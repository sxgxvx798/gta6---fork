@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 V5 — PLAY_DLSS_3X.cmd
rem Main profile with DLSS FG 3X (RTX 50). Same as PERFORMANCE but FG 3X (no compaction).
rem Rendered FPS is what matters; displayed = rendered x3.
rem ============================================================================
call "%~dp0_V5_COMMON.cmd" || exit /b 2
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5_BASE% ^
  --framegen 3 --fg-type dlss --fps 30 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=92
exit /b %errorlevel%
