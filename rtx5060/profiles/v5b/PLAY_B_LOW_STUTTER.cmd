@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_LOW_STUTTER.cmd
rem Fewest long freezes: STABLE +
rem   PIPELINE_WAIT_ALL=0   a draw whose pipeline is not made within the frame's
rem                         half second is dropped instead of held (up to 10 s).
rem                         Trade: a stand of trees or a body may be missing for
rem                         about a second until the pipeline is made (base note,
rem                         user clip 2026-11-30). Screen passes still wait.
rem   PIPELINE_WORKERS=4    four driver compiles at once (base: up to 8 on
rem                         <24 GB RAM): less RAM and CPU taken from the game.
rem   PIPELINE_KEEP_FREE=1  pipelines nobody asked for yet leave one worker free
rem                         for the ones a draw waits on.
rem   texture room 76 %%    more VRAM left for Streamline / DLSS FG.
rem (V5's VICTORY_PIPELINE_WAIT_ONCE does not exist in this base.)
rem ============================================================================
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
set "INT_CSV=%~dp0logs\lowstutter_%TS%_internal.csv"
echo Internal CSV: %INT_CSV%
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_PIPELINE_WAIT_ALL=0 ^
  --set VICTORY_PIPELINE_WORKERS=4 ^
  --set VICTORY_PIPELINE_KEEP_FREE=1 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=76 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
