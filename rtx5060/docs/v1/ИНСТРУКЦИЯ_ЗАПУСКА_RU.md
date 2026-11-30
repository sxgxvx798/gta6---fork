# Инструкция по запуску — PROJECT VICTORY RTX 5060 LOW MEMORY

Эта сборка специально оптимизирована для ноутбука **GIGABYTE GAMING A16 3VH**:
- **CPU**: AMD Ryzen 7 260 (8C/16T Zen 4 — сборка скомпилирована с `-C target-cpu=native` + ThinLTO)
- **GPU**: NVIDIA GeForce RTX 5060 Laptop GPU, **8 ГБ GDDR7** (драйвер `621.40`)
- **RAM**: **16 ГБ DDR5-5600** + 32 ГБ файл подкачки на диске `G:`

---

## Совместимость с существующим кэшем шейдеров

- Сборка сохраняет **100% идентичный отпечаток транслятора шейдеров** (`VICTORY_TRANSLATOR = b1d978cbe090b465e32f28bef3e7adce17e400d38600b1942814621d2daf7c89`), что и оригинальный `G:\gta\moxya\victory.exe`.
- Все лаунчеры используют ваш существующий кэш `%LOCALAPPDATA%\VIctory\cache-lowend`.
- **Повторная 46-минутная предкомпиляция шейдеров НЕ требуется.**
- Оригинальная папка `G:\gta\moxya`, сохранения и настройки `F1` не изменялись.

---

## Готовые профили запуска (`G:\gta\VICTORY_5060_BUILD`)

| Файл | Режим | Для чего подходит |
|---|---|---|
| **`PLAY_STABLE.cmd`** | Series S (`540p → 1080p` DLSS Performance) + **DLSS FG 2X**, лимит 30 real FPS (~60 displayed) | **Основной рекомендуемый режим.** Максимальная стабильность в открытом мире на 16 ГБ RAM / 8 ГБ VRAM без `E_OUTOFMEMORY` и вылетов. |
| **`PLAY_PERFORMANCE.cmd`** | Series S (`540p → 1080p` DLSS Performance) + **DLSS FG 2X**, лимит 60 real FPS, `VICTORY_CARD_BUFFERS_MB=1280`, `VICTORY_STAGING_NO_ZERO=1` | Максимальный настоящий FPS при сохранении нормального качества изображения и защиты VRAM. |
| **`PLAY_DLSS_3X.cmd`** | Series S (`540p → 1080p` DLSS Performance) + **DLSS Multi Frame Generation 3X**, лимит 30 real FPS (~90 displayed) | Плавная картинка с MFG 3X на RTX 5060: снижен потолок текстур (2816 МБ / 74% DXGI бюджета), чтобы оптический поток 3X не выходил за 8 ГБ VRAM. |
| **`PLAY_FSR3_FALLBACK.cmd`** | Series S (`540p → 1080p` DLSS Performance) + **AMD FSR 3 FG 2X**, лимит 30 real FPS | Запасной режим с альтернативной генерацией кадров FSR 3 (при проблемах со Streamline FG). |
| **`PLAY_DIAGNOSTIC.cmd`** | Как `PLAY_STABLE.cmd` + `VICTORY_LOG=info` + встроенный `VICTORY_TELEMETRY_CSV` + внешний монитор RAM/VRAM | Диагностика, сбор CSV и логов в папку `G:\gta\VICTORY_5060_BUILD\logs\`. |

---

## Важные особенности запуска

1. **Первый запуск нового `victory.exe` с DLSS Frame Generation**:
   - При первом запуске новой сборки с `VICTORY_FRAMEGEN=1` транслятор может выполнить одноразовый автоматический прогревочный перезапуск через 20 секунд после входа в игру (это защищает от бага Streamline с ограничением 14 FPS на первом запуске нового бинарника). Дайте игре перезапуститься один раз — все последующие запуски пойдут сразу на полной скорости.
2. **Независимость профилей от `victory-settings.txt`**:
   - Все `.cmd` лаунчеры передают новый флаг `--no-menu-override`, поэтому сохранённые ранее настройки меню `F1` не перезаписывают выбранный вами профиль.
   - Если хотите, чтобы правки из меню `F1` сохранялись между запусками — просто уберите `--no-menu-override` из нужного `.cmd` файла.
3. **Горячие клавиши в игре**:
   - `F1` — меню настроек VIctory.
   - `F3` — встроенная панель статистики (FPS, VRAM).
   - `Enter` — кнопка `A` (вход с титульного экрана), `Esc` — меню (Start).
4. **Рекомендации перед запуском на 16 ГБ RAM / 8 ГБ VRAM**:
   - Закройте тяжёлые браузеры (Chrome/Edge/Firefox) и оверлеи, занимающие 1–2 ГБ VRAM и 2–4 ГБ ОЗУ.
   - Не запускайте два экземпляра `victory.exe` одновременно.

---

## Мониторинг памяти и автоматический подбор параметров

- **Отдельный монитор памяти и GPU** (`tools\victory_monitor.ps1`):
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File "G:\gta\VICTORY_5060_BUILD\tools\victory_monitor.ps1" -OutCsv "G:\gta\VICTORY_5060_BUILD\logs\my_run.csv" -StopOnExit
  ```
- **Автоматический прогон и сравнение профилей** (`tools\auto_tune.ps1`):
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File "G:\gta\VICTORY_5060_BUILD\tools\auto_tune.ps1" -DurationSec 120
  ```
- **Воспроизводимый бенчмарк одного профиля** (`tools\run_benchmark.ps1`):
  См. параметры внутри скрипта; сохраняет `monitor.csv`, `internal_telemetry.csv`, лог VIctory и `summary.json`.
