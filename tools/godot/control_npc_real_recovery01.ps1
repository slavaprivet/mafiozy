param([Parameter(Mandatory=$true)][string]$OutputRoot)
$ErrorActionPreference = 'Stop'
$out = [IO.Path]::GetFullPath($OutputRoot)
if (Test-Path -LiteralPath $out) { throw 'Existing evidence preserved; use a new OutputRoot.' }
[IO.Directory]::CreateDirectory($out) | Out-Null
function Write-RecoveryReceipt01([string]$Name, [object]$Data) {
    $target = Join-Path $out $Name
    $temporary = $target + '.tmp'
    [IO.File]::WriteAllText($temporary, ($Data | ConvertTo-Json -Depth 12), [Text.UTF8Encoding]::new($false))
    [IO.File]::Move($temporary, $target)
}
$runtimeRoot = 'D:/KnightLocalAI'
$record = Get-Content -LiteralPath (Join-Path $runtimeRoot 'SERVER.json') -Raw | ConvertFrom-Json
$vk = Get-Content -LiteralPath (Join-Path $runtimeRoot 'RUNTIME_vulkan.json') -Raw | ConvertFrom-Json
$model = [IO.Path]::GetFullPath((Join-Path $runtimeRoot 'Qwen3.5-4B-Q4_K_M.gguf'))
function Get-RecoveryOwnedModel01 {
    $native = Get-CimInstance Win32_Process -Filter "ProcessId=$($record.pid)"
    $owner = Get-Process -Id $record.pid -ErrorAction Stop
    if ($record.server -ne $vk.server -or $native.ExecutablePath -ne $vk.server -or
        $owner.StartTime.ToUniversalTime() -ne [datetime]$record.started_utc -or
        $native.CommandLine.IndexOf($model, [StringComparison]::OrdinalIgnoreCase) -lt 0 -or
        $native.CommandLine -notmatch '(?:^|\s)-ngl\s+24(?:\s|$)' -or
        $native.CommandLine -notmatch '(?:^|\s)-t\s+4(?:\s|$)') { throw 'Expected exact owned4B process/profile not found; no stop authorized.' }
    return $owner
}
$owner = Get-RecoveryOwnedModel01
if ((Get-FileHash -LiteralPath $vk.server -Algorithm SHA256).Hash.ToLowerInvariant() -ne $vk.server_sha256) { throw 'Pinned server executable changed; preserved.' }
$receiptHash = (Get-FileHash -LiteralPath (Join-Path $runtimeRoot 'INSTALL_RECEIPT.json') -Algorithm SHA256).Hash
$props = Invoke-RestMethod -Uri 'http://127.0.0.1:8086/props' -TimeoutSec 5
if ([IO.Path]::GetFullPath([string]$props.model_path) -ne $model) { throw 'Actual loaded model differs; preserved.' }
Write-RecoveryReceipt01 'MODEL_BEFORE.json' @{record=$record;actual_loaded_model=$props.model_path;receipt_sha256=$receiptHash;observed_utc=[DateTime]::UtcNow.ToString('o')}
$stopped = $false
try {
    $deadline = [DateTime]::UtcNow.AddSeconds(180)
    $marker = $null
    while ([DateTime]::UtcNow -lt $deadline) {
        if (Test-Path -LiteralPath (Join-Path $out 'MODEL_STOP_SKIPPED.json')) { throw 'Game fixture skipped interruption; model preserved.' }
        if (Test-Path -LiteralPath (Join-Path $out 'MODEL_STOP_REQUESTED.json')) {
            try { $marker = Get-Content -LiteralPath (Join-Path $out 'MODEL_STOP_REQUESTED.json') -Raw | ConvertFrom-Json } catch { $marker=$null }
            if ($null -ne $marker) { break }
        }
        Start-Sleep -Milliseconds 50
    }
    if ($null -eq $marker -or $marker.pending_id -le 0 -or ([string]$marker.actual_partial).Length -lt 3) { throw 'No genuine pending stream marker; model preserved.' }
    $owner = Get-RecoveryOwnedModel01
    Microsoft.PowerShell.Management\Stop-Process -Id $owner.Id -ErrorAction Stop
    if (-not $owner.WaitForExit(5000)) { throw 'Exact owned model has not exited; no replacement started.' }
    $stopped = $true
    Write-RecoveryReceipt01 'MODEL_STOPPED.json' @{old_pid=$owner.Id;old_started_utc=$record.started_utc;stopped_utc=[DateTime]::UtcNow.ToString('o');stream_marker=$marker;scope='Direct exact-owned process stop for actual in-flight SSE failure test; no foreign process touched.'}
    & (Join-Path $PSScriptRoot 'start_npc_model01.ps1') -ModelVariant modern -Backend vulkan -GpuLayers 24 -Threads 4 -Restart
    if ($LASTEXITCODE -ne 0) { throw 'Actual model restart wrapper failed; inspect same owned process before retry.' }
    $new = Get-Content -LiteralPath (Join-Path $runtimeRoot 'SERVER.json') -Raw | ConvertFrom-Json
    $native = Get-CimInstance Win32_Process -Filter "ProcessId=$($new.pid)"
    $newOwner = Get-Process -Id $new.pid -ErrorAction Stop
    $health = Invoke-RestMethod -Uri 'http://127.0.0.1:8086/health' -TimeoutSec 5
    $props = Invoke-RestMethod -Uri 'http://127.0.0.1:8086/props' -TimeoutSec 5
    $unchangedReceipt = $receiptHash -eq (Get-FileHash -LiteralPath (Join-Path $runtimeRoot 'INSTALL_RECEIPT.json') -Algorithm SHA256).Hash
    $ready = $health.status -eq 'ok' -and [IO.Path]::GetFullPath([string]$props.model_path) -eq $model -and
        $new.pid -ne $record.pid -and $native.ExecutablePath -eq $vk.server -and
        $newOwner.StartTime.ToUniversalTime() -eq [datetime]$new.started_utc -and
        $new.gpu_layers -eq 24 -and $new.batch_tokens -eq 128 -and $unchangedReceipt
    if (-not $ready) { throw 'Restored model identity/profile/receipt mismatch; inspect native state.' }
    Write-RecoveryReceipt01 'MODEL_RESTORED.json' @{ready=$true;old_pid=$record.pid;new_record=$new;new_native=$native.CommandLine;health=$health.status;actual_loaded_model=$props.model_path;active_receipt_unchanged=$unchangedReceipt;observed_utc=[DateTime]::UtcNow.ToString('o')}
} catch {
    Write-RecoveryReceipt01 'MODEL_RECOVERY_ERROR.json' @{failure=$_.Exception.Message;old_model_stopped=$stopped;observed_utc=[DateTime]::UtcNow.ToString('o');instruction='Inspect exact native process/health; never start another instance on timeout alone.'}
    throw
}
