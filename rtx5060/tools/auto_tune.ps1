# G:\gta\VICTORY_5060_DEV\tools\auto_tune.ps1
# Local parameter sweep & scorer for 16 GB RAM / 8 GB VRAM (RTX 5060 Laptop).
# Sweeps only source-verified parameters:
#   VICTORY_CARD_BUFFERS_MB, VICTORY_TEXTURE_BUDGET_MB,
#   VICTORY_CARD_ROOM_FOR_TARGETS_MB, VICTORY_TEXTURE_STAGE_MB,
#   VICTORY_TEXTURE_ROOM_PERCENT, DLSS mode, and FG mode (DLSS 2X / DLSS 3X / FSR3 2X).

param(
    [string]$BuildDir = "G:\gta\VICTORY_5060_BUILD",
    [int]$DurationSec = 75,
    [string]$OutCsv = "G:\gta\VICTORY_5060_DEV\bench_results\autotune_matrix.csv"
)

$ErrorActionPreference = 'Continue'
$exe = Join-Path $BuildDir "victory.exe"
$game = "G:\gta\GTA6.Xbox.v1.0.2.1-CYBERLEEK\game_scarlett_master.exe"
$runner = "G:\gta\VICTORY_5060_DEV\tools\run_benchmark.ps1"

$profiles = @(
    @{
        Name = "dlss_perf_fg2x_balanced8gb"
        Args = @("play", $game, "--series-s", "--dlss", "performance", "--framegen", "2", "--fg-type", "dlss", "--fps", "60", "--no-menu-override",
            "--set", "VICTORY_CARD_BUFFERS_MB=1024",
            "--set", "VICTORY_TEXTURE_BUDGET_MB=3072",
            "--set", "VICTORY_CARD_ROOM_FOR_TARGETS_MB=1536",
            "--set", "VICTORY_TEXTURE_STAGE_MB=96",
            "--set", "VICTORY_TEXTURE_ROOM_PERCENT=78",
            "--set", "VICTORY_DSTORAGE_STAGING_MB=128",
            "--set", "VICTORY_AMBIENT=0.8", "--set", "VICTORY_AMBIENT_AIR=1.5", "--set", "VICTORY_AMBIENT_SPECULAR=1",
            "--set", "VICTORY_BVH_BUILDER=0", "--set", "VICTORY_FULLSCREEN=1")
    },
    @{
        Name = "dlss_perf_fg2x_highcardbuf"
        Args = @("play", $game, "--series-s", "--dlss", "performance", "--framegen", "2", "--fg-type", "dlss", "--fps", "60", "--no-menu-override",
            "--set", "VICTORY_CARD_BUFFERS_MB=1280",
            "--set", "VICTORY_TEXTURE_BUDGET_MB=3200",
            "--set", "VICTORY_CARD_ROOM_FOR_TARGETS_MB=1536",
            "--set", "VICTORY_TEXTURE_STAGE_MB=128",
            "--set", "VICTORY_TEXTURE_ROOM_PERCENT=80",
            "--set", "VICTORY_DSTORAGE_STAGING_MB=128",
            "--set", "VICTORY_STAGING_NO_ZERO=1",
            "--set", "VICTORY_AMBIENT=0.8", "--set", "VICTORY_AMBIENT_AIR=1.5", "--set", "VICTORY_AMBIENT_SPECULAR=1",
            "--set", "VICTORY_BVH_BUILDER=0", "--set", "VICTORY_FULLSCREEN=1")
    },
    @{
        Name = "dlss_perf_fg3x_mfg"
        Args = @("play", $game, "--series-s", "--dlss", "performance", "--framegen", "3", "--fg-type", "dlss", "--fps", "60", "--no-menu-override",
            "--set", "VICTORY_CARD_BUFFERS_MB=1024",
            "--set", "VICTORY_TEXTURE_BUDGET_MB=2816",
            "--set", "VICTORY_CARD_ROOM_FOR_TARGETS_MB=1408",
            "--set", "VICTORY_TEXTURE_STAGE_MB=96",
            "--set", "VICTORY_TEXTURE_ROOM_PERCENT=74",
            "--set", "VICTORY_DSTORAGE_STAGING_MB=128",
            "--set", "VICTORY_STAGING_NO_ZERO=1",
            "--set", "VICTORY_AMBIENT=0.8", "--set", "VICTORY_AMBIENT_AIR=1.5", "--set", "VICTORY_AMBIENT_SPECULAR=1",
            "--set", "VICTORY_BVH_BUILDER=0", "--set", "VICTORY_FULLSCREEN=1")
    },
    @{
        Name = "dlss_perf_fsr3_2x"
        Args = @("play", $game, "--series-s", "--dlss", "performance", "--framegen", "2", "--fg-type", "fsr", "--fps", "60", "--no-menu-override",
            "--set", "VICTORY_CARD_BUFFERS_MB=1024",
            "--set", "VICTORY_TEXTURE_BUDGET_MB=3072",
            "--set", "VICTORY_CARD_ROOM_FOR_TARGETS_MB=1536",
            "--set", "VICTORY_TEXTURE_STAGE_MB=96",
            "--set", "VICTORY_TEXTURE_ROOM_PERCENT=78",
            "--set", "VICTORY_DSTORAGE_STAGING_MB=128",
            "--set", "VICTORY_AMBIENT=0.8", "--set", "VICTORY_AMBIENT_AIR=1.5", "--set", "VICTORY_AMBIENT_SPECULAR=1",
            "--set", "VICTORY_BVH_BUILDER=0", "--set", "VICTORY_FULLSCREEN=1")
    }
)

$rows = @()
foreach ($p in $profiles) {
    Write-Host "================ AUTOTUNE: $($p.Name) ================"
    & $runner -Name $p.Name -ExePath $exe -WorkDir $BuildDir -ArgsList $p.Args -DurationSec $DurationSec
    $latest = Get-ChildItem "G:\gta\VICTORY_5060_DEV\bench_results" -Directory | Where-Object { $_.Name -like "*_$($p.Name)" } | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($latest -and (Test-Path (Join-Path $latest.FullName "summary.json"))) {
        $s = Get-Content (Join-Path $latest.FullName "summary.json") -Raw | ConvertFrom-Json
        # Composite score: real FPS + stability - OOM/VRAM warn/VRAM overshoot penalties
        $score = [double]$s.avg_rendered_fps * 2.0
        if ($s.crashed) { $score -= 500 }
        $score -= ([int]$s.oom_errors * 50)
        $score -= ([int]$s.sl_vram_warns * 2)
        if ([double]$s.peak_vram_used_mb -gt 7200) { $score -= (([double]$s.peak_vram_used_mb - 7200) / 50.0) }
        $s | Add-Member -NotePropertyName "score" -NotePropertyValue ([math]::Round($score, 2))
        $rows += $s
    }
    Start-Sleep -Seconds 5
}

$rows | Sort-Object score -Descending | Export-Csv -Path $OutCsv -NoTypeInformation -Encoding UTF8
Write-Host "=== AUTOTUNE RANKING ==="
$rows | Sort-Object score -Descending | Format-Table name, score, crashed, avg_rendered_fps, avg_displayed_fps, peak_vram_used_mb, peak_proc_private_mb, oom_errors, sl_vram_warns -AutoSize
