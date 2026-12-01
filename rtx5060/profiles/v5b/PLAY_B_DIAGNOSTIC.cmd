@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_DIAGNOSTIC.cmd
rem STABLE settings + external monitor (hard faults, commit, GPU) + the base's
rem own per-frame CSV (VICTORY_BENCH_CSV: every present, for 1 %% lows).
rem   set V5B_DIAG=stable    (default) STABLE as it is now (B.5 limits + B.7).
rem   set V5B_DIAG=b4        the B.4 set the 011546/012806 runs used: fixes,
rem                          no B.5 limits, texture room 88 %%. memguard's B.5
rem                          change stays (it is in the exe, under LOW_RAM_MODE).
rem   set V5B_DIAG=b5        B.5 as run on 12-01 02:22 (no returned-texture
rem                          protection: VICTORY_RETURNED_IDLE_MS=0).
rem   set V5B_DIAG=b6        B.6 as run on 12-01 03:00: no in-place copies,
rem                          returned textures kept 20 s by the sweep only.
rem   set V5B_DIAG=b8        STABLE + the B.8 CPU set (V5B_B8=1: GUARD_HOT=50,
rem                          PLACED_READS=1; see _V5B_COMMON.cmd).
rem   set V5B_DIAG=b8fill    b8 + FILL_TITLE=1 + FILL_TITLE_FAST=1 (V5B_B8=2).
rem   set V5B_DIAG=b9keep    STABLE + SLOT_EVICT_SAMPLED_KEEP=1 (V5B_B9=1).
rem   set V5B_DIAG=b9small   STABLE + POOL_SMALL=1 (V5B_B9=3).
rem   set V5B_DIAG=b9        STABLE + both (V5B_B9=2).
rem   set V5B_DIAG=b10floor  STABLE + SWEEP_IDLE_FLOOR_MS=8000 (V5B_B10=3).
rem   set V5B_DIAG=b10grow   STABLE + WINDOW_GROW=1 (V5B_B10=2).
rem   set V5B_DIAG=b10       STABLE + both + SLOT_EVICT_SAMPLED_KEEP=1, no
rem                          POOL_SMALL (PLAY_B_EXPERIMENTAL_B10's default).
rem   set V5B_DIAG=b11       STABLE + B.10 + B.11 (V5B_B11=1) + B.8 CPU set:
rem                          PLAY_B_EXPERIMENTAL_B11's default.
rem   set V5B_DIAG=b11nogrow b11 without WINDOW_GROW (the wrong-colours A/B).
rem   set V5B_DIAG=vanilla   the base without the fork's fixes.
rem   set V5B_DIAG_FG=3      before running: FG 3X instead of 2X.
rem ============================================================================
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
if not defined V5B_DIAG set "V5B_DIAG=stable"
if not defined V5B_DIAG_FG set "V5B_DIAG_FG=2"
set "DIAG_EXTRA=%V5B_FIXES% %V5B_LIMITS%"
if /i "%V5B_DIAG%"=="b4" set "DIAG_EXTRA=%V5B_FIXES% --set VICTORY_TEXTURE_ROOM_PERCENT=88"
if /i "%V5B_DIAG%"=="b5" set "DIAG_EXTRA=%V5B_FIXES% %V5B_LIMITS% --set VICTORY_RETURNED_IDLE_MS=0"
if /i "%V5B_DIAG%"=="b6" set "DIAG_EXTRA=%V5B_FIXES% %V5B_LIMITS% --set VICTORY_INPLACE_VIEW=0 --set VICTORY_INPLACE=0 --set VICTORY_RETURNED_IDLE_MS=20000 --set VICTORY_SLOT_EVICT_IDLE_MS=0"
if /i "%V5B_DIAG%"=="b8" set "DIAG_EXTRA=%V5B_FIXES% %V5B_LIMITS% --set VICTORY_GUARD_HOT=50 --set VICTORY_PLACED_READS=1"
if /i "%V5B_DIAG%"=="b8fill" set "DIAG_EXTRA=%V5B_FIXES% %V5B_LIMITS% --set VICTORY_GUARD_HOT=50 --set VICTORY_PLACED_READS=1 --set VICTORY_FILL_TITLE=1 --set VICTORY_FILL_TITLE_FAST=1"
if /i "%V5B_DIAG%"=="b9keep" set "DIAG_EXTRA=%V5B_FIXES% %V5B_LIMITS% --set VICTORY_SLOT_EVICT_SAMPLED_KEEP=1"
if /i "%V5B_DIAG%"=="b9small" set "DIAG_EXTRA=%V5B_FIXES% %V5B_LIMITS% --set VICTORY_POOL_SMALL=1"
if /i "%V5B_DIAG%"=="b9" set "DIAG_EXTRA=%V5B_FIXES% %V5B_LIMITS% --set VICTORY_SLOT_EVICT_SAMPLED_KEEP=1 --set VICTORY_POOL_SMALL=1"
if /i "%V5B_DIAG%"=="b10floor" set "DIAG_EXTRA=%V5B_FIXES% %V5B_LIMITS% --set VICTORY_SWEEP_IDLE_FLOOR_MS=8000"
if /i "%V5B_DIAG%"=="b10grow" set "DIAG_EXTRA=%V5B_FIXES% %V5B_LIMITS% --set VICTORY_WINDOW_GROW=1"
if /i "%V5B_DIAG%"=="b10" set "DIAG_EXTRA=%V5B_FIXES% %V5B_LIMITS% --set VICTORY_SLOT_EVICT_SAMPLED_KEEP=1 --set VICTORY_WINDOW_GROW=1 --set VICTORY_SWEEP_IDLE_FLOOR_MS=8000"
if /i "%V5B_DIAG%"=="b11" set "DIAG_EXTRA=%V5B_FIXES% %V5B_LIMITS% --set VICTORY_SLOT_EVICT_SAMPLED_KEEP=1 --set VICTORY_WINDOW_GROW=1 --set VICTORY_SWEEP_IDLE_FLOOR_MS=8000 --set VICTORY_SWEEP_HELD_GRACE_S=10 --set VICTORY_SWEEP_CAPPED=1 --set VICTORY_KEEP_SIZED=0 --set VICTORY_ROOM_HEADROOM_MB=512 --set VICTORY_TEXTURE_SOFT_MB=3072 --set VICTORY_GUARD_HOT=50 --set VICTORY_PLACED_READS=1"
if /i "%V5B_DIAG%"=="b11nogrow" set "DIAG_EXTRA=%V5B_FIXES% %V5B_LIMITS% --set VICTORY_SLOT_EVICT_SAMPLED_KEEP=1 --set VICTORY_SWEEP_IDLE_FLOOR_MS=8000 --set VICTORY_SWEEP_HELD_GRACE_S=10 --set VICTORY_SWEEP_CAPPED=1 --set VICTORY_KEEP_SIZED=0 --set VICTORY_ROOM_HEADROOM_MB=512 --set VICTORY_TEXTURE_SOFT_MB=3072 --set VICTORY_GUARD_HOT=50 --set VICTORY_PLACED_READS=1"
if /i "%V5B_DIAG%"=="vanilla" set "DIAG_EXTRA="
set "INT_CSV=%~dp0logs\diag_v5b_%V5B_DIAG%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\diag_v5b_%V5B_DIAG%_%TS%_monitor.csv"
set "FRAME_CSV=%~dp0logs\diag_v5b_%V5B_DIAG%_%TS%_frames.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo Frames CSV  : %FRAME_CSV%
echo Profile     : %V5B_DIAG%   FG=%V5B_DIAG_FG%X
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %DIAG_EXTRA% ^
  --framegen %V5B_DIAG_FG% --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%" ^
  --set VICTORY_BENCH_CSV="%FRAME_CSV%"
exit /b %errorlevel%
