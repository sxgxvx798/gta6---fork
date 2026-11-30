@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL.cmd
rem STABLE + two of the base's own low-memory switches, untested here:
rem   VICTORY_KEEP_RAM_GB=6       Windows keeps at least 6 GB of the game in RAM
rem                               (run 1 of V5 had 9x the hard faults of V4).
rem                               Other programs get paged out instead. If
rem                               Windows refuses, the console says so.
rem   VICTORY_LOWSPEC_ADAPTIVE=1  buffers made ahead are trimmed under RAM pressure.
rem   set V5B_KEEP_RAM_GB=4       before running: another size (0: off).
rem ============================================================================
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
if not defined V5B_KEEP_RAM_GB set "V5B_KEEP_RAM_GB=6"
set "KEEP="
if not "%V5B_KEEP_RAM_GB%"=="0" set "KEEP=--set VICTORY_KEEP_RAM_GB=%V5B_KEEP_RAM_GB%"
set "INT_CSV=%~dp0logs\experimental_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\experimental_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%   keep_ram=%V5B_KEEP_RAM_GB% GB
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %KEEP% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=88 ^
  --set VICTORY_LOWSPEC_ADAPTIVE=1 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
