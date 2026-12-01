# B.17: открытые проблемы V5B, порты из PR и форков

Ветка `victory-5060-v5b`, PR #2 (draft, не мержить). База: trustno1 `e1251c31`.
Хэш транслятора не изменился: `7ff85b12936e93f69f07941fe030b7a316b1232d759aaa2e34b8644d6964148f`.
`crates/victory-shader` и `shader_cache.rs` не тронуты (`git diff 1f97a1df` пуст), поэтому `cache-v5b` остаётся валидным.

Каждое изменение B.17 включается только своим флагом, по умолчанию всё выключено.
`PLAY_B_STABLE`, `PLAY_B_DIAGNOSTIC` и `PLAY_B_EXPERIMENTAL_B11..B16` ведут себя как раньше.
Где порт трогал общий путь, при выключенном флаге работает прежний код (подробности в разделе 4).

Полевых логов B.15 и B.16 пока нет. Все цифры ниже принадлежат авторам портов, источник указан у каждой. На RTX 5060 они не измерялись.

---

## 1. Что сделано

| # | Флаг (`=1`, если не сказано иное) | Откуда | Какую проблему решает | Колонки CSV |
|---|---|---|---|---|
| 1 | `VICTORY_TEXTURE_ROWS` | upstream PR #4808 | Текстура, в которую игра пишет страницу за страницей, раньше заново детайлилась и копировалась на карту целиком: 64 КиБ записи стоили 16 МиБ. Теперь детайлятся и копируются только строки блоков, которые попали в записанные страницы. Если изменилось больше ¾ текстуры, она обновляется целиком, как раньше. Цель: `tex_ms`, `b_texpass_*`, `copy_mb`. | `b_rows_refreshes`, `b_rows_read_mb`, `b_rows_whole`, `b_rows_copies`, `b_rows_left_mb` |
| 2 | `VICTORY_TEXTURE_BLIND_ONCE` | aspect a1ace7d91 ← foxhound 3ec2d19 | «Горячая» охраняемая текстура хешировалась при каждой проверке, а их около 28 за кадр (по одной на каждый список). Теперь, если слепой хеш уже ничего не нашёл в этом кадре, повторные проверки до конца кадра пропускаются. Перенос адаптирован: в нашей базе нет turn back-off, cooling и look-behind. | `b_blind_once_skipped` |
| 3 | `VICTORY_COPY_MIPS_FIX` | turing 61d03c1f6 | Копия между двумя мипами или слоями **одной** текстуры читала источник, пока вся текстура стояла в COPY_DEST, а D3D12 это запрещает: результат зависит от драйвера. Теперь на время копии читаемый мип переводится в COPY_SOURCE и сразу возвращается. Кандидат на «неправильные цвета вдали» и на мусор в мипах. | `b_copy_mips_fixed` |
| 4 | `VICTORY_HEAPS_BOTH` | upstream PR #4806 | Если запасную кучу дескрипторов не удалось создать, root signature привязывалась с одной кучей, и повторная попытка была только при смене куч игры. Теперь такой draw пропускается, а кучи пробуются заново на следующем. | `b_heaps_both_skipped` |
| 5 | `VICTORY_SWEEP_WEAK` | linko 1361964fa ← VIctory-NVIDIA-Lite 0aca5809 | Проход по буферным слотам куч держал копии через `Arc`. Куча, которую после смены сцены больше не обходят, удерживала свои окна в shared GPU memory. По замеру linko это 4+ ГБ на ноутбуке с 16 ГБ после загрузочных экранов. Теперь ссылки слабые. | `b_sweep_weak_gone` |
| 6 | `VICTORY_L0_SLOT_EVICT` | linko 6764f394d ← VIctory-NVIDIA-Lite 0673ea2d, 9fa00968, 5731c480 | При давлении на shared memory (вход от 78 % бюджета, выход ниже 70 %) или на RAM слоты, которые одни удерживают простаивающее окно, сбрасываются в null. Следующий sweep отпускает окно, а когда его снова читают, слот пересоздаётся. По замеру linko (вместе с п. 5) shared на загрузочном экране упал с 6,6 до 4,9 ГБ. За один sweep отпускается не больше 256 МиБ. | `b_l0_windows`, `b_l0_mb`, `b_l0_slots`, `b_l0_sweeps`, `b_shared_pressured` |
| 7 | `VICTORY_POOL_BEST_FIT` | enhanced ea0af1a2c ← foxhound 47bd47b7 (PR #54) | Пул текстур ставил кусок в первую подходящую дыру, поэтому мелкие куски резали большие свободные диапазоны, а мелкие дыры не сливались. По замеру автора на RTX 4070 SUPER в блоках простаивало 1,1–1,9 ГБ. Теперь кусок встаёт в самую тесную подходящую дыру, и блоки чаще освобождаются целиком. | нет, смотреть `vram_used_mb` и `b_pool_widest_free_mb` |
| 8 | `VICTORY_TAKE_BLOCKS` | aspect e01358416 ← mandy 6d0ba44, d920d85 | Записанная страница копии в памяти карты уходила на карту целиком. Теперь она сравнивается с CPU-стороной по 4 КиБ, и уходят только изменившиеся блоки. По замеру автора (RTX 4060 Ti): 27 → 10 МБ за кадр по шине, медиана кадра −1,69 мс. В A/B aspect на его дереве: −0,39 ± 0,67 мс. | `b_take_blocks_pages`, `b_take_blocks_same_mb` |
| 9 | `VICTORY_SLOTS_BESIDE` | aspect 4de7a949c ← Yuk1 1e7af4c | Динамические слоты списка возвращались на потоке сабмита, под замком кучи, который берут и потоки записи. Теперь их возвращает отдельный поток `victory-slots` (очередь на 8 списков); если очередь полна, возврат идёт как раньше. Слоты возвращаются только позже, раньше никогда. По замеру автора на RTX 3080: 3,77 → 2,12 мс за кадр. В A/B aspect: −0,71 ± 0,70 мс. | `b_slots_beside`, `b_slots_inline` |
| 10 | `VICTORY_FLUSH_INLINE_KB=<n>` | turing 4f7b86b79 | Флаш обновлений в несколько КиБ дольше будил шесть помощников и ждал их, чем делал саму работу. Теперь флаш меньше n КиБ выполняется на вызывающем потоке, а выше будит одного помощника на каждый МиБ. | `b_flush_inline` |
| 11 | аудит B.16 | наш | Массив `LAND_BEFORE` в telemetry имел жёсткий размер вместо `land::stat::COUNT`. | нет |

Всего 243 колонки (было 224). Все новые колонки считаются с начала запуска.

## 2. Что проверено и не взято (с причиной)

| Кандидат | Решение |
|---|---|
| #3832 (ограничить повторы очереди при полной карте) | **Не нужен.** Он чинит бесконечные удержания (`due = u64::MAX`), а у нас удержание всегда `frame + most` (`draw.rs`, `Told::Held(frame + most)`). Проблемы, которую он решает, в нашей базе нет. |
| turing 378de5273 (UAV-барьеры card_steps) | **Не нужен.** Он возвращает барьер, который снял Gemini 9b35db39 в дереве turing. У нас этот барьер уже есть (`card_steps.rs`, `sources ∪ dests ∪ later`). |
| #3943 (`memory::ready` без замка) | **Отложен.** 1 762 строки параллельного кода (поколения, вне замка) в пути RT-структур, и upstream не прячет его за флагом. В логе уже есть строка «title memory by address: …», где видно время `ready`. Если в полевом логе это заметная доля кадра, сделаем B.18. |
| #4794 (BatchPrune, ListPipelineManifest) | **Отложен.** По замеру автора на 4090 refreshes стоят 9,2 мс за кадр. Но порт 4 321 строки даёт 15 отклонённых кусков в `host.rs`: у нас другая форма `Batch.refreshes` (после B.16 `REFRESH_APART`). Плюс правки по умолчанию в `watch.rs` и `card_steps.rs`. Нужен полевой `b_sub_*`/`copy_ms`, чтобы понять, стоит ли. |
| aspect 92b31decb (`DETILE_BANDS`) | **Отложен.** Он меняет `Layout::walk` в `victory-formats`, ту же функцию, что и #4808. Сначала нужен полевой результат `TEXTURE_ROWS`. |
| aspect f6fbae830 (`D3D12_BACKGROUND=world`) | Вместо порта взят A/B на базовом `VICTORY_D3D12_BACKGROUND=0`: `V5B_D3D12_BACKGROUND=0`. |
| `WAIT_RESIDENT=textures` (upstream 275044b) | Уже есть в базе. Добавлен A/B `V5B_WAIT_RESIDENT=textures`: у aspect +0,5 fps (−0,2…1,3). |
| renderlab 5a65e55b0 (`FILL_TITLE_FILLS`, `INPLACE_GPU_*`, `CARD_COPY_MIRRORS`) | Не взят: этих механизмов в нашей базе нет, это отдельная ветка renderlab. `LEGACY_SHORT` меняет транслятор, а это запрещено. |
| enhanced 634f20d78 (пробуждение по пайплайну) | Не взят: помогает только пока строятся пайплайны, а с тёплым кэшем это редкость. |

## 3. Как запускать

`PLAY_B_EXPERIMENTAL_B17.cmd`. По умолчанию `V5B_B17=all` поверх умолчаний B.16 (`V5B_B16=all`, `V5B_B15=1` и т. д.).

| Режим | Что включает |
|---|---|
| `V5B_B17=all` | P1 + P2 + P3 |
| `V5B_B17=1` | P1 текстуры: `TEXTURE_ROWS`, `TEXTURE_BLIND_ONCE`, `COPY_MIPS_FIX`, `HEAPS_BOTH` |
| `V5B_B17=2` | P2 память: `SWEEP_WEAK`, `L0_SLOT_EVICT`, `POOL_BEST_FIT` |
| `V5B_B17=3` | P3 CPU: `TAKE_BLOCKS`, `SLOTS_BESIDE`, `FLUSH_INLINE_KB=64` |
| `V5B_B17=none` | ничего, только новые колонки |
| `V5B_B16=none` | B.17 без B.16, чтобы различить их вклад |

A/B по одному против умолчания: `V5B_WAIT_RESIDENT=textures`, `V5B_D3D12_BACKGROUND=0`, `V5B_FLUSH_INLINE_KB=256`.
Чтобы выключить один флаг P обратно: `V5B_TEXTURE_ROWS=0`, `V5B_BLIND_ONCE=0`, `V5B_SWEEP_WEAK=0`, `V5B_L0_EVICT=0`, `V5B_TAKE_BLOCKS=0`.
Зелёные объекты по-прежнему проверяются через `V5B_CARD_STEPS=1` из B.16.

Порядок полевого теста, если время есть только на 2–3 запуска:
1. `PLAY_B_EXPERIMENTAL_B17.cmd` как есть (all).
2. Если есть зависание или артефакты: `set V5B_B17=1`, затем `2`, затем `3`, чтобы найти группу.
3. Если всё стабильно: `set V5B_CARD_STEPS=1` для зелёных объектов.

Что сравнивать с B.16:
- `rendered_fps`, `cpu_submit_ms`, `copy_ms`, `copy_mb`, `tex_ms`, `b_texpass_*`;
- `proc_private_mb`, `shared_used_mb`, `vram_used_mb`;
- отличны ли от нуля новые `b_*` (флаг действительно сработал).

## 4. Гарантии «по умолчанию ни байта»

- **#4808.** `texture_rows()` = `asked_for!("VICTORY_TEXTURE_ROWS")`. Без флага:
  - проверка идёт по прежней ветке `writes_since` (код скопирован дословно);
  - `copy_plan` не зовётся (`plan = None`, тот же `CopyTextureRegion(…, 0, 0, 0, …, None)`);
  - в `defer_host` и в прологе прежний `dirty.store(false)` и `claim_upload`;
  - `detile` ставит `dirty` как раньше;
  - `row_parts` не считается;
  - `GetCopyableFootprints` получает `None` для `row_bytes`, как раньше;
  - в `victory-formats` у `walk` появился параметр `ys`, но при `None` это `0..m.height`, тот же цикл (88/88 тестов `victory-formats` проходят нативно, включая новые построчные).
- **TAKE_BLOCKS.** `take_landed(…, false)` даёт `noted = landed`, ровно как было. Условие в `take` то же, переставлены только чистые чтения.
- **FLUSH_INLINE_KB.** Без значения `flush_helpers` возвращает `usize::MAX`, а `helpers.min(wide_threads())` равно прежнему `wide_threads()`. Сумма байт считается лениво, только при заданном пороге.
- **SWEEP_WEAK.** Без флага в `SweepRef::Strong` лежит тот же `Arc`. Цикл берёт `&Arc` без клонирования.
- **POOL_BEST_FIT.** `take` вызывает `take_with(…, false)`, то есть прежний first-fit.
- **BLIND_ONCE, COPY_MIPS_FIX, HEAPS_BOTH, L0_SLOT_EVICT, SLOTS_BESIDE.** Все ранние выходы и барьеры стоят под флагом. Без флага пишется только поле `blind_still`, которое никто не читает.

## 5. Проверки

- `cargo check --workspace --tests --target x86_64-pc-windows-msvc`: EXIT 0, хэш `7ff85b12…`. Предупреждения только прежние (`ranged`, `loop_caps`).
- `cargo check -p victory-gpu --features diagnostics --tests --target x86_64-pc-windows-msvc`: EXIT 0. Предупреждения только прежние (`mb`, `ranged`).
- `git diff --quiet 1f97a1df -- crates/victory-shader crates/victory-gpu/src/shader_cache.rs`: без изменений.
- Нативные тесты:
  - `victory-formats` (cargo test, Linux): 88 passed, включая построчный детайлинг #4808 против целого.
  - `b17.rs` (чистые функции скопированы из исходников): 7/7. Покрыты `Changed`, `written_ranges`, `row_plan` и `rows_in`, `blind_still_this_frame`, давление shared и выбор жертв L0, `helpers_for`, best-fit пула плюс 5 000 случайных take/give без перекрытий и с возвратом к целому блоку.
- Тесты в крейте (компилируются для Windows): `row_tests` (#4808), `b17_blind_once_tests`, `b17_shown_tests`, `b17_shared_tests`, `only_the_blocks_the_title_changed_go_up`, `a_small_piece_takes_the_tightest_hole`, `helpers_for_*`, `inline_flush_*`, колонки telemetry 224/230/235/239/242.

## 6. Обход форков за 1 декабря

`fork_heads` 355 голов, 10 050 тем коммитов. Новых коммитов с момента B.16 71 (aspect, enhanced, linko, reloaded, renderlab, rtx3070, turing, vicelite). Разобраны все, что касаются текстур, памяти, CPU-сабмита и корректности. Что взято и что нет, перечислено в разделах 1–2.
