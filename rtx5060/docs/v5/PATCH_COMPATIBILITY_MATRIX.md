# PATCH_COMPATIBILITY_MATRIX — V5 (30.11.2026)

Колонки: репозиторий · коммит · дата · лицензия · файлы/функции · механизм · заявленный эффект (их железо) ·
подтверждено у нас · было в V4 · статус · риск · кеш шейдеров · выключатель.

«Подтверждено у нас» везде = **нет игровых данных**: изменения только скомпилированы (`cargo check --tests`,
target `x86_64-pc-windows-msvc`) и хеш транслятора проверен. Сборка exe, unit-тесты и игра — на ноутбуке.

Статусы: **ЕСТЬ** уже присутствует · **ПЕРЕНЕСЕНО** · **АДАПТИРОВАНО** · **ЭКСПЕРИМЕНТ** · **НЕ ПОДТВЕРЖДЕНО** ·
**ОТКЛОНЕНО** · **НЕТ ИСХОДНИКОВ** · **НЕПРИМЕНИМО** (кода нет в нашей базе).

| # | Репо · коммит · дата | Лиц. | Файлы / функции | Механизм | Заявлено (железо) | У нас | Статус | Риск | Кеш | Выключатель |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | tapin `3dba942c` 29.11 | GPL-3 | `pool.rs` `Pool::live`, `Reclaim.texture`, `take_ripe`, `reclaim` | учёт живых текстур в блоках; не резать куски из осушаемых блоков; вернуть осушённый блок | компакция пула (RTX 3070) | V5.3/5.4 перенесли **только выбор блоков** — `live` пуст, ничего не двигалось | **ПЕРЕНЕСЕНО** (V5.5 `4df00ac`) | средний: перемещение текстур под нагрузкой | не влияет | `VICTORY_POOL_DRAIN`, `VICTORY_POOL_COMPACT` (выкл. по умолчанию) |
| 2 | trustno1 #2530 `1ae4ca89` 29.11 | GPL-3 | `shadow.rs` `take`, `take_landed`, `update_free`, `refresh`; `watch.rs` `parts_written` | один лок `kept`/`dirty` на вызов вместо на 64 КиБ страницу; счётчики раз в вызов | меньше CPU в refresh | нет | **АДАПТИРОВАНО** (V5.6 `3fd13e3`) — не cherry-pick: наш `shadow.rs` старее | низкий: те же байты, тот же порядок | не влияет | нет (без изменения поведения) |
| 3 | trustno1 #2604 `d3035ad9` 29.11 | GPL-3 | `watch.rs` `wrote`, `ask_once_end` | атомарный `KEPT` — без write-lock журнала, когда asking не стоит | меньше конкуренции за журнал | нет | **ЧАСТИЧНО** (V5.7 `f144794`) | низкий (доказательство в коммите) | не влияет | нет |
| 3b | trustno1 #2604 (остальное) | GPL-3 | `ask_once` single-pass, `owned_snapshot` | — | — | нужен `Askings::hold_or_all`, `merged()` из новой базы | **НЕПРИМЕНИМО** | — | — | — |
| 4 | trustno1 #2814 `f366c825` | GPL-3 | `watch.rs` `wait_open_done` | QPC-free spin перед yield | — | наш обработчик ждёт иначе (100 мкс + `writable()`) | **НЕПРИМЕНИМО** | — | — | — |
| 5 | trustno1 #2854 `2a5b86ad` | GPL-3 | `watch.rs` `ask_rest` | partition_point по группе | — | наш `ask_rest` другой | **НЕПРИМЕНИМО** | — | — | — |
| 6 | trustno1 #2607 `d052b34d`, `223f22f0` | GPL-3 | `descriptor/host.rs` `RemapQueue` | компакция очереди | — | `RemapQueue` нет | **НЕПРИМЕНИМО** | — | — | — |
| 7 | trustno1 #2509 `c267dc88` | GPL-3 | `host/send.rs`, `shadow.rs` | параллельные мелкие копии | — | V5.2 | **ЕСТЬ** | — | — | — |
| 8 | trustno1 #2116 / `36c23d49` | GPL-3 | safe copy SSE2 | — | — | V1 | **ЕСТЬ** | — | — | `VICTORY_SMALL_COPY` |
| 9 | trustno1 #2834 / `897b0f92` | GPL-3 | refused keep 64 кадра | — | — | V1 | **ЕСТЬ** | — | — | `VICTORY_REFUSED_KEEP` |
| 10 | trustno1 #2971 / `9780f5c4` | GPL-3 | coalesce written parts | — | — | V1 | **ЕСТЬ** | — | — | — |
| 11 | trustno1 `71add4c`, `cfa18bf` 28.11 | GPL-3 | LUT clash, UNORDERED_NOW_KB | — | — | V3 | **ЕСТЬ** | — | — | `VICTORY_UNORDERED_NOW_KB` |
| 12 | trustno1 `c9c5354` 28.11 | GPL-3 | `neutral_for`, slot eviction | — | — | `neutral_for` есть | **ЕСТЬ** (по содержимому) | — | — | `VICTORY_NEUTRAL_ALPHA` |
| 13 | tapin `7343b3e6` 27.11 | GPL-3 | `shadow.rs` `wc_bar_takes`, `gpu_writes`, `Entry.unordered`; `resource.rs` `register_buffer` | буферы, которые пишут шейдеры, не мапятся / их записи забираются назад | убирает мерцание WC BAR (RTX 3070; cpu_prepare 47→35 мс с WC BAR) | V4 включала WC_BAR=1 **без** фикса → мерцание | **ПЕРЕНЕСЕНО ядро** (V5.8 `7fcbe35`); FENCED/KEEP_WRITTEN — нет | средний | не влияет | `VICTORY_WC_BAR` (0 во всех основных лаунчерах), `_READONLY`, `_WRITTEN_MIN_KB`, `_LEAVE_ALL` |
| 14 | tapin `1dbb8f85` r24 28.11 | GPL-3 | 31 файл, вкл. `victory-shader/*` | per-draw fast paths, texfix | +1–2 fps (RTX 3070) | нет | **ОТКЛОНЕНО** для основной ветки | **меняет хеш транслятора** | новый кеш | — |
| 15 | midrange `cbb78916` 29.11 | GPL-3 | `watch.rs` 64 шарда, `shadow.rs`, барьеры | меньше lock contention write-watch | ожидание полётов 20–53→4 мс (16 ГБ, «не измерено целиком») | нет | **ЭКСПЕРИМЕНТ** (11 конфликтов; write-watch = риск мерцания) | высокий | не влияет | — |
| 16 | LowStutter `47fdf2b9` 29.11 | GPL-3 | `resource.rs` first_upload | резерв 12 % VRAM при FG | нет `out of VRAM 39` | V4: `sl_vram_warns=0` уже | **ОТКЛОНЕНО** (−830 МБ под текстуры) | — | — | — |
| 17 | LowStutter `64ee1b3f` / наш `PIPELINE_WAIT_ONCE` | GPL-3 | `pipeline/make.rs` | не ждать безнадёжный не-экранный PSO каждый кадр | меньше 500 мс фризов (4070) | переключатель есть, выкл. | **ЭКСПЕРИМЕНТ** → `PLAY_LOW_STUTTER`, `PLAY_EXPERIMENTAL` | низкий: часть off-screen проходов на кадр позже | не влияет | `VICTORY_PIPELINE_WAIT_ONCE` |
| 18 | LowStutter `935ae6bc`, `ff256634`, `fb775322` | GPL-3 | DynamicBits, HeapRanges buckets, flush spans | CPU | — | база другая | **НЕПРИМЕНИМО** (Стратегия B) | — | — | — |
| 19 | LinkoArts имя exe | GPL-3 | — | драйверный профиль `victory.exe` | present 8–10 мс (RTX 4060) | нет | **ЭКСПЕРИМЕНТ** → `AB_EXE_NAME.cmd` | нулевой для кода | не влияет (`VICTORY_CACHE_DIR`) | имя файла |
| 20 | LinkoArts настройки `COPY_BESIDE`, `STORE_BESIDE` | GPL-3 | `titlewrite.rs` | — | часть 45→29.5 мс submit (RTX 4060, 32 ГБ) | переключатели есть | **ЭКСПЕРИМЕНТ** → `PLAY_EXPERIMENTAL` | средний | не влияет | env |
| 21 | LinkoArts `TEXTURE_HASH_EVERY` | GPL-3 | `texture.rs` | реже полный хеш текстур | «в 3 раза реже» | у нас жёстко 8 | **НЕ ПОРТИРОВАНО** (код на новой базе) | риск устаревших текстур | — | — |
| 22 | betterVIctory `VICTORY_PORT_CONSTANTS=1` | GPL-3 | — | константы in-place | submit 78.5→45–53 | — | **ОТКЛОНЕНО**: trustno1 `ffe92c57` выключил (3 fps через шину) | высокий | — | — |
| 23 | VIEW_REMAP (Cryst/DexNom) | GPL-3 | descriptor remap | — | — | нет | **ОТКЛОНЕНО** для основного (по брифу, дорого) | — | — | — |
| 24 | KARMA slot wait | GPL-3 | `host.rs` `dynamic_or_wait` | ждать слот без submission lock | 17→24 медиана (4070S) | нет такой функции | **НЕПРИМЕНИМО** (Стратегия B) | — | — | `VICTORY_KARMA_SLOT_WAIT` |
| 25 | modest-pc `NO_WATCHDOG`, `PIPELINE_WORKERS=3` | GPL-3 | — | — | — | нет | **НЕ ПОДТВЕРЖДЕНО** | — | — | — |
