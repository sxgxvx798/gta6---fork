# REGRESSION_ANALYSIS — Аудит коммитов Фазы 1 и исправления Фазы 2

## 1. Ревизия всех 10 коммитов Фазы 1 (`victory-5060-lowmem`)

| Коммит | Что делал | Статус в V2 | Техническая оценка |
|---|---|---|---|
| `05078ecd` | Внутренняя телеметрия `VICTORY_TELEMETRY_CSV` | **Оставлен** | Регрессий нет; ключевой инструмент диагностики реального геймплея |
| `009f4ef3` | `residency` по физ. RAM, OOM reclaim+retry, `trim_idle`, `release_scratch`, `resize_fetch`, XMem spare | **Исправлен (`d7dd1d55`)** | **Регрессия фризов >100 мс**: порог `enter_phys=3584 MiB / exit=5 GiB` на 16 ГБ RAM держал `pressured=true` 100% времени, `pool.rs` ставил `staging_limit=0`, `sweep()` чистил `list::IDLE` (8 списков / 2 с) и `resize_fetch` (2 с) каждую секунду. Исправлено двухуровневым гистерезисом (`1.5 / 2.5 GiB`), тёплым минимумом `staging_limit=1` (64 МБ), 15 с cooldown и сохранением OOM retry + `release_scratch` |
| `4817e3b9` | жёсткий потолок DXGI в `room()`, `POOL_GATE`, `POOL_FULLEST`, 8 ГБ target reserve, `by_address` leak fix, 393k dynamic slots | **Исправлен (`89d70ee3`)** | **Регрессия краша `E_INVALIDARG`**: `resource.rs:3114` не проверял `pool::waits()`, из-за чего отказ `POOL_GATE` проваливался в `CreateCommittedResource`, что вскрывало латентный баг `host.rs:7710` (aliasing-барьер на committed-текстуре). Исправлено `pool::is_pooled()` + `if pool::waits() { return None; }`. Полезные части (`POOL_GATE`, `POOL_FULLEST`, `room()`, `by_address`, 393k slots) сохранены |
| `6f7f613b` | `presentCommon` GC-прокси, `eWarnOutOfVRAM(39)`, `DLSSG_RETAIN=0` на 8 ГБ, `--no-menu-override` | **Исправлен (`e6c7763b`, `d7dd1d55`)** | **Две регрессии**: (1) `restart_args()` терял `--no-menu-override` при warm-up рестарте; (2) `DLSSG_RETAIN=0` сбрасывал и пересоздавал VRAM буферы DLSS-G при переходах меню/сцен (вызывая статтеры). Исправлены обе; `presentCommon` GC-прокси и мягкая обработка `eWarnOutOfVRAM(39)` сохранены |
| `0a40f7d6` | `trustno1 36c23d49`: SSE2 small copies <1 KiB | **Оставлен** | Чистый CPU-патч, 8/8 unit-тестов PASS, без регрессий |
| `13136fd3` | `trustno1 06ff01a6`: пропуск write-journal при texture refresh | **Оставлен** | Чистый CPU-патч, без регрессий |
| `5ea9ea9b` | `trustno1 897b0f92`: кеш отказов write-watch на 64 кадра | **Оставлен** | Чистый CPU-патч, 39/39 `watch::tests` PASS |
| `103f021b` | `trustno1 9780f5c4`: склейка copy runs | **Оставлен** | Чистый CPU-патч, без регрессий |
| `8989ab40` | `ThinLTO` + `-C target-cpu=native` | **Оставлен** | 0 влияния на шейдерный кеш (`VICTORY_TRANSLATOR` идентичен) |
| `85abe427` | Ограничение `send::SPARE` и `ahead::fill` + `ahead::trim()` в `sweep()` | **Исправлен (`d7dd1d55`)** | **Регрессия фризов >100 мс**: при постоянном `pressured=true` `sweep()` вызывал `ahead::trim()` и `send::trim_spare()` **каждую секунду**, а `ahead::fill()` полностью останавливался — каждый мелкий 64 КБ буфер делал синхронный `CreateCommittedResource` на потоке сабмита. Исправлено: тёплый резерв `ahead` (128 shared / 64 card), тёплый пол `send::SPARE` (32 МБ) и полный сброс только при `critical_commit()` / OOM |

---

## 2. Ревизия конфигурации V1 (`PLAY_STABLE.cmd`)

В V1 комбинация `VICTORY_TEXTURE_BUDGET_MB=3072` + `VICTORY_TEXTURE_ROOM_PERCENT=78` + `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1536` + `VICTORY_CARD_BUFFERS_MB=1024` на RTX 5060 Laptop (DXGI budget `7131 МБ`, линия 78% = `5562 МБ`) оставляла текстурам всего ~`1050–1320 МБ` реальной памяти до срабатывания `the card has no room for more; they wait`, что запускало цикл вытеснения и 200 повторных загрузок текстур.

В V2 конфигурация приведена к не-голодающему балансу для 8 ГБ VRAM (подтверждённому также данными `VIctory-Midrange` на RTX 4060 Laptop 8 GB):
- убран искусственный потолок `VICTORY_TEXTURE_BUDGET_MB=3072`;
- `VICTORY_TEXTURE_ROOM_PERCENT=84` (`~5990 МБ` линия из `7131 МБ` DXGI бюджета) на `PLAY_STABLE`, `85` на `PLAY_PERFORMANCE`, `80` на `PLAY_DLSS_3X`;
- `VICTORY_CARD_ROOM_FOR_TARGETS_MB=1536` (1408 для 3X), `VICTORY_CARD_BUFFERS_MB=1024` (1280 для Performance);
- `VICTORY_STAGE_POOL_MB=64`, `VICTORY_CARD_WINDOW_UPLOAD_MB=128`, `VICTORY_SHARED_RECLAIM_PERCENT=85`;
- включены CPU-ускорители `VICTORY_FRONT_SIFT=1`, `VICTORY_FLUSH_SIFT=1`, `VICTORY_COMING_AT_SUBMIT=1`, `VICTORY_PLACED_ORDER=1`, `VICTORY_PLACED_READS=1`, `VICTORY_FAULT_UNLOCKED=1`, `VICTORY_GUARD_HOT=50`.

---

## 3. Исследование 5 новых репозиториев сообщества (§10)

Все 5 репозиториев проверены локально через read-only `git fetch` (не объединялись вслепую):

| Репозиторий | Статус / лицензия | Что изучено и решение (Adopt / Reject) |
|---|---|---|
| `skornuta/victory-memory-stack` | Активен (`85c86c17`, 27 патчей, GPL-3.0) | **ADOPT (частично)**: подтверждены параметры `VICTORY_STAGE_POOL_MB=64`, `VICTORY_CARD_WINDOW_UPLOAD_MB` и концепция тёплого пула (уже интегрированы `ALLOCATOR_TRIM`, `PRELUDE_POOL`, `BUDGET_PACK`, `SLOT_EVICT`; `shadow.rs::take` в нашей базе уже использует 64 КБ буфер `PAGE`, компактнее чем 1 МБ в патче 0024). **REJECT** `GPU_DETILE` / `BINDLESS_FEEDBACK` — затрагивают шейдеры/пайплайны и риск поломки 46-минутного кеша |
| `Zeitad/VIctory-NVIDIA-MemoryStack` | Активен (`397e5842`, порт MemoryStack) | **REJECT**: дублирует `skornuta` поверх более ранней ветки `.7`, полезных уникальных фиксов сверх нашей базы не обнаружено |
| `crbns/victory-tapin` | Активен (`fe0e108d`, r35) | **OBSERVE / DEFER**: дефрагментация/компакция текстурных блоков r35 интересна для длинных сессий, но коммит `3dba942c` монолитный и сам автор отмечает нестабильность/мерцания в r35 и отсутствие длинных замеров — не переносим до стабилизации |
| `edsuuu/VI-BR-PORT` | Активен (ветки `agente/dlss-fix`, `codex-vram`, `crash31`) | **ADOPT (подтверждено)**: обработка `eWarnOutOfVRAM` уже реализована в нашей ветке; остальные ветки экспериментальные |
| `sh4rron/VIctory-Midrange` | Активен (`1154064d`, целевой стенд RTX 4060 Laptop 8 GB + Ryzen 7 8845HS Zen 4!) | **ADOPT (`f33692ae`)**: портированы CPU-оптимизации `1154064d` (`VICTORY_FRONT_SIFT`, `VICTORY_FLUSH_SIFT`, `VICTORY_COMING_AT_SUBMIT`, чанковый `wide_each`) — на идентичном классе CPU/GPU они снизили нагрузку потока сабмита с `109–124 мс` до `~68 мс` (0 влияния на шейдерный кеш). Также учтены выводы Finding 11/13 по 8 ГБ VRAM и вреду заниженного `TEXTURE_ROOM_PERCENT` |
