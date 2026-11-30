@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"

rem ============================================================================
rem PROJECT VICTORY RTX 5060 LOW MEMORY V4 — PLAY_DIAGNOSTIC.cmd
rem Matched-settings telemetry launcher (IDENTICAL switches & VICTORY_LOG=warn
rem to PLAY_STABLE.cmd, zero D3D12 Debug Layer overhead unless USE_D3D12_DEBUG=1).
rem Records:
rem   - logs\diag_<ts>_internal.csv  (rendered/displayed FPS, p95/p99, DXGI VRAM,
rem                                   shared GPU, neutral_standins, tex_wait_*)
rem   - logs\diag_<ts>_monitor.csv   (RAM/Commit, REAL hard page reads/sec, GPU)
rem   - Auto-exits monitor when game closes (-StopOnExit).
rem Optional: set DISABLE_FG=1 to test base renderer without Frame Generation.
rem ============================================================================

if not defined VICTORY_GAME_DIR set "VICTORY_GAME_DIR=G:\gta\GTA6.Xbox.v1.0.2.1-CYBERLEEK"
if not exist "%VICTORY_GAME_DIR%\game_scarlett_master.exe" (
  echo [ERROR] Set VICTORY_GAME_DIR to the folder containing game_scarlett_master.exe.
  exit /b 2
)

if not exist "%~dp0logs" mkdir "%~dp0logs"
for /f %%I in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"') do set "TS=%%I"

set "INT_CSV=%~dp0logs\diag_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\diag_%TS%_monitor.csv"

if not defined VICTORY_STREAMLINE_DIR set "VICTORY_STREAMLINE_DIR=%~dp0nvidia-sdk\Streamline\bin\x64"
if not defined VICTORY_FIDELITYFX_DIR set "VICTORY_FIDELITYFX_DIR=%~dp0amd-sdk\FidelityFX\bin"
if not defined VICTORY_CACHE_DIR set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-lowend"
if not defined VICTORY_LOG set "VICTORY_LOG=warn"

set "TARGET_EXE=%~dp0victory.exe"
set "EXTRA_DEBUG="
if "%USE_D3D12_DEBUG%"=="1" (
  set "TARGET_EXE=%~dp0victory_diag.exe"
  set "EXTRA_DEBUG=--set VICTORY_D3D12_DEBUG=1"
  echo [DIAG] Using diagnostics binary with D3D12 Debug Layer + InfoQueue!
)

set "FG_ARGS=--framegen 2 --fg-type dlss"
if "%DISABLE_FG%"=="1" (
  set "FG_ARGS="
  echo [DIAG] Frame Generation DISABLED for base-render A/B verification!
)

echo [DIAG] Internal telemetry CSV : %INT_CSV%
echo [DIAG] External monitor CSV   : %MON_CSV%
echo [DIAG] Matched settings with PLAY_STABLE.cmd (VICTORY_LOG=%VICTORY_LOG%).

start "VIctory-Monitor-V4" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit

"%TARGET_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" ^
  --series-s ^
  --dlss performance ^
  %FG_ARGS% ^
  --fps 30 ^
  --no-menu-override ^
  %EXTRA_DEBUG% ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%" ^
  --set VICTORY_LOW_RAM_MODE=1 ^
  --set VICTORY_HOLD_UNTIL_READY=1 ^
  --set VICTORY_NEUTRAL_ALPHA=0 ^
  --set VICTORY_XMEM_USED=title ^
  --set VICTORY_QUEUE_FRESH_FIRST=1 ^
  --set VICTORY_RESIDENCY_PRIORITY=1 ^
  --set VICTORY_POOL_GATE=0 ^
  --set VICTORY_POOL_FULLEST=1 ^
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
  --set VICTORY_WC_BAR=1 ^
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

set "EC=%errorlevel%"
echo [DIAG] Game exited with code %EC%. Telemetry saved to %~dp0logs\
exit /b %EC%
