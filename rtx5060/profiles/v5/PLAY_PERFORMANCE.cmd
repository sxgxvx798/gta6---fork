@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 V5 — PLAY_PERFORMANCE.cmd
rem Max real FPS without lowering texture quality: STABLE + pool compaction,
rem texture room 92% (V4), FG 2X. Compaction is unverified: watch for flicker.
rem ============================================================================
call "%~dp0_V5_COMMON.cmd" || exit /b 2
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5_BASE% %V5_COMPACT% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=92
exit /b %errorlevel%
