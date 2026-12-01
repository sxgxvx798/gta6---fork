@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_B13.cmd   (B.13)
rem B.12 with safe VRAM defaults + B.13, with both CSVs. EXPERIMENTAL, not in
rem STABLE. The B.11 and B.12 launchers do not change.
rem   default          V5B_B13=1: card rule counts textures back within 60 s
rem                    (SWEEP_CAPPED_BACK_S=60), CPU buffer copies look up card
rem                    copies by range (SEND_COPIED_RANGE=1), refreshes split
rem                    finer (TAKE_SPLIT_FINE=1), idle ReBAR windows go after
rem                    8 s (REBAR_IDLE_MS=8000);
rem                    V5B_B12=5: ALLOCATOR=system (environment + --set),
rem                    INPLACE_SYNC_ONLY=1, ASYNC_LAND=1, WAIT_RESIDENT=textures,
rem                    PROCESS_HEAPS=1 (no SUBMIT_SPLIT: V5B_SPLIT=1 adds it);
rem                    V5B_B11=2: HELD_GRACE_S=10 + SWEEP_CAPPED=1 + KEEP_SIZED=0,
rem                    NO ROOM_HEADROOM_MB=512 and NO TEXTURE_SOFT_MB=3072
rem                    (B.11 run 064419: VRAM 7,077 of 6,925 MB, 4,339
rem                    Streamline warnings);
rem                    V5B_B10=3: SWEEP_IDLE_FLOOR_MS=8000, NO WINDOW_GROW
rem                    (131,225 slots remade a frame late: wrong colours);
rem                    V5B_B9=1: SLOT_EVICT_SAMPLED_KEEP=1;
rem                    V5B_B8=0: no GUARD_HOT/PLACED_READS (copy_mb 80-100
rem                    with them in B.11 vs 40-64 without in B.10).
rem   set V5B_B13=2    textures only.   set V5B_B13=3   CPU only.
rem   set V5B_B13=4    nothing switched, the new CSV columns alone.
rem   A/B (see _V5B_COMMON.cmd): V5B_KEEP_SHOWN=2 (or 1, checked),
rem   V5B_AHEAD=1 (UPLOAD_AHEAD ungated, 32 MB cap) or 2, V5B_HEADROOM=1024,
rem   V5B_SPLIT=1, and V5B_B8=1 / V5B_B12=1 as before.
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem New CSV columns: b_texpass_ms / _n / _max_ms (texture pass on the recording
rem thread, ms a frame), b_card_pauses, b_card_back_any (made again however
rem late), b_checked_kept, b_small_made, b_small_refused_full (not made small:
rem card past 97 %%, the slot shows the stand-in).
rem Compare with B.10 054759 and B.11 064419: rendered_fps, dxgi_vram_used_mb
rem vs dxgi_vram_budget_mb, sl_vram_warns, page_faults_s, proc_ws_mb, copy_mb,
rem copy_ms, cpu_submit_ms, tex_wait_no_room, neutral_standins, tex_returned,
rem b_card_let_go / b_card_back_10s / b_card_paused / b_card_pauses.
rem Watch for: white player, wrong colours (KEEP_SHOWN=2), a Streamline VRAM
rem warning, stalls while driving, a hang (logs/).
rem ============================================================================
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
set "INT_CSV=%~dp0logs\b13_%V5B_B13%_b12_%V5B_B12%_b11_%V5B_B11%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\b13_%V5B_B13%_b12_%V5B_B12%_b11_%V5B_B11%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo B.13 set    : %V5B_B13_SET%
echo B.13 A/B    : %V5B_B13_AB%
echo B.12 set    : %V5B_B12_SET%
echo B.11 set    : %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET%
if defined VICTORY_ALLOCATOR echo Allocator   : %VICTORY_ALLOCATOR%
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET% %V5B_B12_SET% %V5B_B13_SET% %V5B_B13_AB% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
