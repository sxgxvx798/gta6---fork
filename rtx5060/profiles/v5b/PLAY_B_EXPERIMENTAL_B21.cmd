@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_B21.cmd   (B.21)
rem B.20's clean set, and textures take the free part of the texture blocks
rem already made (ROOM_IN_BLOCKS): in B.20 run 220717 the card was 305 MB
rem under its budget with 556 MB free in the blocks, and the texture line kept
rem all of it from the textures. EXPERIMENTAL, not in STABLE. The B.11-B.20
rem launchers do not change.
rem   default          V5B_B21=all on V5B_B20=all, V5B_B19..B16=none,
rem                    V5B_B15=1, V5B_B14=3, V5B_B13=1, V5B_B12=5, V5B_B11=2,
rem                    V5B_B10=3, V5B_B9=1, V5B_B8=0:
rem     B.20   SMALL_WHEN_FULL=0, INPLACE_VIEW=0, the speed ports, SWEEP_PRESSURE
rem            (+SPARSE), POOL_MAX_BLOCKS_MB=2688, POOL_ROOM_USABLE=1,
rem            SWEEP_STARVED_MB=128 (see PLAY_B_EXPERIMENTAL_B20.cmd).
rem     B.21   ROOM_IN_BLOCKS=1: room for textures while the blocks have 64 MB
rem            and more a piece can take and the card is under its budget
rem            less 256 MB (with 128 MB and more: always); no new block while
rem            the line says no (a texture that fits no free range is made at
rem            its own size); room asked again every 16 MB uploaded.
rem            WINDOWS_BAR_MB=256 + ROOM_HEADROOM_MB=768 (your 220717 run).
rem   set V5B_B21=1    ROOM_IN_BLOCKS=1 only (with the other V5B_B* as set).
rem   set V5B_B21=none nothing switched, the new CSV columns alone.
rem   A/B (see _V5B_COMMON.cmd), one at a time against the default:
rem     set V5B_ROOM_IN_BLOCKS=0    B.20's room (the line alone)
rem     set V5B_ROOM_IN_BLOCKS=2    and the sweep's card rule by the blocks
rem     set V5B_WINDOWS_BAR_MB=512  more mapped windows (speed, more VRAM)
rem     set V5B_KEEP_SHOWN=0        pixel squares A/B (gray instead)
rem     set V5B_CARD_STEPS=1        green objects A/B
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem New CSV columns (286 in all): b_room_by_blocks, b_pool_grow_held,
rem b_held_grown, b_view_coarser (since the start).
rem Compare with B.20 220717: dxgi_vram_used_mb (aim <= budget - 200),
rem sl_vram_warns (0), vic_tex_filled_mb (up from 1,740), b_pool_usable_mb
rem (down from 556), b_sw_waits (down from 8,412/s), tex_wait_no_room,
rem b_room_by_blocks (> 0), b_pool_grow_held, tex_returned.
rem Pixel squares: b_rewrite_kept (a slot keeps a smaller texture until the
rem larger one is uploaded), b_view_coarser and b_held_grown (a copy made
rem again with finer levels; the slot shows the coarser one meanwhile).
rem Watch for: pixel squares, textures blinking, white Jason, a hang (logs/).
rem ============================================================================
if not defined V5B_B21 set "V5B_B21=all"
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
set "INT_CSV=%~dp0logs\b21_%V5B_B21%_b20_%V5B_B20%_b14_%V5B_B14%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\b21_%V5B_B21%_b20_%V5B_B20%_b14_%V5B_B14%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo B.21 set    : %V5B_B21_SET%
echo B.21 A/B    : %V5B_B21_AB%
echo B.20 set    : %V5B_B20_SET%
echo B.20 A/B    : %V5B_B20_AB%
echo B.19 set    : %V5B_B19_SET%
echo B.18 set    : %V5B_B18_SET%
echo B.17 set    : %V5B_B17_SET%
echo B.16 set    : %V5B_B16_SET%
echo B.16 A/B    : %V5B_B16_AB%
echo B.15 set    : %V5B_B15_SET%
echo B.14 set    : %V5B_B14_SET% %V5B_B14_AB%
echo B.13 set    : %V5B_B13_SET% %V5B_B13_AB%
echo B.12 set    : %V5B_B12_SET%
echo B.11 set    : %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET%
if defined VICTORY_ALLOCATOR echo Allocator   : %VICTORY_ALLOCATOR%
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET% %V5B_B12_SET% %V5B_B13_SET% %V5B_B13_AB% %V5B_B14_SET% %V5B_B14_AB% %V5B_B15_SET% %V5B_B15_AB% %V5B_B16_SET% %V5B_B16_AB% %V5B_B17_SET% %V5B_B17_AB% %V5B_B18_SET% %V5B_B18_AB% %V5B_B19_SET% %V5B_B19_AB% %V5B_B20_SET% %V5B_B20_AB% %V5B_B21_SET% %V5B_B21_AB% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
