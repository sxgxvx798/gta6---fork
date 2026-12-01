@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_B15.cmd   (B.15)
rem B.14 + B.15, with both CSVs. EXPERIMENTAL, not in STABLE. The B.11-B.14
rem launchers do not change.
rem   default          V5B_B15=1: upstream CPU switches for the submitting
rem                    thread and copies (HEAP_ASK_LINES, DECLARED_INDEX,
rem                    COPY_RANGES_STACK, TEXBACK_BATCH, FLUSH_FAST_NOOP + _V2,
rem                    COPIES_FILLS_FAST, WATCH_FAST_JOURNAL), the stand-in for
rem                    views without a description (NEUTRAL_DEFAULT_VIEW), level
rem                    shift of every view dimension (FROM_BASE_ALL), the Rust
rem                    heap counted (HEAP_COUNT) and 128 MB of idle snapshots
rem                    (LOWSPEC_SNAPSHOT_MB=128);
rem                    V5B_B14=1, V5B_B13=1, V5B_B12=5, V5B_B11=2, V5B_B10=3,
rem                    V5B_B9=1, V5B_B8=0: as PLAY_B_EXPERIMENTAL_B14.cmd.
rem   set V5B_B15=2    CPU only.   set V5B_B15=3   RAM only (+ heap compaction
rem                    every 60 s).   set V5B_B15=4   visual only.
rem   set V5B_B15=5    nothing switched, the new CSV columns alone.
rem   A/B (see _V5B_COMMON.cmd), one at a time against the default:
rem     set V5B_SUBMIT_PARALLEL=4   write-watch askings over 4 threads.
rem     set V5B_HEAP_COMPACT_S=60   heap compaction (watch b_heap_compact_ms).
rem     set V5B_SNAPSHOT_MB=64      idle snapshot buffers cap.
rem     set V5B_WINDOW_KB=1024      finer windows (watch for wrong colours).
rem     set V5B_ASK_LINES=0 / V5B_TEXBACK_BATCH=0 / V5B_FAST_NOOP=0 /
rem         V5B_FILLS_FAST=0        one CPU switch off again.
rem     and B.14's: V5B_PASS_ASIDE=0, V5B_KEEP_SHOWN=2, V5B_STAGE_MB=128, ...
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem New CSV columns (203 in all): b_sub_* (the submitting thread's preparing
rem by part, ms a frame: ask, under, steps, refresh, refresh_one, copyfill,
rem snap, cardcopy, send, lock_wait, flight_wait, heaps), b_cp_send_copied_ms,
rem b_rb_texback_ms / _n (texture read-backs landed), b_rust_live_mb /
rem b_rust_big_mb (the layer's Rust heap), b_snapshot_pool_mb,
rem b_title_sections_mb (title pages: sections, not private bytes),
rem b_heap_compact_ms / _mb, b_sw_null_default / b_sw_default_given (views
rem without a description: black before), b_from_base_other.
rem Compare with B.13 074818 / B.14: copy_ms, cpu_submit_ms, readback_ms,
rem rendered_fps, proc_private_mb, b_host_private_mb.
rem Watch for: stalls, a hang (logs/), black or green textures.
rem ============================================================================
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
set "INT_CSV=%~dp0logs\b15_%V5B_B15%_b14_%V5B_B14%_b13_%V5B_B13%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\b15_%V5B_B15%_b14_%V5B_B14%_b13_%V5B_B13%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo B.15 set    : %V5B_B15_SET%
echo B.15 A/B    : %V5B_B15_AB%
echo B.14 set    : %V5B_B14_SET% %V5B_B14_AB%
echo B.13 set    : %V5B_B13_SET% %V5B_B13_AB%
echo B.12 set    : %V5B_B12_SET%
echo B.11 set    : %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET%
if defined VICTORY_ALLOCATOR echo Allocator   : %VICTORY_ALLOCATOR%
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET% %V5B_B12_SET% %V5B_B13_SET% %V5B_B13_AB% %V5B_B14_SET% %V5B_B14_AB% %V5B_B15_SET% %V5B_B15_AB% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
