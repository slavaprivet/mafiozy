param([ValidateRange(30,540)][int]$Seconds = 540, [switch]$Traits, [switch]$Interactions)
$ErrorActionPreference = 'Stop'
$repoRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$projectRoot = Join-Path $repoRoot 'godot/mafiozi_walk'
$engine = Join-Path $env:LOCALAPPDATA 'MafioziTools/Godot-4.7.2/Godot_v4.7.2-stable_win64.exe'
if (-not (Test-Path -LiteralPath $engine)) { throw 'Pinned Godot engine is missing.' }
& (Join-Path $PSScriptRoot 'start_npc_model01.ps1')
if ($LASTEXITCODE -ne 0) { throw 'Local model startup failed; no game started.' }
$stamp = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssfff')
$evidence = Join-Path $repoRoot "docs/ai/LIVING_NPC01_20261229/manual_$stamp"
$scheduler = Join-Path $PSScriptRoot 'test_scheduler.py'
$showTraits = $Traits -or $Interactions
$observer = if ($showTraits) { Join-Path $PSScriptRoot 'test_npc_traits_ui01.gd' } else { 'res://scripts/tests/observe_npc_chat01.gd' }
$qaOptions = @('--npc-chat=1', '--no-open-world', "--npc-qa-duration=$Seconds", "--npc-qa-out=$evidence")
if ($Interactions) { $qaOptions += '--npc-interactions=1' }
if ($showTraits) { $qaOptions += '--npc-qa-manual=1' } else { $qaOptions += '--npc-qa-clearing=1' }
Write-Output "Opening bounded NPC chat QA session for $Seconds seconds; evidence: $evidence"
& python $scheduler run --mode graphical --project $projectRoot --timeout 600 --wait-seconds 120 `
    --out ($evidence + '_run') -- $engine --path $projectRoot `
    --script $observer '--' @qaOptions
if ($LASTEXITCODE -ne 0) { throw 'QA session did not pass; inspect its preserved logs.' }
