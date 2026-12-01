# FlowerShop 0.2 — Моя цветочная дача

Небольшая изометрическая 3D-игра для Windows на Godot и GDScript. Интерфейс на русском языке.

## Как играть

- WASD или стрелки — движение, колесо мыши — масштаб камеры, E — ближайшее действие.
- Выберите одно из трёх бесплатных семян. В стартовой теплице посадите, полейте и соберите цветок. У прилавка можно продать корзину, а кнопка «Из корзины на склад декора» переносит один цветок выбранного вида на склад.
- В магазине есть цветы, десять фикусов, мебель, декор, постройки и краски. Участок можно расширить дважды по 60 монет.
- B открывает обустройство. Выберите предмет на складе или нажмите на установленный предмет. ЛКМ размещает его, R поворачивает, ПКМ отменяет действие, Esc выходит из режима. WASD перемещает камеру. Для переноса растения между садом и комнатой воспользуйтесь складом.
- У двери стартового дома нажмите E или «Войти в дом». Дом имеет одну комнату. Стартовая теплица открыта со стороны дорожки. Купленные домики и теплицы служат уличными постройками с зарезервированной площадью.
- Для перекраски выберите купленную краску и часть предмета. Нажмите на установленный предмет и примените краску. Для стартового дома есть отдельная кнопка.
- Поливайте живой декор, чтобы он прошёл три стадии роста. В сухом состоянии рост останавливается. «Компактность» фиксирует текущую стадию. Склад хранит возраст и влажность.
- F5 сохраняет игру. Сохранение также происходит при изменениях, периодически и при закрытии окна.

## Сохранения Windows

Версия 0.2 хранит данные в `%APPDATA%\FlowerShop\0.2\game_save.dat`. Предыдущая запись хранится в `game_save.bak`. При первом запуске игра читает старый файл из `%APPDATA%\Godot\app_userdata\Flower Shop\game_save.dat` и записывает данные в папку 0.2.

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
