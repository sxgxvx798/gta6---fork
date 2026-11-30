@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"

rem ============================================================================
rem PROJECT VICTORY RTX 5060 LOW MEMORY V5 (DRAFT) — PLAY_DIAGNOSTIC_V5_DRAFT.cmd
rem Key V5 changes vs V4:
rem   - VICTORY_WC_BAR=0 (eliminates V4 whole-screen/ground flicker until tapin
rem     7343b3e6 WC BAR flicker fix is ported)
rem   - VICTORY_POOL_COMPACT=1 + VICTORY_POOL_DRAIN=1 (reclaims 551 MB texture
rem     pool fragmentation via V5.3/V5.4 drain_moves)
rem   - VICTORY_POOL_GATE=0 + VICTORY_XMEM_USED=title + VICTORY_QUEUE_FRESH_FIRST=1
rem     + VICTORY_RESIDENCY_PRIORITY=1
rem   - VICTORY_NEUTRAL_ALPHA=0 or 128 (A/B test cleanly with WC_BAR=0!)
rem ============================================================================

if not defined VICTORY_GAME_DIR set "VICTORY_GAME_DIR=G:\gta\GTA6.Xbox.v1.0.2.1-CYBERLEEK"
if not exist "%VICTORY_GAME_DIR%\game_scarlett_master.exe" (
  echo [ERROR] Set VICTORY_GAME_DIR to the folder containing game_scarlett_master.exe.
  exit /b 2
)

if not exist "%~dp0logs" mkdir "%~dp0logs"
for /f %%I in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"') do set "TS=%%I"

set "INT_CSV=%~dp0logs\diag_v5_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\diag_v5_%TS%_monitor.csv"

if not defined VICTORY_STREAMLINE_DIR set "VICTORY_STREAMLINE_DIR=%~dp0nvidia-sdk\Streamline\bin\x64"
if not defined VICTORY_FIDELITYFX_DIR set "VICTORY_FIDELITYFX_DIR=%~dp0amd-sdk\FidelityFX\bin"
if not defined VICTORY_CACHE_DIR set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-lowend"
if not defined VICTORY_LOG set "VICTORY_LOG=warn"
if not defined VICTORY_NEUTRAL_ALPHA set "VICTORY_NEUTRAL_ALPHA=0"

start "VIctory-Monitor-V5" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit

"%~dp0victory.exe" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" ^
  --series-s ^
  --dlss performance ^
  --framegen 2 ^
  --fg-type dlss ^
  --fps 30 ^
  --no-menu-override ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%" ^
  --set VICTORY_LOW_RAM_MODE=1 ^
  --set VICTORY_HOLD_UNTIL_READY=1 ^
  --set VICTORY_NEUTRAL_ALPHA=%VICTORY_NEUTRAL_ALPHA% ^
  --set VICTORY_XMEM_USED=title ^
  --set VICTORY_QUEUE_FRESH_FIRST=1 ^
  --set VICTORY_RESIDENCY_PRIORITY=1 ^
  --set VICTORY_POOL_GATE=0 ^
  --set VICTORY_POOL_FULLEST=1 ^
  --set VICTORY_POOL_DRAIN=1 ^
  --set VICTORY_POOL_COMPACT=1 ^
  --set VICTORY_UNORDERED_NOW_KB=1024 ^
  --set VICTORY_STAGE_POOL_MB=64 ^
  --set VICTORY_CARD_WINDOW_UPLOAD_MB=128 ^
  --set VICTORY_SHARED_RECLAIM_PERCENT=85 ^
  --set VICTORY_CARD_BUFFERS_MB=1024 ^
  --set VICTORY_CARD_ROOM_FOR_TARGETS_MB=1536 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=92 ^
  --set VICTORY_TEXTURE_STAGE_MB=96 ^
  --set VICTORY_DSTORAGE_STAGING_MB=128 ^
  --set VICTORY_TEXTURE_LOOK_ONCE=1 ^
  --set VICTORY_STAGING_NO_ZERO=1 ^
  --set VICTORY_WC_BAR=0 ^
  --set VICTORY_CARD_AWAKE=0 ^
  --set VICTORY_FRONT_SIFT=1 ^
  --set VICTORY_FLUSH_SIFT=1 ^
  --set VICTORY_COMING_AT_SUBMIT=1 ^
  --set VICTORY_PLACED_ORDER=1 ^
  --set VICTORY_PLACED_READS=1 ^
  --set VICTORY_FAULT_UNLOCKED=1 ^
  --set VICTORY_GUARD_HOT=50 ^
  --set VICTORY_AMBIENT=0.8 ^
  --set VICTORY_AMBIENT_AIR=1.5 ^
  --set VICTORY_AMBIENT_SPECULAR=1 ^
  --set VICTORY_BVH_BUILDER=0 ^
  --set VICTORY_FULLSCREEN=1

exit /b %errorlevel%
