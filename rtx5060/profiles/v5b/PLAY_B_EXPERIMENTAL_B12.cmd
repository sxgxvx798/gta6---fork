@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_B12.cmd   (B.12)
rem PLAY_B_EXPERIMENTAL_B11 (B.8 + B.9 + B.10 + B.11, same defaults) + B.12,
rem with both CSVs. EXPERIMENTAL, not in STABLE (STABLE changes only after a
rem run says so). B.11's own launcher does not change.
rem   default          V5B_B12=1: the Windows heap for the layer's Rust code
rem                    (ALLOCATOR=system, PR #4531), no private title memory
rem                    in place beside the relay (INPLACE_SYNC_ONLY=1, after
rem                    PR #4646), landed lists reset by the helper thread
rem                    (ASYNC_LAND=1, PR #4396), next submission prepared while
rem                    one is sent (SUBMIT_SPLIT=1 + OFF_LINE=1, PR #4654), no
rem                    residency wait for plain buffers (WAIT_RESIDENT=textures,
rem                    PR #4644) (B.14: no PROCESS_HEAPS, it held the submit thread);
rem                    and B.11's set: V5B_B11=1, V5B_B10=1, V5B_B9=1, V5B_B8=1.
rem   set V5B_B12=2    RAM only (ALLOCATOR + INPLACE_SYNC_ONLY).
rem   set V5B_B12=3    CPU only (ASYNC_LAND + SUBMIT_SPLIT + OFF_LINE +
rem                    WAIT_RESIDENT=textures).
rem   set V5B_B12=4    X-ray only, slow: PROCESS_HEAPS=1 + PROCMEM_WALK=1.
rem   set V5B_MI_PURGE=1  with 3 or 4: MIMALLOC_PURGE_DELAY=0.
rem   set V5B_B10=3 / V5B_B11=2 / V5B_B8=0 as in PLAY_B_EXPERIMENTAL_B11.
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem Compare with the B.10 run 054759 / your B.11 run: proc_private_mb,
rem sys_commit_used_mb, page_faults_s, cpu_submit_ms, copy_ms, over_100ms,
rem and the B.12 columns: b_pm_* (the process's memory by address),
rem b_pm_no_address_mb (private bytes at no address of ours), b_mi_commit_mb
rem (mimalloc; 0 with ALLOCATOR=system), b_heap_system (1 = Windows heap),
rem b_heaps_committed_mb / b_heaps_free_kept_mb, b_shader_*_mb,
rem b_host_copies_mb, b_windows_slot_mb / _held_mb / _touched_mb,
rem b_async_landed, b_inplace_late_refused_mb, b_direct_mb.
rem Watch for: a hang or a device-removed crash (SUBMIT_SPLIT; logs/), wrong
rem colours, white player, a Streamline VRAM warning, stalls while driving.
rem ============================================================================
if not defined V5B_B12 set "V5B_B12=1"
if not defined V5B_B11 set "V5B_B11=1"
if not defined V5B_B10 set "V5B_B10=1"
if not defined V5B_B9 set "V5B_B9=1"
if not defined V5B_B8 set "V5B_B8=1"
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
rem The allocator is chosen at the process's first allocation, before --set is
rem read: it must be in the environment (this launcher's only, setlocal above).
set "VICTORY_ALLOCATOR="
if "%V5B_B12%"=="1" set "VICTORY_ALLOCATOR=system"
if "%V5B_B12%"=="2" set "VICTORY_ALLOCATOR=system"
if "%V5B_MI_PURGE%"=="1" set "MIMALLOC_PURGE_DELAY=0"
set "INT_CSV=%~dp0logs\b12_%V5B_B12%_b11_%V5B_B11%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\b12_%V5B_B12%_b11_%V5B_B11%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo B.12 set    : %V5B_B12_SET%
echo B.11 set    : %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET%
if defined VICTORY_ALLOCATOR echo Allocator   : %VICTORY_ALLOCATOR%
if defined MIMALLOC_PURGE_DELAY echo mimalloc    : MIMALLOC_PURGE_DELAY=%MIMALLOC_PURGE_DELAY%
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B11_SET% %V5B_B10_SET% %V5B_B9_SET% %V5B_B8_SET% %V5B_B12_SET% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
