@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"

rem ============================================================================
rem PROJECT VICTORY RTX 5060 LOW MEMORY V4 — PLAY_STABLE.cmd
rem Recommended daily profile: DLSS Performance + DLSS FG 2X (30 -> 60 FPS)
rem V4 fixes:
rem   - VICTORY_NEUTRAL_ALPHA=0: eliminates opaque grey angular foliage/particle
rem     triangles while waiting textures upload
rem   - VICTORY_POOL_GATE=0 + VICTORY_XMEM_USED=title + VICTORY_QUEUE_FRESH_FIRST=1
rem     + VICTORY_RESIDENCY_PRIORITY=1 + adaptive RETURNED_IDLE_MS: fixes driving
rem     texture streaming starvation and 8 GB VRAM / 16 GB RAM spillover
rem   - VICTORY_TEXTURE_LOOK_ONCE=1 + VICTORY_STAGING_NO_ZERO=1 + VICTORY_WC_BAR=1
rem     + VICTORY_CARD_AWAKE=0: cuts CPU copy/refresh overhead
rem   - Preserves all V2/V3 crash, 737k NVIDIA descriptor slot, and UAV fixes.
rem ============================================================================

if not defined VICTORY_GAME_DIR set "VICTORY_GAME_DIR=G:\gta\GTA6.Xbox.v1.0.2.1-CYBERLEEK"
if not exist "%VICTORY_GAME_DIR%\game_scarlett_master.exe" (
  echo [ERROR] Set VICTORY_GAME_DIR to the folder containing game_scarlett_master.exe.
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
  --fps 30 ^
  --no-menu-override ^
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

exit /b %errorlevel%
