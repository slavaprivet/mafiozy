param([string]$RuntimeRoot = 'D:/KnightLocalAI', [switch]$Restart, [switch]$StopOnly, [switch]$TrialLarger,
    [switch]$TestSlotMaintenance,
    [ValidateRange(1,8)][int]$Threads = 4,
    [ValidateSet('current','small','balanced','russian','modern','larger')][string]$ModelVariant = 'current',
    [ValidateSet('current','cpu','vulkan')][string]$Backend = 'current',
    [ValidateRange(0,40)][int]$GpuLayers = 0)
$ErrorActionPreference = 'Stop'
if ($ModelVariant -eq 'larger' -and -not $TrialLarger) { throw 'Larger model requires explicit -TrialLarger; normal profile preserved.' }
if ($TrialLarger) {
    if ($ModelVariant -ne 'larger') { throw 'TrialLarger requires explicit -ModelVariant larger.' }
    if ($Backend -notin @('cpu','vulkan')) { throw 'TrialLarger requires an explicit cpu/vulkan backend.' }
    if ($Backend -eq 'vulkan' -and -not $PSBoundParameters.ContainsKey('GpuLayers')) { throw 'TrialLarger requires explicit GPU layers; do not inherit the 4B profile.' }
    if ($GpuLayers -gt 12) { throw 'Initial larger trial is capped at 12 GPU layers until actual allocation is verified.' }
}
$serverRecordPath = Join-Path $RuntimeRoot 'SERVER.json'
$recorded = if (Test-Path -LiteralPath $serverRecordPath) {
    Get-Content -LiteralPath $serverRecordPath -Raw | ConvertFrom-Json
} else { $null }
$chosenBackend = $Backend
if ($chosenBackend -eq 'current') {
    $chosenBackend = if ($null -ne $recorded -and $recorded.PSObject.Properties.Name -contains 'backend') { [string]$recorded.backend } else { 'cpu' }
    if ($chosenBackend -notin @('cpu','vulkan')) { throw 'Unknown recorded backend; preserved.' }
    if (-not $PSBoundParameters.ContainsKey('Threads') -and $null -ne $recorded) {
        $Threads = [int]$recorded.threads
        if ($Threads -lt 1 -or $Threads -gt 8) { throw 'Invalid recorded thread count; preserved.' }
    }
}
if (-not $PSBoundParameters.ContainsKey('GpuLayers') -and $chosenBackend -eq 'vulkan') {
    $GpuLayers = if ($Backend -eq 'current' -and $null -ne $recorded) { [int]$recorded.gpu_layers } else { 12 }
}
if ($GpuLayers -lt 0 -or $GpuLayers -gt 40 -or ($chosenBackend -eq 'cpu' -and $GpuLayers -ne 0)) {
    throw 'Invalid GPU layer configuration; no process changed.'
}
$receiptPath = Join-Path $RuntimeRoot 'INSTALL_RECEIPT.json'
if ($ModelVariant -ne 'current') { $receiptPath = Join-Path $RuntimeRoot "INSTALL_$ModelVariant.json" }
if (-not (Test-Path -LiteralPath $receiptPath)) { throw 'Run install_npc_model01.py first.' }
$receipt = Get-Content -LiteralPath $receiptPath -Raw | ConvertFrom-Json
if ([string]$receipt.variant -eq 'larger' -and -not $TrialLarger) { throw 'A larger receipt cannot become the normal profile without explicit trial.' }
if ($TrialLarger) {
    if ([string]$receipt.variant -ne 'larger') { throw 'Larger trial receipt variant mismatch.' }
    $trialModel = [IO.Path]::GetFullPath([string]$receipt.model_file)
    $trialPins = @($receipt.files | Where-Object { [IO.Path]::GetFullPath([string]$_.path) -eq $trialModel })
    if ([IO.Path]::GetFileName($trialModel) -ne 'Qwen3.5-9B-Q4_K_M.gguf' -or
        -not (Test-Path -LiteralPath $trialModel) -or
        (Get-Item -LiteralPath $trialModel).Length -ne 5627044256 -or $trialPins.Count -ne 1 -or
        $trialPins[0].sha256 -ne 'cd76ec205963b3b33350093e6904d9de16c4e666fd104e1f632d25c7f15f2a13') {
        throw 'Larger trial requires the complete pinned9B model and verified installer receipt; partial files are not loadable.'
    }
}
foreach ($file in $receipt.files) {
    if (-not (Test-Path -LiteralPath $file.path)) { throw "Missing pinned file: $($file.path)" }
    if ((Get-FileHash -LiteralPath $file.path -Algorithm SHA256).Hash.ToLowerInvariant() -ne $file.sha256) {
        throw "Pinned runtime/model changed: $($file.path)"
    }
}
if ($receipt.PSObject.Properties.Name -contains 'server_sha256') {
    if ((Get-FileHash -LiteralPath $receipt.server -Algorithm SHA256).Hash.ToLowerInvariant() -ne $receipt.server_sha256) {
        throw 'Extracted server binary changed; preserved for inspection.'
    }
}
$selectedServer = [string]$receipt.server
$selectedServerHash = [string]$receipt.server_sha256
$vulkanReceiptPath = Join-Path $RuntimeRoot 'RUNTIME_vulkan.json'
$vulkanReceipt = if (Test-Path -LiteralPath $vulkanReceiptPath) {
    Get-Content -LiteralPath $vulkanReceiptPath -Raw | ConvertFrom-Json
} else { $null }
if ($chosenBackend -eq 'vulkan') {
    if ($null -eq $vulkanReceipt) { throw 'Run install_npc_vulkan01.py before selecting Vulkan.' }
    $vulkanFolder = [IO.Path]::GetFullPath((Join-Path $RuntimeRoot 'llama-b13368-vulkan')) + [IO.Path]::DirectorySeparatorChar
    foreach ($runtimeFile in $vulkanReceipt.files) {
        $runtimeFilePath = [IO.Path]::GetFullPath([string]$runtimeFile.path)
        if (-not $runtimeFilePath.StartsWith($vulkanFolder, [StringComparison]::OrdinalIgnoreCase) -or
            (Get-FileHash -LiteralPath $runtimeFilePath -Algorithm SHA256).Hash.ToLowerInvariant() -ne $runtimeFile.sha256) {
            throw 'Vulkan runtime path/hash differs from pinned receipt; preserved.'
        }
    }
    $selectedServer = [IO.Path]::GetFullPath([string]$vulkanReceipt.server)
    $selectedServerHash = [string]$vulkanReceipt.server_sha256
    if (-not $selectedServer.StartsWith($vulkanFolder, [StringComparison]::OrdinalIgnoreCase) -or
        (Get-FileHash -LiteralPath $selectedServer -Algorithm SHA256).Hash.ToLowerInvariant() -ne $selectedServerHash) {
        throw 'Selected Vulkan server is not the pinned extracted binary.'
    }
}
$batchThreads = [Math]::Min(6, $Threads + 2)
$model = if ($receipt.PSObject.Properties.Name -contains 'model_file') { $receipt.model_file } else {
    Join-Path $RuntimeRoot 'qwen2.5-1.5b-instruct-q4_k_m.gguf'
}
$port = 8086
$listener = @(Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue)
if ($listener.Count -gt 0) {
    if ($listener.Count -ne 1) { throw 'Ambiguous port 8086 listeners; all processes preserved.' }
    $live = Get-CimInstance Win32_Process -Filter "ProcessId=$($listener[0].OwningProcess)"
    $knownServer = $live.ExecutablePath -eq $receipt.server -or
        ($null -ne $vulkanReceipt -and $live.ExecutablePath -eq $vulkanReceipt.server)
    if (-not $knownServer) { throw 'Port 8086 belongs to another process; preserved.' }
    # Ownership is a native process identity check, not an HTTP readiness check.
    # A hung/loading owned server must still be stoppable with explicit flags.
    $old = Get-Content -LiteralPath (Join-Path $RuntimeRoot 'SERVER.json') -Raw | ConvertFrom-Json
    $ownedProcess = Get-Process -Id $live.ProcessId -ErrorAction Stop
    if ($old.pid -ne $live.ProcessId -or $old.server -ne $live.ExecutablePath -or
        $ownedProcess.StartTime.ToUniversalTime() -ne [datetime]$old.started_utc -or
        $live.CommandLine.IndexOf([string]$old.model, [StringComparison]::OrdinalIgnoreCase) -lt 0) {
        throw 'Existing model is not the exact recorded owned process; preserved.'
    }
    $matchingTarget = $live.ExecutablePath -eq $selectedServer -and
        $live.CommandLine.IndexOf($model, [StringComparison]::OrdinalIgnoreCase) -ge 0 -and
        $live.CommandLine -match "(?:^|\s)-ngl\s+$GpuLayers(?:\s|$)" -and
        $live.CommandLine -match "(?:^|\s)-t\s+$Threads(?:\s|$)"
    # Test cache erasure must be explicit and cannot silently become normal reuse.
    $hasSlotMaintenance = $live.CommandLine -match '(?:^|\s)--slot-save-path(?:\s|$)'
    $matchingTarget = $matchingTarget -and ($hasSlotMaintenance -eq [bool]$TestSlotMaintenance)
    if ($TrialLarger) {
        $matchingTarget = $matchingTarget -and $live.CommandLine -match '(?:^|\s)-b\s+64(?:\s|$)' -and
            $live.CommandLine -match '(?:^|\s)-ub\s+64(?:\s|$)' -and
            $live.CommandLine -match '(?:^|\s)-c\s+4096(?:\s|$)' -and
            $live.CommandLine -match '(?:^|\s)-np\s+1(?:\s|$)'
    }
    if ($matchingTarget -and -not $Restart -and -not $StopOnly) {
        $health = Invoke-RestMethod "http://127.0.0.1:$port/health" -TimeoutSec 5
        if ($health.status -ne 'ok') { throw 'Existing recorded model is not ready; inspect logs or explicitly restart it.' }
        if ($ModelVariant -ne 'current' -and -not $TrialLarger) {
            Copy-Item -LiteralPath $receiptPath -Destination (Join-Path $RuntimeRoot 'INSTALL_RECEIPT.json')
        }
        Write-Output "Existing matching model ready on 127.0.0.1:$port (PID $($live.ProcessId))."
        exit 0
    }
    if (-not $Restart -and -not $StopOnly) { throw 'A different model/backend/profile is running; use -Restart for the recorded owned server.' }
    Stop-Process -Id $ownedProcess.Id -ErrorAction Stop
    if (-not $ownedProcess.WaitForExit(5000)) { throw 'Owned model has not exited; no replacement started.' }
    $stamp = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfff')
    foreach ($stream in @('stdout', 'stderr')) {
        $oldLog = Join-Path $RuntimeRoot "server.$stream.log"
        if (Test-Path -LiteralPath $oldLog) {
            Copy-Item -LiteralPath $oldLog -Destination (Join-Path $RuntimeRoot "server.$stamp.$stream.log")
        }
    }
}
if ($StopOnly) { Write-Output 'Recorded owned model server stopped (or was already absent).'; exit 0 }
$arguments = @('-m', ('"' + $model + '"'), '--alias', 'npc-local', '--host', '127.0.0.1',
    '--port', "$port", '-c', '4096', '-t', "$Threads", '-tb', "$batchThreads", '-ngl', "$GpuLayers", '-np', '1',
    '--no-webui', '--no-slots', '--jinja', '--cache-ram', '256', '--no-cache-idle-slots')
if ($TestSlotMaintenance) {
    # Erase-only QA uses the pinned server's slot-action API. No save/restore
    # requests are issued; normal launches never enable this endpoint.
    $slotFolder = Join-Path $RuntimeRoot 'qa-slot-maintenance'
    New-Item -ItemType Directory -Force -Path $slotFolder | Out-Null
    $arguments += @('--slot-save-path', ('"' + $slotFolder + '"'))
}
$batchTokens = $null
if ([string]$receipt.variant -in @('modern','larger')) {
    # Bound hybrid-model prefill buffers on the user's 16GiB machine.
    $batchTokens = if ($TrialLarger) { 64 } else { 128 }
    $arguments += @('-b', "$batchTokens", '-ub', "$batchTokens")
}
$serverProcess = Start-Process -FilePath $selectedServer -ArgumentList $arguments -WindowStyle Hidden `
    -PassThru -RedirectStandardOutput (Join-Path $RuntimeRoot 'server.stdout.log') `
    -RedirectStandardError (Join-Path $RuntimeRoot 'server.stderr.log')
$serverProcess.PriorityClass = 'BelowNormal'
# Record the process we actually created before waiting for model/shader startup.
# This is ownership/configuration evidence, not a claim that the model is ready.
@{ pid = $serverProcess.Id; started_utc = $serverProcess.StartTime.ToUniversalTime().ToString('o');
    server = $selectedServer; server_sha256 = $selectedServerHash; backend = $chosenBackend;
    endpoint = "http://127.0.0.1:$port/v1/chat/completions";
    model = $model; threads = $Threads; batch_threads = $batchThreads; cache_ram_mib = 256;
    batch_tokens = $batchTokens; microbatch_tokens = $batchTokens;
    trial_larger = [bool]$TrialLarger;
    test_slot_maintenance = [bool]$TestSlotMaintenance;
    gpu_layers = $GpuLayers; context = 4096 } |
    ConvertTo-Json | Set-Content -LiteralPath $serverRecordPath -Encoding utf8
$ready = $false
for ($attempt = 0; $attempt -lt 60; $attempt++) {
    $serverProcess.Refresh()
    if ($serverProcess.HasExited) { throw 'Local model exited; inspect server.stderr.log.' }
    try {
        $health = Invoke-RestMethod "http://127.0.0.1:$port/health" -TimeoutSec 1
        if ($health.status -eq 'ok') { $ready = $true; break }
    } catch { }
    Start-Sleep -Milliseconds 500
}
if (-not $ready) { throw 'Model startup not ready yet; process preserved, inspect logs before retrying.' }
$readyListener = @(Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction Stop)
if ($readyListener.Count -ne 1 -or $readyListener[0].OwningProcess -ne $serverProcess.Id) {
    throw 'Health response was not from the newly started recorded process; processes preserved.'
}
if ($ModelVariant -ne 'current' -and -not $TrialLarger) {
    # Promote only after a verified candidate process reports healthy. A staged
    # download alone must never change the normal launcher to an untested file.
    Copy-Item -LiteralPath $receiptPath -Destination (Join-Path $RuntimeRoot 'INSTALL_RECEIPT.json')
}
Write-Output "Local model ready on 127.0.0.1:$port (PID $($serverProcess.Id))."
if ($TrialLarger) { Write-Output 'Experimental9B trial only; normal INSTALL_RECEIPT.json preserved. Actual game/resource/semantic acceptance is still required.' }
exit 0
