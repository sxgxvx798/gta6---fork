@echo off
rem ============================================================================
rem PROJECT VICTORY RTX 5060 V5 — shared settings for every PLAY_*.cmd in V5.
rem Called by the launchers (call "%~dp0_V5_COMMON.cmd"); not meant to be run.
rem
rem Flicker rules (V4 playtest: whole-screen flicker):
rem   * VICTORY_WC_BAR=0 here. WC_BAR=1 only in PLAY_EXPERIMENTAL_WCBAR.cmd
rem     (V5.8 carries tapin 7343b3e6's fix, still unverified on this laptop).
rem   * VICTORY_NEUTRAL_ALPHA defaults to 128 (the code default; V2 had it).
rem     0 + WC_BAR=1 was the V4 flicker combo. To A/B grey foliage triangles,
rem     run:  set VICTORY_NEUTRAL_ALPHA=0  before a launcher.
rem Translator hash must stay b1d978cb...c89 (cache-lowend stays valid).
rem ============================================================================

if not defined VICTORY_GAME_DIR set "VICTORY_GAME_DIR=G:\gta\GTA6.Xbox.v1.0.2.1-CYBERLEEK"
if not exist "%VICTORY_GAME_DIR%\game_scarlett_master.exe" (
  echo [ERROR] Set VICTORY_GAME_DIR to the folder containing game_scarlett_master.exe.
  exit /b 2
)
rem Same binary under another name for the NVIDIA-profile A/B (AB_EXE_NAME.cmd).
if not defined VICTORY_EXE set "VICTORY_EXE=%~dp0victory.exe"
if not exist "%VICTORY_EXE%" (
  echo [ERROR] %VICTORY_EXE% not found.
  exit /b 2
)
if not defined VICTORY_STREAMLINE_DIR set "VICTORY_STREAMLINE_DIR=%~dp0nvidia-sdk\Streamline\bin\x64"
if not defined VICTORY_FIDELITYFX_DIR set "VICTORY_FIDELITYFX_DIR=%~dp0amd-sdk\FidelityFX\bin"
if not defined VICTORY_CACHE_DIR set "VICTORY_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-lowend"
if not defined VICTORY_LOG set "VICTORY_LOG=warn"
if not defined VICTORY_NEUTRAL_ALPHA set "VICTORY_NEUTRAL_ALPHA=128"

rem Base set = V4 streaming/memory fixes minus the flicker flags.
rem V5.10: VICTORY_ACTIVATE_RAYS=1. Without the BVH builder this base leaves
rem the screen probes' ray activation out, the probes keep stale values and
rem far surfaces take a pink/violet/colour cast (trustno1 runs it by default
rem since 2026-11-27, issue #2 there: no frame-rate cost measured). Not part
rem of the translator hash; the pipeline is made once into cache-lowend.
set V5_BASE=--series-s --dlss performance --no-menu-override ^
 --set VICTORY_LOW_RAM_MODE=1 ^
 --set VICTORY_HOLD_UNTIL_READY=1 ^
 --set VICTORY_NEUTRAL_ALPHA=%VICTORY_NEUTRAL_ALPHA% ^
 --set VICTORY_WC_BAR=0 ^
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
 --set VICTORY_TEXTURE_STAGE_MB=96 ^
 --set VICTORY_DSTORAGE_STAGING_MB=128 ^
 --set VICTORY_TEXTURE_LOOK_ONCE=1 ^
 --set VICTORY_STAGING_NO_ZERO=1 ^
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
 --set VICTORY_ACTIVATE_RAYS=1 ^
 --set VICTORY_FULLSCREEN=1

rem Texture pool compaction. V5.5 moved textures but never freed the old
rem copies (run diag_v5_20261130-233852: VRAM over budget, 4.8 fps). V5.9
rem fixes that (slots remade, breaker, no moves at >=95% VRAM) but is
rem unverified: only PLAY_DIAGNOSTIC and PLAY_EXPERIMENTAL use it.
set V5_COMPACT=--set VICTORY_POOL_DRAIN=1 --set VICTORY_POOL_COMPACT=1
exit /b 0
