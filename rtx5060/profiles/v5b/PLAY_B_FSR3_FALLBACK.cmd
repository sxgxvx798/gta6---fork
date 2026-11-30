@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_FSR3_FALLBACK.cmd
rem Fallback frame generation: AMD FSR 3 FG 2X with DLSS Performance upscaling
rem (this base calls it "--fg-type fsr"; V1-V5's "fsr3" is not a value here).
rem Use if DLSS frame generation misbehaves. Same fixes and limits as STABLE.
rem Needs AMD's FidelityFX DLLs in amd-sdk\FidelityFX\bin (VICTORY_FIDELITYFX_DIR).
rem ============================================================================
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
if not exist "%VICTORY_FIDELITYFX_DIR%" echo [WARN] %VICTORY_FIDELITYFX_DIR% not found: FSR 3 frame generation will be off.
set "INT_CSV=%~dp0logs\fsr3_%TS%_internal.csv"
echo Internal CSV: %INT_CSV%
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% ^
  --framegen 2 --fg-type fsr --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
