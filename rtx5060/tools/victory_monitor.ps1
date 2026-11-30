# G:\gta\VICTORY_5060_BUILD_V4\tools\victory_monitor.ps1
# External Windows + NVIDIA GPU memory/performance monitor for VIctory V4.
# Collects: Process Private Bytes, Working Set, Private Working Set, Peak WS, CPU%,
# System Physical Avail, System Commit Used/Limit, Pagefile Usage,
# REAL Hard Page Faults (PageReadsPersec, PagesInputPersec, PagesPersec),
# NVIDIA GPU Util%, Dedicated VRAM Used/Total, GPU Temp C, GPU Power W.

param(
    [string]$OutCsv = "G:\gta\VICTORY_5060_BUILD_V4\logs\monitor.csv",
    [int]$IntervalMs = 1000,
    [int]$DurationSec = 0,
    [int]$TargetPid = 0,
    [string]$ProcessName = "victory",
    [switch]$StopOnExit,
    [int]$MaxCommitPercent = 94,
    [int]$MaxGpuTempC = 92
)

$ErrorActionPreference = 'Continue'

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;

public static class WinMemV4 {
    [StructLayout(LayoutKind.Sequential)]
    public struct MEMORYSTATUSEX {
        public uint dwLength;
        public uint dwMemoryLoad;
        public ulong ullTotalPhys;
        public ulong ullAvailPhys;
        public ulong ullTotalPageFile;
        public ulong ullAvailPageFile;
        public ulong ullTotalVirtual;
        public ulong ullAvailVirtual;
        public ulong ullAvailExtendedVirtual;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct PROCESS_MEMORY_COUNTERS_EX {
        public uint cb;
        public uint PageFaultCount;
        public UIntPtr PeakWorkingSetSize;
        public UIntPtr WorkingSetSize;
        public UIntPtr QuotaPeakPagedPoolUsage;
        public UIntPtr QuotaPagedPoolUsage;
        public UIntPtr QuotaPeakNonPagedPoolUsage;
        public UIntPtr QuotaNonPagedPoolUsage;
        public UIntPtr PagefileUsage;
        public UIntPtr PeakPagefileUsage;
        public UIntPtr PrivateUsage;
    }

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX lpBuffer);

    [DllImport("psapi.dll", SetLastError = true)]
    public static extern bool GetProcessMemoryInfo(IntPtr hProcess, out PROCESS_MEMORY_COUNTERS_EX ppsmemCounters, uint cb);

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern IntPtr OpenProcess(uint dwDesiredAccess, bool bInheritHandle, int dwProcessId);

    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool CloseHandle(IntPtr hObject);
}
"@

$parent = Split-Path -Parent $OutCsv
if ($parent -and !(Test-Path $parent)) { New-Item -ItemType Directory -Force -Path $parent | Out-Null }

$header = "timestamp,elapsed_s,pid,proc_private_mb,proc_ws_mb,proc_peak_ws_mb,proc_private_ws_mb,proc_pagefile_mb,proc_cpu_pct,sys_phys_avail_mb,sys_mem_load_pct,sys_commit_used_mb,sys_commit_limit_mb,sys_commit_pct,pagefile_used_mb,hard_page_reads_s,hard_pages_input_s,pages_per_sec,gpu_util_pct,gpu_vram_used_mb,gpu_vram_total_mb,gpu_temp_c,gpu_power_w"
Set-Content -Path $OutCsv -Value $header -Encoding UTF8

$sw = [System.Diagnostics.Stopwatch]::StartNew()
$prevCpuTime = $null
$prevWallTime = $null
$logicalCores = [Environment]::ProcessorCount
$seenProc = $false
$missedAfterSeen = 0

Write-Host "[victory_monitor V4] Writing to $OutCsv (interval=${IntervalMs}ms, stopOnExit=$StopOnExit)"

while ($true) {
    $elapsed = $sw.Elapsed.TotalSeconds
    if ($DurationSec -gt 0 -and $elapsed -ge $DurationSec) { break }

    $proc = $null
    if ($TargetPid -gt 0) {
        $proc = Get-Process -Id $TargetPid -ErrorAction SilentlyContinue
    } else {
        $proc = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue | Sort-Object PrivateMemorySize64 -Descending | Select-Object -First 1
    }

    if ($proc) {
        $seenProc = $true
        $missedAfterSeen = 0
    } elseif ($StopOnExit -and $seenProc) {
        $missedAfterSeen++
        # Allow a brief warmup-restart gap (up to 10s) before exiting.
        if ($missedAfterSeen -ge 10) {
            Write-Host "[victory_monitor V4] Target process exited at $([math]::Round($elapsed,1))s."
            break
        }
    }

    $procPrivateMb = 0; $procWsMb = 0; $procPeakWsMb = 0; $procPrivateWsMb = 0; $procPagefileMb = 0; $procCpuPct = 0.0; $pidOut = 0
    if ($proc) {
        $pidOut = $proc.Id
        $h = [WinMemV4]::OpenProcess(0x0410, $false, $proc.Id)
        if ($h -ne [IntPtr]::Zero) {
            try {
                $pmc = New-Object WinMemV4+PROCESS_MEMORY_COUNTERS_EX
                $pmc.cb = [System.Runtime.InteropServices.Marshal]::SizeOf($pmc)
                if ([WinMemV4]::GetProcessMemoryInfo($h, [ref]$pmc, $pmc.cb)) {
                    $procPrivateMb = [math]::Round([double]$pmc.PrivateUsage.ToUInt64() / 1MB, 1)
                    $procWsMb = [math]::Round([double]$pmc.WorkingSetSize.ToUInt64() / 1MB, 1)
                    $procPeakWsMb = [math]::Round([double]$pmc.PeakWorkingSetSize.ToUInt64() / 1MB, 1)
                    $procPagefileMb = [math]::Round([double]$pmc.PagefileUsage.ToUInt64() / 1MB, 1)
                }
            } finally {
                [void][WinMemV4]::CloseHandle($h)
            }
        }
        try {
            $perfProc = Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -Filter "IDProcess=$($proc.Id)" -ErrorAction SilentlyContinue
            if ($perfProc) {
                $procPrivateWsMb = [math]::Round([double]$perfProc.WorkingSetPrivate / 1MB, 1)
            }
        } catch {}
        try {
            $curCpu = $proc.TotalProcessorTime.TotalSeconds
            $curWall = $sw.Elapsed.TotalSeconds
            if ($null -ne $prevCpuTime -and ($curWall - $prevWallTime) -gt 0.05) {
                $procCpuPct = [math]::Round((($curCpu - $prevCpuTime) / ($curWall - $prevWallTime)) / $logicalCores * 100.0, 1)
            }
            $prevCpuTime = $curCpu
            $prevWallTime = $curWall
        } catch {}
    }

    # System memory
    $ms = New-Object WinMemV4+MEMORYSTATUSEX
    $ms.dwLength = [System.Runtime.InteropServices.Marshal]::SizeOf($ms)
    [void][WinMemV4]::GlobalMemoryStatusEx([ref]$ms)
    $sysPhysAvailMb = [math]::Round([double]$ms.ullAvailPhys / 1MB, 1)
    $sysMemLoadPct = $ms.dwMemoryLoad
    $sysCommitLimitMb = [math]::Round([double]$ms.ullTotalPageFile / 1MB, 1)
    $sysCommitUsedMb = [math]::Round([double]($ms.ullTotalPageFile - $ms.ullAvailPageFile) / 1MB, 1)
    $sysCommitPct = if ($sysCommitLimitMb -gt 0) { [math]::Round($sysCommitUsedMb / $sysCommitLimitMb * 100.0, 1) } else { 0 }

    $pfUsedMb = 0
    try {
        $pf = Get-CimInstance Win32_PageFileUsage -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($pf) { $pfUsedMb = $pf.CurrentUsage }
    } catch {}

    # Real hard page faults / disk paging counters (distinct from total soft+hard PageFaultCount)
    $hardPageReads = 0; $hardPagesInput = 0; $pagesPerSec = 0
    try {
        $perfMem = Get-CimInstance Win32_PerfFormattedData_PerfOS_Memory -ErrorAction SilentlyContinue
        if ($perfMem) {
            $hardPageReads  = $perfMem.PageReadsPersec
            $hardPagesInput = $perfMem.PagesInputPersec
            $pagesPerSec    = $perfMem.PagesPersec
        }
    } catch {}

    # GPU metrics via nvidia-smi
    $gpuUtil = 0; $gpuVramUsed = 0; $gpuVramTotal = 0; $gpuTemp = 0; $gpuPower = 0
    try {
        $nv = & nvidia-smi --query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu,power.draw --format=csv,noheader,nounits 2>$null
        if ($nv) {
            $parts = ($nv -split ',') | ForEach-Object { $_.Trim() }
            if ($parts.Count -ge 5) {
                $gpuUtil = $parts[0]
                $gpuVramUsed = $parts[1]
                $gpuVramTotal = $parts[2]
                $gpuTemp = $parts[3]
                $gpuPower = if ($parts[4] -match '^[0-9.]+$') { $parts[4] } else { 0 }
            }
        }
    } catch {}

    $ts = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss.fff")
    $row = "$ts,$([math]::Round($elapsed,2)),$pidOut,$procPrivateMb,$procWsMb,$procPeakWsMb,$procPrivateWsMb,$procPagefileMb,$procCpuPct,$sysPhysAvailMb,$sysMemLoadPct,$sysCommitUsedMb,$sysCommitLimitMb,$sysCommitPct,$pfUsedMb,$hardPageReads,$hardPagesInput,$pagesPerSec,$gpuUtil,$gpuVramUsed,$gpuVramTotal,$gpuTemp,$gpuPower"
    Add-Content -Path $OutCsv -Value $row -Encoding UTF8

    if ([double]$gpuTemp -ge $MaxGpuTempC) {
        Write-Warning "[victory_monitor V4] SAFETY: GPU temp ${gpuTemp}C >= ${MaxGpuTempC}C!"
    }
    if ([double]$sysCommitPct -ge $MaxCommitPercent) {
        Write-Warning "[victory_monitor V4] SAFETY: System commit ${sysCommitPct}% >= ${MaxCommitPercent}%!"
    }

    Start-Sleep -Milliseconds $IntervalMs
}
Write-Host "[victory_monitor V4] Done."
