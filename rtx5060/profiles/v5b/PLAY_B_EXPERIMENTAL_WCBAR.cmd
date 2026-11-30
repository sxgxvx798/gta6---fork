@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_WCBAR.cmd
rem SEPARATE experimental profile: VICTORY_WC_BAR=1 in this base's guarded
rem mode (only copies of 1 MB or more whose shader writes stay on the card:
rem WC_NO_BACK=1, WC_NO_BACK_MIN_KB=1024). V4's flicker came from WC_BAR=1.
rem If the screen or the ground flickers: close the game at once and report it.
rem tapin's 7343b3e6 (fox2 r18 WC BAR flicker fix) is NOT in e1251c31; this
rem base has its own guard instead: WC_BAR=1 only takes copies at or over the
rem WC_NO_BACK_MIN_KB cutoff, smaller shader-written ones keep two sides.
rem ============================================================================
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
set "INT_CSV=%~dp0logs\wcbar_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\wcbar_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
rem (WC_BAR=0 from the base is overridden by the later --set: the last one wins.)
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_WC_BAR=1 --set VICTORY_WC_NO_BACK=1 --set VICTORY_WC_NO_BACK_MIN_KB=1024 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
