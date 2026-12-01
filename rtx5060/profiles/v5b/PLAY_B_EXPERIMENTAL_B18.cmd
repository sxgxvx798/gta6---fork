@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_B18.cmd   (B.18)
rem The picture of B.17 fixed (white, square particles, textures blinking)
rem while keeping what made B.17 smooth. EXPERIMENTAL, not in STABLE. The
rem B.11-B.17 launchers do not change.
rem   default          V5B_B18=all on V5B_B17=none, V5B_B16=all, V5B_B15=1,
rem                    V5B_B14=1, V5B_B13=1, V5B_B12=5, V5B_B11=2, V5B_B10=3,
rem                    V5B_B9=1, V5B_B8=0:
rem     fixes  SWEEP_PRESSURE=1 + SWEEP_PRESSURE_SPARSE=1 (the idle sweep lets
rem            idle textures go while the card is within 384 MB of its budget
rem            or the pool is over 2,560 MB with under 400 MB free; small ones
rem            too after 60 s unused; HELD_GRACE=10 s still keeps Jason's),
rem            NEUTRAL_CLEAR_MASKS=1 (BC1/A8 alpha stand-in 0: no gray quads).
rem     drops  TEXTURE_PASS_ASIDE (starved uploads, a frame or two late),
rem            LEVELS_SMALL_TILES (0 MB), and B.17's TEXTURE_ROWS,
rem            TEXTURE_BLIND_ONCE, HEAPS_BOTH, SWEEP_WEAK, L0_SLOT_EVICT,
rem            SLOTS_BESIDE (0 or a risk; V5B_B17=none).
rem     kept   B.17's TAKE_BLOCKS, FLUSH_INLINE_KB=64, POOL_BEST_FIT,
rem            COPY_MIPS_FIX; B.16 all; B.15 all; B.14's PAUSE_GUARD_MB=384,
rem            KEEP_SMALL_KB=256 (now with its time to live), NEUTRAL_CLEAR.
rem   set V5B_B18=1    fixes and drops only (with V5B_B17 as set).
rem   set V5B_B18=2    the sweep's pressure alone.
rem   set V5B_B18=none nothing switched, the new CSV columns alone.
rem   set V5B_B17=all  B.17 whole underneath (with V5B_B18=1: B.17 + fixes).
rem   A/B (see _V5B_COMMON.cmd), one at a time against the default:
rem     set V5B_PASS_ASIDE=1    texture pass aside again, with the span fix
rem     set V5B_CLEAR_MASKS=2   R8/BC4 masks get a stand-in of 0 too
rem     set V5B_PRESSURE=0      the sweep's pressure off again
rem     set V5B_PRESSURE_GUARD_MB=512 / V5B_PRESSURE_POOL_MB=2816 /
rem         V5B_PRESSURE_IDLE_S=20 / V5B_SMALL_TTL_S=120 / V5B_PRESSURE_STEP_MB=64
rem     and B.17's: V5B_BLIND_ONCE=1, V5B_TEXTURE_ROWS=1, ...; B.16's:
rem         V5B_CARD_STEPS=1 (green objects), ...
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem New CSV columns (265 in all, all since the start): b_pressure_on,
rem b_pressure_looks, b_pressure_enters, b_pressure_unpaused, b_pressure_let_go,
rem b_pressure_let_go_mb, b_small_ttl_gone, b_pressure_sparse,
rem b_texpass_left_stop_first, b_texpass_left_quick, b_swn_show_later,
rem b_swn_unmake, b_swn_first_upload, b_swn_dynamic, b_swn_new_later,
rem b_swn_waits, b_swn_not_made, b_null_buffer, b_null_texture, b_null_other,
rem b_clear_more, b_clear_masks.
rem Compare with B.17: dxgi_vram_used_mb (aim 6,500-6,700), sl_vram_warns,
rem vic_tex_pool_blocks_mb (aim <= 2,700) and vic_tex_pool_free_mb (>= 400),
rem tex_wait_no_room, b_small_refused_full, b_sw_waits, b_card_let_go,
rem tex_returned, rendered_fps, gpu_wait_ms, b_texpass_*.
rem Watch for: white or gray textures, square particles, textures blinking,
rem Jason's textures leaving, stalls, a hang (logs/).
rem ============================================================================
if not defined V5B_B18 set "V5B_B18=all"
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
set "INT_CSV=%~dp0logs\b18_%V5B_B18%_b17_%V5B_B17%_b16_%V5B_B16%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\b18_%V5B_B18%_b17_%V5B_B17%_b16_%V5B_B16%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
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
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET% %V5B_B12_SET% %V5B_B13_SET% %V5B_B13_AB% %V5B_B14_SET% %V5B_B14_AB% %V5B_B15_SET% %V5B_B15_AB% %V5B_B16_SET% %V5B_B16_AB% %V5B_B17_SET% %V5B_B17_AB% %V5B_B18_SET% %V5B_B18_AB% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
