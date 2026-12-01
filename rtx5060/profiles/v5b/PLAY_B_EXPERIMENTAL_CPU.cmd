@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_CPU.cmd   (B.8)
rem STABLE + the B.8 CPU set, with both CSVs. EXPERIMENTAL, not in STABLE.
rem   default         V5B_B8=1: VICTORY_GUARD_HOT=50 + VICTORY_PLACED_READS=1
rem                   (both were in the V4 and V5 launchers; this base has both
rem                   switches, off by default).
rem   set V5B_B8=2    also VICTORY_FILL_TITLE=1 + VICTORY_FILL_TITLE_FAST=1.
rem   set V5B_WINDOWS_BAR_MB=768   also cap windows in CPU-mapped VRAM.
rem Nothing here is in the shader cache key: cache-v5b stays valid.
rem Compare with a STABLE run of the same length and place:
rem   page_faults_s, cpu_submit_ms, copy_ms / copy_mb, readback_ms, and the
rem   B.8 columns b_settle_wait_ms, b_wait_read_*_ms, b_relay_fetch_ms.
rem Watch for: stale or flickering constants (lights, exposure) with V5B_B8=2.
rem ============================================================================
if not defined V5B_B8 set "V5B_B8=1"
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
set "INT_CSV=%~dp0logs\cpu_b8_%V5B_B8%_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\cpu_b8_%V5B_B8%_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
echo Monitor CSV : %MON_CSV%
echo B.8 set     : %V5B_B8_SET%
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% %V5B_B8_SET% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
