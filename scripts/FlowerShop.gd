extends Node3D

const Dacha := preload("res://scripts/Dacha.gd")
const Yard := preload("res://scripts/Yard.gd")
const FLOWERS := [
	{"name": "Тюльпан", "color": Color("#ed859b"), "seconds": 9.0, "price": 25},
	{"name": "Ромашка", "color": Color("#fff9df"), "seconds": 13.0, "price": 32},
	{"name": "Лаванда", "color": Color("#ab94ea"), "seconds": 17.0, "price": 40},
]
const COUNTER := Vector3(-3.2, 0, 0.9)
const REACH := 1.65

var yard := Yard.new()
var dacha := Dacha.new()
var marker: MeshInstance3D
var indicators: Array[Label3D] = []
var autosave := 0.0
var player: CharacterBody3D
var camera: Camera3D
var beds: Array[Dictionary] = [{}, {}, {}]
var bouquet: Array[int] = [0, 0, 0]
var focus := -1
var seeds: OptionButton
var balance: Label
var hint: Label
var notice: Label
var action: Button
var hint_refresh_time := 0.0
var inventory: PanelContainer
var inventory_rows: VBoxContainer
var inventory_notice: Label
var sale_confirmation: ConfirmationDialog
var pending_sale: Callable
var transplant_button: Button
var transplant_source: Dictionary = {}
var transplant_ficus := false


func _ready() -> void:
	add_child(yard)
	yard.build(COUNTER)
	player = yard.make_player()
	camera = Camera3D.new()
	add_child(camera)
	camera.set_orthogonal(16.0, 0.1, 100.0)
	camera.position = Vector3(15, 15, 15)
	camera.look_at(Vector3(0, 0.4, 0.3))
	add_child(dacha)
	dacha.setup(self)
	marker = yard._ball(self, Vector3.ZERO, Vector3(1.35, 0.07, 1.15), Color(1.0, 0.91, 0.57, 0.52))
	marker.hide()
	for index in beds.size():
		yard._sign(self, "", yard.bed_position(index) + Vector3.UP * 1.42)
		indicators.append(get_child(-1) as Label3D)
	_build_interface()
	if GameManager.load_game():
		_restore()
		_save()
	_refresh()


func _physics_process(delta: float) -> void:
	var direction := Vector2(
		_axis(KEY_D, KEY_A, KEY_RIGHT, KEY_LEFT),
		_axis(KEY_S, KEY_W, KEY_DOWN, KEY_UP)
	).limit_length()
	var right := camera.basis.x
	var down := Vector3(-camera.basis.z.x, 0, -camera.basis.z.z).normalized()
	var motion := right * direction.x - down * direction.y
	player.velocity = Vector3.ZERO if dacha.building or _overlay_open() else motion * 4.2
	player.move_and_slide()
	var edge: Vector2 = Vector2(4.7, 3.7) if dacha.room else dacha.extent() - Vector2(0.35, 0.35)
	player.position.x = clampf(player.position.x, -edge.x, edge.x)
	player.position.z = clampf(player.position.z, -edge.y, edge.y)
	if dacha.building:
		var shift := motion * delta * 2.0
		camera.position += shift
	else:
		var destination := Vector3(15, 15, 15) + player.position * 0.58
		camera.position = camera.position.lerp(destination, minf(delta * 4, 1.0))
	dacha.tick(delta)
	autosave += delta
	if autosave >= 12.0:
		autosave = 0.0
		_save()
	var next_focus := _nearby()
	if next_focus != focus:
		focus = next_focus
		_refresh()

	var growing := false
	for index in beds.size():
		var bed := beds[index]
		if advance_bed(bed, delta, dacha.starter_irrigation):
			growing = true
			_redraw(index)
			_save()
	if growing or dacha.focus >= 0 or not dacha.building:
		hint_refresh_time += delta
		if hint_refresh_time >= 0.25:
			hint_refresh_time = 0.0
			_refresh()


func _axis(positive: Key, negative: Key, arrow_positive: Key, arrow_negative: Key) -> float:
	return float(Input.is_physical_key_pressed(positive) or Input.is_physical_key_pressed(arrow_positive)) - float(Input.is_physical_key_pressed(negative) or Input.is_physical_key_pressed(arrow_negative))


func _overlay_open() -> bool:
	return inventory.visible or sale_confirmation.visible or dacha.shop.visible or dacha.design.visible or dacha.book.visible or dacha.purchase.visible


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.physical_keycode != KEY_ESCAPE:
		return
	if sale_confirmation.visible:
		sale_confirmation.hide()
	elif dacha.purchase.visible:
		dacha.purchase.hide()
	elif dacha.design.visible:
		dacha.design.hide()
	elif dacha.book.visible:
		dacha.book.hide()
	elif inventory.visible:
		inventory.hide()
	elif dacha.shop.visible:
		dacha.shop.hide()
	elif dacha.building:
		dacha.set_build(false)
	elif not transplant_source.is_empty():
		transplant_source = {}
		transplant_ficus = false
		notice.text = "Пересадка отменена."
	else:
		return
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _overlay_open():
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: camera.size = maxf(8.0, camera.size - 1.5)
			MOUSE_BUTTON_WHEEL_DOWN: camera.size = minf(30.0, camera.size + 1.5)
			MOUSE_BUTTON_LEFT:
				if dacha.building:
					dacha.click()
			MOUSE_BUTTON_RIGHT:
				if dacha.building:
					dacha.cancel()


func _unhandled_key_input(event: InputEvent) -> void:
	if not _overlay_open() and event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_B:
			dacha.set_build(not dacha.building)
			_refresh()
		elif event.physical_keycode == KEY_ESCAPE and dacha.building:
			dacha.set_build(false)
		elif event.physical_keycode == KEY_R and dacha.building:
			dacha.rotate_held()
		elif event.physical_keycode == KEY_E:
			interact()
		elif event.physical_keycode == KEY_F5:
			_manual_save()
		elif event.physical_keycode in [KEY_1, KEY_2, KEY_3]:
			seeds.select(event.physical_keycode - KEY_1)


func _nearby() -> int:
	if dacha.building:
		dacha.focus = -1
		return -1
	dacha.focus = dacha.nearest_plant(player.position)
	if dacha.room:
		if dacha.focus >= 0:
			return beds.size() + 1
		return beds.size() + 2 if player.position.z >= 2.8 else -1
	if player.position.distance_to(yard.fixed_point("home", Vector3(-4.5, 0, -0.3))) < 1.15:
		return beds.size() + 2
	var nearest := REACH
	var result := -1
	dacha.pot_focus = dacha.nearest_pot(player.position)
	if dacha.pot_focus >= 0:
		var cell: Vector2 = dacha.placed[dacha.pot_focus]["cell"]
		nearest = player.position.distance_to(Vector3(cell.x, 0, cell.y))
		result = beds.size() + 3
	for index in yard.BEDS.size():
		var distance := player.position.distance_to(yard.bed_position(index))
		if distance < nearest:
			nearest = distance
			result = index
	if dacha.focus >= 0:
		var plant_cell: Vector2 = dacha.placed[dacha.focus]["cell"]
		var gap := player.position.distance_to(Vector3(plant_cell.x, 0, plant_cell.y))
		if gap < nearest:
			nearest = gap
			result = beds.size() + 1
	if player.position.distance_to(yard.fixed_point("counter", COUNTER)) < nearest:
		return beds.size()
	return result


func interact() -> void:
	if _overlay_open():
		return
	if not transplant_source.is_empty():
		transplant()
		return
	var target := _nearby()
	if target < 0:
		return
	if target == beds.size() + 3:
		dacha.tend_pot(dacha.pot_focus)
	elif target == beds.size() + 2:
		dacha.toggle_room()
	elif target == beds.size() + 1:
		dacha.water(dacha.focus)
	elif target == beds.size():
		_open_inventory()
	else:
		_tend(target)
		_redraw(target)
	_refresh()


func _tend(index: int) -> void:
	beds[index] = tend_bed(beds[index])
	_save()


func tend_bed(bed: Dictionary) -> Dictionary:
	if bed.is_empty():
		var kind := seeds.selected
		notice.text = "Посадили семена. Теперь полейте их."
		return {"kind": kind, "watered": false, "remaining": FLOWERS[kind]["seconds"]}
	if not bed["watered"]:
		bed["watered"] = true
		notice.text = "Полили. Можно заняться соседними горшками."
	elif float(bed["remaining"]) <= 0.0:
		bouquet[int(bed["kind"])] += 1
		notice.text = "Цветок в корзине. Его можно продать у прилавка."
		return {}
	return bed


func advance_bed(bed: Dictionary, delta: float, irrigated: bool) -> bool:
	if bed.is_empty() or float(bed["remaining"]) <= 0.0:
		return false
	var was_dry := not bool(bed["watered"])
	if was_dry and not irrigated:
		return false
	bed["watered"] = true
	bed["remaining"] = maxf(0.0, float(bed["remaining"]) - delta)
	return was_dry or float(bed["remaining"]) == 0.0


func bed_stage(bed: Dictionary) -> int:
	if bed.is_empty():
		return 0
	if not bed["watered"]:
		return 1
	return 2 if float(bed["remaining"]) > 0 else 3


func transplant() -> void:
	if _overlay_open() or dacha.building:
		return
	var target := _nearby()
	if transplant_source.is_empty():
		var bed := focused_bed(target)
		transplant_ficus = target == beds.size() + 1 and dacha.focus >= 0 and not Dacha.Catalog.FLOWER_IDS.has(dacha.placed[dacha.focus]["id"])
		if transplant_ficus:
			bed = dacha.placed[dacha.focus]
		if bed.is_empty():
			return
		transplant_source = bed
		notice.text = "Подойдите к пустому новому горшку и нажмите E. Esc отменяет пересадку."
		_refresh()
		return
	if target != beds.size() + 3 or not focused_bed(target).is_empty():
		notice.text = "Для пересадки нужен пустой горшок в теплице."
		return
	var destination := dacha.pot_focus
	if transplant_ficus:
		transplant_decor(destination)
		return
	for index in beds.size():
		if is_same(beds[index], transplant_source):
			beds[index] = {}
			_redraw(index)
			finish_transplant(destination)
			return
	for index in dacha.placed.size():
		if is_same(dacha.placed[index].get("bed"), transplant_source):
			dacha.placed[index]["bed"] = {}
			dacha.redraw(index)
			finish_transplant(destination)
			return
	transplant_source = {}
	notice.text = "Исходное растение недоступно."


func transplant_decor(destination: int) -> void:
	var target: Dictionary = dacha.placed[destination]
	for index in dacha.placed.size():
		if not is_same(dacha.placed[index], transplant_source):
			continue
		var candidate := transplant_source.duplicate(true)
		candidate["cell"] = target["cell"]
		var radius := dacha.footprint(candidate) * 0.5
		if maxf(radius.x, radius.y) > 0.51:
			notice.text = "Для этого фикуса нужен горшок побольше."
			return
		var greenhouse := dacha.greenhouse_at(dacha.area(candidate))
		if greenhouse == -2 or greenhouse != dacha.greenhouse_at(dacha.area(target)):
			notice.text = "Для фикуса в этом горшке мало места."
			return
		for other in dacha.placed:
			if is_same(other, target) or is_same(other, transplant_source) or other.get("room", false) != dacha.room or other["id"] == "glasshouse":
				continue
			if dacha.area(candidate).grow(0.1).intersects(dacha.area(other)):
				notice.text = "Для фикуса в этом горшке мало места."
				return
		dacha.placed[destination] = candidate
		candidate["planter"] = target.get("paint", Dacha.Catalog.ITEMS["pot"][4])
		var previous_pot: Variant = transplant_source.get("planter")
		if previous_pot == null:
			dacha.placed.remove_at(index)
		else:
			dacha.placed[index] = {"id": "pot", "cell": transplant_source["cell"], "room": dacha.room, "paint": previous_pot}
		transplant_source = {}
		transplant_ficus = false
		dacha.rebuild()
		focus = -1
		dacha.focus = -1
		dacha.pot_focus = -1
		notice.text = "Фикус пересажен. Возраст, сорт и влажность сохранены."
		_save()
		_refresh()
		return
	transplant_source = {}
	transplant_ficus = false
	notice.text = "Исходное растение недоступно."


func finish_transplant(destination: int) -> void:
	dacha.placed[destination]["bed"] = transplant_source
	transplant_source = {}
	dacha.redraw(destination)
	notice.text = "Цветок пересажен. Рост и полив сохранены."
	_save()
	_refresh()


func focused_bed(target: int) -> Dictionary:
	if target >= 0 and target < beds.size():
		return beds[target]
	if target == beds.size() + 3 and dacha.pot_focus >= 0:
		return dacha.placed[dacha.pot_focus].get("bed", {})
	return {}


func _open_inventory() -> void:
	if sale_confirmation.visible:
		return
	if inventory.visible:
		inventory.hide()
		return
	dacha.set_build(false)
	dacha.shop.hide()
	dacha.book.hide()
	dacha.design.hide()
	inventory_notice.text = ""
	inventory.show()
	_refresh_inventory()


func _refresh_inventory() -> void:
	for child in inventory_rows.get_children():
		inventory_rows.remove_child(child)
		child.queue_free()
	var total := 0
	for kind in bouquet.size():
		var unit_price := int(FLOWERS[kind]["price"])
		var count := bouquet[kind]
		total += count * unit_price
		var label := "%s · %d × %d = %d монет" % [FLOWERS[kind]["name"], count, unit_price, count * unit_price]
		_inventory_label(label)
		var button := dacha.button(inventory_rows, "Продать 1 шт.", _confirm_sale.bind(
			"Продать «%s» за %d монет?" % [FLOWERS[kind]["name"], unit_price], _sell_flowers.bind(kind)))
		button.disabled = count == 0
	var all := dacha.button(inventory_rows, "Продать все цветы · %d монет" % total,
		_confirm_sale.bind("Продать всю корзину за %d монет?" % total, _sell_flowers.bind(-1)))
	all.disabled = total == 0
	_inventory_label("Фикусы · склад и участок")
	for records in [dacha.stock, dacha.placed]:
		for index in records.size():
			var item: Dictionary = records[index]
			var id := String(item["id"])
			if not Dacha.Catalog.PLANTS.has(id) or Dacha.Catalog.FLOWER_IDS.has(id):
				continue
			var phase := dacha.stage(item, item.get("age", 0.0))
			var price := _ficus_price(item)
			var location := ("В доме %s" if item.get("room", false) else "На участке %s") % item["cell"] if is_same(records, dacha.placed) else "На складе №%d" % (index + 1)
			var label := "%s · %s · %s · %d монет" % [dacha.item_name(id), location, ["Молодой", "Подросший", "Взрослый"][phase], price]
			dacha.button(inventory_rows, label, _confirm_sale.bind("Продать этот фикус?\n" + label,
				_sell_ficus.bind(records, index, item, price)))


func _inventory_label(value: String) -> void:
	var label := Label.new()
	label.text = value
	inventory_rows.add_child(label)


func _confirm_sale(question: String, operation: Callable) -> void:
	pending_sale = operation
	sale_confirmation.dialog_text = question
	sale_confirmation.popup_centered()


func _sell_flowers(kind: int) -> void:
	var earnings := 0
	var count := 0
	for index in bouquet.size():
		if kind >= 0 and index != kind:
			continue
		var amount := bouquet[index] if kind < 0 else mini(1, bouquet[index])
		earnings += amount * int(FLOWERS[index]["price"])
		count += amount
		bouquet[index] -= amount
	if count > 0:
		GameManager.add_money(earnings)
		GameManager.add_score(count * GameManager.SCORE_PER_SALE)
		notice.text = "Продано цветов: %d. Выручка: %d монет." % [count, earnings]
		_save()
		inventory_notice.text = notice.text
	_refresh_inventory()


func _ficus_price(item: Dictionary) -> int:
	return [11, 24, 42][dacha.stage(item, item.get("age", 0.0))]


func _sell_ficus(records: Array[Dictionary], index: int, expected: Dictionary, price: int) -> void:
	if index >= records.size() or not is_same(records[index], expected):
		return
	if is_same(records, dacha.placed) and expected.has("planter"):
		records[index] = {"id": "pot", "cell": expected["cell"], "room": expected.get("room", false), "paint": expected["planter"]}
	else:
		records.remove_at(index)
	dacha.cancel()
	dacha.rebuild()
	dacha.update_stock()
	GameManager.add_money(price)
	notice.text = "Фикус продан. Выручка: %d монет." % price
	focus = -1
	dacha.focus = -1
	_save()
	inventory_notice.text = notice.text
	_refresh_inventory()


func _redraw(index: int) -> void:
	var bed := beds[index]
	if bed.is_empty():
		yard.show_flower(index, 0, Color.WHITE)
	else:
		var stage := 1
		if bed["watered"]:
			stage = 2 if float(bed["remaining"]) > 0.0 else 3
		var kind := int(bed["kind"])
		yard.show_flower(index, stage, FLOWERS[kind]["color"], kind)


func _save() -> bool:
	var saved := GameManager.save_game({"beds": beds, "bouquet": bouquet, "dacha": dacha.snapshot()})
	if not saved:
		notice.text = "Не удалось сохранить игру."
	return saved


func _manual_save() -> void:
	if _save():
		notice.text = "Игра сохранена."


func _restore() -> void:
	var saved := GameManager.garden_save
	dacha.restore(saved.get("dacha", {}))
	var saved_beds: Variant = saved.get("beds", [])
	var saved_bouquet: Variant = saved.get("bouquet", [])
	for index in beds.size():
		if saved_beds is Array and index < saved_beds.size() and saved_beds[index] is Dictionary:
			var bed: Dictionary = saved_beds[index]
			var kind: Variant = bed.get("kind")
			if kind is int and kind >= 0 and kind < FLOWERS.size():
				var remaining: Variant = bed.get("remaining")
				if (remaining is float or remaining is int) and is_finite(float(remaining)):
					beds[index] = {
						"kind": kind,
						"watered": bed.get("watered") == true,
						"remaining": clampf(float(remaining), 0.0, FLOWERS[kind]["seconds"]),
					}
		if saved_bouquet is Array and index < saved_bouquet.size() and saved_bouquet[index] is int:
			bouquet[index] = maxi(0, saved_bouquet[index])
		_redraw(index)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		_save()


func _refresh() -> void:
	dacha.refresh_offer()
	dacha.refresh_irrigation()
	transplant_button.visible = not dacha.building and not _overlay_open() and (not transplant_source.is_empty() or not focused_bed(focus).is_empty() or (focus == beds.size() + 1 and dacha.focus >= 0 and not Dacha.Catalog.FLOWER_IDS.has(dacha.placed[dacha.focus]["id"])))
	transplant_button.text = "Пересадить сюда" if not transplant_source.is_empty() else "Пересадить растение"
	marker.visible = focus >= 0 and not dacha.building
	for index in beds.size():
		var bed := beds[index]
		indicators[index].position = yard.bed_position(index) + Vector3.UP * 1.42
		indicators[index].visible = not bed.is_empty() and not dacha.room and not dacha.building
		if not bed.is_empty():
			var left := ceili(float(bed["remaining"]))
			indicators[index].text = "Полить" if not bed["watered"] else ("%d с" % left if left > 0 else "Готово")
	if marker.visible:
		var point := yard.fixed_point("counter", COUNTER)
		if focus < beds.size():
			point = yard.bed_position(focus)
		elif focus == beds.size() + 1 and dacha.focus >= 0:
			var cell: Vector2 = dacha.placed[dacha.focus]["cell"]
			point = Vector3(cell.x, 0, cell.y)
		elif focus == beds.size() + 3 and dacha.pot_focus >= 0:
			var cell: Vector2 = dacha.placed[dacha.pot_focus]["cell"]
			point = Vector3(cell.x, 0, cell.y)
		elif focus == beds.size() + 2:
			point = Vector3(0, 0, 3.35) if dacha.room else yard.fixed_point("home", Vector3(-4.5, 0, -0.3))
		marker.position = point + Vector3.UP * 0.06
	var count: int = bouquet[0] + bouquet[1] + bouquet[2]
	balance.text = "%d монет    ·    Цветы в корзине: %d" % [GameManager.money, count]
	hint.text = "Режим обустройства · WASD перемещает камеру" if dacha.building else ("Цветочный дом · выход у края комнаты" if dacha.room else "Горшки в теплице · прилавок возле дома")
	action.text = "Действие"
	action.disabled = true
	if focus < 0:
		return
	if focus == beds.size() + 2:
		hint.text = "Дверь цветочного дома"
		action.text = "Выйти [E]" if dacha.room else "Войти [E]"
		action.disabled = false
		return
	if focus == beds.size() + 1 and dacha.focus >= 0:
		hint.text = dacha.plant_hint(dacha.focus)
		action.text = "Полить [E]"
		action.disabled = not dacha.can_water(dacha.focus)
		return
	if focus == beds.size():
		hint.text = "В корзине нет цветов для продажи" if count == 0 else "Прилавок у дома"
		action.text = "Открыть инвентарь [E]"
		action.disabled = false
		return
	var bed: Dictionary
	if focus == beds.size() + 3:
		if dacha.pot_focus < 0:
			return
		bed = dacha.placed[dacha.pot_focus].get("bed", {})
	else:
		bed = beds[focus]
	if bed.is_empty():
		hint.text = "Свободный горшок"
		action.text = "Посадить [E]"
		action.disabled = false
	else:
		var flower_name: String = FLOWERS[int(bed["kind"])]["name"]
		hint.text = flower_name
		if not bed["watered"]:
			action.text = "Полить [E]"
			action.disabled = false
		elif float(bed["remaining"]) > 0.0:
			hint.text = "%s · до цветения %d сек." % [flower_name, ceili(bed["remaining"])]
			action.text = "Растёт"
		else:
			action.text = "Собрать [E]"
			action.disabled = false


func _build_interface() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var screen := Control.new()
	layer.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := _panel(screen, false)
	var title := Label.new()
	title.text = "Моя цветочная дача"
	title.add_theme_font_size_override("font_size", 25)
	top.add_child(title)
	balance = Label.new()
	top.add_child(balance)
	var bottom := _panel(screen, true)
	hint = Label.new()
	bottom.add_child(hint)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bottom.add_child(row)
	var seed_label := Label.new()
	seed_label.text = "Семена"
	row.add_child(seed_label)
	seeds = OptionButton.new()
	for flower in FLOWERS:
		seeds.add_item(flower["name"])
	seeds.tooltip_text = "Семена для посадки"
	seeds.focus_mode = Control.FOCUS_NONE
	row.add_child(seeds)
	action = Button.new()
	action.pressed.connect(interact)
	action.focus_mode = Control.FOCUS_NONE
	row.add_child(action)
	transplant_button = dacha.button(row, "Пересадить цветок", transplant)
	var save_button := Button.new()
	save_button.text = "Сохранить"
	save_button.pressed.connect(_manual_save)
	save_button.focus_mode = Control.FOCUS_NONE
	row.add_child(save_button)
	notice = Label.new()
	notice.text = "В теплице ждут свободные горшки. Семена бесплатные."
	bottom.add_child(notice)
	var keys := Label.new()
	keys.text = "WASD / стрелки · движение    Колесо · камера    F5 · сохранить"
	keys.add_theme_font_size_override("font_size", 14)
	bottom.add_child(keys)
	dacha.make_interface(screen)
	dacha.button(top, "Инвентарь", _open_inventory)
	inventory = PanelContainer.new()
	screen.add_child(inventory)
	inventory.custom_minimum_size = Vector2(560, 420)
	inventory.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	inventory.position -= inventory.custom_minimum_size * 0.5
	var contents := VBoxContainer.new()
	inventory.add_child(contents)
	dacha.button(contents, "Закрыть [Esc]", inventory.hide)
	inventory_notice = Label.new()
	contents.add_child(inventory_notice)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contents.add_child(scroll)
	inventory_rows = VBoxContainer.new()
	inventory_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(inventory_rows)
	inventory.hide()
	sale_confirmation = ConfirmationDialog.new()
	sale_confirmation.title = "Подтверждение продажи"
	sale_confirmation.ok_button_text = "Продать"
	sale_confirmation.cancel_button_text = "Отмена"
	sale_confirmation.confirmed.connect(func(): pending_sale.call())
	screen.add_child(sale_confirmation)


func _panel(screen: Control, at_bottom: bool) -> VBoxContainer:
	var panel := PanelContainer.new()
	screen.add_child(panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#283c35f5")
	style.set_corner_radius_all(14)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	if at_bottom:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		panel.offset_left = 16
		panel.offset_bottom = -16
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	else:
		panel.position = Vector2(16, 16)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 5)
	panel.add_child(contents)
	return contents
