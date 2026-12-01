@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_VRAM.cmd   (B.9)
rem STABLE + the B.9 VRAM set, with both CSVs. EXPERIMENTAL, not in STABLE.
rem   default         V5B_B9=2: VICTORY_SLOT_EVICT_SAMPLED_KEEP=1 (slot eviction
rem                   keeps what shaders marked lately) + VICTORY_POOL_SMALL=1
rem                   (small textures at 4 KiB in the texture blocks).
rem   set V5B_B9=1    the eviction guard alone.
rem   set V5B_B9=3    POOL_SMALL alone.
rem   set V5B_WINDOWS_BAR_MB=512   also cap windows in CPU-mapped VRAM (B.8).
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem Compare with the B.7 run 033748: dxgi_vram_used_mb against
rem dxgi_vram_budget_mb, vic_tex_pool_blocks_mb / _free_mb, tex_evicted,
rem tex_returned, tex_wait_no_room, b_slot_sampled_kept, b_evict_*.
rem Watch for: trees or foliage flashing in and out (POOL_SMALL, the reason
rem upstream turned it off), a device-removed crash (logs/), white textures.
rem ============================================================================
if not defined V5B_B9 set "V5B_B9=2"
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
set "INT_CSV=%~dp0logs\vram_b9_%V5B_B9%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\vram_b9_%V5B_B9%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo B.9 set     : %V5B_B9_SET% %V5B_B8_SET%
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B9_SET% %V5B_B8_SET% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
