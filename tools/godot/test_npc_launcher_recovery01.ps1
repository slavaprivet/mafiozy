param([Parameter(Mandatory=$true)][string]$OutputRoot,
    [string]$LauncherPath = (Join-Path $PSScriptRoot 'start_npc_model01.ps1'),
    [ValidateSet('all','healthy_reuse','unhealthy_reuse','unhealthy_stop','unhealthy_restart','bad_pid','bad_start','bad_model','foreign_executable','multiple_listeners')]
    [string]$CaseName = 'all')
$ErrorActionPreference = 'Stop'
if ($CaseName -eq 'all') {
    $results = @()
    foreach ($case in @('healthy_reuse','unhealthy_reuse','unhealthy_stop','unhealthy_restart','bad_pid','bad_start','bad_model','foreign_executable','multiple_listeners')) {
        & $PSCommandPath -OutputRoot $OutputRoot -LauncherPath $LauncherPath -CaseName $case
        $results += Get-Content -LiteralPath (Join-Path $OutputRoot "$case/REPORT.json") -Raw | ConvertFrom-Json
    }
    @{ scope = 'Real expendable Python HTTP processes and native identity/stop APIs. Listener lookup and health URI redirected to fixture-only ephemeral ports. Not an LLM or game test.';
       passed = @($results | Where-Object { -not $_.passed }).Count -eq 0; cases = $results } |
       ConvertTo-Json -Depth 10 | Set-Content -LiteralPath (Join-Path $OutputRoot 'REPORT.json') -Encoding utf8
    exit [int](@($results | Where-Object { -not $_.passed }).Count -ne 0)
}
$caseRoot = [IO.Path]::GetFullPath((Join-Path $OutputRoot $CaseName))
if (Test-Path -LiteralPath $caseRoot) { throw 'Existing evidence preserved; use a new OutputRoot.' }
[IO.Directory]::CreateDirectory($caseRoot) | Out-Null
$python = (Get-Command python -ErrorAction Stop).Source
$readyPath = Join-Path $caseRoot 'READY.json'
$model = Join-Path $caseRoot 'fixture-model.txt'
[IO.File]::WriteAllText($model, 'TEST FIXTURE ONLY; NOT A MODEL')
$fixture = Join-Path $PSScriptRoot 'npc_recovery_fixture01.py'
$mode = if ($CaseName -eq 'healthy_reuse') { 'healthy' } else { 'unhealthy' }
$process = Start-Process -FilePath $python -ArgumentList @('-u', ('"'+$fixture+'"'), '--mode', $mode,
    '--ready', ('"'+$readyPath+'"'), '--fake-model', ('"'+$model+'"'), '-ngl', '0', '-t', '4') `
    -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $caseRoot 'fixture.stdout.txt') `
    -RedirectStandardError (Join-Path $caseRoot 'fixture.stderr.txt')
try {
    for ($attempt=0; $attempt -lt 50 -and -not (Test-Path -LiteralPath $readyPath); $attempt++) { Start-Sleep -Milliseconds 100 }
    $port = [int](Get-Content -LiteralPath $readyPath -Raw | ConvertFrom-Json).port
    $live = Get-CimInstance Win32_Process -Filter "ProcessId=$($process.Id)"
    $exe = [string]$live.ExecutablePath
    $owned = @{pid=$process.Id; started_utc=$process.StartTime.ToUniversalTime().ToString('o');server=$exe;model=$model;backend='cpu';threads=4;gpu_layers=0}
    $receipt = @{variant='fixture';server=$exe;server_sha256=(Get-FileHash -LiteralPath $exe -Algorithm SHA256).Hash.ToLowerInvariant();model_file=$model;
        files=@(@{path=$model;sha256=(Get-FileHash -LiteralPath $model -Algorithm SHA256).Hash.ToLowerInvariant()})}
    if ($CaseName -eq 'bad_pid') { $owned.pid = $process.Id + 1 }
    if ($CaseName -eq 'bad_start') { $owned.started_utc = $process.StartTime.ToUniversalTime().AddSeconds(-1).ToString('o') }
    if ($CaseName -eq 'bad_model') { $owned.model = Join-Path $caseRoot 'different-model.txt' }
    if ($CaseName -eq 'foreign_executable') {
        $receipt.server = $model
        $receipt.server_sha256 = (Get-FileHash -LiteralPath $model -Algorithm SHA256).Hash.ToLowerInvariant()
    }
    $owned | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $caseRoot 'SERVER.json') -Encoding utf8
    $receipt | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $caseRoot 'INSTALL_RECEIPT.json') -Encoding utf8
    $global:npcRecoveryPid = $process.Id
    $global:npcRecoveryStarted = $process.StartTime.ToUniversalTime()
    $global:npcRecoveryPort = $port
    $global:npcRecoveryCase = $CaseName
    $global:npcRecoveryHealthCalls = 0
    $global:npcRecoveryStopCalls = 0
    function Get-NetTCPConnection {
        [CmdletBinding()]param([int]$LocalPort, [string]$State)
        if ($LocalPort -ne 8086) { throw 'Unexpected port request' }
        $found = @(NetTCPIP\Get-NetTCPConnection -LocalPort $global:npcRecoveryPort -State Listen -ErrorAction Stop)
        if ($found.Count -ne 1 -or $found[0].OwningProcess -ne $global:npcRecoveryPid) { throw 'Fixture identity changed' }
        $found
        if ($global:npcRecoveryCase -eq 'multiple_listeners') { $found }
    }
    function Invoke-RestMethod {
        [CmdletBinding()]param([string]$Uri, [int]$TimeoutSec)
        if ($Uri -ne 'http://127.0.0.1:8086/health') { throw 'Unexpected network request' }
        $global:npcRecoveryHealthCalls++
        Microsoft.PowerShell.Utility\Invoke-RestMethod -Uri "http://127.0.0.1:$($global:npcRecoveryPort)/health" -TimeoutSec $TimeoutSec
    }
    function Stop-Process {
        [CmdletBinding()]param([int]$Id)
        if ($Id -ne $global:npcRecoveryPid) { throw 'Attempt to stop a non-fixture process blocked' }
        $target = Get-Process -Id $Id -ErrorAction Stop
        if ($target.StartTime.ToUniversalTime() -ne $global:npcRecoveryStarted -or $target.ProcessName -ne 'python') { throw 'Fixture ownership changed; stop blocked' }
        $global:npcRecoveryStopCalls++
        if ($global:npcRecoveryCase -eq 'unhealthy_restart') { throw 'NPC_RECOVERY_RESTART_REACHED' }
        Microsoft.PowerShell.Management\Stop-Process -Id $Id -ErrorAction Stop
    }
    $failure = ''
    try {
        if ($CaseName -in @('healthy_reuse','unhealthy_reuse')) { & $LauncherPath -RuntimeRoot $caseRoot -Backend cpu -GpuLayers 0 -Threads 4 | Out-Null }
        elseif ($CaseName -eq 'unhealthy_restart') { & $LauncherPath -RuntimeRoot $caseRoot -Backend cpu -GpuLayers 0 -Threads 4 -Restart | Out-Null }
        else { & $LauncherPath -RuntimeRoot $caseRoot -Backend cpu -GpuLayers 0 -Threads 4 -StopOnly | Out-Null }
    } catch { $failure = $_.Exception.Message }
    $process.Refresh()
    $stopped = $process.HasExited
    $passed = switch ($CaseName) {
        'healthy_reuse' { $failure -eq '' -and -not $stopped -and $global:npcRecoveryStopCalls -eq 0 -and $global:npcRecoveryHealthCalls -eq 1 }
        'unhealthy_reuse' { $failure -ne '' -and -not $stopped -and $global:npcRecoveryStopCalls -eq 0 -and $global:npcRecoveryHealthCalls -eq 1 }
        'unhealthy_stop' { $failure -eq '' -and $stopped -and $global:npcRecoveryStopCalls -eq 1 -and $global:npcRecoveryHealthCalls -eq 0 }
        'unhealthy_restart' { $failure -eq 'NPC_RECOVERY_RESTART_REACHED' -and -not $stopped -and $global:npcRecoveryStopCalls -eq 1 -and $global:npcRecoveryHealthCalls -eq 0 }
        default { $failure -ne '' -and -not $stopped -and $global:npcRecoveryStopCalls -eq 0 }
    }
    @{ case=$CaseName; passed=[bool]$passed; fixture_pid=$process.Id; fixture_started_utc=$global:npcRecoveryStarted.ToString('o');
       fixture_port=$port; fixture_stopped=$stopped; failure=$failure; health_calls=$global:npcRecoveryHealthCalls;
       stop_calls=$global:npcRecoveryStopCalls; launcher=$LauncherPath;
       launcher_sha256=(Get-FileHash -LiteralPath $LauncherPath -Algorithm SHA256).Hash.ToLowerInvariant();
       harness_sha256=(Get-FileHash -LiteralPath $PSCommandPath -Algorithm SHA256).Hash.ToLowerInvariant();
       scope='Real expendable process; fixture-only redirected listener/health, native CIM identity; Restart stops intercepted before replacement startup.' } |
       ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $caseRoot 'REPORT.json') -Encoding utf8
    Write-Output "NPC_LAUNCHER_RECOVERY01 $CaseName passed=$passed health=$global:npcRecoveryHealthCalls stop=$global:npcRecoveryStopCalls"
} finally {
    $process.Refresh()
    if (-not $process.HasExited) {
        $cleanup = Get-Process -Id $process.Id -ErrorAction Stop
        if ($cleanup.StartTime.ToUniversalTime() -ne $process.StartTime.ToUniversalTime() -or $cleanup.ProcessName -ne 'python') { throw 'Cleanup identity mismatch; preserved' }
        Microsoft.PowerShell.Management\Stop-Process -Id $cleanup.Id -ErrorAction Stop
        $cleanup.WaitForExit(5000) | Out-Null
    }
}
exit [int](-not $passed)
