@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_B20.cmd   (B.20)
rem A clean set: no small copies (SMALL_WHEN_FULL), no INPLACE_VIEW, the speed
rem ports kept, and a pool that neither deadlocks (B.19) nor takes the card
rem past its budget (MASTER). EXPERIMENTAL, not in STABLE. The B.11-B.19
rem launchers do not change.
rem   default          V5B_B20=all on V5B_B19=none, V5B_B18=none, V5B_B17=none,
rem                    V5B_B16=none, V5B_B15=1, V5B_B14=3, V5B_B13=1, V5B_B12=5,
rem                    V5B_B11=2, V5B_B10=3, V5B_B9=1, V5B_B8=0:
rem     off    SMALL_WHEN_FULL, INPLACE_VIEW + INPLACE, WINDOW_GROW (+READONLY),
rem            NEUTRAL_CLEAR (+MASKS), TEXTURE_PASS_ASIDE, LEVELS_SMALL_TILES,
rem            POOL_BEST_FIT; no PROCESS_HEAPS / PROCMEM_WALK.
rem     speed  ALLOCATOR=system, INPLACE_SYNC_ONLY, ASYNC_LAND,
rem            WAIT_RESIDENT=textures (B.12=5); SEND_COPIED_RANGE,
rem            TAKE_SPLIT_FINE (B.13=1); B.15 CPU ports; RYZEN_PREP, LAND_BATCH,
rem            RT_RECLAIM_FIX, FLUSH_INLINE_KB=64, COPY_MIPS_FIX;
rem            CARD_STEPS=2 (play default).
rem     memory SWEEP_PRESSURE + _SPARSE, POOL_MAX_BLOCKS_MB=2688,
rem            POOL_ROOM_USABLE=1, SWEEP_STARVED_MB=128; HELD_GRACE 10 s and
rem            IDLE_FLOOR 8 s (B.11=2, B.10=3); KEEP_SMALL_KB=256 (B.14=3).
rem   set V5B_B20=1    off + memory only (with the other V5B_B* as set).
rem   set V5B_B20=none nothing switched, the new CSV columns alone.
rem   A/B (see _V5B_COMMON.cmd), one at a time against the default:
rem     set V5B_SMALL_WHEN_FULL=1   small copies back (acid/squares A/B)
rem     set V5B_INPLACE_VIEW=2      INPLACE_VIEW=2 + INPLACE=3 back
rem     set V5B_CARD_STEPS=1        green objects A/B
rem     set V5B_POOL_MAX_MB=2816 / V5B_ROOM_USABLE=0 / V5B_STARVED_MB=0 /
rem         V5B_DRAIN=1 / V5B_PRESSURE_FLOOR_S=12
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem New CSV columns (282 in all): b_pool_starved, b_starved_small_gone (since
rem the start), b_pool_usable_mb (now).
rem Compare with MASTER and B.19: dxgi_vram_used_mb (aim <= budget),
rem sl_vram_warns, vic_tex_pool_free_mb (> 128), b_pool_usable_mb,
rem b_small_made (0), tex_returned, b_card_let_go, neutral_standins,
rem tex_wait_no_room, b_pool_grow_refused, b_pool_starved.
rem Watch for: acid colours, pixel squares, textures blinking, white Jason,
rem a white world (deadlock), stalls, a hang (logs/).
rem ============================================================================
if not defined V5B_B20 set "V5B_B20=all"
if not defined V5B_B19 set "V5B_B19=none"
if not defined V5B_B18 set "V5B_B18=none"
if not defined V5B_B17 set "V5B_B17=none"
if not defined V5B_B16 set "V5B_B16=none"
if not defined V5B_B15 set "V5B_B15=1"
if not defined V5B_B14 set "V5B_B14=3"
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
set "INT_CSV=%~dp0logs\b20_%V5B_B20%_b16_%V5B_B16%_b14_%V5B_B14%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\b20_%V5B_B20%_b16_%V5B_B16%_b14_%V5B_B14%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo B.20 set    : %V5B_B20_SET%
echo B.20 A/B    : %V5B_B20_AB%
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
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET% %V5B_B12_SET% %V5B_B13_SET% %V5B_B13_AB% %V5B_B14_SET% %V5B_B14_AB% %V5B_B15_SET% %V5B_B15_AB% %V5B_B16_SET% %V5B_B16_AB% %V5B_B17_SET% %V5B_B17_AB% %V5B_B18_SET% %V5B_B18_AB% %V5B_B19_SET% %V5B_B19_AB% %V5B_B20_SET% %V5B_B20_AB% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
