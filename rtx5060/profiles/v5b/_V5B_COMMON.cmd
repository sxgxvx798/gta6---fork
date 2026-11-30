@echo off
rem ============================================================================
rem PROJECT VICTORY RTX 5060 - STRATEGY B (V5B) - shared settings.
rem Called by the PLAY_B_*.cmd launchers; not meant to be run on its own.
rem
rem V5B = trustno1 VIctory-NVIDIA v2026.11.30.03 (e1251c31) + the RTX 5060
rem fork's 16 GB / 8 GB fixes (B.1-B.4). EXPERIMENTAL: it does not replace
rem V2/V4/V5 until the comparison runs are in.
rem
rem Isolation (nothing of V1-V5 is read or written):
rem   * Shader cache : %LOCALAPPDATA%\VIctory\cache-strategyB  (never cache-lowend:
rem                    this base translates shaders differently, translator
rem                    7ff85b12..., and deletes a foreign cache it is not told
rem                    to keep. A named cache is never deleted.)
rem   * Settings/logs: <this folder>\home   (F1 saves of V5B stay here)
rem   * Saves        : <this folder>\data   (a COPY of %LOCALAPPDATA%\victory\data,
rem                    made once at the first start; the originals are not touched)
rem Main rules kept: VICTORY_WC_BAR=0 (only PLAY_B_EXPERIMENTAL_WCBAR sets it),
rem --no-menu-override (saved F1 values do not override the launcher).
rem ASCII only.
rem ============================================================================

if not defined VICTORY_GAME_DIR set "VICTORY_GAME_DIR=G:\gta\GTA6.Xbox.v1.0.2.1-CYBERLEEK"
if not exist "%VICTORY_GAME_DIR%\game_scarlett_master.exe" (
  echo [ERROR] Set VICTORY_GAME_DIR to the folder containing game_scarlett_master.exe.
  exit /b 2
)
if not defined VICTORY_EXE set "VICTORY_EXE=%~dp0victory.exe"
if not exist "%VICTORY_EXE%" (
  echo [ERROR] %VICTORY_EXE% not found. Build the v5b branch and copy victory.exe here.
  exit /b 2
)
if not defined VICTORY_STREAMLINE_DIR set "VICTORY_STREAMLINE_DIR=%~dp0nvidia-sdk\Streamline\bin\x64"
if not defined VICTORY_FIDELITYFX_DIR set "VICTORY_FIDELITYFX_DIR=%~dp0amd-sdk\FidelityFX\bin"

rem --- Shader cache: always named, never the V1-V5 one. ----------------------
if not defined V5B_CACHE_DIR set "V5B_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-strategyB"
echo "%V5B_CACHE_DIR%" | findstr /i /c:"cache-lowend" >nul && (
  echo [ERROR] V5B must not use cache-lowend ^(V1-V5 cache^). Unset V5B_CACHE_DIR.
  exit /b 2
)
set "VICTORY_CACHE_DIR=%V5B_CACHE_DIR%"
if not exist "%VICTORY_CACHE_DIR%" mkdir "%VICTORY_CACHE_DIR%"

rem --- Own settings, logs and saves. -----------------------------------------
rem Where V1-V5 keep them: VICTORY_HOME / VICTORY_DATA_DIR if set for the whole
rem user (setx), else %LOCALAPPDATA%\victory. Read once, never written.
set "V5B_SRC_HOME=%LOCALAPPDATA%\victory"
if defined VICTORY_HOME if /i not "%VICTORY_HOME%"=="%~dp0home" set "V5B_SRC_HOME=%VICTORY_HOME%"
set "V5B_SRC_DATA=%V5B_SRC_HOME%\data"
if defined VICTORY_DATA_DIR if /i not "%VICTORY_DATA_DIR%"=="%~dp0data" set "V5B_SRC_DATA=%VICTORY_DATA_DIR%"
set "VICTORY_HOME=%~dp0home"
set "VICTORY_DATA_DIR=%~dp0data"
if not exist "%VICTORY_HOME%" (
  mkdir "%VICTORY_HOME%"
  if exist "%V5B_SRC_HOME%\victory-settings.txt" copy /y "%V5B_SRC_HOME%\victory-settings.txt" "%VICTORY_HOME%\victory-settings.txt" >nul
)
if not exist "%VICTORY_DATA_DIR%" (
  if exist "%V5B_SRC_DATA%" (
    echo Copying saves once: %V5B_SRC_DATA% -^> %VICTORY_DATA_DIR%
    robocopy "%V5B_SRC_DATA%" "%VICTORY_DATA_DIR%" /E /R:1 /W:1 /NFL /NDL /NJH /NJS >nul
    if errorlevel 8 (
      echo [ERROR] Copying the saves failed. Nothing was changed in the original folder.
      exit /b 2
    )
  ) else (
    mkdir "%VICTORY_DATA_DIR%"
  )
)
if not defined VICTORY_LOG set "VICTORY_LOG=warn"

rem --- Settings shared by every V5B profile. ---------------------------------
rem Picture as in V5 (ambient stand-in), FG 2X DLSS at 30 fps, Series S, DLSS Performance.
set V5B_BASE=--series-s --dlss performance --no-menu-override ^
 --set VICTORY_WC_BAR=0 ^
 --set VICTORY_AMBIENT=0.8 ^
 --set VICTORY_AMBIENT_AIR=1.5 ^
 --set VICTORY_AMBIENT_SPECULAR=1 ^
 --set VICTORY_FULLSCREEN=1

rem The RTX 5060 fork's verified 16 GB / 8 GB fixes, as ported to this base:
rem   LOW_RAM_MODE    B.2  pressure from commit / real RAM exhaustion / shared GPU spill,
rem                        not from the 200-600 MB "free" memory compression leaves
rem   XMEM_USED=title B.3  the title is told its own memory use, not the whole process
rem   RESIDENCY_PRIORITY   targets/depth/UAV stay in VRAM first (this base has it)
rem   DYNAMIC_SLOTS   V3   262144 dynamic -> 737,855 title view slots (base default 393,216
rem                        leaves 606,783; V3 saw black textures past that). Telemetry
rem                        columns null_slot_clips / max_title_slot / dropped_draws decide.
rem   COMING_AT_SUBMIT V2  the heap pass is waited for at submission (V2 setting; the
rem                        base has it, off by default). FRONT/FLUSH_SIFT are on there.
set V5B_FIXES=--set VICTORY_LOW_RAM_MODE=1 ^
 --set VICTORY_XMEM_USED=title ^
 --set VICTORY_RESIDENCY_PRIORITY=1 ^
 --set VICTORY_DYNAMIC_SLOTS=262144 ^
 --set VICTORY_COMING_AT_SUBMIT=1

rem Timestamp and log folder for the CSVs.
if not exist "%~dp0logs" mkdir "%~dp0logs"
for /f %%I in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"') do set "TS=%%I"
echo V5B: cache=%VICTORY_CACHE_DIR%
echo V5B: home=%VICTORY_HOME%  data=%VICTORY_DATA_DIR%
exit /b 0
