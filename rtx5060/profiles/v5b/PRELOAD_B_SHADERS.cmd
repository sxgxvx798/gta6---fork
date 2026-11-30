@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PRELOAD_B_SHADERS.cmd
rem Fills the V5B shader cache (cache-strategyB) before playing, with the
rem STABLE profile's settings (some switches are part of the cache key), then
rem starts the game. Takes a while; stopped, the next run goes on from there.
rem A named cache gets no automatic preload, so the first V5B run without
rem this stutters while shaders are made. cache-lowend is not touched.
rem ============================================================================
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=88 ^
  --preload
exit /b %errorlevel%
