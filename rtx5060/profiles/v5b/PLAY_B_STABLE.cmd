@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - PLAY_B_STABLE.cmd
rem New base + the fork's 16 GB / 8 GB fixes (LOW_RAM_MODE incl. memguard,
rem XMEM_USED=title, RESIDENCY_PRIORITY, 737,855 title view slots) + the B.5
rem limits (CARD_ALL=0, no texture catch-up, 96 MB/frame staging, 4 spare
rem blocks, soft texture budget 2560 MB, card copies 1024 MB).
rem DLSS Performance + FG 2X, 30 fps cap. Texture room: the base's own 80 %%
rem with frame generation (B.4 had 88 %%: VRAM over budget, Streamline warnings).
rem WC_BAR=0. CSV always on.
rem ============================================================================
call "%~dp0_V5B_COMMON.cmd" || exit /b 2
set "INT_CSV=%~dp0logs\stable_%TS%_internal.csv"
echo Internal CSV: %INT_CSV%
"%VICTORY_EXE%" play "%VICTORY_GAME_DIR%\game_scarlett_master.exe" %V5B_BASE% %V5B_FIXES% %V5B_LIMITS% ^
  --framegen 2 --fg-type dlss --fps 30 ^
  --set VICTORY_TELEMETRY_CSV="%INT_CSV%"
exit /b %errorlevel%
