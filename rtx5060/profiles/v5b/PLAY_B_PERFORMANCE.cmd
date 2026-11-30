@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_PERFORMANCE.cmd
rem Most real FPS without lowering texture quality, at the cost of RAM:
rem STABLE + the base's own bench set kept (VICTORY_CARD_ALL=1: on an RTX 5080
rem with 32 GB it gave 17.4-18.4 fps instead of 15.7) + texture room 84 %% (as
rem V2). Compare with STABLE on the same route: if it is not faster here, the
rem extra shared GPU memory is not worth it on 16 GB.
rem ============================================================================
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
set "INT_CSV=%~dp0logs\performance_%TS%_internal.csv"
echo Internal CSV: %INT_CSV%
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_CARD_ALL=1 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=84 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
