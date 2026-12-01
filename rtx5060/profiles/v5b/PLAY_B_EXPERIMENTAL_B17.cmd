@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_B17.cmd   (B.17)
rem B.16 + B.17, with both CSVs. EXPERIMENTAL, not in STABLE. The B.11-B.16
rem launchers do not change.
rem   default          V5B_B17=all: the three B.17 groups together (below), on
rem                    top of PLAY_B_EXPERIMENTAL_B16.cmd's default (V5B_B16=all,
rem                    V5B_B15=1, V5B_B14=1, V5B_B13=1, V5B_B12=5, V5B_B11=2,
rem                    V5B_B10=3, V5B_B9=1, V5B_B8=0).
rem   set V5B_B17=1    P1 textures: TEXTURE_ROWS + TEXTURE_BLIND_ONCE +
rem                    COPY_MIPS_FIX + HEAPS_BOTH (texpass, wrong mips/colours).
rem   set V5B_B17=2    P2 memory: SWEEP_WEAK + L0_SLOT_EVICT + POOL_BEST_FIT
rem                    (RAM, shared GPU memory, VRAM blocks).
rem   set V5B_B17=3    P3 CPU: TAKE_BLOCKS + SLOTS_BESIDE + FLUSH_INLINE_KB=64
rem                    (copy_mb, cpu_submit_ms).
rem   set V5B_B17=none nothing switched, the new CSV columns alone.
rem   set V5B_B16=none B.17 alone on top of B.15 (to tell them apart).
rem   A/B (see _V5B_COMMON.cmd), one at a time against the default:
rem     set V5B_WAIT_RESIDENT=textures / V5B_D3D12_BACKGROUND=0 /
rem         V5B_FLUSH_INLINE_KB=256
rem     set V5B_TEXTURE_ROWS=0 / V5B_BLIND_ONCE=0 / V5B_SWEEP_WEAK=0 /
rem         V5B_L0_EVICT=0 / V5B_TAKE_BLOCKS=0   (one switch off again)
rem     and B.16's: V5B_CARD_STEPS=1 (green objects), V5B_STEPS_LEARN=1, ...
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem New CSV columns (243 in all, all since the start): b_rows_refreshes,
rem b_rows_read_mb, b_rows_whole, b_rows_copies, b_rows_left_mb,
rem b_heaps_both_skipped, b_sweep_weak_gone, b_l0_windows, b_l0_mb, b_l0_slots,
rem b_l0_sweeps, b_shared_pressured, b_take_blocks_pages, b_take_blocks_same_mb,
rem b_slots_beside, b_slots_inline, b_blind_once_skipped, b_flush_inline,
rem b_copy_mips_fixed.
rem Compare with B.16: rendered_fps, cpu_submit_ms, copy_ms, copy_mb, tex_ms,
rem b_texpass_*, proc_private_mb, shared_used_mb, vram_used_mb.
rem Watch for: stalls, a hang (logs/), white, black or green textures, video
rem playback (a still texture may be seen a frame late with BLIND_ONCE).
rem ============================================================================
if not defined V5B_B17 set "V5B_B17=all"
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
set "INT_CSV=%~dp0logs\b17_%V5B_B17%_b16_%V5B_B16%_b15_%V5B_B15%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\b17_%V5B_B17%_b16_%V5B_B16%_b15_%V5B_B15%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo B.17 set    : %V5B_B17_SET%
echo B.17 A/B    : %V5B_B17_AB%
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
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET% %V5B_B12_SET% %V5B_B13_SET% %V5B_B13_AB% %V5B_B14_SET% %V5B_B14_AB% %V5B_B15_SET% %V5B_B15_AB% %V5B_B16_SET% %V5B_B16_AB% %V5B_B17_SET% %V5B_B17_AB% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
