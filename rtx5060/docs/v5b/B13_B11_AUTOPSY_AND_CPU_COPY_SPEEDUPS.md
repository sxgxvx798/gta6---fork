# B.13: вскрытие B.11 (run 064419) и CPU/copy-ускорения

Ветка `victory-5060-v5b` (Strategy B, PR #2), база trustno1 `e1251c31`.
Логи: `rtx5060/benchmarks/v5b/b11_1_b10_1_20261201-064419_internal.csv` и `_monitor.csv` (main `d74a8a25`, 15.1 мин), для сравнения B.10 `054759` (16.6 мин).
`crates/victory-shader` не тронут, `VICTORY_TRANSLATOR = 7ff85b12936e93f69f07941fe030b7a316b1232d759aaa2e34b8644d6964148f`, ключ кэша шейдеров (`KEYED`, 47 ключей) не менялся, так что `cache-v5b` остаётся валидным.

## Коротко

1. **Перелив VRAM в B.11 устроил `ROOM_HEADROOM_MB=512`.** Он поднял линию текстур с 80 % (5 557 MB) до 6 413 MB при бюджете 6 925 MB. Текстуры съели резерв FG/DLSS, и с 4-й минуты VRAM держался выше бюджета: медиана 7 077 MB. Вывод пользователя подтверждается: на 8 GB с FG `ROOM_HEADROOM_MB=512` и `TEXTURE_SOFT_MB=3072` не годятся по умолчанию. В B.13 их нет.
2. **Рост page faults вдвое — это не только WDDM.** Уже на 2-й минуте, пока VRAM был под бюджетом, B.11 давал +27 % page faults и +49 % copy_mb против B.10. Это совпадает с набором B.8 (`GUARD_HOT=50` + `PLACED_READS=1`), которого в профиле B.10 не было. Дальше добавилась обрезка рабочего набора: WS 7.0→4.4 GB, свободной RAM 789→527 MB. При этом жёсткие чтения с диска даже упали: 1 649→1 476/s. Разделить два вклада точно сможет только прогон с `V5B_B8=0`, и это ваш текущий полевой тест.
3. **Пауза card rule замёрзла не из-за бага в счётчике.** Её не вызывали условия. Под бюджетом цель была недостижима (`b_card_unreachable`), и правило отпускало только копии, простаивавшие ≥30 s, примерно 100/s. Из них в течение 10 s возвращались 1.4 % (1 278 из 92 342), а порог паузы 3 %. Остальные возвраты приходили позже 10 s и не считались. Исправление: `VICTORY_SWEEP_CAPPED_BACK_S` (окно «вернулась», по умолчанию 10 s, как раньше; в профиле B.13 стоит 60).
4. **`b_checked_neutral` — штатный путь базы, а не регрессия B.11.** Белое держится потому, что в этот момент нет места (VRAM > 97 % бюджета), и `SMALL_WHEN_FULL` отказывается делать маленькую копию. Поэтому на слоте остаётся заглушка, пока не освободится место. Лечится местом в VRAM (п. 1). `KEEP_SHOWN=2` вынесен в A/B (`V5B_KEEP_SHOWN=2`) с явным риском «кислоты».
5. **`WINDOW_GROW`: draw-таблицы на старом окне не остаются.** Табличный путь переделал всего 6 слотов, потому что heap pass успевает раньше: 131 225 переделок, ~145/s. Опасность GROW в другом. То, что шейдеры пишут через старое окно, попадает в новое только после copy-back и refresh, то есть на кадр позже. Плюс сама «карусель» переделок. В B.13 GROW выключен.
6. **Три CPU-фичи из списка B.12 уже есть в нашей базе** (`TAKE_LEAN`, `TEXTURE_ASK_SCRATCH`, `COPY_RUNS_WIDE`). Портировать нечего, и copy_ms 57 ms не из-за них. Портировано за opt-in: из turing 8bc49a018 `SEND_COPIED_RANGE`, `TAKE_SPLIT_FINE`, `REBAR_IDLE_MS`; из render-lab `UPLOAD_AHEAD_UNGATED` с жёстким потолком 32 MB. Для ViceLite `TEXTURE_PASS_ASIDE` сначала добавлена колонка времени texture pass, сам перенос отложен до цифр (причины в §5).
7. Новый профиль `PLAY_B_EXPERIMENTAL_B13.cmd` с безопасными VRAM-дефолтами. В CSV 161 колонка (+8).

## 1. Цифры B.10 и B.11 (медианы после 2-й минуты)

| | B.10 054759 | B.11 064419 |
|---|---:|---:|
| rendered_fps | 10.3 | 7.6 |
| p95_ms | 140 | 192 |
| VRAM used / budget, MB | 6 632 / 6 946 | 7 077 / 6 925 |
| shared GPU, MB | 4 251 | 5 072 |
| линия текстур (`b_room_line_mb`) | ~5 557 (80 %, колонки не было) | 6 413 (budget - 512) |
| page_faults_s | 31 746 | 65 467 |
| hard_page_reads_s (monitor) | 1 649 | 1 476 |
| proc_private_mb | 20 986 | 22 376 |
| proc_ws_mb | 7 053 | 4 407 |
| sys_phys_avail_mb | 789 | 527 |
| copy_mb / copy_ms | 56.2 / 36.4 | 87.8 / 57.5 |
| cpu_submit_ms | 70.5 | 103.9 |
| b_sys_other_mb | 2 837 | 3 696 |
| GPU util % (monitor) | 67 | 52 |

Итоговые счётчики B.11: `b_card_let_go` 92 342, `b_card_back_10s` 1 278, `b_card_paused` 149 (все в первые 3 мин), `b_card_unreachable` 1 743, `b_card_protected` 382 144, `tex_evicted` 120 699, `tex_returned` 25 138, `tex_wait_no_room` 12 005, `neutral_standins` 9 243 517, `b_checked_neutral` 134 319, `b_rewrite_sized` 616, `b_rewrite_kept` 6 284, `b_grow_heap_remade` 131 225, `b_grow_table_remade` 6, `b_windows_grown` 9 927.

По минутам видно, что fps упал раньше перелива. На 2-й минуте B.11 давал 7.9 fps при VRAM 6 645/6 907 (под бюджетом), B.10 давал 9.9. copy_mb в ту же минуту: 89.7 против 60.1, cpu_submit 96.8 против 73.8.

## 2. Перелив VRAM, page faults и падение fps

**Механизм** (`resource.rs`, `room_line` → `room_line_raised`). При `ROOM_HEADROOM_MB=512` линия равна `max(80 % бюджета, бюджет - 512 MB)` = 6 413 MB. Очередь текстур добирала до этой линии. На всё остальное (render targets, scratch DLSS/FG, копии буферов) оставалось меньше 512 MB, хотя Streamline нужно ≥350–400 MB под бюджетом. Отсюда 4 339 предупреждений «Exceeded VRAM budget» и WDDM-перелив: shared +0.8 GB к B.10, GPU util 67→52 %. Реальная граница (`REAL_MARGIN`, 256 MB) не спасает, потому что она про счёт системы, а цели FG она не резервирует. `TEXTURE_SOFT_MB=3072` (вместо 2 560) работает в ту же сторону: копии текстур держатся дольше.

**Page faults.** Колонка `page_faults_s` считает и мягкие fault'ы (write watch, guards), и жёсткие. Вклады такие:
- **B.8 (`GUARD_HOT=50` + `PLACED_READS=1`, `V5B_B8=1` в B.11).** Блок, который тайтл снова пишет в течение 50 ms, остаётся под guard. Это больше мягких fault'ов и больше копий. Уже на 2-й минуте, без перелива, видно +27 % page faults и +49 % copy_mb. В профиле B.10 этого набора не было.
- **Обрезка рабочего набора.** Private вырос на 1.4 GB, свободной RAM 527 MB, WS 4.4 GB. Windows отбирает страницы, и они возвращаются как мягкие fault'ы (из standby-списка). Жёсткие чтения при этом упали (1 649→1 476/s), то есть это не своп с диска.
- **WDDM-перелив.** Ресурсы в shared-памяти добавляют давление на RAM (b_sys_other +0.86 GB).

Маршрут тоже различался (B.11 ехал другим путём). Чистое разделение вкладов даст прогон B.12 с `V5B_B11=2`, `V5B_B10=3`, `V5B_B8=0`, который идёт сейчас. Цифры для этого прогона я не придумываю.

**Решение B.13:** `V5B_B11=2` (без HEADROOM и SOFT), `V5B_B8=0` по умолчанию. Если нужно поднять линию, есть A/B `V5B_HEADROOM=1024` (не меньше 1024 на 8 GB с FG).

## 3. Белые текстуры

### 3.1 Почему пауза перестала срабатывать

`resource.rs`, `let_go_idle` → `card_backoff_weighed`. Каждые 20 s (`BACKOFF_WINDOW_MS`) правило сравнивает, сколько копий отпущено (≥16) и сколько из них «вернулось». Если вернулось ≥3 % (`SWEEP_CAPPED_BACK_PERCENT`), правило встаёт на паузу на 60 s. Но «вернулась» засчитывалось только в `card_came_back`, и только если копию пересоздали **в течение 10 s** после отпускания (`long_ago(swept, 10_000, 0)`).

Что было в B.11:
- до ~180 s VRAM под бюджетом: правило отпускало активно, возвраты в 10 s были частыми, и набралось 149 «взглядов в паузе» (`b_card_paused` считает взгляды, а не паузы);
- с 4-й минуты цель недостижима (`cap_card_rule`: отпускать только копии, простаивавшие ≥30 s, `b_card_unreachable` 1 743). Такие копии возвращаются позже: камера поворачивается обратно, машина возвращается на перекрёсток. В 10 s уложились 1.4 % (1 278 из 92 342), это ниже 3 %;
- при этом из 120 699 отпущенных (все правила) 25 138 были созданы снова (21 %), и всё это время слот показывал заглушку.

**Исправление.** `VICTORY_SWEEP_CAPPED_BACK_S` (`resource.rs`, `capped_back_ms`, `back_window_ms`): окно «вернулась» от 5 до 600 s. Без переменной оно 10 s, как раньше, так что B.11 и B.12 не меняются. В профиле B.13 стоит 60. Тест `late_returns_pause_the_rule_when_counted` воспроизводит пропорции B.11: при 10 s паузы нет, при 60 s пауза есть. Побочный эффект: копия, вернувшаяся в течение окна, защищена от правила 30 мин (`back_protect_ms`). При окне 60 s таких копий станет больше, и цель чаще будет недостижима. Следите за `b_card_unreachable` и `b_card_protected`.

Новые колонки: `b_card_pauses` (сколько пауз началось) и `b_card_back_any` (отпущенные правилом копии, созданные снова, когда угодно).

### 3.2 `b_checked_neutral`: путь построчно

`descriptor/host.rs`:
1. Слот, который показывает текстуру, переписан view другой текстуры. `kin(old, new)` сравнивает описания (`Placed`, слова 2..13). Если они совпадают, а адрес другой, это `Kin::Moved`.
2. `kept_meanwhile`: для `Kin::Moved` при `keep_checked()` (по умолчанию `VICTORY_KEEP_SHOWN` не задан, значит `checked`) вызывается `moved_whole(old, new)`. Тот берёт размер (`placed_bytes`) и `same_ends`, то есть читает первые и последние 4 KiB обеих памятей через `read_into`.
3. Если байты разные или чтение не удалось, `CHECKED[1] += 1` (это `b_checked_neutral`) и `false`: слот **не** держит старую текстуру.
4. Слот показывает нейтральную заглушку (`neutral_standins`), пока новая текстура не будет создана и загружена (texture pass, `heap_textures`).
5. В texture pass, если места нет (`resource::room` = false, `tex_wait_no_room`), есть два выхода: первая загрузка «чуть выше линии» (`room_for_first_upload`) или маленькая копия из младших уровней (`make_small`, `SMALL_WHEN_FULL`). Но `small_room` отказывает, если VRAM > 97 % бюджета (`SMALL_WHY[8]`). В B.11 VRAM был >100 % бюджета с 4-й минуты, так что маленьких копий не было. Слот оставался на заглушке, пока место не появлялось.

Темп: B.10 давал ~13.7 тыс. `neutral_standins`/s, B.11 ~10.2 тыс./s, то есть этот путь существовал и раньше. Сам `checked` защищает от «радужного шума»: стример переиспользует слот под другую текстуру того же размера, и старая память уже чужая. Белое в B.11 — следствие отсутствия места (§2), а не проверки.

Что добавлено:
- колонки `b_checked_kept` (moved с одинаковыми байтами, слот сохранил текстуру), `b_small_made` (маленькие копии) и `b_small_refused_full` (не сделаны, VRAM > 97 %). Последняя прямо показывает, сколько слотов остались белыми из-за нехватки места;
- A/B `V5B_KEEP_SHOWN=2` (как в PR #4718/#4602). Moved держится без проверки, Other тоже держится, Sized остаётся на `KEEP_SIZED=0` из B.11 (он проверяется раньше в `kept_meanwhile`). Белых вспышек меньше, но возможна чужая или шумная текстура, то есть «кислота». Есть промежуточный `V5B_KEEP_SHOWN=1`: держит moved без проверки, а Other нет.

## 4. «Кислотные» цвета и `WINDOW_GROW`

`b_rewrite_sized` всего 616, так что `KEEP_SIZED=0` почти ни на что не влиял, а кислота осталась. Код GROW:
- `shadow.rs` (~9931): при росте окна новое, более длинное окно занимает место старого (`TAKEN_OVER`), `GROWN[0]` (`b_windows_grown` 9 927, ~11/s);
- heap pass (`draw.rs` ~1890–1935): слоты на захваченных окнах переделываются вне очереди (`host.make_again`, `GROWN[1]` = 131 225). Слоты, уже скопированные для таблицы draw в этом кадре (`copied_tabled`), он пропускает;
- табличный путь (`draw.rs` ~6018–6040): если слот таблицы показывает захваченное окно, он переделывается прямо там (`GROWN[2]` = 6).

Вывод: таблицы draw **не** остаются на старом окне, потому что heap pass переделывает почти всё раньше, чем дело доходит до таблицы, и 6 случаев это подтверждают. Риск GROW в другом, и он описан в комментарии самого кода: то, что шейдеры (UAV) пишут через старое окно, видно в новом только после copy-back и refresh, «a frame late». Для буферов, которые GPU пишет и сразу читает (скиннинг, частицы, процедурные цвета), это кадр с чужими или старыми данными, а при 145 переделках в секунду это непрерывная рябь. В B.13 GROW выключен (`V5B_B10=3`). Ваш полевой тест B.12 с `V5B_B10=3` покажет, остаётся ли кислота без GROW. Если остаётся, следующий подозреваемый — `b_rewrite_kept` (6 284 слота держали старую текстуру); в B.13 к нему добавлена колонка `b_checked_kept`.

## 5. CPU и копирование: что было в списке и что сделано

| Фича | Источник | Статус в нашей базе `e1251c31` | Флаг B.13 |
|---|---|---|---|
| `TAKE_LEAN` | trustno1 f37bf099 / 9780f5c4 | **Уже в базе**: `by_parts` идёт по `watch::part_runs`, нет страниц → нет `parts_written` (`Shadow::copy_stale`), `update_free` пишет `watched` только при смене, `ECHO`/`SEND`/`card_changed_runs` один раз за вызов | не нужен |
| `TEXTURE_ASK_SCRATCH` | 06ff01a6 | **Уже в базе**: `texture.rs` refresh зовёт `watch::writes_since(start, end, guarded, since)`, списки страниц не собираются | не нужен |
| `COPY_RUNS_WIDE` | abf4fe07 | **Уже в базе**: `host/send.rs` `parallel_copy_work` (64 runs / 256 KiB, задачи по 128 KiB) | не нужен |
| range-filter `send_copied` | turing 8bc49a018 | портировано: `CARDED` хранит `(start, end, Weak)`; при флаге берутся только копии, пересекающие диапазон, а не все тысячи `upgrade()` на каждое CPU-копирование буфера | `VICTORY_SEND_COPIED_RANGE=1` |
| мелкий split `take_all` | turing 8bc49a018 | портировано: 256 KiB / 64 KiB вместо 1 MiB / 256 KiB (`take_split`, `take_parts`) | `VICTORY_TAKE_SPLIT_FINE=1` |
| idle ReBAR-окна | turing 8bc49a018 | портировано со своим временем: у turing это `CARD_WINDOWS_IDLE_MS`, который в наших профилях не задан, так что там был бы no-op | `VICTORY_REBAR_IDLE_MS=8000` |
| `window_card_percent` + `card_copy_fits` для mapped | turing 8bc49a018 | **не портировано**: на бюджете < 12 GiB `window_card_percent` = 80, то есть тот же `budget/10*8`; `card_copy_fits` = `room_line`, который без HEADROOM ≈ те же 80 %, а с HEADROOM мягче, не строже | — |
| `UPLOAD_AHEAD_UNGATED` | render-lab | портировано, плюс жёсткий потолок 32 MB в пути (`ahead_most`). Работает только вместе с `UPLOAD_AHEAD=1` | `VICTORY_UPLOAD_AHEAD_UNGATED=1` (A/B `V5B_AHEAD=1`) |
| `TEXTURE_PASS_ASIDE` | ViceLite | **сначала колонка** `b_texpass_ms` / `_n` / `_max_ms`: весь texture pass от входа до выхода на записывающем потоке. Перенос отложен | — |

**Почему `TEXTURE_PASS_ASIDE` пока не перенесён.** Дифф ViceLite опирается на инфраструктуру, которой в нашей базе нет:
- обобщённый `Coming<T>` с `begin_with` и `wait_counted`;
- отдельные потоки по `Kind` в `host/aside.rs`;
- хук `HostList::textures_coming`, который вызывается на close списка;
- `TextureQueue::same` / `texture_slot_is`.

Сам перенос передаёт сырые указатели на `State`, `Heap` и `HostHeap` в другой поток. Это безопасно, только если close списка гарантированно ждёт сортировку, а этого хука у нас нет. Наш `heap_textures` тоже другой: bake-sync, `due_index`/`texspk`, GROW-переделки. Ошибка здесь означает гонку на дескрипторах и device removed, а польза пока не доказана: ViceLite меряли 15–18 ms на кадр у себя. Новая колонка покажет нашу цифру. Если `b_texpass_ms` ≥10 ms на кадр, перенос пойдёт в B.14 вместе с инфраструктурой.

**Откуда тогда copy_ms 57 ms.** Не из трёх «уже в базе» фич. Главный кандидат — набор B.8 (`GUARD_HOT=50`): больше копий, copy_mb 88 против 56. В B.13 он выключен (`V5B_B8=0`).

## 6. `PLAY_B_EXPERIMENTAL_B13.cmd`

Значения по умолчанию:
- `V5B_B13=1`: `SWEEP_CAPPED_BACK_S=60`, `SEND_COPIED_RANGE=1`, `TAKE_SPLIT_FINE=1`, `REBAR_IDLE_MS=8000`;
- `V5B_B12=5` (новый вариант: B.12 без SUBMIT_SPLIT/OFF_LINE): `ALLOCATOR=system` (и в окружении, и через `--set`), `INPLACE_SYNC_ONLY=1`, `ASYNC_LAND=1`, `WAIT_RESIDENT=textures`, `PROCESS_HEAPS=1`;
- `V5B_B11=2`: `SWEEP_HELD_GRACE_S=10`, `SWEEP_CAPPED=1`, `KEEP_SIZED=0`. **Без** `ROOM_HEADROOM_MB=512` и **без** `TEXTURE_SOFT_MB=3072`;
- `V5B_B10=3`: только `SWEEP_IDLE_FLOOR_MS=8000`, **без** `WINDOW_GROW`;
- `V5B_B9=1`: `SLOT_EVICT_SAMPLED_KEEP=1`;
- `V5B_B8=0`.

Варианты:
- `V5B_B13=2`: только текстуры;
- `V5B_B13=3`: только CPU;
- `V5B_B13=4`: только новые колонки.

A/B (по умолчанию пусто):

| Переменная | Что включает |
|---|---|
| `V5B_KEEP_SHOWN=2` / `1` / `checked` | `VICTORY_KEEP_SHOWN` |
| `V5B_AHEAD=1` | `UPLOAD_AHEAD=1` + `UPLOAD_AHEAD_UNGATED=1` (32 MB) |
| `V5B_AHEAD=2` | `UPLOAD_AHEAD=1` с гейтом |
| `V5B_HEADROOM=1024` | `ROOM_HEADROOM_MB=1024` |
| `V5B_SPLIT=1` | `SUBMIT_SPLIT=1` + `OFF_LINE=1` |
| `V5B_B8=1`, `V5B_B12=1` | как раньше |

CSV: `logs\b13_<B13>_b12_<B12>_b11_<B11>_<время>_internal.csv` и `_monitor.csv`.

STABLE, B.11, B.12 и DIAGNOSTIC не меняются. `V5B_B13_SET` и `V5B_B13_AB` пусты, если переменные не заданы, и попадают только в командную строку B.13. Вариант `V5B_B12=5` новый, значения 1–4 остались прежними.

Предлагаемый порядок прогонов (тот же маршрут, 15 мин):
1. B.13 по умолчанию.
2. `set V5B_KEEP_SHOWN=2`: белое против кислоты.
3. `set V5B_B13=4`: тот же набор без B.13-флагов, чистая база для сравнения CPU-портов.

Что смотреть:
- `dxgi_vram_used_mb` против `_budget_mb` (должно быть под бюджетом), Streamline-предупреждения в логе;
- `b_small_refused_full` (должен почти не расти, когда VRAM под 97 %);
- `b_card_pauses` и `b_card_back_any`;
- `b_texpass_ms`;
- `copy_mb`, `copy_ms`, `cpu_submit_ms`, `page_faults_s`, `proc_ws_mb`.

## 7. Проверки

- `cargo check --workspace --tests --target x86_64-pc-windows-msvc`: **EXIT 0**, только прежние предупреждения (`ranged`, `loop_caps`). С `--features diagnostics` для `victory-gpu` тоже EXIT 0 (плюс прежнее `mb` в copystat).
- `VICTORY_TRANSLATOR = 7ff85b12…148f`; `crates/victory-shader` и `shader_cache.rs` без изменений; новых ключей в `KEYED` нет.
- Новые unit-тесты (Windows-target, компилируются в `cargo check --tests`):
  - `resource.rs`: `the_back_window_is_10_s_unless_set`, `late_returns_pause_the_rule_when_counted`;
  - `shadow.rs`: `the_range_look_picks_what_the_cut_keeps`, `only_mapped_windows_go_sooner_and_only_when_set`, `parts_cover_the_runs_exactly`;
  - `texture/ahead.rs`: `ungated_is_held_to_32_mib`;
  - `draw.rs`: `pass_times_add_up_and_keep_the_longest`;
  - `telemetry.rs`: заголовок, 161 колонка.
- Чистые функции этих тестов дополнительно прогнаны нативно (`rustc --test`): 7 из 7 ok.
- `.cmd` только ASCII.
