# CRASH_ANALYSIS — Разбор двух реальных игровых вылетов V1 (`E_INVALIDARG 0x80070057`)

## 1. Исходные файлы крашей

| Параметр | Вылет #1 | Вылет #2 |
|---|---|---|
| Лог | `G:\gta\VICTORY_5060_BUILD\victory-nvidia-crash-20261130-003340-9772.log` (21.6 КБ) | `G:\gta\VICTORY_5060_BUILD\victory-nvidia-crash-20261130-003818-22012.log` (252.8 КБ) |
| Дамп | `victory-nvidia-crash-20261130-003340-9772.dmp` (944.6 КБ, `MDMP`, 15 потоков, software abort через `fail()`) | `victory-nvidia-crash-20261130-003818-22012.dmp` (1014.6 КБ, `MDMP`, 15 потоков, software abort через `fail()`) |
| Время до вылета | ~60 секунд | ~7 минут (412 с по таймеру Streamline) |
| Фактический FG | `VICTORY_FRAMEGEN_X=3` (ошибка наследования F1 при warm-up рестарте!) | `VICTORY_FRAMEGEN_X=2` (после ручного переименования `victory-settings.txt`) |
| Фатальная ошибка | `a host state prelude did not record (Параметр задан неверно. (0x80070057))` | `a host state prelude did not record (Параметр задан неверно. (0x80070057))` |
| Триггер перед вылетом | `textures picked by index: the card has no room for more; they wait` (**за 0.51 с до краша**) | `textures picked by index: the card has no room for more; they wait` (в `00:40:43`) |
| Память по `residency` | `physical_free_mib=3440`, `available_commit_mib=25877`, `tight_ram=true`, `game_filled_gpu_texture_mib=1050` | `physical_free_mib=2616`, `available_commit_mib=25746`, `tight_ram=true`, `game_filled_gpu_texture_mib=1320` |

---

## 2. Полная частотная сводка предупреждений и ошибок в Вылете #2 (7 минут игры)

Пересчитано напрямую по полному логу `victory-nvidia-crash-20261130-003818-22012.log`:

| Кол-во | Сообщение | Классификация |
|---:|---|---|
| **957** | `streamline: dlfgPresent.cpp:1323[presentCommon] Frame rate over 100.00ms, reseting frame timer` | **Критично (фризы >100 мс)** — вызвано 1 Гц сбросом пулов в V1 + голоданием VRAM + `DLSSG_RETAIN=0` |
| **200** | `victory_gpu::draw: a texture picked by index changed after its upload with nothing to tell of it: uploaded again` | Повторная загрузка текстур (усугублялась вытеснением при зажатом бюджете VRAM) |
| **29** | `victory_gpu::device: a pipeline creation method that is not implemented` | Штатное предупреждение базы VIctory (игнорируется игрой) |
| **1** | `victory_gpu::host: a host state prelude did not record (0x80070057)` | **ФАТАЛЬНЫЙ КРАШ** |
| **1** | `victory_gpu::draw: textures picked by index: the card has no room for more; they wait` | **Непосредственный триггер падения через fallback в committed-текстуру** |
| **1** | `victory_gpu::residency: host memory pressure: limiting texture prefetch and idle upload storage` | Ложное постоянное срабатывание (`3584 MiB` порог на 16 ГБ RAM) |
| **1** | `victory_gpu::descriptor::host: host view heap capped at 1000000; views past it read a null slot count=1245184` | Штатное ограничение D3D12 Tier 2/3 view heap (`1_000_000`) |
| **1** | `streamline: dlssEntry.cpp:847[slGetData] DLSSContext 'getOptimalSettings' returns invalid size (0 x 0)` | Однократный опрос всех режимов `plan::MODES` при старте (один из режимов невалиден для 1080p) |
| **1** | `streamline: dlfgPresent.cpp:421[sanitizeResourceExtent] Invalid backbuffer resource extent ... (0 x 0)` | Однократный сброс дефолтного нулевого extent в `(1920 x 1080)` при переходе |
| **1** | `streamline: d3d12.cpp:2533[cloneResource] One or more tagged resources use an unsupported alignment (65536)` | Однократное внутреннее предупреждение Streamline при клонировании D3D12-ресурса |
| **1** | `victory_gpu::descriptor::host: constant buffer not 256-byte aligned / buffer view not on an element / unordered buffer view` | Штатные предупреждения транслятора (по 1 разу) |
| **1** | `victory_gpu::texback: a texture copied back could not be tiled e=Unsupported` | Штатное предупреждение (1 раз) |
| **1** | `victory_gpu::draw: a dispatch without a host pipeline dropped` / `shader does not translate` (wave64 compute `6b82bc7d22016cb5`) | Штатное ограничение базы VIctory (1 раз) |

---

## 3. Точная первопричина `a host state prelude did not record (0x80070057 E_INVALIDARG)`

Ошибка возникает в `crates/victory-gpu/src/host.rs:7778` (`HostList::prelude()`), когда `ID3D12GraphicsCommandList::Close()` возвращает `E_INVALIDARG (0x80070057)` из-за невалидной команды, записанной в командный список прелюдии.

### Цепочка отказа (подтверждена построчно по исходникам и обоим краш-логам):

1. В `crates/victory-gpu/src/resource.rs:3096-3113` (`host_texture()`) вызывается `crate::pool::texture(...)` для выделения текстуры внутри 64 МБ пул-хипа (`CreatePlacedResource`).
2. В коммите V1 `4817e3b9` был добавлен `VICTORY_POOL_GATE=1`: когда карта доходила до лимита текстур (`textures picked by index: the card has no room for more; they wait`), `pool::texture()` выставлял thread-local флаг `WAITED = true` и возвращал `None`.
3. **Регрессия V1 (`resource.rs:3114`)**: `host_texture()` **не проверял** `if crate::pool::waits() { return None; }` после `pool::texture()`. Вместо ожидания функция проваливалась напрямую в строку `3134`: `host.device.CreateCommittedResource(...)` — создавая **committed**-текстуру в обход пула!
4. **Латентный баг базового кода `49069dfc` (`host.rs:7710` и `texture.rs:1222`)**:
   ```rust
   if crate::pool::on() && *first_upload {
       aliasing.push(D3D12_RESOURCE_BARRIER {
           Type: D3D12_RESOURCE_BARRIER_TYPE_ALIASING,
           ...
           pResourceAfter: copy.texture,
       });
   }
   ```
   В Direct3D 12 барьер `D3D12_RESOURCE_BARRIER_TYPE_ALIASING` **строго запрещён для committed-ресурсов** (он допустим только для `Placed` и `Reserved` ресурсов). Как только `host.rs::prelude()` записывал `ResourceBarrier(&aliasing)` для committed-текстуры (созданной fallback-путём из шага 3 — либо любой текстуры > 32 МБ / с XOR-свиззлом), последующий вызов `list.Close()` гарантированно возвращал **`0x80070057 (E_INVALIDARG)`**!
5. В обоих краш-логах `textures picked by index: the card has no room for more; they wait` появлялся непосредственно перед `a host state prelude did not record (0x80070057)` (в Вылете #1 — ровно за 513 мс до падения). Независимое подтверждение найдено в сообществе VIctory (коммит `cc3b4655`: *«committed fallback textures ... must not receive aliasing barriers or `Close()` fails with `E_INVALIDARG`»*).

### Внесённое исправление (коммит `89d70ee3`):
1. В `crates/victory-gpu/src/pool.rs` добавлена функция `is_pooled(texture: &ID3D12Resource) -> bool`, проверяющая наличие приватного COM-ключа `RECLAIM_KEY` (`GetPrivateData`) — она возвращает `true` **строго** для placed-текстур из пула и `false` для любых committed/reserved текстур.
2. В `host.rs::prelude()` и `texture.rs::record_upload()` `D3D12_RESOURCE_BARRIER_TYPE_ALIASING` теперь записывается **только** при `crate::pool::is_pooled(...) == true`.
3. В `resource.rs:3114` добавлен `if crate::pool::waits() { return None; }`, чтобы `VICTORY_POOL_GATE=1` действительно ставил текстуру в ожидание, а не обходил пул через `CreateCommittedResource`.
4. В `pool.rs` разделены `BlockGrowth::Deferred` и `BlockGrowth::Attempted(None)` (порт `85d3c36f`), чтобы отложенная спекулятивная предзагрузка не включала 500 мс backoff для обязательных текстур.
5. В `host.rs::prelude()` добавлено подробное логирование этапа (`allocator.Reset` / `list.Reset` / `list.Close`) и счётчиков (`aliasing`, `to_copy`, `syncs`, `uploads`, `barriers`) при любой ошибке записи.

---

## 4. Первопричина конфликта F1 и `--no-menu-override` (Вылет #1 с `VICTORY_FRAMEGEN_X=3`)

В `PLAY_STABLE.cmd` были переданы `--framegen 2 --fg-type dlss --fps 30 --no-menu-override`, однако в логе Вылета #1 оказалось:
- `VICTORY_MENU_ARGS=play ... --framegen 2 --fg-type 'dlss' --fps 30 ...` (**без `--no-menu-override`!**)
- `VICTORY_MENU_FRAMEGEN=3`, `VICTORY_FRAMEGEN_X=3`!

**Причина**: при первом запуске нового `victory.exe` включается автоматический warm-up перезапуск (`VICTORY_WARMUP_RESTART=10`, `apps/victory/src/play.rs:929`), который перезапускает процесс с аргументами из `VICTORY_MENU_ARGS`, собранными функцией `restart_args(o, &exe)` (`play.rs:983`). В V1 `restart_args()` не добавлял `--no-menu-override`, поэтому дочерний процесс после warm-up перезапуска молча загружал `VICTORY_MENU_FRAMEGEN=3` из `%LOCALAPPDATA%\victory\victory-settings.txt`.

**Исправление (коммит `e6c7763b`)**: `restart_args()` теперь включает `--no-menu-override`, когда флаг задан; добавлен регрессионный тест `no_menu_override_beats_saved_f1_fg3x_and_survives_restart` (`13/13` `play::tests` PASS) и подтверждено вживую в логе `v2_d3d12_debug` (`HAS_NO_MENU_OVERRIDE_IN_MENU_ARGS=True`, `VICTORY_FRAMEGEN_X=2`).

---

## 5. Проверка D3D12 Debug Layer (`victory_diag.exe`)

- Собран диагностический бинарник `victory_diag.exe` + PDB (`--profile diag --features diagnostics`), поддерживающий `VICTORY_D3D12_DEBUG=1`, `ID3D12InfoQueue` и DRED-маркеры.
- При живом запуске `v2_d3d12_debug` (45.5 с) Windows вернул `0x887A002D` (`no D3D12 debug layer`), т.к. в ОС не установлен опциональный компонент Windows «Graphics Tools» (`d3d12SDKLayers.dll`). По условиям безопасности (§13) компоненты Windows без согласования не модифицировались. При желании пользователь может установить «Graphics Tools» в Windows и запустить `set USE_D3D12_DEBUG=1 && PLAY_DIAGNOSTIC.cmd`.
