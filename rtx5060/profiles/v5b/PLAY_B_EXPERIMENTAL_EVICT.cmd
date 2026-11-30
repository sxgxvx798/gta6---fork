@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_EXPERIMENTAL_EVICT.cmd
rem STABLE + VICTORY_SAMPLED_EVICT=1 (EXPERIMENTAL, not in STABLE).
rem The base marks every texture slot a shader samples (SAMPLED_MARKS=1, on;
rem it is part of the shader cache key and stays as it is). With EVICT=1, slot
rem eviction also lets go of textures picked by index that no shader marked
rem within its idle time; a slot read again is queued and uploaded again,
rem woken every 4 frames while slots are held. Upstream turned it off on
rem 2026-11-28: "textures it let go flickered on foliage in play".
rem What it can give: VRAM (texture pool) back, not RAM: the title's own
rem copies stay. Not part of the shader cache key: cache-v5b stays valid.
rem Watch for: foliage / far objects blinking, tex_evicted and tex_returned in
rem the CSV, vic_tex_filled_mb and dxgi_vram_used_mb against STABLE.
rem ============================================================================
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
set "INT_CSV=%~dp0logs\evict_%TS%_internal.csv"
set "MON_CSV=%~dp0logs\evict_%TS%_monitor.csv"
echo Internal CSV: %INT_CSV%
start "VIctory-Monitor-V5B" /min powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\victory_monitor.ps1" -OutCsv "%MON_CSV%" -IntervalMs 1000 -StopOnExit
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_SAMPLED_EVICT=1 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
