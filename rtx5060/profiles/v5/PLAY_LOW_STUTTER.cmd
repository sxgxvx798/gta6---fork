@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 V5 — PLAY_LOW_STUTTER.cmd
rem Fewest long freezes: STABLE + VICTORY_PIPELINE_WAIT_ONCE=1 (a non-screen
rem pipeline that cannot be ready within the frame budget is not waited for
rem again every frame; screen passes keep their own budget) + room 85%.
rem Some off-screen passes may appear one frame later while their pipeline compiles.
rem ============================================================================
call "%~dp0_V5_COMMON.cmd" || exit /b 2
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5_BASE% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=85 ^
  --set VICTORY_PIPELINE_WAIT_ONCE=1
exit /b %errorlevel%
