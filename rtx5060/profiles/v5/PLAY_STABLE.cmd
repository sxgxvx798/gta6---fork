@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 V5 — PLAY_STABLE.cmd
rem Balanced profile for long sessions: DLSS Performance + DLSS FG 2X, 30 fps cap.
rem No WC_BAR, no pool compaction (both unverified on this laptop), ALPHA 128.
rem Texture room 88% (V2 84%, V4 92%): a middle value, V4's 92% filled VRAM.
rem ============================================================================
call "%~dp0_V5_COMMON.cmd" || exit /b 2
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5_BASE% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=88
exit /b %errorlevel%
