param([ValidateRange(30,540)][int]$Seconds = 540)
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
Write-Output "Opening bounded NPC chat QA session for $Seconds seconds; evidence: $evidence"
& python $scheduler run --mode graphical --project $projectRoot --timeout 600 --wait-seconds 120 `
    --out ($evidence + '_run') -- $engine --path $projectRoot `
    --script 'res://scripts/tests/observe_npc_chat01.gd' -- '--npc-chat=1' `
    "--npc-qa-duration=$Seconds" '--npc-qa-clearing=1' "--npc-qa-out=$evidence"
if ($LASTEXITCODE -ne 0) { throw 'QA session did not pass; inspect its preserved logs.' }
