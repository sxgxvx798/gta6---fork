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
rem   * Shader cache : %LOCALAPPDATA%\VIctory\cache-v5b  (never cache-lowend:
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
if not defined V5B_CACHE_DIR set "V5B_CACHE_DIR=%LOCALAPPDATA%\VIctory\cache-v5b"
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
rem Picture as in V5 (ambient stand-in), Series S, DLSS Performance. Series S
rem outputs 1920x1080; the scene is DLSS Performance's 960x540.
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
rem   LOW_RAM_MODE also  B.5  memguard: driver compiles are not held one at a time
rem                        (nor the title's own put off) for "free" RAM under 1 GB
rem                        while commit is left; only under 192 MB free or commit
rem                        under 8 GB.
set V5B_FIXES=--set VICTORY_LOW_RAM_MODE=1 ^
 --set VICTORY_XMEM_USED=title ^
 --set VICTORY_RESIDENCY_PRIORITY=1 ^
 --set VICTORY_DYNAMIC_SLOTS=262144 ^
 --set VICTORY_COMING_AT_SUBMIT=1

rem B.5: limits for 16 GB RAM / 8 GB VRAM (runs 20261201-011546 / -012806:
rem 22.4 GB private, 5.3-6.5 GB shared GPU, 7.2-7.55 GB VRAM over a 6.95 GB
rem budget, 460-1300 hard page reads/s). None of these is in the shader
rem cache key (cache-v5b stays valid; checked against shader_cache.rs KEYED).
rem   CARD_ALL=0          upstream turned it on 2026-11-30 (c71899d9), measured
rem                       on an RTX 5080 with 32 GB: every title buffer's copy
rem                       gets a second side, in shared (PC) memory when the
rem                       card has no room. Off = the code default of every
rem                       earlier release. PERFORMANCE keeps it on for A/B.
rem   TEXTURE_CATCHUP=0   no 3x texture upload per frame (staging 384 MB,
rem                       copy_ms 44-49) while a backlog drains.
rem   TEXTURE_STAGE_MB=96 texture uploads per frame (base: 128 on <24 GB RAM).
rem   SPARE_BLOCKS=4      empty 64 MB texture blocks kept: 256 MB, not 4 GB.
rem   TEXTURE_SOFT_MB=2560 idle (5 s) texture copies let go above 2.5 GB
rem                       (base 3000; the runs held 2.7 GB, peaks 3.2-3.7).
rem   CARD_BUFFERS_MB=1024 card copies of title buffers (base: 18 %% of the
rem                       budget = 1252 MB), as V5.
rem   Texture room: NOT set here. With frame generation the base keeps 80 %%
rem   (a fifth for FG, 1.5-2 GB); V5B 88 %% filled the card (2026 Streamline
rem   VRAM warnings). Profiles that set VICTORY_TEXTURE_ROOM_PERCENT say why.
rem Not in this base (no effect, so not set): STAGE_POOL_MB, TEXTURE_LOOK_ONCE,
rem STAGING_NO_ZERO, QUEUE_FRESH_FIRST, POOL_COMPACT. CARD_AWAKE is off by
rem default here. --res: Series S always outputs 1920x1080 (scene 960x540 with
rem DLSS Performance); "--res 1440" in the log is the option's default and is
rem used only by the Series X profile. "--res 1080" does not exist.
rem B.6/B.7: RETURNED_IDLE_MS=60000  a texture let go once (by the idle sweep
rem                       or by slot eviction) that came back is not let go
rem                       again for 60 s. B.6 had it in the idle sweep only;
rem                       slot eviction, which lets most go, never asked it
rem                       (run 030025: b_returned_kept=0, 83,309 let go).
rem B.7: SLOT_EVICT_IDLE_MS=8000  slot eviction lets a texture go only after
rem                       its slots went unseen 8 s (base: 3 s over the card's
rem                       budget, where this card sits the whole run).
rem B.7: INPLACE_VIEW=2 + INPLACE=3  the copies the base refuses a card side
rem                       (b_sysmem_copies_mb 3.3-3.8 GB in run 030025: full
rem                       copies of title memory in PC memory) are made as
rem                       buffers over the title's own memory instead: no
rem                       copy, no refresh, no copy-back. The base's own path
rem                       (53094eba, off by default, not measured upstream).
rem                       Where the memory cannot be opened the copy is made
rem                       as before. b_direct_mb shows what is in place.
rem                       set V5B_INPLACE=0 before a launcher turns it off.
if not defined V5B_INPLACE set "V5B_INPLACE=1"
set "V5B_INPLACE_SET="
if not "%V5B_INPLACE%"=="0" set "V5B_INPLACE_SET=--set VICTORY_INPLACE_VIEW=2 --set VICTORY_INPLACE=3 --set VICTORY_MEMORY_REPORT=1"
set V5B_LIMITS=--set VICTORY_CARD_ALL=0 ^
 %V5B_INPLACE_SET% ^
 --set VICTORY_RETURNED_IDLE_MS=60000 ^
 --set VICTORY_SLOT_EVICT_IDLE_MS=8000 ^
 --set VICTORY_TEXTURE_CATCHUP=0 ^
 --set VICTORY_TEXTURE_STAGE_MB=96 ^
 --set VICTORY_SPARE_BLOCKS=4 ^
 --set VICTORY_TEXTURE_SOFT_MB=2560 ^
 --set VICTORY_CARD_BUFFERS_MB=1024

rem B.8 (EXPERIMENTAL, empty unless V5B_B8 is set before a launcher: STABLE
rem and DIAGNOSTIC's default mode do not change). Only switches this base
rem already has; none is in the shader cache key (cache-v5b stays valid).
rem   V5B_B8=1  GUARD_HOT=50     a block the title writes again within 50 ms
rem                              of its last guard is left open that long
rem                              and copied at each refresh instead of
rem                              faulting (V4/V5 had it; V5B ran 35-41k page
rem                              faults/s against V4's 19.5k and V5.9's 16.9k).
rem             PLACED_READS=1   a fill behind a copy at its place reads the
rem                              copy's bytes on the card instead of the
rem                              submission waiting for the flights to land
rem                              (V4/V5 had it; off by default here).
rem   V5B_B8=2  1 + FILL_TITLE=1 + FILL_TITLE_FAST=1: small fills of upload
rem                              memory the title wrote itself go on without
rem                              waiting for landings (the base's switch, off
rem                              by default; risk: a constant a shader in the
rem                              air writes is read as it was). FAST asks the
rem                              lock-free question first (B.8 port, tapin).
rem   V5B_WINDOWS_BAR_MB=<n>     cap for windows in CPU-mapped VRAM (base on
rem                              this laptop: 4096; run 030025 held 1.1 GB).
rem                              Windows over it go to PC memory: frees VRAM,
rem                              costs RAM. Unset: the base decides.
set "V5B_B8_SET="
if "%V5B_B8%"=="1" set "V5B_B8_SET=--set VICTORY_GUARD_HOT=50 --set VICTORY_PLACED_READS=1"
if "%V5B_B8%"=="2" set "V5B_B8_SET=--set VICTORY_GUARD_HOT=50 --set VICTORY_PLACED_READS=1 --set VICTORY_FILL_TITLE=1 --set VICTORY_FILL_TITLE_FAST=1"
if defined V5B_WINDOWS_BAR_MB set "V5B_B8_SET=%V5B_B8_SET% --set VICTORY_WINDOWS_BAR_MB=%V5B_WINDOWS_BAR_MB%"

rem B.9 (EXPERIMENTAL, empty unless V5B_B9 is set before a launcher: STABLE
rem and DIAGNOSTIC's default mode do not change; none of these is in the
rem shader cache key). Run 20261201-033748 (B.7): VRAM 7.0-7.15 GB against a
rem 6.96 GB budget from 430 s on, texture blocks 2560 MB with 400-580 MB of
rem holes, 145,141 textures let go, 17,565 waits for room.
rem   V5B_B9=1  SLOT_EVICT_SAMPLED_KEEP=1  slot eviction keeps any texture a
rem                              shader marked lately (B.9 switch, only fewer
rem                              textures go). b_slot_sampled_kept counts it.
rem   V5B_B9=2  1 + POOL_SMALL=1  textures of 64 KiB and less placed at 4 KiB,
rem                              not 64 KiB, in the texture blocks (the base's
rem                              switch; upstream turned it off on 2026-11-28:
rem                              "trees flashed in and out"; measured upstream
rem                              on Series S, 8 GB: ~800 MB less on the card).
rem   V5B_B9=3  POOL_SMALL=1 alone.
set "V5B_B9_SET="
if "%V5B_B9%"=="1" set "V5B_B9_SET=--set VICTORY_SLOT_EVICT_SAMPLED_KEEP=1"
if "%V5B_B9%"=="2" set "V5B_B9_SET=--set VICTORY_SLOT_EVICT_SAMPLED_KEEP=1 --set VICTORY_POOL_SMALL=1"
if "%V5B_B9%"=="3" set "V5B_B9_SET=--set VICTORY_POOL_SMALL=1"

rem B.10 (EXPERIMENTAL, empty unless V5B_B10 is set before a launcher: STABLE
rem and DIAGNOSTIC's default mode do not change; none of these is in the
rem shader cache key). Run 20261201-051655 (B.9, V5B_B9=2): windows of title
rem memory in CPU-mapped VRAM up to 2108 MB, the same kind of windows in
rem system memory 2840-3432 MB (b_sys_other_mb), about 113,000 textures let
rem go by the idle sweep's card rule at 1.5 s idle.
rem   V5B_B10=1  WINDOW_GROW=1 + SWEEP_IDLE_FLOOR_MS=8000 (both below).
rem   V5B_B10=2  WINDOW_GROW=1 alone: a 4 MiB cell's window covers only the
rem              256 KiB steps asked for and grows when more is (the base's
rem              switch, off by default; upstream RTX 5080: 3,100 MB of
rem              windows over 1,700 MB asked). Fewer bytes in VRAM and RAM.
rem   V5B_B10=3  SWEEP_IDLE_FLOOR_MS=8000 alone: the card rule lets a texture
rem              copy no slot holds go after 8 s idle, not 1.5 s (B.10).
set "V5B_B10_SET="
if "%V5B_B10%"=="1" set "V5B_B10_SET=--set VICTORY_WINDOW_GROW=1 --set VICTORY_SWEEP_IDLE_FLOOR_MS=8000"
if "%V5B_B10%"=="2" set "V5B_B10_SET=--set VICTORY_WINDOW_GROW=1"
if "%V5B_B10%"=="3" set "V5B_B10_SET=--set VICTORY_SWEEP_IDLE_FLOOR_MS=8000"

rem B.11 (EXPERIMENTAL, empty unless V5B_B11 is set before a launcher: STABLE
rem and DIAGNOSTIC's default mode do not change; none of these is in the
rem shader cache key). Run 20261201-054759 (B.10): 134,244 textures let go
rem by the idle sweep's card rule (10.4 GB) with the card 347 MB under its
rem budget, 46,258 made again, the player white by turns, wrong colours on
rem the move. See docs/v5b/B11_CROSS_FORK_AUDIT_AND_TEXTURE_FIX.md.
rem   V5B_B11=1  all of B.11:
rem              SWEEP_HELD_GRACE_S=10  a texture a slot or list held in the
rem                    last 10 s, or a slot write named, is not let go (the
rem                    title moves views between slots; uses by index stamp
rem                    nothing) - upstream PR #3475.
rem              SWEEP_CAPPED=1  the card rule goes only as far as textures
rem                    idle 30 s can take it, pauses 60 s when 3 %% of what it
rem                    let go comes back within 10 s, keeps returned ones 5 min
rem                    (30 min if back within 10 s) - upstream PR #3475.
rem              KEEP_SIZED=0  a slot rewritten with a texture of another
rem                    size shows the stand-in or small levels meanwhile, not
rem                    the old texture (which may be another surface's).
rem              ROOM_HEADROOM_MB=512 + TEXTURE_SOFT_MB=3072  texture line at
rem                    budget - 512 MB (6.4 GB of 6.95), not 80 %% (5.56 GB);
rem                    the 256 MB real-budget guard stays.
rem   V5B_B11=2  1 without the line change (ROOM_HEADROOM_MB, SOFT_MB).
rem   V5B_B11=3  HELD_GRACE + KEEP_SIZED alone (no capped rule, no line).
set "V5B_B11_SET="
if "%V5B_B11%"=="1" set "V5B_B11_SET=--set VICTORY_SWEEP_HELD_GRACE_S=10 --set VICTORY_SWEEP_CAPPED=1 --set VICTORY_KEEP_SIZED=0 --set VICTORY_ROOM_HEADROOM_MB=512 --set VICTORY_TEXTURE_SOFT_MB=3072"
if "%V5B_B11%"=="2" set "V5B_B11_SET=--set VICTORY_SWEEP_HELD_GRACE_S=10 --set VICTORY_SWEEP_CAPPED=1 --set VICTORY_KEEP_SIZED=0"
if "%V5B_B11%"=="3" set "V5B_B11_SET=--set VICTORY_SWEEP_HELD_GRACE_S=10 --set VICTORY_KEEP_SIZED=0"

rem B.12 (EXPERIMENTAL, empty unless V5B_B12 is set before a launcher: STABLE,
rem B.11 and DIAGNOSTIC's default mode do not change; none of these is in the
rem shader cache key). Taken from open upstream pull requests after their
rem diffs were read. See docs/v5b/B12_OPEN_PRS_CPU_AND_RAM_DEEP_DIVE.md.
rem   V5B_B12=1  all of B.12:
rem              ALLOCATOR=system  the layer's Rust code on the Windows heap,
rem                    not mimalloc (upstream PR #4531, measured on this base
rem                    e1251c3 on an RTX 5060 Ti: 1.2-1.5 GB less peak private
rem                    memory). Chosen at the first allocation: set in the
rem                    environment here AND passed with --set, so a restart
rem                    from the F1 menu keeps it.
rem              INPLACE_SYNC_ONLY=1  no private title memory in place while
rem                    the relay sends ahead (upstream PR #4646: such buffers
rem                    do not declare their writes to the flights); the view
rem                    stage (INPLACE_VIEW=2) stays.
rem              ASYNC_LAND=1  landed lists reset and buried by the helper
rem                    thread, not the submitting one (upstream PR #4396:
rem                    2.3-3.8 ms a frame there).
rem              SUBMIT_SPLIT=1 + OFF_LINE=1  the next submission prepared
rem                    while one is sent (base switches, off; upstream PR
rem                    #4654 turns them on: "the card stands 25-45 ms a frame
rem                    waiting on the submitting thread").
rem              WAIT_RESIDENT=textures  new plain buffers are not waited for
rem                    to become resident; texture blocks still are (base
rem                    switch; upstream PR #4644: stall seconds 36 -> 17 %%).
rem              (B.14: no PROCESS_HEAPS any more. Its heap walk held the
rem              submitting thread up to 1.4 s, b_pm_walk_ms 1.1-1.6 s.)
rem   V5B_B12=2  RAM only: ALLOCATOR=system + INPLACE_SYNC_ONLY.
rem   V5B_B12=3  CPU only: ASYNC_LAND + SUBMIT_SPLIT + OFF_LINE +
rem              WAIT_RESIDENT=textures.
rem   V5B_B12=4  X-ray only, DIAGNOSTIC (slow): PROCESS_HEAPS=1 (the process
rem              heaps' committed and kept-free bytes, b_heaps_*) +
rem              PROCMEM_WALK=1 (the VirtualQuery walk, b_pm_*), both every 5 s.
rem   V5B_MI_PURGE=1  mimalloc gives freed memory back at once
rem              (MIMALLOC_PURGE_DELAY=0; its default here is 1000 ms). Only
rem              with mimalloc, i.e. V5B_B12=3 or 4.
set "V5B_B12_SET="
if "%V5B_B12%"=="1" set "V5B_B12_SET=--set VICTORY_ALLOCATOR=system --set VICTORY_INPLACE_SYNC_ONLY=1 --set VICTORY_ASYNC_LAND=1 --set VICTORY_SUBMIT_SPLIT=1 --set VICTORY_OFF_LINE=1 --set VICTORY_WAIT_RESIDENT=textures"
if "%V5B_B12%"=="2" set "V5B_B12_SET=--set VICTORY_ALLOCATOR=system --set VICTORY_INPLACE_SYNC_ONLY=1"
if "%V5B_B12%"=="3" set "V5B_B12_SET=--set VICTORY_ASYNC_LAND=1 --set VICTORY_SUBMIT_SPLIT=1 --set VICTORY_OFF_LINE=1 --set VICTORY_WAIT_RESIDENT=textures"
if "%V5B_B12%"=="4" set "V5B_B12_SET=--set VICTORY_PROCESS_HEAPS=1 --set VICTORY_PROCMEM_WALK=1"
if "%V5B_B12%"=="5" set "V5B_B12_SET=--set VICTORY_ALLOCATOR=system --set VICTORY_INPLACE_SYNC_ONLY=1 --set VICTORY_ASYNC_LAND=1 --set VICTORY_WAIT_RESIDENT=textures"
rem   V5B_B12=5  (B.13's and B.14's base) 1 without SUBMIT_SPLIT + OFF_LINE.

rem B.13 (EXPERIMENTAL, empty unless V5B_B13 is set before a launcher: STABLE,
rem B.11, B.12 and DIAGNOSTIC's default mode do not change; none of these is in
rem the shader cache key). See docs/v5b/B13_B11_AUTOPSY_AND_CPU_COPY_SPEEDUPS.md.
rem   V5B_B13=1  all of B.13:
rem              SWEEP_CAPPED_BACK_S=60  a texture the card rule let go that
rem                    is made again within 60 s (not 10 s) counts against the
rem                    rule (pause at 3 %%) and is kept from it 30 min. B.11
rem                    run 064419: 1.4 %% back within 10 s, never a pause after
rem                    minute 3, 25,015 made again later. Needs SWEEP_CAPPED=1
rem                    (V5B_B11=1 or 2).
rem              SEND_COPIED_RANGE=1  a CPU buffer copy looks only at the card
rem                    copies that hold its range (turing 8bc49a018).
rem              TAKE_SPLIT_FINE=1  refreshes of 256 KiB and more taken by
rem                    several threads in 64 KiB parts (turing 8bc49a018; was
rem                    1 MiB / 256 KiB).
rem              REBAR_IDLE_MS=8000  windows in CPU-mapped card memory (ReBAR)
rem                    let go after 8 s idle (turing 8bc49a018, own time).
rem   V5B_B13=2  textures only (SWEEP_CAPPED_BACK_S=60).
rem   V5B_B13=3  CPU only (SEND_COPIED_RANGE + TAKE_SPLIT_FINE + REBAR_IDLE_MS).
rem   V5B_B13=4  nothing switched: the B.13 CSV columns alone.
rem A/B switches (empty: off), for any launcher that adds V5B_B13_AB:
rem   V5B_KEEP_SHOWN=2        a slot rewritten with another texture keeps the
rem                           old one until the new one is up, unchecked (PRs
rem                           #4718/#4602; fewer white flashes, may show another
rem                           surface's or noisy texels: acid colours).
rem   V5B_KEEP_SHOWN=1        the same for moved/resized ones only.
rem   V5B_KEEP_SHOWN=checked  the default spelled out (moved: same bytes only).
rem   V5B_AHEAD=1             first uploads on a copy queue of their own
rem                           (UPLOAD_AHEAD=1) without the commit gate, held to
rem                           32 MB on their way (UPLOAD_AHEAD_UNGATED=1).
rem   V5B_AHEAD=2             UPLOAD_AHEAD=1 with the gate (as upstream).
rem   V5B_HEADROOM=1024       texture line at budget - 1024 MB (B.11 had 512:
rem                           over budget). Not below 1024 on 8 GB with FG.
rem   V5B_SPLIT=1             SUBMIT_SPLIT=1 + OFF_LINE=1 (B.12's CPU pair).
set "V5B_B13_SET="
if "%V5B_B13%"=="1" set "V5B_B13_SET=--set VICTORY_SWEEP_CAPPED_BACK_S=60 --set VICTORY_SEND_COPIED_RANGE=1 --set VICTORY_TAKE_SPLIT_FINE=1 --set VICTORY_REBAR_IDLE_MS=8000"
if "%V5B_B13%"=="2" set "V5B_B13_SET=--set VICTORY_SWEEP_CAPPED_BACK_S=60"
if "%V5B_B13%"=="3" set "V5B_B13_SET=--set VICTORY_SEND_COPIED_RANGE=1 --set VICTORY_TAKE_SPLIT_FINE=1 --set VICTORY_REBAR_IDLE_MS=8000"
set "V5B_B13_AB="
if defined V5B_KEEP_SHOWN set "V5B_B13_AB=%V5B_B13_AB% --set VICTORY_KEEP_SHOWN=%V5B_KEEP_SHOWN%"
if "%V5B_AHEAD%"=="1" set "V5B_B13_AB=%V5B_B13_AB% --set VICTORY_UPLOAD_AHEAD=1 --set VICTORY_UPLOAD_AHEAD_UNGATED=1"
if "%V5B_AHEAD%"=="2" set "V5B_B13_AB=%V5B_B13_AB% --set VICTORY_UPLOAD_AHEAD=1"
if defined V5B_HEADROOM set "V5B_B13_AB=%V5B_B13_AB% --set VICTORY_ROOM_HEADROOM_MB=%V5B_HEADROOM%"
if "%V5B_SPLIT%"=="1" set "V5B_B13_AB=%V5B_B13_AB% --set VICTORY_SUBMIT_SPLIT=1 --set VICTORY_OFF_LINE=1"

rem B.14 (EXPERIMENTAL, empty unless V5B_B14 is set before a launcher: STABLE,
rem B.11-B.13 and DIAGNOSTIC's default mode do not change; none of these is in
rem the shader cache key). See docs/v5b/B14_PASS_ASIDE_VRAM_GUARD_AND_STANDINS.md.
rem   V5B_B14=1  all of B.14:
rem              TEXTURE_PASS_ASIDE=1  the texture pass's sort run on the
rem                    "victory-textures" thread while the list records; the
rem                    slots it could not finish are walked at the list's
rem                    close and shown after their upload ran (ViceLite
rem                    56e6d728e + 2ed0b62e0). B.13 run 074818: b_texpass_ms
rem                    median 21.2 ms a frame on the recording thread.
rem              SWEEP_PAUSE_GUARD_MB=384  no card-rule pause (and a running
rem                    one ends) while the card uses more than budget - 384 MB
rem                    (B.13 run 074818: 8 pauses, VRAM median 7,456 of 6,953).
rem              SWEEP_KEEP_SMALL_KB=256  an idle texture of 256 KB or less is
rem                    not let go by the sweep (particles, decals: square
rem                    particles when they come back as the stand-in).
rem              NEUTRAL_CLEAR=1  the stand-in for a view with alpha (RGBA8,
rem                    BC2, BC3, BC7) is gray with alpha 0, not 0.5; other views
rem                    keep the gray (V4's global NEUTRAL_ALPHA=0 flickered).
rem   V5B_B14=2  ASIDE only.   V5B_B14=3  VRAM guard + KEEP_SMALL only.
rem   V5B_B14=4  stand-in fixes only (KEEP_SMALL + NEUTRAL_CLEAR).
rem   V5B_B14=5  nothing switched: the B.14 CSV columns alone.
rem A/B switches (empty: off), for any launcher that adds V5B_B14_AB (it goes
rem last on the command line, so these win over V5B_LIMITS and V5B_B14):
rem   V5B_PASS_ASIDE=0        TEXTURE_PASS_ASIDE off again.
rem   V5B_PAUSE_GUARD_MB=512  another guard (0: off).
rem   V5B_KEEP_SMALL_KB=0     small idle textures go again (or another size).
rem   V5B_NEUTRAL_CLEAR=0     the gray stand-in with alpha 0.5 for all.
rem   V5B_STAGE_MB=128        texture uploads a frame (V5B_LIMITS: 96; base 128).
rem   V5B_CATCHUP=1           3x texture uploads when 1024+ are due and there
rem                           is room (V5B_LIMITS: 0).
rem   V5B_SMALL_WHEN_FULL=0   no textures from their small levels when the
rem                           card is full (they wait as the stand-in).
rem   V5B_WINDOWS_BAR_MB=640  soft ReBAR windows limit (512/640; NOT 192: run
rem                           081319, 7.6 fps, system memory +1.3 GB).
rem   (V5B_KEEP_SHOWN=2 / 1 / checked: see the B.13 A/B above.)
set "V5B_B14_SET="
if "%V5B_B14%"=="1" set "V5B_B14_SET=--set VICTORY_TEXTURE_PASS_ASIDE=1 --set VICTORY_SWEEP_PAUSE_GUARD_MB=384 --set VICTORY_SWEEP_KEEP_SMALL_KB=256 --set VICTORY_NEUTRAL_CLEAR=1"
if "%V5B_B14%"=="2" set "V5B_B14_SET=--set VICTORY_TEXTURE_PASS_ASIDE=1"
if "%V5B_B14%"=="3" set "V5B_B14_SET=--set VICTORY_SWEEP_PAUSE_GUARD_MB=384 --set VICTORY_SWEEP_KEEP_SMALL_KB=256"
if "%V5B_B14%"=="4" set "V5B_B14_SET=--set VICTORY_SWEEP_KEEP_SMALL_KB=256 --set VICTORY_NEUTRAL_CLEAR=1"
set "V5B_B14_AB="
if defined V5B_PASS_ASIDE set "V5B_B14_AB=%V5B_B14_AB% --set VICTORY_TEXTURE_PASS_ASIDE=%V5B_PASS_ASIDE%"
if defined V5B_PAUSE_GUARD_MB set "V5B_B14_AB=%V5B_B14_AB% --set VICTORY_SWEEP_PAUSE_GUARD_MB=%V5B_PAUSE_GUARD_MB%"
if defined V5B_KEEP_SMALL_KB set "V5B_B14_AB=%V5B_B14_AB% --set VICTORY_SWEEP_KEEP_SMALL_KB=%V5B_KEEP_SMALL_KB%"
if defined V5B_NEUTRAL_CLEAR set "V5B_B14_AB=%V5B_B14_AB% --set VICTORY_NEUTRAL_CLEAR=%V5B_NEUTRAL_CLEAR%"
if defined V5B_STAGE_MB set "V5B_B14_AB=%V5B_B14_AB% --set VICTORY_TEXTURE_STAGE_MB=%V5B_STAGE_MB%"
if defined V5B_CATCHUP set "V5B_B14_AB=%V5B_B14_AB% --set VICTORY_TEXTURE_CATCHUP=%V5B_CATCHUP%"
if defined V5B_SMALL_WHEN_FULL set "V5B_B14_AB=%V5B_B14_AB% --set VICTORY_SMALL_WHEN_FULL=%V5B_SMALL_WHEN_FULL%"

rem B.15 (EXPERIMENTAL, empty unless V5B_B15 is set before a launcher: STABLE,
rem B.11-B.14 and DIAGNOSTIC's default mode do not change; none of these is in
rem the shader cache key). See docs/v5b/B15_COPY_MS_AND_LAYER_RAM_ATTACK.md.
rem   V5B_B15=1  CPU + visual + RAM counters (no heap compaction):
rem     CPU (upstream PRs, all their own switches, off in the base):
rem       HEAP_ASK_LINES=1       heap rounds ask the write watch only for the
rem                              lines written since (#4653; 28 ms a frame of
rem                              asking measured there).
rem       DECLARED_INDEX=1       large copy plans: declared buffers in a hash
rem                              set, not a linear search per range (#4394).
rem       COPY_RANGES_STACK=1    descriptor copies of <=16 ranges on the stack
rem                              (#4444).
rem       TEXBACK_BATCH=1        a flight's texture read-backs landed together,
rem                              duplicates dropped, on several threads (#4682).
rem       FLUSH_FAST_NOOP=1 + FLUSH_FAST_NOOP_V2=1  refreshes known to copy
rem                              nothing dropped early (#4774).
rem       COPIES_FILLS_FAST=1    fills split by bytes over threads, send_copied
rem                              without the pending lock when none (#4757).
rem       WATCH_FAST_JOURNAL=1   no dead BTreeMap writes in the journal (#4757).
rem     visual:
rem       NEUTRAL_DEFAULT_VIEW=1 a slot whose view has no description gets the
rem                              gray stand-in, not a null view (black).
rem       FROM_BASE_ALL=1        cube/3D/1D views of a copy begun at a later
rem                              level are shifted too (before: past its end).
rem     RAM:
rem       HEAP_COUNT=1           the layer's Rust blocks counted (b_rust_*_mb);
rem                              environment AND --set (read at the first
rem                              allocation).
rem       LOWSPEC_SNAPSHOT_MB=128  idle snapshot buffers kept: 128 MB, not 512.
rem   V5B_B15=2  CPU only.   V5B_B15=3  RAM only (+ HEAP_COMPACT_S=60).
rem   V5B_B15=4  visual only.   V5B_B15=5  nothing switched, the new columns.
rem A/B switches (empty: off), for any launcher that adds V5B_B15_AB (last on
rem the command line, so these win):
rem   V5B_SUBMIT_PARALLEL=4   write-watch askings over 4 threads (#4576).
rem   V5B_HEAP_COMPACT_S=60   compact the process heap every 60 s (10-600;
rem                           ALLOCATOR=system only; locks the heap meanwhile:
rem                           see b_heap_compact_ms).
rem   V5B_SNAPSHOT_MB=64      another cap for the idle snapshot buffers.
rem   V5B_WINDOW_KB=1024      windows of asks with a length on a 1 MiB grid
rem                           (base switch; the same memory may then lie in
rem                           two windows: watch for wrong colours).
rem   V5B_ASK_LINES=0  V5B_TEXBACK_BATCH=0  V5B_FAST_NOOP=0  V5B_FILLS_FAST=0
rem                           one of B.15's CPU switches off again.
set "V5B_B15_CPU=--set VICTORY_HEAP_ASK_LINES=1 --set VICTORY_DECLARED_INDEX=1 --set VICTORY_COPY_RANGES_STACK=1 --set VICTORY_TEXBACK_BATCH=1 --set VICTORY_FLUSH_FAST_NOOP=1 --set VICTORY_FLUSH_FAST_NOOP_V2=1 --set VICTORY_COPIES_FILLS_FAST=1 --set VICTORY_WATCH_FAST_JOURNAL=1"
set "V5B_B15_VIS=--set VICTORY_NEUTRAL_DEFAULT_VIEW=1 --set VICTORY_FROM_BASE_ALL=1"
set "V5B_B15_RAM=--set VICTORY_HEAP_COUNT=1 --set VICTORY_LOWSPEC_SNAPSHOT_MB=128"
set "V5B_B15_SET="
if "%V5B_B15%"=="1" set "V5B_B15_SET=%V5B_B15_CPU% %V5B_B15_VIS% %V5B_B15_RAM%"
if "%V5B_B15%"=="2" set "V5B_B15_SET=%V5B_B15_CPU%"
if "%V5B_B15%"=="3" set "V5B_B15_SET=%V5B_B15_RAM% --set VICTORY_HEAP_COMPACT_S=60"
if "%V5B_B15%"=="4" set "V5B_B15_SET=%V5B_B15_VIS%"
set "V5B_B15_AB="
if defined V5B_SUBMIT_PARALLEL set "V5B_B15_AB=%V5B_B15_AB% --set VICTORY_SUBMIT_PARALLEL=%V5B_SUBMIT_PARALLEL%"
if defined V5B_HEAP_COMPACT_S set "V5B_B15_AB=%V5B_B15_AB% --set VICTORY_HEAP_COMPACT_S=%V5B_HEAP_COMPACT_S%"
if defined V5B_SNAPSHOT_MB set "V5B_B15_AB=%V5B_B15_AB% --set VICTORY_LOWSPEC_SNAPSHOT_MB=%V5B_SNAPSHOT_MB%"
if defined V5B_WINDOW_KB set "V5B_B15_AB=%V5B_B15_AB% --set VICTORY_WINDOW_KB=%V5B_WINDOW_KB%"
if defined V5B_ASK_LINES set "V5B_B15_AB=%V5B_B15_AB% --set VICTORY_HEAP_ASK_LINES=%V5B_ASK_LINES%"
if defined V5B_TEXBACK_BATCH set "V5B_B15_AB=%V5B_B15_AB% --set VICTORY_TEXBACK_BATCH=%V5B_TEXBACK_BATCH%"
if defined V5B_FAST_NOOP set "V5B_B15_AB=%V5B_B15_AB% --set VICTORY_FLUSH_FAST_NOOP=%V5B_FAST_NOOP% --set VICTORY_FLUSH_FAST_NOOP_V2=%V5B_FAST_NOOP%"
if defined V5B_FILLS_FAST set "V5B_B15_AB=%V5B_B15_AB% --set VICTORY_COPIES_FILLS_FAST=%V5B_FILLS_FAST%"

rem B.16 (EXPERIMENTAL, empty unless V5B_B16 is set before a launcher: STABLE,
rem B.11-B.15 and DIAGNOSTIC's default mode do not change; none of these is in
rem the shader cache key). See docs/v5b/B16_GRAND_FORK_PR_SURVEY_AND_SOLUTIONS.md.
rem   V5B_B16=all  everything below (1 to 5 together).
rem   V5B_B16=1  P1 windows: WINDOW_GROW=1 + WINDOW_GROW_READONLY=1: windows
rem              grow only while shaders never wrote them; a written cell gets
rem              its whole window at once (no frame-late copy, B.11's wrong
rem              colours). Columns b_win_ro_full, b_win_grown_written.
rem   V5B_B16=2  P2 readback: LAND_BATCH=1: a copy's landed pieces in one job,
rem              their guards opened a run at a time (upstream #3626). Columns
rem              b_rb_land_* split readback_ms by stage.
rem   V5B_B16=3  P3 CPU: REFRESH_APART=1 (a copy's distant ranges refreshed
rem              apart, not their span; #4807) + RT_RECLAIM_FIX=1 (dead render
rem              targets reclaimed with #4736's fixes; before: nothing freed,
rem              slots remade every 5 s).
rem   V5B_B16=4  P4 RAM: BUFFER_COPY_IDLE_S=30: copies of title buffers idle
rem              30 s let go while the PC has under 4 GB free (#3500).
rem   V5B_B16=5  P5 streaming: QUEUE_FRESH_FIRST=1 (new slots, which show a
rem              stand-in, before rechecks), TARGETS_SETTLE=1 (the render
rem              targets' reserve given back once they settle), LEVELS_SMALL_
rem              TILES=8 (a texture's smallest levels get tiles without room:
rem              blurred, not black; turing 3d57b92b3).
rem   V5B_B16=none  nothing switched, the new columns.
rem A/B switches (empty: off), for any launcher that adds V5B_B16_AB (last on
rem the command line, so these win):
rem   V5B_CARD_STEPS=1        green objects: card steps stage 1 instead of the
rem                           play default 2 (midrange 932efad1e/f296a5fbc:
rem                           stage 2 drew vehicles pure green; stage 1 none).
rem   V5B_STEPS_LEARN=1       green objects, cheaper try: stage 2 learns the
rem                           pages the title writes late (base switch).
rem   V5B_TEXTURE_CAP_MB=2048 texture copies capped (#3397; more stand-ins).
rem   V5B_BUF_IDLE_S=60  V5B_BUF_IDLE_FREE_MB=0  other idle-copy rules.
rem   V5B_LAND_THREADS=6      landing threads (base: CPUs/4, 1 to 4).
rem   V5B_SMALL_TILES=16      more tiles for the smallest levels.
set "V5B_B16_P1=--set VICTORY_WINDOW_GROW=1 --set VICTORY_WINDOW_GROW_READONLY=1"
set "V5B_B16_P2=--set VICTORY_LAND_BATCH=1"
set "V5B_B16_P3=--set VICTORY_REFRESH_APART=1 --set VICTORY_RT_RECLAIM_FIX=1"
set "V5B_B16_P4=--set VICTORY_BUFFER_COPY_IDLE_S=30"
set "V5B_B16_P5=--set VICTORY_QUEUE_FRESH_FIRST=1 --set VICTORY_TARGETS_SETTLE=1 --set VICTORY_LEVELS_SMALL_TILES=8"
set "V5B_B16_SET="
if "%V5B_B16%"=="all" set "V5B_B16_SET=%V5B_B16_P1% %V5B_B16_P2% %V5B_B16_P3% %V5B_B16_P4% %V5B_B16_P5%"
if "%V5B_B16%"=="1" set "V5B_B16_SET=%V5B_B16_P1%"
if "%V5B_B16%"=="2" set "V5B_B16_SET=%V5B_B16_P2%"
if "%V5B_B16%"=="3" set "V5B_B16_SET=%V5B_B16_P3%"
if "%V5B_B16%"=="4" set "V5B_B16_SET=%V5B_B16_P4%"
if "%V5B_B16%"=="5" set "V5B_B16_SET=%V5B_B16_P5%"
set "V5B_B16_AB="
if defined V5B_CARD_STEPS set "V5B_B16_AB=%V5B_B16_AB% --set VICTORY_CARD_STEPS=%V5B_CARD_STEPS%"
if defined V5B_STEPS_LEARN set "V5B_B16_AB=%V5B_B16_AB% --set VICTORY_CARD_STEPS_LEARN=%V5B_STEPS_LEARN%"
if defined V5B_TEXTURE_CAP_MB set "V5B_B16_AB=%V5B_B16_AB% --set VICTORY_TEXTURE_CAP_MB=%V5B_TEXTURE_CAP_MB%"
if defined V5B_BUF_IDLE_S set "V5B_B16_AB=%V5B_B16_AB% --set VICTORY_BUFFER_COPY_IDLE_S=%V5B_BUF_IDLE_S%"
if defined V5B_BUF_IDLE_FREE_MB set "V5B_B16_AB=%V5B_B16_AB% --set VICTORY_BUFFER_COPY_IDLE_FREE_MB=%V5B_BUF_IDLE_FREE_MB%"
if defined V5B_LAND_THREADS set "V5B_B16_AB=%V5B_B16_AB% --set VICTORY_LAND_THREADS=%V5B_LAND_THREADS%"
if defined V5B_SMALL_TILES set "V5B_B16_AB=%V5B_B16_AB% --set VICTORY_LEVELS_SMALL_TILES=%V5B_SMALL_TILES%"
rem B.17 (EXPERIMENTAL, empty unless V5B_B17 is set before a launcher: STABLE,
rem B.11-B.16 and DIAGNOSTIC's default mode do not change; none of these is in
rem the shader cache key). See docs/v5b/B17_OPEN_PROBLEMS_PORTS.md.
rem   V5B_B17=all  everything below (1 to 3 together).
rem   V5B_B17=1  P1 textures: TEXTURE_ROWS=1 (a written page detiles and
rem              copies only its rows of blocks; #4808), TEXTURE_BLIND_ONCE=1
rem              (a still guarded texture hashed once a frame, not at every
rem              list; texpass), COPY_MIPS_FIX=1 (a copy between levels of one
rem              texture reads its level as COPY_SOURCE: wrong mips), HEAPS_
rem              BOTH=1 (no draw with one descriptor heap; #4806).
rem   V5B_B17=2  P2 memory: SWEEP_WEAK=1 (the buffer sweep no longer keeps
rem              copies alive; shared GPU memory), L0_SLOT_EVICT=1 (idle
rem              windows only slots keep let go under pressure), POOL_BEST_
rem              FIT=1 (texture pool pieces in the tightest hole: whole blocks
rem              free up).
rem   V5B_B17=3  P3 CPU: TAKE_BLOCKS=1 (written pages go up by the 4 KiB that
rem              changed), SLOTS_BESIDE=1 (lists' dynamic slots given back on
rem              a thread of their own), FLUSH_INLINE_KB=64 (small refresh
rem              flushes without waking helpers).
rem   V5B_B17=none  nothing switched, the new columns.
rem A/B switches (empty: off), for any launcher that adds V5B_B17_AB:
rem   V5B_WAIT_RESIDENT=textures  new card memory waited for only for
rem                               textures (base switch; +0.5 fps in aspect's
rem                               A/B on its tree, not measured here).
rem   V5B_D3D12_BACKGROUND=0      the driver's background shader work off
rem                               (base switch).
rem   V5B_FLUSH_INLINE_KB=256     another inline-flush threshold.
rem   V5B_TEXTURE_ROWS=0 / V5B_BLIND_ONCE=0 / V5B_SWEEP_WEAK=0 /
rem   V5B_L0_EVICT=0 / V5B_TAKE_BLOCKS=0   one P switch off again.
set "V5B_B17_P1=--set VICTORY_TEXTURE_ROWS=1 --set VICTORY_TEXTURE_BLIND_ONCE=1 --set VICTORY_COPY_MIPS_FIX=1 --set VICTORY_HEAPS_BOTH=1"
set "V5B_B17_P2=--set VICTORY_SWEEP_WEAK=1 --set VICTORY_L0_SLOT_EVICT=1 --set VICTORY_POOL_BEST_FIT=1"
set "V5B_B17_P3=--set VICTORY_TAKE_BLOCKS=1 --set VICTORY_SLOTS_BESIDE=1 --set VICTORY_FLUSH_INLINE_KB=64"
set "V5B_B17_SET="
if "%V5B_B17%"=="all" set "V5B_B17_SET=%V5B_B17_P1% %V5B_B17_P2% %V5B_B17_P3%"
if "%V5B_B17%"=="1" set "V5B_B17_SET=%V5B_B17_P1%"
if "%V5B_B17%"=="2" set "V5B_B17_SET=%V5B_B17_P2%"
if "%V5B_B17%"=="3" set "V5B_B17_SET=%V5B_B17_P3%"
set "V5B_B17_AB="
if defined V5B_WAIT_RESIDENT set "V5B_B17_AB=%V5B_B17_AB% --set VICTORY_WAIT_RESIDENT=%V5B_WAIT_RESIDENT%"
if defined V5B_D3D12_BACKGROUND set "V5B_B17_AB=%V5B_B17_AB% --set VICTORY_D3D12_BACKGROUND=%V5B_D3D12_BACKGROUND%"
if defined V5B_FLUSH_INLINE_KB set "V5B_B17_AB=%V5B_B17_AB% --set VICTORY_FLUSH_INLINE_KB=%V5B_FLUSH_INLINE_KB%"
if defined V5B_TEXTURE_ROWS set "V5B_B17_AB=%V5B_B17_AB% --set VICTORY_TEXTURE_ROWS=%V5B_TEXTURE_ROWS%"
if defined V5B_BLIND_ONCE set "V5B_B17_AB=%V5B_B17_AB% --set VICTORY_TEXTURE_BLIND_ONCE=%V5B_BLIND_ONCE%"
if defined V5B_SWEEP_WEAK set "V5B_B17_AB=%V5B_B17_AB% --set VICTORY_SWEEP_WEAK=%V5B_SWEEP_WEAK%"
if defined V5B_L0_EVICT set "V5B_B17_AB=%V5B_B17_AB% --set VICTORY_L0_SLOT_EVICT=%V5B_L0_EVICT%"
if defined V5B_TAKE_BLOCKS set "V5B_B17_AB=%V5B_B17_AB% --set VICTORY_TAKE_BLOCKS=%V5B_TAKE_BLOCKS%"
rem B.18 (EXPERIMENTAL, empty unless V5B_B18 is set before a launcher: STABLE,
rem B.11-B.17 and DIAGNOSTIC's default mode do not change; none of these is in
rem the shader cache key). See docs/v5b/B18_VISUAL_REGRESSION_FIX_AND_B17_AUDIT.md.
rem   V5B_B18=all  the clean set: the fixes, the drops and the B.17 switches
rem              that helped (below). PLAY_B_EXPERIMENTAL_B18.cmd runs it with
rem              V5B_B17=none, so B.17's other switches stay off.
rem     fixes:   SWEEP_PRESSURE=1 (the idle sweep under pressure: card above
rem              its budget less 384 MB, or the pool's blocks above 2,560 MB
rem              with under 400 MB free; no pause, copies idle 12 s go, small
rem              ones too after 60 s unused, 128 MB a look; out at budget less
rem              512 MB), SWEEP_PRESSURE_SPARSE=1 (copies in the emptiest pool
rem              blocks first: blocks empty and go back to the card),
rem              NEUTRAL_CLEAR_MASKS=1 (BC1, A8 and 16-bit alpha formats get
rem              the alpha-0 stand-in: no gray quads), TEXTURE_PASS_ASIDE_SPAN=1
rem              (only with TEXTURE_PASS_ASIDE=1: the sorting no longer spends
rem              the frame's 8 ms of the texture pass).
rem     drops:   TEXTURE_PASS_ASIDE=0 (B.17: the walk into the list starved,
rem              8,402 stops with 0 bytes, 635,643 slots left, a frame or two
rem              late), LEVELS_SMALL_TILES=0 (no tiled textures: 0 MB).
rem     kept from B.17: TAKE_BLOCKS=1, FLUSH_INLINE_KB=64, POOL_BEST_FIT=1,
rem              COPY_MIPS_FIX=1. Not kept: TEXTURE_ROWS (0 refreshes by
rem              rows), TEXTURE_BLIND_ONCE (a texture checked once a frame:
rem              a change in the same frame seen late), HEAPS_BOTH (0),
rem              SWEEP_WEAK (0), L0_SLOT_EVICT (0), SLOTS_BESIDE (0).
rem   V5B_B18=1  fixes and drops only (on whatever V5B_B17 says).
rem   V5B_B18=2  the sweep's pressure alone (SWEEP_PRESSURE + _SPARSE).
rem   V5B_B18=none  nothing switched, the new columns.
rem A/B switches (empty: off), for any launcher that adds V5B_B18_AB (last on
rem the command line, so these win):
rem   V5B_PASS_ASIDE=1        the texture pass sorted aside again, with B.18's
rem                           span fix (TEXTURE_PASS_ASIDE + _ASIDE_SPAN).
rem   V5B_CLEAR_MASKS=2       also R8/BC4 masks get a stand-in of 0 (particles
rem                           whose opacity is such a mask: no square; an
rem                           occlusion or roughness mask is black meanwhile).
rem   V5B_CLEAR_MASKS=0       B.14's alpha formats only.
rem   V5B_PRESSURE=0  V5B_PRESSURE_SPARSE=0   the sweep's pressure off again.
rem   V5B_PRESSURE_GUARD_MB=512   V5B_PRESSURE_POOL_MB=2816
rem   V5B_PRESSURE_IDLE_S=20      V5B_PRESSURE_STEP_MB=64
rem   V5B_SMALL_TTL_S=120         other lines for the pressure.
set "V5B_B18_FIX=--set VICTORY_SWEEP_PRESSURE=1 --set VICTORY_SWEEP_PRESSURE_SPARSE=1 --set VICTORY_NEUTRAL_CLEAR_MASKS=1 --set VICTORY_TEXTURE_PASS_ASIDE_SPAN=1"
set "V5B_B18_DROP=--set VICTORY_TEXTURE_PASS_ASIDE=0 --set VICTORY_LEVELS_SMALL_TILES=0"
set "V5B_B18_KEEP17=--set VICTORY_TAKE_BLOCKS=1 --set VICTORY_FLUSH_INLINE_KB=64 --set VICTORY_POOL_BEST_FIT=1 --set VICTORY_COPY_MIPS_FIX=1"
set "V5B_B18_SET="
if "%V5B_B18%"=="all" set "V5B_B18_SET=%V5B_B18_KEEP17% %V5B_B18_DROP% %V5B_B18_FIX%"
if "%V5B_B18%"=="1" set "V5B_B18_SET=%V5B_B18_DROP% %V5B_B18_FIX%"
if "%V5B_B18%"=="2" set "V5B_B18_SET=--set VICTORY_SWEEP_PRESSURE=1 --set VICTORY_SWEEP_PRESSURE_SPARSE=1"
set "V5B_B18_AB="
if defined V5B_PASS_ASIDE set "V5B_B18_AB=%V5B_B18_AB% --set VICTORY_TEXTURE_PASS_ASIDE=%V5B_PASS_ASIDE% --set VICTORY_TEXTURE_PASS_ASIDE_SPAN=%V5B_PASS_ASIDE%"
if defined V5B_CLEAR_MASKS set "V5B_B18_AB=%V5B_B18_AB% --set VICTORY_NEUTRAL_CLEAR_MASKS=%V5B_CLEAR_MASKS%"
if defined V5B_PRESSURE set "V5B_B18_AB=%V5B_B18_AB% --set VICTORY_SWEEP_PRESSURE=%V5B_PRESSURE%"
if defined V5B_PRESSURE_SPARSE set "V5B_B18_AB=%V5B_B18_AB% --set VICTORY_SWEEP_PRESSURE_SPARSE=%V5B_PRESSURE_SPARSE%"
if defined V5B_PRESSURE_GUARD_MB set "V5B_B18_AB=%V5B_B18_AB% --set VICTORY_SWEEP_PRESSURE_GUARD_MB=%V5B_PRESSURE_GUARD_MB%"
if defined V5B_PRESSURE_POOL_MB set "V5B_B18_AB=%V5B_B18_AB% --set VICTORY_SWEEP_PRESSURE_POOL_MB=%V5B_PRESSURE_POOL_MB%"
if defined V5B_PRESSURE_IDLE_S set "V5B_B18_AB=%V5B_B18_AB% --set VICTORY_SWEEP_PRESSURE_IDLE_S=%V5B_PRESSURE_IDLE_S%"
if defined V5B_PRESSURE_STEP_MB set "V5B_B18_AB=%V5B_B18_AB% --set VICTORY_SWEEP_PRESSURE_STEP_MB=%V5B_PRESSURE_STEP_MB%"
if defined V5B_SMALL_TTL_S set "V5B_B18_AB=%V5B_B18_AB% --set VICTORY_SWEEP_SMALL_TTL_S=%V5B_SMALL_TTL_S%"
rem B.19 (EXPERIMENTAL, empty unless V5B_B19 is set before a launcher: STABLE,
rem B.11-B.18 and DIAGNOSTIC's default mode do not change; none of these is in
rem the shader cache key). See docs/v5b/B19_CLEAN_VISUALS_AND_POOL_CONTROL.md.
rem   V5B_B19=all  the clean set. PLAY_B_EXPERIMENTAL_B19.cmd runs it with
rem              V5B_B18=none and V5B_B17=none (all B.17/B.18 switches that
rem              stay are named here):
rem     off:     WINDOW_GROW=0 + WINDOW_GROW_READONLY=0 (B.18 run: 9,992
rem              windows grown, 131,741 heaps remade, read-only fix never
rem              fired: acid road colours), NEUTRAL_CLEAR=0 and
rem              NEUTRAL_CLEAR_MASKS=0 (4.3 M + 1.4 M alpha-0 stand-ins on
rem              BC1: black flicker), POOL_BEST_FIT=0, TEXTURE_PASS_ASIDE=0,
rem              LEVELS_SMALL_TILES=0.
rem     kept:    TAKE_BLOCKS=1, FLUSH_INLINE_KB=64, COPY_MIPS_FIX=1,
rem              SWEEP_PRESSURE=1 + SWEEP_PRESSURE_SPARSE=1.
rem     new:     SWEEP_DRAIN=1 (under pressure a small copy goes only from a
rem              pool block under half full; in fuller ones it stays: no TTL
rem              churn), POOL_MAX_BLOCKS_MB=2688 (under pressure no new 64 MB
rem              block past 2,688 MB: the texture is made on its own instead;
rem              one empty block kept at most), SWEEP_PRESSURE_IDLE_S=20 +
rem              SWEEP_PRESSURE_FLOOR_S=20 (under pressure nothing goes idle
rem              under 20 s), SWEEP_HELD_GRACE_S=20, WINDOWS_BAR_MB=512 (soft
rem              ReBAR windows limit), NEUTRAL_PLACED_DIM=1 (a placed view with
rem              no dimension gets its resource's: fewer null textures).
rem   V5B_B19=1  off + new only (on whatever V5B_B17/V5B_B18 say).
rem   V5B_B19=2  the pool control alone (DRAIN, MAX_BLOCKS, floors).
rem   V5B_B19=none  nothing switched, the new columns.
rem A/B switches (empty: off), for any launcher that adds V5B_B19_AB (last on
rem the command line, so these win):
rem   V5B_WINDOW_GROW=1     windows grow again, with READONLY and B.19's
rem                         MARK_WRITES (declared writes mark their cells).
rem   V5B_TEXSPK_PASS_MS=12 the frame's texture pass loop gets 12 ms (8).
rem   V5B_POOL_MAX_MB=2560  another pool cap (0: none).
rem   V5B_CLEAR=1           NEUTRAL_CLEAR back (alpha-0 stand-ins).
rem   V5B_DRAIN=0           small copies by their time to live again.
rem   V5B_PLACED_DIM=0      placed views without dimension stay null.
rem   V5B_PRESSURE_FLOOR_S=15  another floor under pressure.
rem   V5B_HELD_GRACE_S=10   B.11's grace again.
rem   V5B_WINDOWS_BAR_MB=640  another soft ReBAR windows limit (wins over 512).
set "V5B_B19_OFF=--set VICTORY_WINDOW_GROW=0 --set VICTORY_WINDOW_GROW_READONLY=0 --set VICTORY_NEUTRAL_CLEAR=0 --set VICTORY_NEUTRAL_CLEAR_MASKS=0 --set VICTORY_POOL_BEST_FIT=0 --set VICTORY_TEXTURE_PASS_ASIDE=0 --set VICTORY_LEVELS_SMALL_TILES=0"
set "V5B_B19_KEEP=--set VICTORY_TAKE_BLOCKS=1 --set VICTORY_FLUSH_INLINE_KB=64 --set VICTORY_COPY_MIPS_FIX=1 --set VICTORY_SWEEP_PRESSURE=1 --set VICTORY_SWEEP_PRESSURE_SPARSE=1"
set "V5B_B19_POOL=--set VICTORY_SWEEP_PRESSURE=1 --set VICTORY_SWEEP_PRESSURE_SPARSE=1 --set VICTORY_SWEEP_DRAIN=1 --set VICTORY_POOL_MAX_BLOCKS_MB=2688 --set VICTORY_SWEEP_PRESSURE_IDLE_S=20 --set VICTORY_SWEEP_PRESSURE_FLOOR_S=20 --set VICTORY_SWEEP_HELD_GRACE_S=20"
set "V5B_B19_NEW=%V5B_B19_POOL% --set VICTORY_WINDOWS_BAR_MB=512 --set VICTORY_NEUTRAL_PLACED_DIM=1"
set "V5B_B19_SET="
if "%V5B_B19%"=="all" set "V5B_B19_SET=%V5B_B19_KEEP% %V5B_B19_OFF% %V5B_B19_NEW%"
if "%V5B_B19%"=="1" set "V5B_B19_SET=%V5B_B19_OFF% %V5B_B19_NEW%"
if "%V5B_B19%"=="2" set "V5B_B19_SET=%V5B_B19_POOL%"
set "V5B_B19_AB="
if defined V5B_WINDOW_GROW set "V5B_B19_AB=%V5B_B19_AB% --set VICTORY_WINDOW_GROW=%V5B_WINDOW_GROW% --set VICTORY_WINDOW_GROW_READONLY=%V5B_WINDOW_GROW% --set VICTORY_WINDOW_GROW_MARK_WRITES=%V5B_WINDOW_GROW%"
if defined V5B_TEXSPK_PASS_MS set "V5B_B19_AB=%V5B_B19_AB% --set VICTORY_TEXSPK_PASS_MS=%V5B_TEXSPK_PASS_MS%"
if defined V5B_POOL_MAX_MB set "V5B_B19_AB=%V5B_B19_AB% --set VICTORY_POOL_MAX_BLOCKS_MB=%V5B_POOL_MAX_MB%"
if defined V5B_CLEAR set "V5B_B19_AB=%V5B_B19_AB% --set VICTORY_NEUTRAL_CLEAR=%V5B_CLEAR%"
if defined V5B_DRAIN set "V5B_B19_AB=%V5B_B19_AB% --set VICTORY_SWEEP_DRAIN=%V5B_DRAIN%"
if defined V5B_PLACED_DIM set "V5B_B19_AB=%V5B_B19_AB% --set VICTORY_NEUTRAL_PLACED_DIM=%V5B_PLACED_DIM%"
if defined V5B_PRESSURE_FLOOR_S set "V5B_B19_AB=%V5B_B19_AB% --set VICTORY_SWEEP_PRESSURE_FLOOR_S=%V5B_PRESSURE_FLOOR_S%"
if defined V5B_HELD_GRACE_S set "V5B_B19_AB=%V5B_B19_AB% --set VICTORY_SWEEP_HELD_GRACE_S=%V5B_HELD_GRACE_S%"
if defined V5B_WINDOWS_BAR_MB set "V5B_B19_AB=%V5B_B19_AB% --set VICTORY_WINDOWS_BAR_MB=%V5B_WINDOWS_BAR_MB%"
rem B.20 (EXPERIMENTAL, empty unless V5B_B20 is set before a launcher: STABLE,
rem B.11-B.19 and DIAGNOSTIC's default mode do not change; none of these is in
rem the shader cache key). See docs/v5b/B20_SMALL_WHEN_FULL_AND_V5_DIFF.md.
rem   V5B_B20=all  the clean set. PLAY_B_EXPERIMENTAL_B20.cmd runs it with
rem              V5B_B19..B16=none, V5B_B14=3 (no ASIDE, no NEUTRAL_CLEAR):
rem     off:     SMALL_WHEN_FULL=0 (a texture's copy from its small levels
rem              shifts its view's levels: a shader's Load or GetDimensions
rem              reads another level; b_small_made 237/s in MASTER),
rem              INPLACE_VIEW=0 + INPLACE=0 (b_direct_mb 0-12 MB, ~40 MB/s
rem              of attempts refused), WINDOW_GROW=0 + _READONLY=0,
rem              NEUTRAL_CLEAR=0 + _MASKS=0, TEXTURE_PASS_ASIDE=0,
rem              LEVELS_SMALL_TILES=0, POOL_BEST_FIT=0.
rem     speed:   RYZEN_PREP=1, LAND_BATCH=1, RT_RECLAIM_FIX=1,
rem              FLUSH_INLINE_KB=64, COPY_MIPS_FIX=1 (B.12=5, B.13=1 and
rem              B.15=1 underneath; CARD_STEPS=2 is the play default).
rem     memory:  SWEEP_PRESSURE=1 + SWEEP_PRESSURE_SPARSE=1,
rem              POOL_MAX_BLOCKS_MB=2688 (B.19: VRAM 6,808 of 7,001, no
rem              Streamline warning), POOL_ROOM_USABLE=1 (free ranges under
rem              2 MB are not room), SWEEP_STARVED_MB=128 (a pool at its cap
rem              with under 128 MB free lets idle small copies go at the
rem              card's 8 s floor). No DRAIN, no 20 s floors (B.19's deadlock).
rem   V5B_B20=1  off + memory only (on whatever the other V5B_B* say).
rem   V5B_B20=none  nothing switched, the new columns.
rem A/B switches (empty: off), for any launcher that adds V5B_B20_AB (last on
rem the command line, so these win):
rem   V5B_SMALL_WHEN_FULL=1   small copies again (for the acid/squares A/B).
rem   V5B_INPLACE_VIEW=2      INPLACE_VIEW=2 + INPLACE=3 again.
rem   V5B_CARD_STEPS=1        (B.16's switch) green objects A/B.
rem   V5B_POOL_MAX_MB=2816    another pool cap (0: none).
rem   V5B_ROOM_USABLE=0       free ranges count whole again.
rem   V5B_STARVED_MB=0        no starvation release.
rem   V5B_DRAIN=1             B.19's drain, with B.20's fallback.
rem   V5B_PRESSURE_FLOOR_S=12 a floor under pressure.
set "V5B_B20_OFF=--set VICTORY_SMALL_WHEN_FULL=0 --set VICTORY_INPLACE_VIEW=0 --set VICTORY_INPLACE=0 --set VICTORY_WINDOW_GROW=0 --set VICTORY_WINDOW_GROW_READONLY=0 --set VICTORY_NEUTRAL_CLEAR=0 --set VICTORY_NEUTRAL_CLEAR_MASKS=0 --set VICTORY_TEXTURE_PASS_ASIDE=0 --set VICTORY_LEVELS_SMALL_TILES=0 --set VICTORY_POOL_BEST_FIT=0"
set "V5B_B20_SPEED=--set VICTORY_RYZEN_PREP=1 --set VICTORY_LAND_BATCH=1 --set VICTORY_RT_RECLAIM_FIX=1 --set VICTORY_FLUSH_INLINE_KB=64 --set VICTORY_COPY_MIPS_FIX=1"
set "V5B_B20_MEM=--set VICTORY_SWEEP_PRESSURE=1 --set VICTORY_SWEEP_PRESSURE_SPARSE=1 --set VICTORY_POOL_MAX_BLOCKS_MB=2688 --set VICTORY_POOL_ROOM_USABLE=1 --set VICTORY_SWEEP_STARVED_MB=128"
set "V5B_B20_SET="
if "%V5B_B20%"=="all" set "V5B_B20_SET=%V5B_B20_SPEED% %V5B_B20_OFF% %V5B_B20_MEM%"
if "%V5B_B20%"=="1" set "V5B_B20_SET=%V5B_B20_OFF% %V5B_B20_MEM%"
set "V5B_B20_AB="
if defined V5B_SMALL_WHEN_FULL set "V5B_B20_AB=%V5B_B20_AB% --set VICTORY_SMALL_WHEN_FULL=%V5B_SMALL_WHEN_FULL%"
if "%V5B_INPLACE_VIEW%"=="2" set "V5B_B20_AB=%V5B_B20_AB% --set VICTORY_INPLACE_VIEW=2 --set VICTORY_INPLACE=3"
if defined V5B_POOL_MAX_MB set "V5B_B20_AB=%V5B_B20_AB% --set VICTORY_POOL_MAX_BLOCKS_MB=%V5B_POOL_MAX_MB%"
if defined V5B_ROOM_USABLE set "V5B_B20_AB=%V5B_B20_AB% --set VICTORY_POOL_ROOM_USABLE=%V5B_ROOM_USABLE%"
if defined V5B_STARVED_MB set "V5B_B20_AB=%V5B_B20_AB% --set VICTORY_SWEEP_STARVED_MB=%V5B_STARVED_MB%"
if defined V5B_DRAIN set "V5B_B20_AB=%V5B_B20_AB% --set VICTORY_SWEEP_DRAIN=%V5B_DRAIN%"
if defined V5B_PRESSURE_FLOOR_S set "V5B_B20_AB=%V5B_B20_AB% --set VICTORY_SWEEP_PRESSURE_FLOOR_S=%V5B_PRESSURE_FLOOR_S%"
rem B.21 (EXPERIMENTAL, empty unless V5B_B21 is set before a launcher: STABLE,
rem B.11-B.20 and DIAGNOSTIC's default mode do not change; none of these is in
rem the shader cache key). See docs/v5b/B21_ROOM_IN_BLOCKS.md.
rem   V5B_B21=all  PLAY_B_EXPERIMENTAL_B21.cmd's set, on B.20's (V5B_B20=all):
rem              ROOM_IN_BLOCKS=1 (the texture queue takes the free part of the
rem              texture blocks already made while the card is 256 MB under its
rem              budget, whatever the line says; no new block meanwhile),
rem              WINDOWS_BAR_MB=256 + ROOM_HEADROOM_MB=768 (the B.20 run
rem              220717 "bar256_hr768": 6,640 of 6,945 MB, 556 MB free in the
rem              blocks that the line kept from the textures).
rem   V5B_B21=1    ROOM_IN_BLOCKS=1 alone (on whatever the other V5B_B* say).
rem   V5B_B21=none nothing switched, the new columns.
rem A/B switches (empty: off), for any launcher that adds V5B_B21_AB (last on
rem the command line, so these win):
rem   V5B_ROOM_IN_BLOCKS=0    B.20's room (the line alone).
rem   V5B_ROOM_IN_BLOCKS=2    and the sweep's card rule weighs the blocks too.
rem   V5B_WINDOWS_BAR_MB=512  more CPU-mapped windows (speed; 0: the base's).
rem   V5B_HEADROOM=1024       another texture line (budget less this).
rem   V5B_KEEP_SHOWN=0        a slot rewritten with a larger texture shows the
rem                           gray stand-in, not the smaller one magnified,
rem                           until the upload (pixel squares A/B).
set "V5B_B21_ALL=--set VICTORY_ROOM_IN_BLOCKS=1 --set VICTORY_WINDOWS_BAR_MB=256 --set VICTORY_ROOM_HEADROOM_MB=768"
set "V5B_B21_SET="
if "%V5B_B21%"=="all" set "V5B_B21_SET=%V5B_B21_ALL%"
if "%V5B_B21%"=="1" set "V5B_B21_SET=--set VICTORY_ROOM_IN_BLOCKS=1"
set "V5B_B21_AB="
if defined V5B_ROOM_IN_BLOCKS set "V5B_B21_AB=%V5B_B21_AB% --set VICTORY_ROOM_IN_BLOCKS=%V5B_ROOM_IN_BLOCKS%"
if defined V5B_WINDOWS_BAR_MB set "V5B_B21_AB=%V5B_B21_AB% --set VICTORY_WINDOWS_BAR_MB=%V5B_WINDOWS_BAR_MB%"
if defined V5B_HEADROOM set "V5B_B21_AB=%V5B_B21_AB% --set VICTORY_ROOM_HEADROOM_MB=%V5B_HEADROOM%"
if defined V5B_KEEP_SHOWN set "V5B_B21_AB=%V5B_B21_AB% --set VICTORY_KEEP_SHOWN=%V5B_KEEP_SHOWN%"
rem (The environment half of ALLOCATOR and V5B_MI_PURGE is set by
rem PLAY_B_EXPERIMENTAL_B12.cmd itself, so no other launcher can pick it up.)

rem Timestamp and log folder for the CSVs.
if not exist "%~dp0logs" mkdir "%~dp0logs"
for /f %%I in ('powershell -NoProfile -Command "Get-Date -Format yyyyMMdd-HHmmss"') do set "TS=%%I"
echo V5B: cache=%VICTORY_CACHE_DIR%
echo V5B: home=%VICTORY_HOME%  data=%VICTORY_DATA_DIR%
exit /b 0
