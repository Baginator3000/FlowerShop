# FlowerShop 0.3 — Цветочная мастерская

Изометрическая 3D-игра для Windows на Godot и GDScript. Интерфейс на русском языке.

## Как играть

- WASD или стрелки — движение, колесо мыши — масштаб камеры, E — ближайшее действие. F5 сохраняет игру.
- В магазине выберите категорию и товар. На карточке видны модель, цена за штуку, количество и сумма. Покупка поступает на склад после подтверждения.
- B открывает строительство. ЛКМ выбирает и ставит предмет, R поворачивает, ПКМ отменяет действие, Esc закрывает режим. Стартовые дом, теплицу и прилавок можно переносить бесплатно. Инструмент «Дорожки» добавляет или удаляет плитку щелчком.
- Поставьте новую теплицу, а затем горшок внутри неё. Выберите семена, посадите, полейте и соберите цветок. Автополив покупается отдельно внутри каждой теплицы за 35 монет и действует во время игры.
- Чтобы пересадить растение, подойдите к нему и нажмите «Пересадить растение». Подойдите к пустому покупному горшку и нажмите E. Esc отменяет пересадку. Обычный горшок подходит для цветов и компактных видов фикуса.
- В инвентаре видна выручка по видам. Можно продать один цветок, всю корзину или отдельный фикус. Цена фикуса зависит от стадии роста. «Из корзины на склад декора» переносит один цветок выбранного вида на склад.
- В дизайне выберите постройку или мебель, примерьте цвета и проверьте сумму. Купленные банки используются первыми. Изменения вступают в силу после оплаты и применения.
- В справочнике 13 растений. Три вида цветов открыты сразу, фикусы отмечаются открытыми после приобретения.
- Игра сохраняется при изменениях, периодически и при закрытии окна.

## Сохранения Windows

Версия 0.3 записывает данные в `%APPDATA%\FlowerShop\0.3\game_save.dat` и хранит предыдущую запись в `game_save.bak`. При первом запуске она читает основное сохранение или резервную запись 0.2 из `%APPDATA%\FlowerShop\0.2`. Обе записи 0.2 остаются доступны версии 0.2.

## Сборка для Windows x64

Установите [Godot 4.7.2 Standard](https://godotengine.org/download/archive/4.7.2-stable/) и официальные шаблоны экспорта той же версии. Из корня проекта в PowerShell:

```powershell
$godot = 'C:\path\to\Godot_v4.7.2-stable_win64_console.exe'
New-Item -ItemType Directory -Force ..\builds | Out-Null
& $godot --headless --path . --editor --import
if ($LASTEXITCODE -ne 0) { throw 'Godot import failed' }
& $godot --headless --path . --export-release 'Windows x64' ../builds/FlowerShop.exe
if ($LASTEXITCODE -ne 0) { throw 'Godot export failed' }
```

Данные игры встроены в EXE. Для запуска Godot не нужен.

## Ботанические референсы

Силуэты и окраска стилизованы. Размеры и время роста подобраны для игры.

- Эластика Робуста, Тинеке, Руби и Бургунди · [RHS Robusta](https://www.rhs.org.uk/plants/70444/ficus-elastica-robusta/details), [RHS Tineke](https://www.rhs.org.uk/plants/304267/ficus-elastica-tineke-v/details), [NC State Ficus elastica](https://plants.ces.ncsu.edu/plants/ficus-elastica/), [Missouri Botanical Garden Burgundy](https://plantfinder.mobot.org/PlantFinderDetails.aspx?taxonid=245739).
- Бенджамина и Старлайт · [RHS Ficus benjamina](https://www.rhs.org.uk/plants/7197/ficus-benjamina/details), [RHS Starlight](https://www.rhs.org.uk/plants/97233/ficus-benjamina-starlight-v/details).
- Лирата, Гинсенг, Одри и Пумила · [NC State Lyrata](https://plants.ces.ncsu.edu/plants/ficus-lyrata/), [RHS Ginseng](https://www.rhs.org.uk/plants/304261/ficus-microcarpa-ginseng/details), [NC State Benghalensis](https://plants.ces.ncsu.edu/plants/ficus-benghalensis/), [NC State Pumila](https://plants.ces.ncsu.edu/plants/ficus-pumila/).
