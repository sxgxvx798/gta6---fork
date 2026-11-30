# FORK_RESEARCH_V5 — исследование форков VIctory (30.11.2026)

Метод: все репозитории ниже склонированы через `git` (blobless) в облачной среде 30.11.2026 ~20:30 UTC,
сравнены по истории коммитов и диффам, а не по README. GitHub API (PR/Issues/Releases) из облака недоступен,
поэтому номера PR трактуются по merge-коммитам в истории; описания релизов, Issues
(`4lwayz/portwatch-vi`, `fxceless/victory-fork#923`, PR `#1031`) **не прочитаны** — это помечено ниже.

**Ни одна цифра производительности в этом файле не измерена на нашем ноутбуке.** Все FPS — заявления авторов
на их железе (указано, на каком). Ни одна из них не является прогнозом для RTX 5060 Laptop + 16 ГБ.

## 0. Главный вывод

1. **Наша база отстала на ~2 250 коммитов.** Наша V4/V5 стоит на `trustno1 63b902fe` (v2026.11.28.01, через
   `Leandroazc/Azc-Low-End 49069dfc`). `trustno1/main` сейчас `e1251c31` (v2026.11.30.03): +105 коммитов 27.11,
   +1 489 — 28.11, +567 — 29.11, +87 — 30.11. Большинство свежих CPU-оптимизаций (PR #2604, #2814, #2854,
   #2607, битсет дескрипторов, sharded write-watch) написаны против кода, которого в нашей базе **нет**
   (`RemapQueue`, `Askings::hold_or_all`, атомарный `ranged` в `shadow.rs`). Поэтому их нельзя «перенести
   патчем» — только переписать.
2. **Стратегия B (свежая база) технически оправдана**, но меняет транслятор шейдеров → другой
   `VICTORY_TRANSLATOR`-хеш → новый кеш (~46 мин компиляции). Это решение пользователя (см. FINAL_REPORT_V5 §16).
3. **Форк, ближе всего к нашей базе — LinkoArts 0.10/0.11** (та же `63b902f`), но его главные выигрыши —
   настройки запуска и переименование exe, а не код.
4. **victory-modest-pc (RTX 5060 Laptop, 16 ГБ) 20–23 FPS — это интерьер (камера в тюрьме)**; в открытом мире
   автор сам пишет «4–10 fps». Сравнивать с нашими 10.9 rendered FPS в открытом мире нельзя.

## 1. Приоритетные репозитории

### 1.1 Hall7556/victory-modest-pc — GPL-3.0
- Ветки: `main`=`luz` `c926c7c1` (28.11), `codex/hall-menu-f1`, `codex/wave64-shader-test`, `organizacao`.
- База: `trustno1 8fc2254` (v2026.11.27.9+), отстаёт от текущего trustno1 на 2 249 коммитов.
- Железо автора: **RTX 5060 Laptop 8 ГБ, 16 ГБ RAM, Intel i5-14450HX** (не Ryzen).
- Заявлено (docs/pc-modesto.md, их железо): медиана 19.8–22 fps; **20–23 fps в интерьерах**, 15–16 в тяжёлых
  сценах, **«мундо аберто 4–10 fps, с падениями из-за нехватки памяти карты»**; DLSS Quality вместо FSR игры
  −10…−22 % времени кадра, +1.4 ГБ VRAM; FG 2X +1.5–2 ГБ VRAM; ~15 тыс. текстур за сессию не помещаются в 8 ГБ.
- Их настройки под 16 ГБ: `VICTORY_LEVELS_ON_DEMAND=0` (с 1 — чёрные текстуры на их базе),
  `VICTORY_WINDOWS_BAR_MB=3072`, `VICTORY_TEXTURE_ROOM_PERCENT=70`, `VICTORY_PIPELINE_WORKERS=3`,
  `VICTORY_NO_WATCHDOG=1` (их коммит `da9e58f`), `lodScale 0.8` и отключение каскадов тени солнца через панель
  игры (−35 % draws).
- Их собственные коммиты: NAN_SCRUB, DEFER_UNMAKE, ARGS_WRITERS, RGB9E5_AS=r11, SAMPLER_ORDER (ломает
  драйверный кеш pipeline), NO_RT_SCENE, NO_WATCHDOG, F1-меню. CPU submit отдельно не оптимизировали.
- Вывод: полезны как **настройки** (`PIPELINE_WORKERS=3` — у нас 8C/16T, не применимо напрямую;
  `lodScale`/тени — снижение качества, не для основного профиля). Код не переносим: другая база.

### 1.2 linkoovosh/LinkoArts-build — GPL-3.0-or-later
- Ветки: `main` `45eed92e` (30.11, сборка 0.12 на trustno1 `41adb551`), `next`, `launcher`, `launcher-next`.
- Сборки 0.4–0.11 — на **trustno1 `63b902f`, той же базе, что у нас** (коммит `d51e0e6f`).
- Железо автора: RTX 4060 8 ГБ + Ryzen 5 7500F + 32 ГБ. Сборка 0.12 «только коротко запущена, не замерялась»
  (их CHANGES.txt).
- Заявлено (README, их железо): CPU-поток подачи 45 → 29.5 мс/кадр; present 0.4 мс; «драйвер NVIDIA имеет
  готовый профиль чужой игры для `victory.exe`, под ним каждый кадр ждал 8–10 мс» → exe назван
  `LinkoArts-VI.exe`.
- Источник CPU-выигрыша, по их тексту: «константы отрисовки больше не идут через карту, записи игры в память
  обрабатываются без тысячи смен защиты страниц за кадр, текстуры перепроверяются в 3 раза реже» — это
  **настройки** `VICTORY_COPY_BESIDE=1`, `VICTORY_STORE_BESIDE=1`, `VICTORY_TEXTURE_HASH_EVERY=24`,
  `VICTORY_CARD_AWAKE=0`, `VICTORY_FILL_TITLE=1`, `VICTORY_PLACED_READS=1` (их `scripts/play.ps1`).
  У нас уже есть `COPY_BESIDE`, `STORE_BESIDE`, `FILL_TITLE`, `PLACED_READS`, `CARD_AWAKE=0`;
  `TEXTURE_HASH_EVERY` — нет (у нас жёстко 8).
- Имя exe: исходник есть (это тот же exe, переименованный). Проверено у нас: `play` перезапускается через
  `current_exe()` (rename-safe), кеш шейдеров задаётся `VICTORY_CACHE_DIR`, F1-настройки в
  `%LOCALAPPDATA%\victory` — от имени exe не зависят. Драйвер NVIDIA хранит скомпилированные pipeline по пути
  программы → первый запуск под новым именем «холодный». **На драйвере 621.40 / RTX 5060 Laptop не проверено.**
  → `AB_EXE_NAME.cmd`.

### 1.3 tiadiff/VIctory-NVIDIA-LowStutter — GPL-3.0
- `main` `96a9f946` (30.11), база trustno1 `41adb551` (v2026.11.29.05). 14 веток, из них 10 `upstream-contrib/*`.
- Железо автора: RTX 4070 12 ГБ / 32 ГБ. Заявлено: 17.5 rendered FPS медиана по 35 тяжёлым сценам (Series S,
  DLSS Perf), пики 23.6–26.
- Коммиты (`upstream-contrib/lowstutter-all`): `935ae6bc` битсет `HostHeap::dynamic` (DynamicBits),
  `ff256634` HeapRanges в 16 бакетов + trim heap_buffer_pass, `fb775322` без Arc-клонов в flush spans,
  `64ee1b3f` без повторных 500 мс ожиданий медленных не-экранных PSO, `47fdf2b9` резерв 12 % VRAM при FG,
  `19427831` FG в сценах с Bink, `cdc6812b` пулы потоков 24+ vs <24 логических CPU и EXTREME-лимиты VRAM.
- Переносимость: у нас нет `DynamicBits`-предшественника в том виде (наш `HostHeap` другой), heap_buffer_pass
  другой. `PIPELINE_WAIT_ONCE` у нас уже есть (выключен) → включён в `PLAY_LOW_STUTTER`/`PLAY_EXPERIMENTAL`.
  Резерв 12 % VRAM под FG: у нас V4 уже дала `sl_vram_warns=0`, лишний резерв 830 МБ ухудшит стриминг →
  отклонено. EXTREME-профили не переносились (по брифу).

### 1.4 trustno1-coder/VIctory-NVIDIA — GPL-3.0
- `main` `e1251c31` = тег v2026.11.30.03. Теги: v2026.11.28.01 `63b902fe` (**наша база**), .28.02/.03,
  .29.01–.05 (`41adb551`), .30.01 `c71899d9`, .30.02 `84bd61e2`, .30.03 `e1251c31`.
- PR из брифа (по merge-коммитам):

| PR | Коммит | Что делает | У нас |
|---|---|---|---|
| #2509 | `c267dc88` | параллельные мелкие host-копии | **есть** (V5.2) |
| #2116 | `6511915c` (`36c23d49`) | SSE2 small copy | **есть** (V1) |
| #2834 | `5b42f998` (`897b0f92`) | отказанный ядром диапазон не спрашивать 64 кадра | **есть** (V1) |
| #2971 | `0f1328be` (`9780f5c4`) | слияние записанных частей страниц в copy runs | **есть** (V1) |
| #2530 | `1ae4ca89` | shadow refresh: меньше локов/атомиков | **адаптирован** (V5.6) |
| #2604 | `d3035ad9` | single-pass ask_once, KEPT fast path | **частично** (V5.7: только KEPT) |
| #2814 | `f366c825` | spin-backoff в ожидании открытия блока | не применим (кода нет в нашей базе) |
| #2854 | `2a5b86ad` | ограничить split-ретраи write-watch | не применим (наш `ask_rest` другой) |
| #2607 | `d052b34d` (+`223f22f0`) | RemapQueue компакция | не применим (`RemapQueue` нет) |
| #2795 | `ad92b353` | write-query summary | не исследован подробно |

- `c9c5354` (зелёные/чёрные текстуры на 8 ГБ), `71add4c` (LUT clash), `cfa18bf` (UNORDERED_NOW_KB) —
  `71add4c` и `cfa18bf` **уже есть** (V3); `c9c5354` — по содержимому присутствует (`neutral_for` в `descriptor/host.rs` есть; построчно не сверялось).
- Свежие (30.11): `1a4c66ca` `VICTORY_SEND_BAR` выкл. по умолчанию («авто-вкл стоил 7–8 % на ПК с 16 ГБ», issue
  3965) — у нас SEND_BAR не включаем; `ffe92c57` port constants выкл. («чтение по шине: 3 fps») — подтверждает,
  что `VICTORY_PORT_CONSTANTS` (betterVIctory) опасен; `661241550` draws ждут pipeline (`PIPELINE_WAIT_ALL`);
  `ec3ac62b` 512 МБ ниже 4 ГиБ для 32-битных резервов; `5baad7e3` кеш другого транслятора удаляется на старте
  (**важно для Стратегии B: использовать отдельный `VICTORY_CACHE_DIR`**).

### 1.5 OGShotz/VIctory-Turing — GPL-3.0
- `main` `12f64d9d` (30.11), база trustno1 `055615fb` (новая). RTX 2070 8 ГБ, 3700X, 24 ГБ.
- Заявлено: submitThreadMs 67.3 → 44.3 мс (−34 %), cardMs −15 %. Коммиты 30.11: AddressHash для HostList,
  RwLock SHADERS, O(P+logW) stale_pages, кеш GetDesc, next-fit дескрипторов, `PIPELINE_WAIT_ONCE_MS`,
  card sweep под давлением RAM на «малых хостах» (`VICTORY_SHARED_GUARD`, `CARD_SWEEP_WINS`, #1520).
- Переносимость: всё на новой базе. Кандидаты для Стратегии B.

### 1.6 KevinPratap/ApexVI — GPL-3.0
- `main` `136703a3` (30.11), база trustno1 `a26859fc` (старее нашей). RTX 4050 Laptop 6 ГБ.
- Заявлено: 6.35–7.5 fps в мире (с 4.8). Коммиты: `3e93bf17` fenced copy-queue uploads
  (`VICTORY_UPLOAD_QUEUE=1`, opt-in), `a06adeab` VICTORY_SECTION_MB, guards absent cache, `c9db4948` ranges
  1 048 576 вместо 32 768 (stale/null текстуры).
- Асинхронного освобождения D3D12-ресурсов как отдельной подсистемы не найдено; deferred destruction
  у нас уже есть (`host::retire`, `REPLACED`). Переносимость низкая (старая база, 6 ГБ-специфика).

### 1.7 crbns/victory-tapin — GPL-3.0
- `main` `fe0e108d` (29.11). После `5244fd49`: `1dbb8f85` r24 (31 файл, **меняет `victory-shader`** →
  хеш транслятора), `3dba942c` r25–r35 (компакция пула, SAFE_SHOW, RESCUE, FILL_TITLE_FAST,
  CARD_STEPS_FAST, AMBIENT_FAST), `c649d3e` лаунчер r35.
- RTX 3070 8 ГБ, 3900X, 32 ГБ, ReBAR on: медиана 19.9 fps (54 с!), CPU prep 38.3 мс; езда по городу 13–17 fps.
- `7343b3e6` (r18, WC BAR flicker fix) — **найден в истории tapin** (в нашем репо его не было) →
  **перенесён ядром** (V5.8).
- `3dba942c` — V5.3/V5.4 перенесли выбор блоков, но не учёт `live` → **дочинено** (V5.5).
- VIEW_REMAP не переносили (по брифу).

### 1.8 sh4rron/VIctory-Midrange — GPL-3.0
- `main` `19c97890` (01.12 UTC), `cbb78916` (29.11): 64-шардовый журнал write-watch, атомарные флаги в shadow,
  коалесценция барьеров. Автор: «16 ГБ: ожидание полётов 20–53 → ~4 мс, card busy 82–96 → 64 мс; объединённое
  дерево ещё не измерено».
- Пробный cherry-pick на наше дерево: 11 конфликтных блоков в `watch.rs`/`shadow.rs`/`host.rs`. Write-watch —
  самая опасная для мерцания подсистема → **не перенесено вслепую**, нужен отдельный эксперимент.

## 2. Приоритет 2 и 3 (кратко: база, железо автора, заявления)

| Репо | HEAD (дата) | База относительно trustno1 | Железо автора | Заявлено | Вывод |
|---|---|---|---|---|---|
| snowboardjesus/4060-VI-Lowstutter | `304a1263` 30.11 | `63b902fe` (наша) +23 | RTX 4060, i5-13400F, 32 ГБ | 18.6–20 лодка | профили/настройки; кандидат на сравнение |
| ReZOnGithub/VIctory-lap | `a6d0a809` 30.11 | `0a435665` +293 | RTX 5070, 32 ГБ | 30.5 fps лодка (3 500 draws) | мощнее; CPU-анализ полезен как ориентир |
| giangero1/VIctory-RTX3070-8GB | `0c676d66` 28.11 | `9ce3cf9e` +2 | RTX 3070 | 21.6–26.5 (FG off) | почти чистый trustno1 + настройки |
| karma-stbl/KARMA | `013e9d86` 30.11 | несвязанная история (merge e1251c31) | 4070 Super | 17 → 24 медиана (slot wait без submission lock, `VICTORY_KARMA_SLOT_WAIT`) | **интересно** для Стратегии B |
| lucaseddd/Victory-Plus | `bb29d95d` 30.11 | несвязанная | RTX 3060 Laptop 6 ГБ, HDD | ~11 fps мир (v0.2.1), dev ~5 | ориентир для 6 ГБ |
| sponex-hub/victory-8gb | `dda858a9` 28.11 | несвязанная | RTX 5060 8 ГБ | 17–25 rendered | только упаковка/лаунчер |
| dnlmksd-gif/VIctory-NVIDIA-8GB | `9d50ec7b` 30.11 (ветка `unified-8gb`) | `55d06914` | — | — | один интеграционный коммит лаунчера |
| HypeLobbiesHD/ViceLite | `187d5de7` 30.11 | `0a435665` +385 | — | — | не исследован глубоко |
| ZigZagBoi1/ScarlettPort | `34624845` 30.11 | ребейз на v2026.11.29.05 | RTX 3060 12 ГБ | мир 16–17 стоя / 11–13 ходьба | подтверждает выигрыш свежей базы (3 → 16 fps у них) |
| Aspect12/VIctory-NVIDIA-Aspect | `a1e2e807` 30.11 | `6a31e431` +517 | RTX 5070 | 17–22 | — |
| louddifference/VIctory-Loud-3070 | `ac42f669` 30.11 | `6a31e431` +25 | RTX 3070 | +0.85 fps от `ASK_EARLY=2` (22.4 мин) | настройки на новой базе |
| POMXARK/victory-city-bench | `5502727f` 29.11 | несвязанная | RTX 5080 лаб. | VirtualProtect −86.6 % | методика бенча (см. §3) |
| Snatukins/victory-render-lab | `18539d99` 30.11 | `0a435665` +995 | RTX 4060 | 6.3 fps в камере; `FILL_TITLE=2` −7.5 % | — |
| voop1x/VIctory-NVIDIA-megafork | `ae0d9d58` 27.11 | несвязанная | 5070 Ti Laptop | 7–9 fps | — |
| kc01-8/VIctoryNVIDIALINUX | `a4bfb354` 30.11 | `bc307099` | 3080 Ti, Proton | 19.5 fps | Linux-специфика (vkd3d) |
| kalinizer/victory-polaris | `6e9b9d6f` 30.11 | `ffe310eb` | — | 1–2 fps | AMD Polaris, не применимо |
| akimfomin/VIctory-NVIDIA-Lab | `05ebd8a1` 30.11 | несвязанная | 4070 Ti S | цель 30 @1440p | исследовательский |
| CSTCryst/VIctory-Cryst-NVIDIA | `1707f1b3` 26.11 | `ffe310eb` +342 | RTX 5060 Ti | 3–4 fps | VIEW_REMAP (DexNom) — дорогой, не переносить |
| JustOptimize/VIctory-Enhanced | `292b1a69` 30.11 | `41adb551` +75 | 4060 Laptop 16 ГиБ (Wine) | ~14 fps первый старт | — |
| lucaseddd/victory-rea | `48551884` 29.11 (84 ветки `round/*`) | несвязанная | — | — | автоматизация раундов теста (см. §3) |
| 3cvil/M1LK | `3a3d905c` 28.11 (66 веток) | несвязанная | **RTX 4060 Laptop 8 ГБ, i5-12500H, 16 ГБ** | ~4.5 fps ходьба | та же RAM, что у нас: подтверждает paging как предел |
| soldsawn/victory-nvidia-8gb | `c09a44e9` 26.11 | `a26859fc` | 4060 Laptop, 48 ГБ | 8–10 fps (DROP_MIPS=2) | ухудшение mip — не для основного профиля |
| Biskwit/VIctory-reloaded | `16e72c29` 29.11 | `0a435665` +779 | RTX 4090, 64 ГБ | 28.8 fps | мощнее, не сравнимо |
| rorodev6/victory-nvidia-megafork | `79f36b3b` 26.11 | `6a31e431` +8 | RTX 5070 | — | — |
| Itsbatt/victory-unified | `92dc8785` 26.11 | `0a435665` +184 | RTX 3070, 32 ГБ | ~22 fps улица | — |
| Corgansm/victory-corgi | `76e25c7c` 29.11 | `4e17478b` +31 | 3080 Ti 12 ГБ | 15–20 мир | — |
| mazenelnahal11/betterVIctory-Nvidia | `a6b73686` 27.11 | `959dcaf6` +1 | «ноутбук» | submit 78.5 → 45–53 (`VICTORY_PORT_CONSTANTS=1`) | **отклонено**: trustno1 `ffe92c57` выключил port constants (3 fps) |
| skornuta/victory-memory-stack | `85c86c17` 27.11 | несвязанная | RTX 5080 | — | memory stack уже в trustno1 |
| Zeitad/VIctory-NVIDIA-MemoryStack | `df2daafe` = trustno1 v2026.11.27.7 | 0 своих | — | — | зеркало тега |
| edsuuu/VI-BR-PORT | `05544b06` 29.11 (37 веток) | `0a435665` +1 787 | 4060 Ti 8 ГБ | 27–30 Series S | — |
| fxceless/victory-fork | `368967f8` 28.11 | `a26859fc` +153 | RTX 4070, 32 ГБ | — | PR #1031 / Issue #923 не прочитаны (нет API) |

«Несвязанная» = импорт без общей истории с trustno1 (squash), сравнение только по файлам.

## 3. Автоматизация тестов (victory-rea, victory-city-bench)
- victory-rea: 84 ветки `round/*` — раунды с фиксированным сценарием; victory-city-bench — «лабораторные»
  флаги `--expNNN`. Ни один не даёт скриптового управления персонажем, которое можно безопасно перенести без
  обхода фокуса Windows → для нас ручной маршрут + телеметрия (см. TEST_PLAN_V5.md).

## 4. Что не удалось
- GitHub API (PR-описания, Issues, Releases) из этой среды закрыт: релизы `v2026.11.30.01` LowStutter,
  `portwatch-vi#376`, `fxceless#923/#1031` не прочитаны. Код этих релизов (по тегам/веткам) — прочитан.
- Ничего не собрано под Windows и не запущено в игре.
