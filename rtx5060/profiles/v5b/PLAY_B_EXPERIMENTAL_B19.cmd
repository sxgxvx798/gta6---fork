@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_B19.cmd   (B.19)
rem B.18's speed with a clean picture and a pool that stops growing.
rem EXPERIMENTAL, not in STABLE. The B.11-B.18 launchers do not change.
rem   default          V5B_B19=all on V5B_B18=none, V5B_B17=none, V5B_B16=all,
rem                    V5B_B15=1, V5B_B14=1, V5B_B13=1, V5B_B12=5, V5B_B11=2,
rem                    V5B_B10=3, V5B_B9=1, V5B_B8=0:
rem     off    WINDOW_GROW + _READONLY (acid road colours at speed),
rem            NEUTRAL_CLEAR + NEUTRAL_CLEAR_MASKS (black flicker on BC1),
rem            POOL_BEST_FIT, TEXTURE_PASS_ASIDE, LEVELS_SMALL_TILES.
rem     kept   TAKE_BLOCKS, FLUSH_INLINE_KB=64, COPY_MIPS_FIX, SWEEP_PRESSURE
rem            + SWEEP_PRESSURE_SPARSE; B.16 all; B.15 all (CPU ports);
rem            B.12=5 (ALLOCATOR=system, INPLACE_SYNC_ONLY, ASYNC_LAND,
rem            WAIT_RESIDENT=textures, SEND_COPIED_RANGE, TAKE_SPLIT_FINE);
rem            LAND_BATCH, REFRESH_APART, QUEUE_FRESH_FIRST, TARGETS_SETTLE.
rem     new    SWEEP_DRAIN=1 (small copies go only from blocks under half
rem            full), POOL_MAX_BLOCKS_MB=2688 (no new block past it under
rem            pressure; one empty block kept), SWEEP_PRESSURE_IDLE_S=20 +
rem            SWEEP_PRESSURE_FLOOR_S=20 + SWEEP_HELD_GRACE_S=20 (Jason's
rem            textures stay), WINDOWS_BAR_MB=512, NEUTRAL_PLACED_DIM=1.
rem   set V5B_B19=1    off + new only (with V5B_B17/V5B_B18 as set).
rem   set V5B_B19=2    the pool control alone.
rem   set V5B_B19=none nothing switched, the new CSV columns alone.
rem   A/B (see _V5B_COMMON.cmd), one at a time against the default:
rem     set V5B_WINDOW_GROW=1      windows grow again (READONLY + MARK_WRITES)
rem     set V5B_TEXSPK_PASS_MS=12  the frame's texture pass loop 12 ms (8)
rem     set V5B_POOL_MAX_MB=2560   another pool cap (0: none)
rem     set V5B_CLEAR=1            alpha-0 stand-ins back
rem     set V5B_DRAIN=0            small copies by time to live again
rem     set V5B_PLACED_DIM=0 / V5B_PRESSURE_FLOOR_S=15 / V5B_HELD_GRACE_S=10 /
rem         V5B_WINDOWS_BAR_MB=640
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem New CSV columns (279 in all): b_win_cells_marked, b_null_tex_ms,
rem b_null_tex_nodim, b_null_tex_otherdim, b_null_tex_nostandin, b_null_uav,
rem b_null_tex_fixed, b_pool_blocks_freed, b_pool_blocks_freed_mb,
rem b_pool_grow_refused, b_drain_small_gone, b_drain_small_kept (since the
rem start), b_texpass_prep_ms, b_texpass_other_ms (ms a frame).
rem Compare with B.18: dxgi_vram_used_mb (aim <= 6,700), sl_vram_warns,
rem vic_tex_pool_blocks_mb (aim <= 2,700), b_pool_blocks_freed (> 0),
rem b_null_texture (aim near 0), b_card_back_10s, tex_returned, b_texpass_*.
rem Watch for: acid colours on the road at speed, black flicker, white Jason,
rem textures vanishing, stalls, a hang (logs/).
rem ============================================================================
if not defined V5B_B19 set "V5B_B19=all"
if not defined V5B_B18 set "V5B_B18=none"
if not defined V5B_B17 set "V5B_B17=none"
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
set "INT_CSV=%~dp0logs\b19_%V5B_B19%_b18_%V5B_B18%_b17_%V5B_B17%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\b19_%V5B_B19%_b18_%V5B_B18%_b17_%V5B_B17%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo B.19 set    : %V5B_B19_SET%
echo B.19 A/B    : %V5B_B19_AB%
echo B.18 set    : %V5B_B18_SET%
echo B.18 A/B    : %V5B_B18_AB%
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
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET% %V5B_B12_SET% %V5B_B13_SET% %V5B_B13_AB% %V5B_B14_SET% %V5B_B14_AB% %V5B_B15_SET% %V5B_B15_AB% %V5B_B16_SET% %V5B_B16_AB% %V5B_B17_SET% %V5B_B17_AB% %V5B_B18_SET% %V5B_B18_AB% %V5B_B19_SET% %V5B_B19_AB% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
