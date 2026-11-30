@echo off
setlocal EnableExtensions DisableDelayedExpansion
cd /d "%~dp0"
rem ============================================================================
rem PROJECT VICTORY RTX 5060 V5 — AB_EXE_NAME.cmd
rem A/B of the SAME binary under another file name (LinkoArts: the NVIDIA
rem driver applies another game's ready profile to "victory.exe" and holds
rem each present 8-10 ms; unverified on driver 621.40 / RTX 5060 Laptop).
rem No driver or global setting is changed: only a copy of victory.exe is made.
rem   AB_EXE_NAME.cmd A   -> PLAY_DIAGNOSTIC with victory.exe
rem   AB_EXE_NAME.cmd B   -> PLAY_DIAGNOSTIC with VI5060-runner.exe (same bytes)
rem The NVIDIA driver keeps compiled pipelines per program path: the FIRST run
rem under a new name starts with a cold driver cache. Run A and B twice each
rem and compare only the second runs (same save, route, 15+ minutes).
rem Shader cache (VICTORY_CACHE_DIR), F1 settings and saves do not depend on
rem the exe name (play restarts itself via its own current path).
rem ============================================================================
if /i "%~1"=="A" (
  set "VICTORY_EXE=%~dp0victory.exe"
) else if /i "%~1"=="B" (
  copy /y "%~dp0victory.exe" "%~dp0VI5060-runner.exe" >nul || exit /b 2
  for /f %%H in ('powershell -NoProfile -Command "(Get-FileHash -Algorithm SHA256 '%~dp0victory.exe').Hash"') do set "HA=%%H"
  for /f %%H in ('powershell -NoProfile -Command "(Get-FileHash -Algorithm SHA256 '%~dp0VI5060-runner.exe').Hash"') do set "HB=%%H"
  set "VICTORY_EXE=%~dp0VI5060-runner.exe"
) else (
  echo Usage: AB_EXE_NAME.cmd A ^| B
  exit /b 1
)
if /i "%~1"=="B" if not "%HA%"=="%HB%" (
  echo [ERROR] copy differs from victory.exe
  exit /b 2
)
echo Running PLAY_DIAGNOSTIC with %VICTORY_EXE%
call "%~dp0PLAY_DIAGNOSTIC.cmd"
exit /b %errorlevel%
