@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_B11.cmd   (B.11)
rem STABLE + B.8 + B.9 + B.10 + B.11, with both CSVs. EXPERIMENTAL, not in
rem STABLE (STABLE changes only after a run says so).
rem   default          V5B_B11=1: textures held lately are not let go
rem                    (SWEEP_HELD_GRACE_S=10), the card rule capped and
rem                    backing off (SWEEP_CAPPED=1), no other-size texture
rem                    shown while a slot waits (KEEP_SIZED=0), texture line at
rem                    budget - 512 MB (ROOM_HEADROOM_MB=512, SOFT_MB=3072);
rem                    V5B_B10=1: WINDOW_GROW=1 + SWEEP_IDLE_FLOOR_MS=8000;
rem                    V5B_B9=1: SLOT_EVICT_SAMPLED_KEEP=1 (POOL_SMALL off);
rem                    V5B_B8=1: GUARD_HOT=50 + PLACED_READS=1 (V4/V5 had them).
rem   set V5B_B10=3    WINDOW_GROW off (if the wrong colours stay: A/B).
rem   set V5B_B11=2    without the texture line change.
rem   set V5B_B11=3    held grace + KEEP_SIZED alone.
rem   set V5B_B8=0     without the B.8 CPU set.
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem Compare with the B.10 run 054759: tex_evicted, tex_returned,
rem b_evict_sweep, b_sweep_held_kept, b_card_let_go / b_card_back_10s /
rem b_card_paused, b_rewrite_sized / b_rewrite_kept, tex_wait_no_room,
rem b_room_line_mb, dxgi_vram_used_mb against the budget, sl_vram_warns.
rem Watch for: the player or near walls going white, wrong colours on the
rem move, blurry textures for long (small levels while waiting), a
rem Streamline VRAM warning, a device-removed crash (logs/).
rem ============================================================================
if not defined V5B_B11 set "V5B_B11=1"
if not defined V5B_B10 set "V5B_B10=1"
if not defined V5B_B9 set "V5B_B9=1"
if not defined V5B_B8 set "V5B_B8=1"
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
set "INT_CSV=%~dp0logs\b11_%V5B_B11%_b10_%V5B_B10%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\b11_%V5B_B11%_b10_%V5B_B10%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo B.11 set    : %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET%
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
