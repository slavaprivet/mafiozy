param([Parameter(Mandatory=$true)][string]$OutputFile, [int]$Seconds = 600,
    [switch]$IncludeGpu)
$ErrorActionPreference = 'Stop'
$deadline = [DateTime]::UtcNow.AddSeconds($Seconds)
while ([DateTime]::UtcNow -lt $deadline) {
    $rows = @(Get-CimInstance Win32_Process | Where-Object {
        ($_.Name -like 'Godot*' -and $_.CommandLine -like '*living_npc01_20261229*') -or
        ($_.Name -eq 'llama-server.exe' -and $_.ExecutablePath -like 'D:\KnightLocalAI\*')
    } | ForEach-Object {
        try {
            $sampleProcess = Get-Process -Id $_.ProcessId -ErrorAction Stop
            @{ pid = $sampleProcess.Id; name = $sampleProcess.ProcessName;
                started = $sampleProcess.StartTime.ToUniversalTime().ToString('o');
                cpu_seconds = $sampleProcess.CPU; working_set = $sampleProcess.WorkingSet64;
                private_bytes = $sampleProcess.PrivateMemorySize64 }
        } catch { }
    })
    $os = Get-CimInstance Win32_OperatingSystem
    $gpuSample = $null
    if ($IncludeGpu) {
        if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) {
            $gpuRows = @(nvidia-smi --query-gpu=index,name,memory.used,memory.total,utilization.gpu --format=csv,noheader,nounits 2>$null)
            $gpuSample = @{ fields = @('index','name','memory_used_mib','memory_total_mib','utilization_percent');
                csv_rows = $gpuRows; exit_code = $LASTEXITCODE }
        } else { $gpuSample = @{ error = 'nvidia-smi unavailable' } }
    }
    @{ utc = [DateTime]::UtcNow.ToString('o'); processes = $rows;
        gpu_sample = $gpuSample;
        free_ram_kib = $os.FreePhysicalMemory; total_ram_kib = $os.TotalVisibleMemorySize } |
        ConvertTo-Json -Compress -Depth 4 | Add-Content -LiteralPath $OutputFile -Encoding utf8
    Start-Sleep -Seconds 10
}
