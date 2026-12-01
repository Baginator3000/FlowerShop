extends Node3D

const Catalog := preload("res://scripts/DachaCatalog.gd")
const LAND_COST := 60
const HOME := Rect2(-7.3, -4.95, 5.6, 4.1)
const GLASS := Rect2(1.05, -4.8, 5.9, 0.32)

var game
var stock: Array[Dictionary] = []
var placed: Array[Dictionary] = []
var models: Array[Node3D] = []
var land := 0
var building := false
var room := false
var room_origin := Vector3.ZERO
var held: Dictionary = {}
var home_colors: Dictionary = {}
var moving := -1
var ghost: MeshInstance3D
var ghost_material := StandardMaterial3D.new()
var grid: MeshInstance3D
var room_grid: ImmediateMesh
var yard_grid: ImmediateMesh
var terrain: Node3D
var focus := -1
var menu: VBoxContainer
var stock_list: OptionButton
var status: Label
var paint: OptionButton
var part: OptionButton
var room_button: Button
var room_shell: Node3D
var shop_category: OptionButton
var offers: OptionButton
var shop_text: Label
var buy_button: Button
var layout: VBoxContainer
var shop: VBoxContainer
var land_button: Button


func setup(owner_game) -> void:
	game = owner_game
	terrain = Node3D.new()
	add_child(terrain)
	grid = MeshInstance3D.new()
	add_child(grid)
	grid.hide()
	ghost = MeshInstance3D.new()
	var tile := BoxMesh.new()
	tile.size = Vector3(1, 0.035, 1)
	ghost.mesh = tile
	ghost.material_override = ghost_material
	add_child(ghost)
	ghost.hide()
	room_shell = Node3D.new()
	add_child(room_shell)
	game.yard._box(room_shell, Vector3(0, -0.09, 0), Vector3(10, 0.18, 8), Color("#e5c7a6"))
	game.yard._box(room_shell, Vector3(0, 0.8, -4), Vector3(10, 1.6, 0.15), Color("#e2af93"))
	game.yard._box(room_shell, Vector3(-5, 0.8, 0), Vector3(0.15, 1.6, 8), Color("#e2af93"))
	room_shell.hide()
	draw_land()


func extent() -> Vector2:
	return Vector2(13 + land * 4, 9 + land * 3)


func draw_land() -> void:
	for child in terrain.get_children():
		child.queue_free()
	var edge := extent()
	game.yard._box(terrain, Vector3(0, -0.31, 0), Vector3(edge.x * 2, 0.6, edge.y * 2), Color("#86aa72"))
	var lines := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#dce8ac")
	lines.surface_begin(Mesh.PRIMITIVE_LINES, material)
	for x in range(-int(edge.x), int(edge.x) + 1):
		lines.surface_add_vertex(Vector3(x, 0.045, -edge.y))
		lines.surface_add_vertex(Vector3(x, 0.045, edge.y))
	for z in range(-int(edge.y), int(edge.y) + 1):
		lines.surface_add_vertex(Vector3(-edge.x, 0.045, z))
		lines.surface_add_vertex(Vector3(edge.x, 0.045, z))
	lines.surface_end()
	yard_grid = lines
	room_grid = make_room_grid(material)
	grid.mesh = room_grid if room else yard_grid


func make_room_grid(material: Material) -> ImmediateMesh:
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES, material)
	for x in range(-5, 6):
		lines.surface_add_vertex(Vector3(x, 0.045, -4))
		lines.surface_add_vertex(Vector3(x, 0.045, 4))
	for z in range(-4, 5):
		lines.surface_add_vertex(Vector3(-5, 0.045, z))
		lines.surface_add_vertex(Vector3(5, 0.045, z))
	lines.surface_end()
	return lines


func set_build(active: bool) -> void:
	building = active
	cancel()
	layout.visible = active
	grid.visible = active
	grid.mesh = room_grid if room else yard_grid
	update_stock()


func toggle_room() -> void:
	var point: Vector3 = game.player.position
	if not room and Vector2(point.x, point.z).distance_to(Vector2(-4.5, -0.3)) > 1.15:
		game.notice.text = "Подойдите к двери цветочного дома."
		return
	set_build(false)
	room = not room
	game.player.collision_mask = 2 if room else 1
	room_button.text = "Выйти в сад" if room else "Войти в дом"
	if room:
		room_origin = point
		game.player.position = Vector3(0, 0, 3.2)
	else:
		game.player.position = room_origin
	for child in game.yard.get_children():
		if child == game.player or child is DirectionalLight3D or child is WorldEnvironment:
			continue
		if child is Node3D:
			child.visible = not room
	room_shell.visible = room
	terrain.visible = not room
	rebuild()


func cursor_cell() -> Vector2:
	var cursor := get_viewport().get_mouse_position()
	var camera: Camera3D = game.camera
	var point: Variant = Plane(Vector3.UP, 0).intersects_ray(camera.project_ray_origin(cursor), camera.project_ray_normal(cursor))
	if point is Vector3:
		return Vector2(point.x, point.z).snapped(Vector2(0.5, 0.5))
	return Vector2.ZERO


func footprint(item: Dictionary) -> Vector2:
	var id := String(item["id"])
	var size: Vector2
	if Catalog.PLANTS.has(id):
		var diameter := maxf(0.65, float(Catalog.PLANTS[id][3]) * 0.9)
		size = Vector2(diameter, diameter)
	else:
		size = Catalog.ITEMS[id][3]
	if int(item.get("rotation", 0)) % 2:
		return Vector2(size.y, size.x)
	return size


func area(item: Dictionary) -> Rect2:
	var size := footprint(item)
	return Rect2(Vector2(item["cell"]) - size / 2, size)


func placement_error(item: Dictionary) -> String:
	var edge := Vector2(5, 4) if room else extent()
	var bounds := area(item)
	if not Rect2(-edge + Vector2(0.2, 0.2), edge * 2 - Vector2(0.4, 0.4)).encloses(bounds):
		return "За границей участка"
	if room:
		if Catalog.ITEMS.get(item["id"], ["", ""])[1] == "Постройки":
			return "Постройкам нужно место в саду"
		if bounds.intersects(Rect2(-0.65, 1.65, 1.3, 2.35)):
			return "Оставьте проход к выходу"
	else:
		var obstacles := [HOME, GLASS, Rect2(-8.55, -4.95, 0.9, 0.9), Rect2(7.55, -4.75, 0.9, 0.9),
			Rect2(7.9, 3.35, 0.9, 0.9), Rect2(-7.75, 3.65, 0.9, 0.9), Rect2(1, -4.7, 0.25, 4.4), Rect2(6.7, -4.7, 0.25, 4.4),
			Rect2(-4.95, -1.1, 1.0, 3.15), Rect2(-4.1, 0.45, 1.85, 1.2), Rect2(1.3, -1.05, 5.3, 1.7)]
		for bed in game.yard.BEDS:
			obstacles.append(Rect2(Vector2(bed.x, bed.z) - Vector2(0.6, 0.48), Vector2(1.2, 0.96)))
		for obstacle in obstacles:
			if bounds.intersects(obstacle):
				return "Освободите постройку или проход"
	var player: Vector3 = game.player.position
	if bounds.grow(0.35).has_point(Vector2(player.x, player.z)):
		return "Здесь стоит персонаж"
	for index in placed.size():
		if index != moving and placed[index].get("room", false) == room and bounds.grow(0.42).intersects(area(placed[index])):
			return "Нужно больше места между предметами"
	return ""


func tick(delta: float) -> void:
	for index in placed.size():
		var item := placed[index]
		if not Catalog.PLANTS.has(item["id"]):
			continue
		var label: Label3D = models[index].get_node("WaterStatus")
		label.text = "Полить" if can_water(index) else ""
		if item.get("compact", false):
			continue
		var cap := float(Catalog.PLANTS[item["id"]][4])
		var age := float(item.get("age", 0.0))
		var growth := minf(delta, float(item.get("water", 0.0)))
		if growth <= 0 or age >= cap:
			continue
		item["age"] = minf(cap, age + growth)
		item["water"] = maxf(0, float(item["water"]) - growth)
		if stage(item, age) != stage(item, item["age"]):
			redraw(index)
	if building and not held.is_empty():
		held["cell"] = cursor_cell()
		var reason := placement_error(held)
		var size := footprint(held)
		var cell: Vector2 = held["cell"]
		ghost.position = Vector3(cell.x, 0.06, cell.y)
		ghost.scale = Vector3(size.x, 1, size.y)
		ghost_material.albedo_color = Color("#8bd081") if reason.is_empty() else Color("#dc7572")
		ghost.show()
		status.text = "ЛКМ · поставить" if reason.is_empty() else reason
	elif building:
		var hovered := hit(cursor_cell())
		status.text = item_name(placed[hovered]["id"]) + " · ЛКМ перенести" if hovered >= 0 else "Выберите предмет на складе или нажмите на него в саду."


func hit(cell: Vector2) -> int:
	for index in placed.size():
		if placed[index].get("room", false) == room and area(placed[index]).grow(0.2).has_point(cell):
			return index
	return -1


func click() -> void:
	if held.is_empty():
		moving = hit(cursor_cell())
		if moving >= 0:
			held = placed[moving].duplicate(true)
		return
	held["cell"] = cursor_cell()
	if not placement_error(held).is_empty():
		return
	held["room"] = room
	if moving >= 0 and Catalog.PLANTS.has(held["id"]):
		held["age"] = placed[moving].get("age", 0.0)
		held["water"] = placed[moving].get("water", 0.0)
	if moving >= 0:
		placed[moving] = held
	else:
		var source := int(held.get("source", -1))
		if source < 0 or source >= stock.size():
			cancel()
			return
		stock.remove_at(source)
		held.erase("source")
		placed.append(held)
	cancel()
	rebuild()
	update_stock()
	game._save()


func cancel() -> void:
	held = {}
	moving = -1
	ghost.hide()
	if stock_list != null:
		stock_list.select(0)


func store_held() -> void:
	if moving < 0:
		return
	var item := placed[moving].duplicate(true)
	item.erase("cell")
	item.erase("room")
	stock.append(item)
	placed.remove_at(moving)
	cancel()
	rebuild()
	update_stock()
	game._save()


func nearest_plant(position: Vector3) -> int:
	var distance := 1.7
	var result := -1
	for index in placed.size():
		var item := placed[index]
		if item.get("room", false) != room or not Catalog.PLANTS.has(item["id"]):
			continue
		var cell: Vector2 = item["cell"]
		var gap := Vector2(position.x, position.z).distance_to(cell)
		if gap < distance:
			distance = gap
			result = index
	return result


func stage(item: Dictionary, age: float) -> int:
	var duration := float(Catalog.PLANTS[item["id"]][4])
	return 2 if age >= duration else int(age >= duration * 0.46)


func plant_hint(index: int) -> String:
	var item := placed[index]
	var name_text := item_name(item["id"])
	if item.get("compact", false):
		return name_text + " · Компактный размер"
	var left := ceili(float(Catalog.PLANTS[item["id"]][4]) - float(item.get("age", 0.0)))
	if left <= 0:
		return name_text + " · Взрослое растение"
	if float(item.get("water", 0.0)) <= 0:
		return name_text + " · Нужен полив"
	return "%s · до зрелости %d сек." % [name_text, left]


func can_water(index: int) -> bool:
	var item := placed[index]
	return not item.get("compact", false) and stage(item, item.get("age", 0.0)) < 2 and float(item.get("water", 0.0)) <= 0


func water(index: int) -> void:
	if can_water(index):
		placed[index]["water"] = 25.0
		game._save()


func compact() -> void:
	var index := nearest_plant(game.player.position)
	if index >= 0:
		placed[index]["compact"] = not placed[index].get("compact", false)
		game._save()


func rebuild() -> void:
	for model in models:
		remove_child(model)
		model.queue_free()
	models.clear()
	for index in placed.size():
		models.append(null)
		redraw(index)


func redraw(index: int) -> void:
	if models[index] != null:
		remove_child(models[index])
		models[index].queue_free()
	var item := placed[index]
	var root := StaticBody3D.new()
	add_child(root)
	var cell: Vector2 = item["cell"]
	root.position = Vector3(cell.x, 0, cell.y)
	root.rotation.y = float(item.get("rotation", 0)) * PI / 2.0
	var id := String(item["id"])
	var size := footprint(item)
	if int(item.get("rotation", 0)) % 2:
		size = Vector2(size.y, size.x)
	var active: bool = item.get("room", false) == room
	root.visible = active
	root.collision_layer = (2 if room else 1) if active else 0
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, 1.3, size.y)
	collision.position.y = 0.65
	collision.shape = shape
	root.add_child(collision)
	models[index] = root
	if Catalog.PLANTS.has(id):
		plant_shape(root, id, stage(item, item.get("age", 0.0)))
		game.yard._sign(root, "", Vector3.UP * 1.95)
		root.get_child(-1).name = "WaterStatus"
		return
	var color := Color(item.get("paint", Catalog.ITEMS[id][4]))
	if id in ["cottage", "glasshouse"]:
		var glass := id == "glasshouse"
		var wall := Color(color, 0.55) if glass else color
		var roof := Color(item.get("roof", "#ad655b"))
		game.yard._box(root, Vector3(0, 0.12, 0), Vector3(size.x, 0.24, size.y), Color("#cba885"))
		for side in [-1, 1]:
			game.yard._box(root, Vector3(side * (size.x / 2 - 0.09), 1.0, 0), Vector3(0.18, 1.8, size.y), wall)
			var panel: MeshInstance3D = game.yard._box(root, Vector3(0, 2.04, side * size.y / 4), Vector3(size.x + 0.13, 0.1, size.y * 0.54), Color(roof, 0.63) if glass else roof)
			panel.rotation.x = side * 0.32
		game.yard._box(root, Vector3(0, 1.0, -size.y / 2 + 0.09), Vector3(size.x, 1.8, 0.18), wall)
		if not glass:
			game.yard._box(root, Vector3(0, 1.0, size.y / 2 - 0.09), Vector3(size.x, 1.8, 0.18), wall)
			game.yard._box(root, Vector3(0, 0.65, size.y / 2), Vector3(0.7, 1.3, 0.08), Color("#6a8975"))
	elif id == "pot":
		game.yard._ball(root, Vector3(0, 0.2, 0), Vector3(0.5, 0.4, 0.5), color)
		game.yard._ball(root, Vector3(0, 0.37, 0), Vector3(0.47, 0.08, 0.47), Color("#634d3c"))
	elif id == "lamp":
		game.yard._box(root, Vector3(0, 0.58, 0), Vector3(0.11, 1.16, 0.11), color)
		game.yard._ball(root, Vector3(0, 1.2, 0), Vector3(0.32, 0.36, 0.32), Color("#ffe4a3"))
	else:
		var height := 0.52 if id == "bench" else 0.84
		game.yard._box(root, Vector3(0, height, 0), Vector3(size.x, 0.12, size.y), color)
		for x in [-1, 1]:
			for z in [-1, 1]:
				game.yard._box(root, Vector3(x * size.x * 0.38, height / 2, z * size.y * 0.36), Vector3(0.12, height, 0.12), color.darkened(0.22))
		if id == "bench":
			game.yard._box(root, Vector3(0, 0.79, -0.31), Vector3(size.x, 0.33, 0.11), color)
		if id == "stand":
			game.yard._box(root, Vector3(0, 0.35, 0), Vector3(size.x, 0.1, size.y), color)


func plant_shape(root: Node3D, id: String, phase: int) -> void:
	var spec: Array = Catalog.PLANTS[id]
	var height: float = float(spec[3]) * [0.48, 0.73, 1.0][phase]
	var green := Color(spec[1])
	var accent := Color(spec[2])
	var habit: String = spec[5]
	game.yard._ball(root, Vector3(0, 0.18, 0), Vector3(0.53, 0.36, 0.53), Color("#bb795e"))
	game.yard._box(root, Vector3(0, 0.32 + height * 0.39, 0), Vector3(0.05, height * 0.78, 0.05), accent.darkened(0.3))
	if habit == "flower":
		for index in range(1 + phase * 2):
			var angle := index * 2.4
			var at := Vector3(cos(angle) * index * 0.045, height + 0.2 - index * 0.038, sin(angle) * index * 0.045)
			game.yard._ball(root, at, Vector3(0.22, 0.23 if id != "daisy" else 0.08, 0.22), green)
			if id == "daisy":
				game.yard._ball(root, at + Vector3.UP * 0.055, Vector3(0.075, 0.045, 0.075), Color("#f1bd42"))
		return
	if habit == "bonsai":
		game.yard._ball(root, Vector3(0, 0.48, 0), Vector3(0.31, 0.48, 0.23), Color("#9c7557"))
	var spread := height * (0.32 if habit in ["tree", "trailing", "bonsai"] else 0.22)
	var count := 4 + phase * (6 if habit in ["tree", "trailing"] else 3)
	for index in count:
		var angle := index * 2.4
		var tier := float(index) / float(count - 1)
		var y := 0.34 + height * lerpf(0.2, 0.8, tier)
		if habit == "tree" or habit == "bonsai":
			y = 0.31 + height * lerpf(0.55, 0.93, tier)
		elif habit == "trailing":
			y = 0.68 - tier * 0.44
		var at := Vector3(cos(angle) * spread, y, sin(angle) * spread)
		var broad := habit in ["rubber", "fiddle"]
		var leaf := Vector3(height * (0.34 if broad else 0.18), height * 0.065, height * (0.16 if broad else 0.13))
		var mesh: MeshInstance3D = game.yard._ball(root, at, leaf, accent if id in ["starlight", "tineke", "ruby"] else green.lerp(accent, tier * 0.55))
		mesh.rotation.y = -angle
		if id in ["starlight", "tineke", "ruby"]:
			game.yard._ball(mesh, Vector3(0, 0.03, 0), leaf * Vector3(0.69, 0.59, 0.63), green)
		if habit == "fiddle":
			game.yard._ball(root, at + Vector3(cos(angle), 0.01, sin(angle)) * 0.12, leaf * 0.8, green)




func make_interface(screen: Control) -> void:
	var panel := PanelContainer.new()
	screen.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	panel.offset_right = -16
	panel.offset_top = 16
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#283c35f5")
	style.set_corner_radius_all(14)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	menu = VBoxContainer.new()
	menu.custom_minimum_size.x = 275
	panel.add_child(menu)
	button(menu, "Обустройство [B]", func(): set_build(not building))
	button(menu, "Магазин", func(): shop.visible = not shop.visible)
	room_button = button(menu, "Войти в дом", toggle_room)
	land_button = button(menu, "Расширить участок · 60 монет", expand_land)
	shop = VBoxContainer.new()
	menu.add_child(shop)
	shop.hide()
	shop_category = OptionButton.new()
	for category in ["Растения", "Фикусы", "Мебель", "Декор", "Постройки", "Краски"]:
		shop_category.add_item(category)
	shop.add_child(shop_category)
	offers = OptionButton.new()
	shop.add_child(offers)
	shop_text = Label.new()
	shop.add_child(shop_text)
	buy_button = button(shop, "Купить", buy)
	offers.item_selected.connect(func(_index): refresh_offer())
	shop_category.item_selected.connect(func(_index): list_offers())
	list_offers()
	layout = VBoxContainer.new()
	menu.add_child(layout)
	layout.hide()
	stock_list = OptionButton.new()
	layout.add_child(stock_list)
	stock_list.item_selected.connect(select_stock)
	update_stock()
	button(layout, "Повернуть [R]", rotate_held)
	button(layout, "Убрать выбранное на склад", store_held)
	button(layout, "Отмена [ПКМ]", cancel)
	status = Label.new()
	status.custom_minimum_size.x = 275
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(status)
	paint = OptionButton.new()
	for color_name in Catalog.PAINTS:
		paint.add_item(color_name)
	layout.add_child(paint)
	part = OptionButton.new()
	part.add_item("Корпус / стены")
	part.add_item("Крыша")
	layout.add_child(part)
	button(layout, "Покрасить выбранное", repaint)
	button(layout, "Покрасить цветочный дом", repaint_home)
	button(menu, "Ближайшее растение · компактность", compact)
	button(menu, "Из корзины на склад декора", prepare_flower)


func button(parent: Control, label: String, callback: Callable) -> Button:
	var control := Button.new()
	control.text = label
	control.focus_mode = Control.FOCUS_NONE
	control.pressed.connect(callback)
	parent.add_child(control)
	return control


func prepare_flower() -> void:
	var kind: int = game.seeds.selected
	if game.bouquet[kind] <= 0:
		game.notice.text = "Сначала соберите выбранный цветок."
		return
	game.bouquet[kind] -= 1
	stock.append({"id": Catalog.FLOWER_IDS[kind], "age": 0.0, "water": 0.0})
	game.notice.text = "Цветок на складе. Выберите его в обустройстве."
	update_stock()
	game._save()


func rotate_held() -> void:
	if not held.is_empty():
		held["rotation"] = (int(held.get("rotation", 0)) + 1) % 4


func select_stock(index: int) -> void:
	cancel()
	if index > 0 and index <= stock.size():
		held = stock[index - 1].duplicate(true)
		held["source"] = index - 1
		stock_list.select(index)
		held["cell"] = cursor_cell()


func update_stock() -> void:
	stock_list.clear()
	stock_list.add_item("Склад · %d" % stock.size())
	for item in stock:
		stock_list.add_item(item_name(item["id"]))
		stock_list.set_item_disabled(stock_list.item_count - 1, Catalog.PAINTS.has(item["id"]))
	stock_list.select(0)


func item_name(id: String) -> String:
	if Catalog.PLANTS.has(id):
		return Catalog.PLANTS[id][0]
	return Catalog.ITEMS.get(id, [id])[0]


func list_offers() -> void:
	offers.clear()
	var category := shop_category.get_item_text(shop_category.selected)
	if category == "Растения" or category == "Фикусы":
		for id in Catalog.PLANTS:
			if Catalog.FLOWER_IDS.has(id) == (category == "Растения"):
				add_offer(id, item_name(id))
	elif category == "Краски":
		for id in Catalog.PAINTS:
			add_offer(id, id)
	else:
		for id in Catalog.ITEMS:
			if Catalog.ITEMS[id][1] == category:
				add_offer(id, item_name(id))
	offers.select(0)
	refresh_offer()


func add_offer(id: String, name_text: String) -> void:
	offers.add_item(name_text)
	offers.set_item_metadata(offers.item_count - 1, id)


func price(id: String) -> int:
	if Catalog.PAINTS.has(id):
		return 6
	if Catalog.PLANTS.has(id):
		return 14 if Catalog.FLOWER_IDS.has(id) else 22
	return Catalog.ITEMS[id][2]


func refresh_offer() -> void:
	var id := String(offers.get_selected_metadata())
	var cost := price(id)
	buy_button.disabled = GameManager.money < cost
	shop_text.text = "%d монет%s" % [cost, " · не хватает монет" if buy_button.disabled else ""]
	land_button.disabled = land >= 2 or GameManager.money < LAND_COST
	land_button.text = "Участок расширен до предела" if land >= 2 else "Расширить участок · 60 монет"


func buy() -> void:
	var id := String(offers.get_selected_metadata())
	if not GameManager.spend_money(price(id)):
		return
	stock.append({"id": id})
	if moving < 0:
		cancel()
	update_stock()
	game.notice.text = "Покупка на складе."
	game._save()


func expand_land() -> void:
	if land < 2 and GameManager.spend_money(LAND_COST):
		land += 1
		draw_land()
		set_build(building)
		game._save()


func repaint() -> void:
	if moving < 0:
		game.notice.text = "Выберите установленный предмет мышью."
		return
	var item := placed[moving]
	var id: String = item["id"]
	var paint_id := paint.get_item_text(paint.selected)
	if not Catalog.ITEMS.has(id) or (part.selected == 1 and id not in ["cottage", "glasshouse"]):
		game.notice.text = "Эту часть предмета нельзя покрасить."
		return
	for index in stock.size():
		if stock[index]["id"] == paint_id:
			item["roof" if part.selected == 1 else "paint"] = Catalog.PAINTS[paint_id]
			stock.remove_at(index)
			cancel()
			rebuild()
			update_stock()
			game._save()
			return
	game.notice.text = "Купите выбранную краску в магазине."


func repaint_home() -> void:
	var paint_id := paint.get_item_text(paint.selected)
	for index in stock.size():
		if stock[index]["id"] == paint_id:
			home_colors["roof" if part.selected == 1 else "wall"] = Catalog.PAINTS[paint_id]
			stock.remove_at(index)
			cancel()
			apply_home_colors()
			update_stock()
			game._save()
			return
	game.notice.text = "Купите выбранную краску в магазине."


func apply_home_colors() -> void:
	if home_colors.has("wall"):
		game.yard.home_wall.material_override.albedo_color = Color(home_colors["wall"])
		for wall in room_shell.get_children().slice(1):
			wall.material_override.albedo_color = Color(home_colors["wall"])
	if home_colors.has("roof"):
		for roof in game.yard.home_roof:
			roof.material_override.albedo_color = Color(home_colors["roof"])


func restore(data: Dictionary) -> void:
	land = clampi(int(data.get("land", 0)), 0, 2)
	if data.get("home_colors") is Dictionary:
		home_colors = data["home_colors"]
		apply_home_colors()
	for key in ["stock", "placed"]:
		var records: Variant = data.get(key, [])
		if not records is Array:
			continue
		for record in records:
			if not record is Dictionary or not record.get("id") is String:
				continue
			var id: String = record["id"]
			var valid_item := Catalog.ITEMS.has(id) or Catalog.PLANTS.has(id)
			if key == "stock" and (valid_item or Catalog.PAINTS.has(id)):
				stock.append(record)
			elif key == "placed" and valid_item and record.get("cell") is Vector2 and record["cell"].is_finite():
				placed.append(record)
	draw_land()
	rebuild()
	update_stock()
	refresh_offer()


func snapshot() -> Dictionary:
	return {"land": land, "stock": stock, "placed": placed, "home_colors": home_colors}
