@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 V5 — PLAY_DIAGNOSTIC.cmd
rem Full telemetry, light logging (VICTORY_LOG=warn). Internal CSV once a
rem second + external monitor (RAM / commit / hard faults / GPU).
rem Default: PERFORMANCE settings (with pool compaction) so the first run
rem shows whether V5.5 compaction works: look at pool_moved, pool_drain_emptied,
rem tex_wait_no_room in the internal CSV.
rem   set V5_DIAG_COMPACT=0    before running: STABLE settings instead.
rem   set V5_DIAG_FG=3         before running: FG 3X instead of 2X.
rem ============================================================================
call "%~dp0_V5_COMMON.cmd" || exit /b 2
if not defined V5_DIAG_COMPACT set "V5_DIAG_COMPACT=1"
if not defined V5_DIAG_FG set "V5_DIAG_FG=2"
set "DIAG_EXTRA="
if "%V5_DIAG_COMPACT%"=="1" set "DIAG_EXTRA=%V5_COMPACT% --set VICTORY_TEXTURE_ROOM_PERCENT=92"
if not "%V5_DIAG_COMPACT%"=="1" set "DIAG_EXTRA=--set VICTORY_TEXTURE_ROOM_PERCENT=88"

if not exist "%~dp0logs" mkdir "%~dp0logs"
for /f %%I in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"') do set "TS=%%I"
set "INT_CSV=%~dp0logs\diag_v5_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\diag_v5_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo Exe         : %VICTORY_EXE%   compaction=%V5_DIAG_COMPACT%  FG=%V5_DIAG_FG%X  alpha=%VICTORY_NEUTRAL_ALPHA%

start "VIctory-Monitor-V5" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit

"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5_BASE% %DIAG_EXTRA% ^
  --framegen %V5_DIAG_FG% --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"

exit /b %errorlevel%
