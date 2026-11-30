@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 V5 — PLAY_EXPERIMENTAL_WCBAR.cmd
rem SEPARATE experimental profile: VICTORY_WC_BAR=1 with the V5.8 port of
rem tapin 7343b3e6 (flicker fix). Conservative mode: only buffers shaders can
rem NOT write go to the mapped card memory (VICTORY_WC_BAR_READONLY=1).
rem If the screen or ground flickers: close the game, report it, do not use.
rem For comparison only: set V5_WCBAR_MODE=leaveall reproduces the V4 bug.
rem Diagnostic CSV is written.
rem ============================================================================
call "%~dp0_V5_COMMON.cmd" || exit /b 2
if not defined V5_WCBAR_MODE set "V5_WCBAR_MODE=readonly"
set "WCB=--set VICTORY_WC_BAR=1 --set VICTORY_WC_BAR_READONLY=1"
if /i "%V5_WCBAR_MODE%"=="written" set "WCB=--set VICTORY_WC_BAR=1 --set VICTORY_WC_NO_BACK=1 --set VICTORY_WC_NO_BACK_MIN_KB=1024"
if /i "%V5_WCBAR_MODE%"=="leaveall" set "WCB=--set VICTORY_WC_BAR=1 --set VICTORY_WC_BAR_LEAVE_ALL=1"
if not exist "%~dp0logs" mkdir "%~dp0logs"
for /f %%I in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"') do set "TS=%%I"
set "INT_CSV=%~dp0logs\wcbar_%V5_WCBAR_MODE%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\wcbar_%V5_WCBAR_MODE%_%TS%_monitor.csv"
echo WC BAR mode: %V5_WCBAR_MODE%
start "VIctory-Monitor-V5" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit

rem (WC_BAR=0 from the base is overridden by the later --set.)
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5_BASE% %WCB% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=88 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"

exit /b %errorlevel%
