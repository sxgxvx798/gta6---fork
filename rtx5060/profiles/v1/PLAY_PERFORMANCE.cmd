@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"

rem ============================================================================
rem PROJECT VICTORY RTX 5060 LOW MEMORY — PLAY_PERFORMANCE.cmd
rem Target: Highest real rendered FPS on RTX 5060 8 GB / 16 GB RAM / Ryzen 7 260
rem Profile: Series S (540p -> 1080p DLSS Performance) + DLSS FG 2X + 60 FPS cap
rem          Higher card buffer budget (1280 MB) + zero-skip staging + Pool Gate
rem ============================================================================

if not defined VICTORY_GAME_DIR set "VICTORY_GAME_DIR=G:\gta\GTA6.Xbox.v1.0.2.1-CYBERLEEK"
if not exist "%VICTORY_GAME_DIR%\game_scarlett_master.exe" (
  echo [ERROR] Set VICTORY_GAME_DIR to the folder containing game_scarlett_master.exe.
  exit /b 2
)
if not exist "%~dp0victory.exe" (
  echo [ERROR] victory.exe is missing from %~dp0
  exit /b 2
)

if not defined VICTORY_STREAMLINE_DIR set "VICTORY_STREAMLINE_DIR=%~dp0nvidia-sdk\Streamline\bin\x64"
if not defined VICTORY_FIDELITYFX_DIR set "VICTORY_FIDELITYFX_DIR=%~dp0amd-sdk\FidelityFX\bin"
if not defined VICTORY_CACHE_DIR set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-lowend"
if not defined VICTORY_LOG set "VICTORY_LOG=warn"

"%~dp0victory.exe" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" ^
  --series-s ^
  --dlss performance ^
  --framegen 2 ^
  --fg-type dlss ^
  --fps 60 ^
  --no-menu-override ^
  --set VICTORY_LOW_RAM_MODE=1 ^
  --set VICTORY_POOL_GATE=1 ^
  --set VICTORY_POOL_FULLEST=1 ^
  --set VICTORY_STAGING_NO_ZERO=1 ^
  --set VICTORY_SHARED_RECLAIM_PERCENT=80 ^
  --set VICTORY_CARD_BUFFERS_MB=1280 ^
  --set VICTORY_CARD_ROOM_FOR_TARGETS_MB=1536 ^
  --set VICTORY_TEXTURE_BUDGET_MB=3200 ^
  --set VICTORY_TEXTURE_ROOM_PERCENT=80 ^
  --set VICTORY_TEXTURE_STAGE_MB=128 ^
  --set VICTORY_DSTORAGE_STAGING_MB=128 ^
  --set VICTORY_AMBIENT=0.8 ^
  --set VICTORY_AMBIENT_AIR=1.5 ^
  --set VICTORY_AMBIENT_SPECULAR=1 ^
  --set VICTORY_BVH_BUILDER=0 ^
  --set VICTORY_FULLSCREEN=1

exit /b %errorlevel%
