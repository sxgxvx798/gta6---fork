@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - V5B - AB_EXE_NAME_B.cmd
rem A/B of the SAME V5B binary under another file name (the NVIDIA driver may
rem apply another game's ready profile to "victory.exe"; unverified on driver
rem 621.40 / RTX 5060 Laptop). No driver or global setting is changed: only a
rem copy of victory.exe is made in this folder.
rem   AB_EXE_NAME_B.cmd A   -> PLAY_B_DIAGNOSTIC with victory.exe
rem   AB_EXE_NAME_B.cmd B   -> PLAY_B_DIAGNOSTIC with VI5060B-runner.exe (same bytes)
rem The NVIDIA driver keeps compiled pipelines per program path: the FIRST run
rem under a new name starts with a cold driver cache. Run A and B twice each
rem and compare only the second runs (same save, route, 10+ minutes).
rem The shader cache (cache-v5b), F1 settings and saves do not depend on the
rem exe name. V5B_DIAG / V5B_DIAG_FG work as in PLAY_B_DIAGNOSTIC.
rem ============================================================================
if /i "%~1"=="A" (
  set "VICTORY_EXE=%~dp0victory.exe"
) else if /i "%~1"=="B" (
  copy /y "%~dp0victory.exe" "%~dp0VI5060B-runner.exe" >nul || exit /b 2
  for /f %%H in ('powershell -NoProfile -Command "(Get-FileHash -Algorithm SHA256 '%~dp0victory.exe').Hash"') do set "HA=%%H"
  for /f %%H in ('powershell -NoProfile -Command "(Get-FileHash -Algorithm SHA256 '%~dp0VI5060B-runner.exe').Hash"') do set "HB=%%H"
  set "VICTORY_EXE=%~dp0VI5060B-runner.exe"
) else (
  echo Usage: AB_EXE_NAME_B.cmd A ^| B
  exit /b 1
)
if /i "%~1"=="B" if not "%HA%"=="%HB%" (
  echo [ERROR] copy differs from victory.exe
  exit /b 2
)
echo Running PLAY_B_DIAGNOSTIC with %VICTORY_EXE%
call "%~dp0PLAY_B_DIAGNOSTIC.cmd"
exit /b %errorlevel%
