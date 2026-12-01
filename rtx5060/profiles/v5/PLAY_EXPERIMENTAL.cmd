@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 V5 — PLAY_EXPERIMENTAL.cmd
rem Potentially useful, NOT yet confirmed on this laptop. Compare against
rem PLAY_DIAGNOSTIC with the same route. Each line below has its source:
rem   VICTORY_COPY_BESIDE=1 / VICTORY_STORE_BESIDE=1  LinkoArts 0.10-0.11 launcher
rem       (same trustno1 63b902f base as ours; measured only on RTX 4060 + 32 GB)
rem   VICTORY_PIPELINE_WAIT_ONCE=1   LowStutter default (non-screen pipelines)
rem   VICTORY_COLD_FRAMES=600        V5.4: move textures unused 600 frames first
rem       when VRAM is over budget (needs compaction, which is on here)
rem Telemetry CSV is written too, so every experiment leaves numbers.
rem ============================================================================
call "%~dp0_V5_COMMON.cmd" || exit /b 2
if not exist "%~dp0logs" mkdir "%~dp0logs"
for /f %%I in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"') do set "TS=%%I"
set "INT_CSV=%~dp0logs\exp_v5_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\exp_v5_%TS%_monitor.csv"
start "VIctory-Monitor-V5" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit

"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5_BASE% %V5_COMPACT% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=92 ^
  --set VICTORY_COPY_BESIDE=1 ^
  --set VICTORY_STORE_BESIDE=1 ^
  --set VICTORY_PIPELINE_WAIT_ONCE=1 ^
  --set VICTORY_COLD_FRAMES=600 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"

exit /b %errorlevel%
