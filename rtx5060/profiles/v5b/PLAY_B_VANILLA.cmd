@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_VANILLA.cmd
rem The new base as upstream tuned it: none of the fork's 16 GB / 8 GB fixes,
rem only the isolation (own cache, saves copy), WC_BAR=0, FG 2X DLSS, 30 fps.
rem Run it once so we know what the base alone does on this laptop.
rem Writes the per-second CSV (logs\vanilla_*_internal.csv) and the monitor CSV.
rem ============================================================================
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
set "INT_CSV=%~dp0logs\vanilla_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\vanilla_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
