@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_B16.cmd   (B.16)
rem B.15 + B.16, with both CSVs. EXPERIMENTAL, not in STABLE. The B.11-B.15
rem launchers do not change.
rem   default          V5B_B16=all: the five B.16 fixes together (below), on
rem                    top of PLAY_B_EXPERIMENTAL_B15.cmd's default (V5B_B15=1,
rem                    V5B_B14=1, V5B_B13=1, V5B_B12=5, V5B_B11=2, V5B_B10=3,
rem                    V5B_B9=1, V5B_B8=0).
rem   set V5B_B16=1    P1 only: WINDOW_GROW + WINDOW_GROW_READONLY (windows
rem                    shaders write are made whole: no frame-late copy).
rem   set V5B_B16=2    P2 only: LAND_BATCH (readback_ms; b_rb_land_* columns).
rem   set V5B_B16=3    P3 only: REFRESH_APART + RT_RECLAIM_FIX (CPU, stutter).
rem   set V5B_B16=4    P4 only: BUFFER_COPY_IDLE_S=30 (layer RAM).
rem   set V5B_B16=5    P5 only: QUEUE_FRESH_FIRST + TARGETS_SETTLE +
rem                    LEVELS_SMALL_TILES=8 (white/black textures driving).
rem   set V5B_B16=none nothing switched, the new CSV columns alone.
rem   A/B (see _V5B_COMMON.cmd), one at a time against the default:
rem     set V5B_CARD_STEPS=1        green objects: card steps stage 1.
rem     set V5B_STEPS_LEARN=1       green objects: stage 2 learns late pages.
rem     set V5B_TEXTURE_CAP_MB=2048 / V5B_BUF_IDLE_S=60 / V5B_LAND_THREADS=6 /
rem         V5B_SMALL_TILES=16
rem     and B.15's / B.14's: V5B_WINDOW_KB=256, V5B_FAST_NOOP=0, ...
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem New CSV columns (224 in all): b_rb_land_* (readback_ms by stage, ms a
rem frame: gather, scan, card, card_all, back, lock, notes, done, readbacks,
rem rest; jobs, pieces, new_mb), b_win_ro_full / b_win_grown_written /
rem b_win_ro_full_mb, b_buf_idle_let_go / b_buf_idle_ram_mb, b_rt_reclaimed /
rem b_rt_reclaimed_mb, b_refresh_apart.
rem Compare with B.15 (or B.13 074818): readback_ms, copy_ms, cpu_submit_ms,
rem rendered_fps, proc_private_mb, b_host_private_mb, b_windows_mb.
rem Watch for: stalls, a hang (logs/), white, black or green textures.
rem ============================================================================
if not defined V5B_B16 set "V5B_B16=all"
if not defined V5B_B15 set "V5B_B15=1"
if not defined V5B_B14 set "V5B_B14=1"
if not defined V5B_B13 set "V5B_B13=1"
if not defined V5B_B12 set "V5B_B12=5"
if not defined V5B_B11 set "V5B_B11=2"
if not defined V5B_B10 set "V5B_B10=3"
if not defined V5B_B9 set "V5B_B9=1"
if not defined V5B_B8 set "V5B_B8=0"
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
rem The allocator and the heap count are chosen at the process's first
rem allocation, before --set is read: they must be in the environment (this
rem launcher's only, setlocal above).
set "VICTORY_ALLOCATOR="
if "%V5B_B12%"=="1" set "VICTORY_ALLOCATOR=system"
if "%V5B_B12%"=="2" set "VICTORY_ALLOCATOR=system"
if "%V5B_B12%"=="5" set "VICTORY_ALLOCATOR=system"
set "VICTORY_HEAP_COUNT="
if "%V5B_B15%"=="1" set "VICTORY_HEAP_COUNT=1"
if "%V5B_B15%"=="3" set "VICTORY_HEAP_COUNT=1"
if "%V5B_MI_PURGE%"=="1" set "MIMALLOC_PURGE_DELAY=0"
set "INT_CSV=%~dp0logs\b16_%V5B_B16%_b15_%V5B_B15%_b14_%V5B_B14%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\b16_%V5B_B16%_b15_%V5B_B15%_b14_%V5B_B14%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo B.16 set    : %V5B_B16_SET%
echo B.16 A/B    : %V5B_B16_AB%
echo B.15 set    : %V5B_B15_SET%
echo B.15 A/B    : %V5B_B15_AB%
echo B.14 set    : %V5B_B14_SET% %V5B_B14_AB%
echo B.13 set    : %V5B_B13_SET% %V5B_B13_AB%
echo B.12 set    : %V5B_B12_SET%
echo B.11 set    : %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET%
if defined VICTORY_ALLOCATOR echo Allocator   : %VICTORY_ALLOCATOR%
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET% %V5B_B12_SET% %V5B_B13_SET% %V5B_B13_AB% %V5B_B14_SET% %V5B_B14_AB% %V5B_B15_SET% %V5B_B15_AB% %V5B_B16_SET% %V5B_B16_AB% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
