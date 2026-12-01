@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 V5 — PLAY_FSR3_FALLBACK.cmd
rem Fallback frame generation: FSR3 FG 2X with DLSS Performance upscaling.
rem Use if DLSS FG misbehaves. Same base as STABLE.
rem ============================================================================
call "%~dp0_V5_COMMON.cmd" || exit /b 2
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5_BASE% ^
  --framegen 2 --fg-type fsr3 --fps 30 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=88
exit /b %errorlevel%
