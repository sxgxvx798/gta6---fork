@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_B10.cmd   (B.10)
rem STABLE + the B.10 set, with both CSVs. EXPERIMENTAL, not in STABLE.
rem   default          V5B_B10=1: VICTORY_WINDOW_GROW=1 (windows of title memory
rem                    only as long as asked for, in VRAM and in RAM alike) +
rem                    VICTORY_SWEEP_IDLE_FLOOR_MS=8000 (the idle sweep's card
rem                    rule lets a texture go after 8 s idle, not 1.5 s);
rem                    V5B_B9=1: SLOT_EVICT_SAMPLED_KEEP=1, POOL_SMALL OFF (to
rem                    see whether the <1 s pop-outs of run 051655 were it).
rem   set V5B_B10=2    WINDOW_GROW alone.   set V5B_B10=3   the floor alone.
rem   set V5B_B9=2     POOL_SMALL back on (if the card is over budget again).
rem   set V5B_WINDOWS_BAR_MB=1024  cap windows in CPU-mapped VRAM (B.8): what
rem                    does not fit goes to system memory (RAM), see the B.10 doc.
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem Compare with the B.9 run 051655: b_windows_mapped_mb, b_sys_other_mb,
rem b_windows_mb / b_windows_asked_mb, b_noopen_holes_mb, b_direct_mb,
rem proc_private_mb, copy_ms, b_evict_sweep, tex_returned, dxgi_vram_used_mb.
rem Watch for: flicker of objects or ground (a window taken over by a longer
rem one, WINDOW_GROW), white textures, a device-removed crash (logs/).
rem ============================================================================
if not defined V5B_B10 set "V5B_B10=1"
if not defined V5B_B9 set "V5B_B9=1"
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
set "INT_CSV=%~dp0logs\b10_%V5B_B10%_b9_%V5B_B9%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\b10_%V5B_B10%_b9_%V5B_B9%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo B.10 set    : %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET%
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
