@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_DLSS_3X.cmd
rem STABLE (fixes + B.5 limits) with DLSS frame generation 3X (RTX 50).
rem Rendered FPS is what matters; displayed = rendered x3. Texture room: the
rem base's 80 %% with frame generation (3X takes a little more VRAM than 2X).
rem ============================================================================
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
set "INT_CSV=%~dp0logs\dlss3x_%TS%_internal.csv"
echo Internal CSV: %INT_CSV%
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% ^
  --framegen 3 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
