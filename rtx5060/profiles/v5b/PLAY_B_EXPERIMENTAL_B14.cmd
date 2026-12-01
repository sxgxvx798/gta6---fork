@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_B14.cmd   (B.14)
rem B.13's best run (074818) cleaned up + B.14, with both CSVs. EXPERIMENTAL,
rem not in STABLE. The B.11, B.12 and B.13 launchers do not change.
rem   default          V5B_B14=1: texture pass sorted on its own thread
rem                    (TEXTURE_PASS_ASIDE=1), no card-rule pause within
rem                    384 MB of the budget (SWEEP_PAUSE_GUARD_MB=384), small
rem                    idle textures kept (SWEEP_KEEP_SMALL_KB=256), stand-in
rem                    with alpha 0 for views with alpha (NEUTRAL_CLEAR=1);
rem                    V5B_B13=1: SWEEP_CAPPED_BACK_S=60, SEND_COPIED_RANGE=1,
rem                    TAKE_SPLIT_FINE=1, REBAR_IDLE_MS=8000;
rem                    V5B_B12=5: ALLOCATOR=system (environment + --set),
rem                    INPLACE_SYNC_ONLY=1, ASYNC_LAND=1, WAIT_RESIDENT=textures,
rem                    NO PROCESS_HEAPS and NO PROCMEM_WALK (both held the
rem                    submitting thread, up to 1.4 s);
rem                    V5B_B11=2: HELD_GRACE_S=10 + SWEEP_CAPPED=1 + KEEP_SIZED=0,
rem                    NO ROOM_HEADROOM_MB=512 and NO TEXTURE_SOFT_MB=3072;
rem                    V5B_B10=3: SWEEP_IDLE_FLOOR_MS=8000, NO WINDOW_GROW;
rem                    V5B_B9=1: SLOT_EVICT_SAMPLED_KEEP=1;
rem                    V5B_B8=0: no GUARD_HOT/PLACED_READS; no WINDOWS_BAR_MB.
rem   set V5B_B14=2    ASIDE only.   set V5B_B14=3   VRAM guard + KEEP_SMALL.
rem   set V5B_B14=4    stand-in fixes only.   set V5B_B14=5   columns alone.
rem   A/B (see _V5B_COMMON.cmd), one at a time against the default:
rem     set V5B_PASS_ASIDE=0       the pass back on the recording thread.
rem     set V5B_KEEP_SHOWN=2       old texture kept until the new one is up.
rem     set V5B_STAGE_MB=128       uploads a frame (default here 96).
rem     set V5B_CATCHUP=1          3x uploads with room (default here 0).
rem     set V5B_SMALL_WHEN_FULL=0  no small levels when full (acid colours?).
rem     set V5B_NEUTRAL_CLEAR=0    gray 0.5-alpha stand-in for all.
rem     set V5B_KEEP_SMALL_KB=0    small idle textures go again.
rem     set V5B_PAUSE_GUARD_MB=512 another guard.
rem     set V5B_WINDOWS_BAR_MB=640 (or 512) soft ReBAR windows limit.
rem                                NOT 192: run 081319, 7.6 fps, +1.3 GB RAM.
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem New CSV columns: b_texpass_aside_ms (sort on the textures thread),
rem b_texpass_wait_ms (close waits for it), b_texpass_left (slots walked at
rem close), b_texpass_stop_time / _bytes (passes stopped by time / by
rem STAGE_MB), b_sw_* (where each stand-in came from: show_later, unmake,
rem first_upload, dynamic, new_later, waits, not_made, null = a null view,
rem black), b_sw_cleared (alpha-0 stand-ins), b_card_guarded (pauses refused
rem near the budget), b_small_kept, b_title_own_mb / b_host_private_mb (title
rem vs layer private memory, from counters, no walk).
rem Compare with B.13 074818: rendered_fps, b_texpass_ms, cpu_submit_ms,
rem dxgi_vram_used_mb vs budget, sl_vram_warns, b_card_pauses,
rem neutral_standins, b_small_refused_full, copy_ms.
rem Watch for: square particles, black blinking, green/acid far textures,
rem textures popping in a frame later (ASIDE), a hang (logs/).
rem ============================================================================
if not defined V5B_B14 set "V5B_B14=1"
if not defined V5B_B13 set "V5B_B13=1"
if not defined V5B_B12 set "V5B_B12=5"
if not defined V5B_B11 set "V5B_B11=2"
if not defined V5B_B10 set "V5B_B10=3"
if not defined V5B_B9 set "V5B_B9=1"
if not defined V5B_B8 set "V5B_B8=0"
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
rem The allocator is chosen at the process's first allocation, before --set is
rem read: it must be in the environment (this launcher's only, setlocal above).
set "VICTORY_ALLOCATOR="
if "%V5B_B12%"=="1" set "VICTORY_ALLOCATOR=system"
if "%V5B_B12%"=="2" set "VICTORY_ALLOCATOR=system"
if "%V5B_B12%"=="5" set "VICTORY_ALLOCATOR=system"
if "%V5B_MI_PURGE%"=="1" set "MIMALLOC_PURGE_DELAY=0"
set "INT_CSV=%~dp0logs\b14_%V5B_B14%_b13_%V5B_B13%_b12_%V5B_B12%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\b14_%V5B_B14%_b13_%V5B_B13%_b12_%V5B_B12%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo B.14 set    : %V5B_B14_SET%
echo B.14 A/B    : %V5B_B14_AB%
echo B.13 set    : %V5B_B13_SET% %V5B_B13_AB%
echo B.12 set    : %V5B_B12_SET%
echo B.11 set    : %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET%
if defined VICTORY_ALLOCATOR echo Allocator   : %VICTORY_ALLOCATOR%
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET% %V5B_B12_SET% %V5B_B13_SET% %V5B_B13_AB% %V5B_B14_SET% %V5B_B14_AB% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
