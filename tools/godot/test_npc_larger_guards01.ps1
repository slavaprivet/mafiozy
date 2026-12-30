param([Parameter(Mandatory=$true)][string]$OutputRoot)
$ErrorActionPreference = 'Stop'
$out = [IO.Path]::GetFullPath($OutputRoot)
if (Test-Path -LiteralPath $out) { throw 'Existing evidence preserved; use a new OutputRoot.' }
[IO.Directory]::CreateDirectory($out) | Out-Null
$launcher = Join-Path $PSScriptRoot 'start_npc_model01.ps1'
$global:npcTrialUnexpectedControl = 0
function Get-NetTCPConnection {
    [CmdletBinding()]param([int]$LocalPort, [string]$State)
    $global:npcTrialUnexpectedControl++
    throw 'UNEXPECTED_CONTROL_FLOW: preflight reached listener lookup'
}
function Stop-Process {
    [CmdletBinding()]param([int]$Id)
    $global:npcTrialUnexpectedControl++
    throw 'UNEXPECTED_CONTROL_FLOW: stop blocked by test'
}
function Start-Process {
    [CmdletBinding()]param([string]$FilePath,[string[]]$ArgumentList,[string]$WindowStyle,
        [switch]$PassThru,[string]$RedirectStandardOutput,[string]$RedirectStandardError)
    $global:npcTrialUnexpectedControl++
    throw 'UNEXPECTED_CONTROL_FLOW: start blocked by test'
}
$cases = @(
    @{name='no_trial_flag';args=@{ModelVariant='larger';Backend='vulkan';GpuLayers=12};expected='requires explicit -TrialLarger'},
    @{name='implicit_variant';args=@{TrialLarger=$true;Backend='vulkan';GpuLayers=12};expected='requires explicit -ModelVariant larger'},
    @{name='implicit_backend';args=@{TrialLarger=$true;ModelVariant='larger';GpuLayers=12};expected='requires an explicit cpu/vulkan'},
    @{name='implicit_gpu_layers';args=@{TrialLarger=$true;ModelVariant='larger';Backend='vulkan'};expected='requires explicit GPU layers'},
    @{name='unproved_gpu24';args=@{TrialLarger=$true;ModelVariant='larger';Backend='vulkan';GpuLayers=24};expected='capped at 12'},
    @{name='cpu_with_gpu_layers';args=@{TrialLarger=$true;ModelVariant='larger';Backend='cpu';GpuLayers=1};expected='Invalid GPU layer configuration'},
    @{name='missing_cpu_receipt';args=@{TrialLarger=$true;ModelVariant='larger';Backend='cpu';GpuLayers=0};expected='Run install_npc_model01.py first'},
    @{name='missing_vulkan_receipt';args=@{TrialLarger=$true;ModelVariant='larger';Backend='vulkan';GpuLayers=12};expected='Run install_npc_model01.py first'},
    @{name='wrong_receipt_variant';args=@{TrialLarger=$true;ModelVariant='larger';Backend='cpu';GpuLayers=0};expected='receipt variant mismatch'},
    @{name='partial_model';args=@{TrialLarger=$true;ModelVariant='larger';Backend='cpu';GpuLayers=0};expected='requires the complete pinned9B'},
    @{name='larger_as_normal_receipt';args=@{Backend='cpu';GpuLayers=0};expected='cannot become the normal profile'}
)
$rows = @()
foreach ($test in $cases) {
    $root = Join-Path $out $test.name
    if ($test.name -in @('wrong_receipt_variant','partial_model','larger_as_normal_receipt')) {
        [IO.Directory]::CreateDirectory($root) | Out-Null
        $receipt = @{variant='larger';files=@()}
        if ($test.name -eq 'wrong_receipt_variant') { $receipt.variant='modern' }
        if ($test.name -eq 'partial_model') {
            $model = Join-Path $root 'Qwen3.5-9B-Q4_K_M.gguf'
            [IO.File]::WriteAllText($model, 'not a complete model')
            $receipt.model_file=$model
            $receipt.files=@(@{path=$model;sha256='cd76ec205963b3b33350093e6904d9de16c4e666fd104e1f632d25c7f15f2a13'})
        }
        $receiptName = if ($test.name -eq 'larger_as_normal_receipt') { 'INSTALL_RECEIPT.json' } else { 'INSTALL_larger.json' }
        $receipt | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $root $receiptName) -Encoding utf8
    }
    $arguments = $test.args.Clone()
    $arguments.RuntimeRoot=$root
    $arguments.Restart=$true
    $failure=''
    try { & $launcher @arguments | Out-Null } catch { $failure=$_.Exception.Message }
    $passed = $failure.Contains([string]$test.expected) -and $global:npcTrialUnexpectedControl -eq 0
    $rows += @{case=$test.name;passed=$passed;failure=$failure;expected_fragment=$test.expected;arguments=$arguments}
    Write-Output "NPC_LARGER_GUARDS01 $($test.name) passed=$passed"
}
$ok = @($rows | Where-Object { -not $_.passed }).Count -eq 0
@{scope='Preflight rejection tests only, isolated synthetic receipt roots; no model inference or valid9B launch tested. Unexpected listener/start/stop operations blocked.';
    passed=$ok;unexpected_control_calls=$global:npcTrialUnexpectedControl;cases=$rows;
    launcher_sha256=(Get-FileHash -LiteralPath $launcher -Algorithm SHA256).Hash.ToLowerInvariant()} |
    ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $out 'REPORT.json') -Encoding utf8
exit [int](-not $ok)
