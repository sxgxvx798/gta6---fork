# G:\gta\VICTORY_5060_DEV\tools\run_benchmark.ps1
# Automated reproducible benchmark runner for VIctory (supports both stock moxya and custom RTX 5060 builds).
# Captures: external Windows+NVIDIA telemetry CSV, internal VICTORY_TELEMETRY_CSV (if supported),
# full VIctory INFO log, and parses rendered FPS / frametime percentiles / RAM / Commit / VRAM / OOM / Streamline errors.

param(
    [Parameter(Mandatory=$true)][string]$Name,
    [Parameter(Mandatory=$true)][string]$ExePath,
    [Parameter(Mandatory=$true)][string[]]$ArgsList,
    [string]$WorkDir = "",
    [int]$DurationSec = 90,
    [string]$OutDir = "G:\gta\VICTORY_5060_DEV\bench_results",
    [string]$LogLevel = "info",
    [switch]$AutoEnterWorld
)

$ErrorActionPreference = 'Continue'

# Safety check: never run a second instance if victory is already running
$existing = Get-Process -Name "victory" -ErrorAction SilentlyContinue
if ($existing) {
    Write-Error "ABORT: victory.exe is already running (PID=$($existing.Id)). Do not launch a second instance."
    exit 10
}

if (!(Test-Path $ExePath)) {
    Write-Error "ABORT: ExePath not found: $ExePath"
    exit 11
}

if (-not $WorkDir) { $WorkDir = Split-Path -Parent $ExePath }
if (!(Test-Path $OutDir)) { New-Item -ItemType Directory -Force -Path $OutDir | Out-Null }

$stamp = (Get-Date).ToString("yyyyMMdd-HHmmss")
$runDir = Join-Path $OutDir "${stamp}_${Name}"
New-Item -ItemType Directory -Force -Path $runDir | Out-Null

$monCsv = Join-Path $runDir "monitor.csv"
$intCsv = Join-Path $runDir "internal_telemetry.csv"
$stdoutLog = Join-Path $runDir "stdout.log"
$stderrLog = Join-Path $runDir "stderr.log"
$summaryPath = Join-Path $runDir "summary.json"

# Snapshot existing logs in %LOCALAPPDATA%\victory\logs so we know which new log belongs to this run
$vicLogsDir = Join-Path $env:LOCALAPPDATA "victory\logs"
$beforeLogs = @{}
if (Test-Path $vicLogsDir) {
    Get-ChildItem $vicLogsDir -Filter "*.log" | ForEach-Object { $beforeLogs[$_.Name] = $_.LastWriteTimeUtc }
}

$env:VICTORY_GAME_DIR = "G:\gta\GTA6.Xbox.v1.0.2.1-CYBERLEEK"
$env:VICTORY_CACHE_DIR = "$env:LOCALAPPDATA\VIctory\cache-lowend"
$env:VICTORY_STREAMLINE_DIR = Join-Path $WorkDir "nvidia-sdk\Streamline\bin\x64"
$env:VICTORY_FIDELITYFX_DIR = Join-Path $WorkDir "amd-sdk\FidelityFX\bin"
$env:VICTORY_LOG = $LogLevel
$env:VICTORY_TELEMETRY_CSV = $intCsv

Write-Host "[bench:$Name] Starting $ExePath for ${DurationSec}s..."
Write-Host "[bench:$Name] Args: $($ArgsList -join ' ')"

$proc = Start-Process -FilePath $ExePath -ArgumentList $ArgsList -WorkingDirectory $WorkDir -PassThru -RedirectStandardOutput $stdoutLog -RedirectStandardError $stderrLog

$monJob = Start-Process -FilePath "powershell.exe" -ArgumentList @(
    "-NoProfile", "-ExecutionPolicy", "Bypass",
    "-File", "G:\gta\VICTORY_5060_DEV\tools\victory_monitor.ps1",
    "-OutCsv", $monCsv,
    "-IntervalMs", "1000",
    "-DurationSec", "$($DurationSec + 10)",
    "-TargetPid", "$($proc.Id)",
    "-StopOnExit"
) -PassThru -WindowStyle Hidden

if ($AutoEnterWorld) {
    Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class BenchInput {
    [DllImport("user32.dll")]
    public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);
    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);
    public static void TapEnter() {
        keybd_event(0x0D, 0x1C, 0, UIntPtr.Zero);
        System.Threading.Thread.Sleep(120);
        keybd_event(0x0D, 0x1C, 2, UIntPtr.Zero);
    }
}
"@ -ErrorAction SilentlyContinue
}

$sw = [System.Diagnostics.Stopwatch]::StartNew()
$crashed = $false
$exitCode = $null
$enterSchedule = @(42, 48, 56, 65)
$enterIdx = 0

while ($sw.Elapsed.TotalSeconds -lt $DurationSec) {
    if ($proc.HasExited) {
        $crashed = $true
        $exitCode = $proc.ExitCode
        Write-Warning "[bench:$Name] Process exited early at $([math]::Round($sw.Elapsed.TotalSeconds,1))s with code $exitCode"
        break
    }
    if ($AutoEnterWorld -and $enterIdx -lt $enterSchedule.Count -and $sw.Elapsed.TotalSeconds -ge $enterSchedule[$enterIdx]) {
        try {
            $proc.Refresh()
            if ($proc.MainWindowHandle -ne [IntPtr]::Zero) {
                [void][BenchInput]::SetForegroundWindow($proc.MainWindowHandle)
            }
            [BenchInput]::TapEnter()
            Write-Host "[bench:$Name] Sent Enter (A) at $([math]::Round($sw.Elapsed.TotalSeconds,1))s"
        } catch {}
        $enterIdx++
    }
    Start-Sleep -Milliseconds 500
}

$ranSec = [math]::Round($sw.Elapsed.TotalSeconds, 1)

if (-not $proc.HasExited) {
    Write-Host "[bench:$Name] Stopping cleanly after ${ranSec}s..."
    try {
        # Try graceful close first, then kill
        $proc.CloseMainWindow() | Out-Null
        Start-Sleep -Seconds 2
        if (-not $proc.HasExited) {
            Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
        }
    } catch {}
}

# Wait briefly for monitor to finish flushing
Start-Sleep -Seconds 2
if (-not $monJob.HasExited) {
    Stop-Process -Id $monJob.Id -Force -ErrorAction SilentlyContinue
}

# Copy the newly created VIctory log into $runDir
$runVicLog = $null
if (Test-Path $vicLogsDir) {
    $newest = Get-ChildItem $vicLogsDir -Filter "*.log" | Where-Object {
        (-not $beforeLogs.ContainsKey($_.Name)) -or ($_.LastWriteTimeUtc -gt $beforeLogs[$_.Name])
    } | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1
    if ($newest) {
        $runVicLog = Join-Path $runDir $newest.Name
        Copy-Item -Force $newest.FullName $runVicLog
    }
}

# Parse monitor.csv
$monRows = @()
if (Test-Path $monCsv) { $monRows = Import-Csv $monCsv | Where-Object { [int]$_.pid -gt 0 } }

function MaxCol($rows, $col) {
    if (-not $rows -or $rows.Count -eq 0) { return 0 }
    ($rows | ForEach-Object { [double]$_.$col } | Measure-Object -Maximum).Maximum
}
function AvgCol($rows, $col) {
    if (-not $rows -or $rows.Count -eq 0) { return 0 }
    [math]::Round((($rows | ForEach-Object { [double]$_.$col } | Measure-Object -Average).Average), 2)
}
function MinCol($rows, $col) {
    if (-not $rows -or $rows.Count -eq 0) { return 0 }
    ($rows | ForEach-Object { [double]$_.$col } | Measure-Object -Minimum).Minimum
}

# Parse internal_telemetry.csv if present
$intRows = @()
if (Test-Path $intCsv) { $intRows = Import-Csv $intCsv | Where-Object { [double]$_.rendered_fps -gt 0 } }

# Parse VIctory log for FPS lines, OOMs, Streamline warnings, DXGI lines, and in-world 3D frames
$oomCount = 0; $slVramWarns = 0; $presentCommonWarns = 0; $deviceRemoved = 0
$logFpsList = @(); $logP95List = @(); $logP99List = @()
$worldFpsList = @(); $worldMsList = @(); $maxDraws = 0
$shaderHits = 0; $shaderMisses = 0
$dxgiVramPeakLog = 0; $dxgiSharedPeakLog = 0

if ($runVicLog -and (Test-Path $runVicLog)) {
    $content = Get-Content $runVicLog -ErrorAction SilentlyContinue
    foreach ($line in $content) {
        if ($line -match "0x8007000E|OUTOFMEMORY|no upload buffer|D3D12 buffer allocation failed") { $oomCount++ }
        if ($line -match "out of VRAM \(39\)|Exceeded VRAM budget") { $slVramWarns++ }
        if ($line -match "presentCommon\(\) was not observed") { $presentCommonWarns++ }
        if ($line -match "DEVICE_REMOVED|0x887A0005|DEVICE_HUNG|0x887A0006") { $deviceRemoved++ }
        if ($line -match "frame times: \d+ frames, median ([0-9.]+) ms, p95 ([0-9.]+), p99 ([0-9.]+)") {
            $med = [double]$Matches[1]
            if ($med -gt 0) { $logFpsList += (1000.0 / $med) }
            $logP95List += [double]$Matches[2]
            $logP99List += [double]$Matches[3]
        }
        if ($line -match "([0-9.]+) fps, ([0-9.]+) ms/frame .*, (\d+) draws/frame") {
            $f = [double]$Matches[1]; $ms = [double]$Matches[2]; $dr = [int]$Matches[3]
            if ($dr -gt $maxDraws) { $maxDraws = $dr }
            if ($dr -ge 100 -and $f -gt 0) {
                $worldFpsList += $f
                $worldMsList += $ms
            }
        }
        if ($line -match "the card's own: budget \d+ MB, in use (\d+) MB.*shared with the card: budget \d+ MB, in use (\d+) MB") {
            $vu = [int]$Matches[1]; $su = [int]$Matches[2]
            if ($vu -gt $dxgiVramPeakLog) { $dxgiVramPeakLog = $vu }
            if ($su -gt $dxgiSharedPeakLog) { $dxgiSharedPeakLog = $su }
        }
        if ($line -match "shaders: (\d+) from cache, (\d+) translated") {
            $shaderHits = [int]$Matches[1]
            $shaderMisses = [int]$Matches[2]
        }
    }
}

$avgRenderedFps = if ($intRows.Count -gt 0) { AvgCol $intRows "rendered_fps" } elseif ($logFpsList.Count -gt 0) { [math]::Round(($logFpsList | Measure-Object -Average).Average, 2) } else { 0 }
$avgDisplayedFps = if ($intRows.Count -gt 0) { AvgCol $intRows "displayed_fps" } else { 0 }
$worldAvgFps = if ($worldFpsList.Count -gt 0) { [math]::Round(($worldFpsList | Measure-Object -Average).Average, 2) } else { 0 }
$worldMinFps = if ($worldFpsList.Count -gt 0) { [math]::Round(($worldFpsList | Measure-Object -Minimum).Minimum, 2) } else { 0 }
$avgP95Ms = if ($intRows.Count -gt 0) { AvgCol $intRows "p95_ms" } elseif ($logP95List.Count -gt 0) { [math]::Round(($logP95List | Measure-Object -Average).Average, 2) } else { 0 }
$avgP99Ms = if ($intRows.Count -gt 0) { AvgCol $intRows "p99_ms" } elseif ($logP99List.Count -gt 0) { [math]::Round(($logP99List | Measure-Object -Average).Average, 2) } else { 0 }
$maxP99Ms = if ($intRows.Count -gt 0) { MaxCol $intRows "p99_ms" } elseif ($logP99List.Count -gt 0) { ($logP99List | Measure-Object -Maximum).Maximum } else { 0 }

$summary = [ordered]@{
    name = $Name
    timestamp = $stamp
    exe = $ExePath
    ran_sec = $ranSec
    crashed = $crashed
    exit_code = $exitCode
    samples_monitor = $monRows.Count
    samples_internal = $intRows.Count
    in_world_samples = $worldFpsList.Count
    max_draws_per_frame = $maxDraws
    in_world_avg_fps = $worldAvgFps
    in_world_min_fps = $worldMinFps
    avg_rendered_fps = $avgRenderedFps
    avg_displayed_fps = $avgDisplayedFps
    avg_p95_ms = $avgP95Ms
    avg_p99_ms = $avgP99Ms
    max_p99_ms = $maxP99Ms
    peak_proc_private_mb = MaxCol $monRows "proc_private_mb"
    peak_proc_ws_mb = MaxCol $monRows "proc_ws_mb"
    peak_proc_private_ws_mb = MaxCol $monRows "proc_private_ws_mb"
    min_sys_phys_avail_mb = MinCol $monRows "sys_phys_avail_mb"
    peak_sys_commit_used_mb = MaxCol $monRows "sys_commit_used_mb"
    peak_pagefile_used_mb = MaxCol $monRows "pagefile_used_mb"
    peak_vram_used_mb = MaxCol $monRows "gpu_vram_used_mb"
    avg_vram_used_mb = AvgCol $monRows "gpu_vram_used_mb"
    peak_dxgi_vram_mb = [math]::Max((MaxCol $intRows "dxgi_vram_used_mb"), $dxgiVramPeakLog)
    peak_dxgi_shared_mb = [math]::Max((MaxCol $intRows "dxgi_shared_used_mb"), $dxgiSharedPeakLog)
    avg_gpu_util_pct = AvgCol $monRows "gpu_util_pct"
    avg_cpu_pct = AvgCol $monRows "proc_cpu_pct"
    peak_gpu_temp_c = MaxCol $monRows "gpu_temp_c"
    avg_gpu_power_w = AvgCol $monRows "gpu_power_w"
    oom_errors = $oomCount
    sl_vram_warns = $slVramWarns
    present_common_warns = $presentCommonWarns
    device_removed = $deviceRemoved
    run_dir = $runDir
    log_file = $runVicLog
}

$summary | ConvertTo-Json -Depth 4 | Set-Content -Path $summaryPath -Encoding UTF8
Write-Host "=== BENCHMARK SUMMARY ($Name) ==="
$summary.GetEnumerator() | ForEach-Object { Write-Host ("  {0,-26}: {1}" -f $_.Key, $_.Value) }
