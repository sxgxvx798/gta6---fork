@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"

rem ============================================================================
rem PROJECT VICTORY RTX 5060 LOW MEMORY V3 — PLAY_DIAGNOSTIC.cmd
rem Real gameplay telemetry launcher for manual prologue / open-world testing.
rem Records:
rem   - logs\diag_<ts>_internal.csv  (rendered/displayed FPS, p95/p99, page_faults_s,
rem                                   null_slot_clips, max_title_slot, neutral_standins,
rem                                   tex_evicted/returned/reuploaded, DXGI VRAM, OOM)
rem   - logs\diag_<ts>_monitor.csv   (Windows RAM/Commit + nvidia-smi GPU/VRAM/Power/Temp)
rem   - >100ms stall attribution warnings in %LOCALAPPDATA%\victory\logs\*.log
rem Optional: set USE_D3D12_DEBUG=1 for victory_diag.exe + D3D12 Debug Layer.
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
if not defined VICTORY_LOG set "VICTORY_LOG=info"

set "TARGET_EXE=%~dp0victory.exe"
set "EXTRA_DEBUG="
if "%USE_D3D12_DEBUG%"=="1" (
  set "TARGET_EXE=%~dp0victory_diag.exe"
  set "EXTRA_DEBUG=--set VICTORY_D3D12_DEBUG=1"
  echo [DIAG] Using diagnostics binary with D3D12 Debug Layer + InfoQueue!
)

echo [DIAG] Internal telemetry CSV : %INT_CSV%
echo [DIAG] External monitor CSV   : %MON_CSV%
echo [DIAG] Press A / Enter in-game to enter prologue / open world. Telemetry runs until exit.

start "VIctory-Monitor" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -WaitForProcess

"%TARGET_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" ^
  --series-s ^
  --dlss performance ^
  --framegen 2 ^
  --fg-type dlss ^
  --fps 30 ^
  --no-menu-override ^
  %EXTRA_DEBUG% ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%" ^
  --set VICTORY_LOW_RAM_MODE=1 ^
  --set VICTORY_HOLD_UNTIL_READY=1 ^
  --set VICTORY_UNORDERED_NOW_KB=1024 ^
  --set VICTORY_POOL_GATE=1 ^
  --set VICTORY_POOL_FULLEST=1 ^
  --set VICTORY_STAGE_POOL_MB=64 ^
  --set VICTORY_CARD_WINDOW_UPLOAD_MB=128 ^
  --set VICTORY_SHARED_RECLAIM_PERCENT=85 ^
  --set VICTORY_CARD_BUFFERS_MB=1024 ^
  --set VICTORY_CARD_ROOM_FOR_TARGETS_MB=1536 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=85 ^
  --set VICTORY_TEXTURE_STAGE_MB=96 ^
  --set VICTORY_DSTORAGE_STAGING_MB=128 ^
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
