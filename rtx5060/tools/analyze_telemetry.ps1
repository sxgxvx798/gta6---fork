# rtx5060/tools/analyze_telemetry.ps1
# Reusable telemetry analyzer for VIctory internal CSV, external monitor CSV, and runtime log.
param(
    [Parameter(Mandatory)][string]$InternalCsv,
    [string]$MonitorCsv = "",
    [string]$LogFile = "",
    [double]$MinTexFilledMb = 1500
)

$rows = Import-Csv $InternalCsv
$gp = $rows | Where-Object { ([double]$_.vic_tex_filled_mb -gt $MinTexFilledMb) -and ([double]$_.rendered_fps -gt 1) }
Write-Output "=== INTERNAL CSV: $InternalCsv ==="
Write-Output "Total rows: $($rows.Count) | Gameplay rows (tex>$MinTexFilledMb MB, fps>1): $($gp.Count) | Elapsed: $($rows[-1].elapsed_s)s"

$keys = @(
    "rendered_fps","displayed_fps","avg_ms","median_ms","p95_ms","p99_ms","over_50ms","over_100ms",
    "cpu_submit_ms","gpu_wait_ms","copy_ms","copy_mb","tex_ms","tex_mb","readback_ms","dropped_draws",
    "dxgi_vram_used_mb","dxgi_vram_budget_mb","dxgi_shared_used_mb",
    "proc_private_mb","proc_ws_mb","sys_commit_used_mb","sys_phys_avail_mb",
    "vic_tex_filled_mb","vic_tex_pool_blocks_mb","vic_tex_pool_free_mb",
    "null_slot_clips","max_title_slot","neutral_standins",
    "tex_evicted","tex_returned","tex_let_go_again","tex_reuploaded",
    "tex_wait_no_room","tex_wait_no_place","oom_errors","reclaims","sl_vram_warns","pressured"
)
$cols = $rows[0].PSObject.Properties.Name
Write-Output ("{0,-24} {1,9} {2,9} {3,9} {4,9} {5,9}" -f "Metric","Min","Med","Mean","P95","Max")
foreach ($k in $keys) {
    if ($cols -notcontains $k) { continue }
    $vals = @($gp | ForEach-Object { [double]($_.$k) })
    if ($vals.Count -eq 0) { continue }
    $s = $vals | Sort-Object
    $mean = ($vals | Measure-Object -Average).Average
    Write-Output ("{0,-24} {1,9:F1} {2,9:F1} {3,9:F1} {4,9:F1} {5,9:F1}" -f $k,$s[0],$s[[int]($s.Count/2)],$mean,$s[[int](($s.Count-1)*0.95)],$s[-1])
}

if ($MonitorCsv -and (Test-Path $MonitorCsv)) {
    Write-Output "`n=== MONITOR CSV: $MonitorCsv ==="
    $mrows = Import-Csv $MonitorCsv
    $mact = $mrows | Where-Object { ([double]$_.gpu_vram_used_mb -gt 1500) }
    Write-Output "Monitor rows: $($mrows.Count) | Active (vram>1500MB): $($mact.Count)"
    foreach ($k in @("proc_private_mb","proc_ws_mb","sys_commit_used_mb","hard_page_reads_s","hard_pages_input_s","pages_per_sec","gpu_vram_used_mb","gpu_util_pct","gpu_temp_c","gpu_power_w")) {
        if ($mact.Count -gt 0 -and $mact[0].PSObject.Properties.Name -contains $k) {
            $v = @($mact | ForEach-Object { [double]($_.$k) }) | Sort-Object
            $mean = ($v | Measure-Object -Average).Average
            Write-Output ("  {0,-22} min={1:F1} med={2:F1} mean={3:F1} p95={4:F1} max={5:F1}" -f $k, $v[0], $v[[int]($v.Count/2)], $mean, $v[[int](($v.Count-1)*0.95)], $v[-1])
        }
    }
}

if ($LogFile -and (Test-Path $LogFile)) {
    Write-Output "`n=== LOG SUMMARY: $LogFile ==="
    $w = @{}; $e = @{}
    foreach ($line in [System.IO.File]::ReadLines($LogFile)) {
        if ($line -match "\bWARN\b") {
            $k = (($line -replace "^.*?\bWARN\b\s*","") -replace "\d+(\.\d+)?","N")
            $k = $k.Substring(0,[Math]::Min(105,$k.Length))
            $w[$k] = 1 + [int]$w[$k]
        } elseif ($line -match "\bERROR\b") {
            $k = (($line -replace "^.*?\bERROR\b\s*","") -replace "\d+(\.\d+)?","N")
            $k = $k.Substring(0,[Math]::Min(105,$k.Length))
            $e[$k] = 1 + [int]$e[$k]
        }
    }
    Write-Output "-- Top WARN --"
    $w.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 12 | ForEach-Object { Write-Output ("{0,7}  {1}" -f $_.Value, $_.Key) }
    Write-Output "-- Top ERROR --"
    $e.GetEnumerator() | Sort-Object Value -Descending | Select-Object -First 10 | ForEach-Object { Write-Output ("{0,7}  {1}" -f $_.Value, $_.Key) }
}
