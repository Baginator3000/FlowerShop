extends Node3D

const Catalog := preload("res://scripts/DachaCatalog.gd")
const LAND_COST := 60
const FIXED_NAMES := {"home": "Цветочный дом", "starter_glass": "Стартовая теплица", "counter": "Прилавок"}
const FIXED_BOUNDS := {
	"home": Rect2(-2.8, -2.05, 5.6, 4.1),
	"starter_glass": Rect2(-2.95, -2.25, 5.9, 4.5),
	"counter": Rect2(-0.92, -0.4, 1.84, 0.8),
}
const FIXED_PASSAGES := {
	"home": Rect2(-0.55, 2.0, 1.1, 2.4),
	"starter_glass": Rect2(-2.55, 2.2, 5.1, 1.25),
	"counter": Rect2(-0.78, -1.32, 1.56, 2.64),
}
const GARDEN_OBSTACLES := [
	Rect2(-8.55, -4.95, 0.9, 0.9), Rect2(7.55, -4.75, 0.9, 0.9),
	Rect2(7.9, 3.35, 0.9, 0.9), Rect2(-7.75, 3.65, 0.9, 0.9),
	Rect2(-8.2, -6.13, 16.4, 0.26),
]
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
var moving_fixed := ""
var ghost: MeshInstance3D
var ghost_material := StandardMaterial3D.new()
var grid: MeshInstance3D
var room_grid: ImmediateMesh
var yard_grid: ImmediateMesh
var terrain: Node3D
var paths: Node3D
var path_cells: Dictionary = {}
var path_mode := false
var focus := -1
var pot_focus := -1
var starter_irrigation := false
const IRRIGATION_PRICE := 35
var irrigation_button: Button
var menu: VBoxContainer
var stock_list: OptionButton
var status: Label
var room_button: Button
var room_shell: Node3D
var shop_category: OptionButton
var offers: OptionButton
var shop_text: Label
var buy_button: Button
var layout: VBoxContainer
var shop: VBoxContainer
var land_button: Button
var shop_quantity: SpinBox
var preview: SubViewport
var preview_model: Node3D
var purchase: ConfirmationDialog
var book: VBoxContainer
var book_species: OptionButton
var book_info: Label
var book_preview: SubViewport
var book_model: Node3D
var discovered: Dictionary = {}
var design: VBoxContainer
var design_targets: OptionButton
var design_wall: OptionButton
var design_roof: OptionButton
var design_preview: SubViewport
var design_model: Node3D
var design_price: Label
var design_apply: Button


func setup(owner_game) -> void:
	game = owner_game
	terrain = Node3D.new()
	add_child(terrain)
	paths = Node3D.new()
	add_child(paths)
	for index in 12:
		var cell := Vector2(-4 + index, 2)
		add_path(cell)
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
	if active:
		shop.hide()
		book.hide()
		design.hide()
		game.inventory.hide()
	cancel()
	layout.visible = active
	grid.visible = active
	grid.mesh = room_grid if room else yard_grid
	update_stock()


func toggle_room() -> void:
	if game._overlay_open():
		return
	var point: Vector3 = game.player.position
	if not room and point.distance_to(game.yard.fixed_point("home", Vector3(-4.5, 0, -0.3))) > 1.15:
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
	paths.visible = not room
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
	if FIXED_BOUNDS.has(id):
		size = FIXED_BOUNDS[id].size
	elif Catalog.PLANTS.has(id):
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
	if not moving_fixed.is_empty():
		return fixed_placement_error(item)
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
		for obstacle in outside_obstacles():
			if bounds.intersects(obstacle):
				return "Освободите постройку или проход"
	var player: Vector3 = game.player.position
	if bounds.grow(0.35).has_point(Vector2(player.x, player.z)):
		return "Здесь стоит персонаж"
	if (item["id"] == "pot" or item.has("planter")) and greenhouse_at(bounds) == -2:
		return "Поставьте горшок внутри теплицы"
	var carried: Array[int] = []
	if String(item["id"]) == "glasshouse":
		carried = greenhouse_contents(moving)
	if String(item["id"]) == "glasshouse":
		var entry := glasshouse_entry(item)
		if not Rect2(-edge, edge * 2).encloses(entry):
			return "Оставьте место у входа"
		for obstacle in outside_obstacles():
			if entry.intersects(obstacle):
				return "Оставьте место у входа"
		for index in placed.size():
			if index != moving and index not in carried and not placed[index].get("room", false) and entry.intersects(area(placed[index])):
				return "Оставьте место у входа"
	for index in placed.size():
		if index == moving or index in carried or placed[index].get("room", false) != room:
			continue
		var other := placed[index]
		if (item["id"] == "pot" or item.has("planter")) and other["id"] == "glasshouse" and greenhouse_at(bounds) == index:
			continue
		if other["id"] == "glasshouse" and glasshouse_entry(other).intersects(bounds):
			return "Оставьте место у входа в теплицу"
		if bounds.grow(0.42).intersects(area(other)):
			return "Нужно больше места между предметами"
	return ""


func glasshouse_entry(item: Dictionary) -> Rect2:
	return fixed_bounds({"cell": item["cell"], "rotation": item.get("rotation", 0)}, Rect2(-0.65, 1.30, 1.30, 1.55))


func greenhouse_at(bounds: Rect2, check_room := true) -> int:
	if check_room and room:
		return -2
	if fixed_bounds(fixed_state("starter_glass"), FIXED_BOUNDS["starter_glass"]).grow(-0.15).encloses(bounds):
		return -1
	for index in placed.size():
		var item := placed[index]
		if item["id"] == "glasshouse" and area(item).grow(-0.20).encloses(bounds) and not glasshouse_entry(item).intersects(bounds):
			return index
	return -2


func greenhouse_contents(index: int) -> Array[int]:
	var result: Array[int] = []
	if index >= 0:
		for candidate in placed.size():
			var item := placed[candidate]
			if (item["id"] == "pot" or item.has("planter")) and not item.get("room", false) and greenhouse_at(area(item)) == index:
				result.append(candidate)
	return result


func nearest_pot(position: Vector3) -> int:
	var result := -1
	var distance := 1.4
	for index in placed.size():
		var item := placed[index]
		if item["id"] != "pot" or item.get("room", false) != room or greenhouse_at(area(item)) == -2:
			continue
		var gap := Vector2(position.x, position.z).distance_to(item["cell"])
		if gap < distance:
			result = index
			distance = gap
	return result


func greenhouse_near_player() -> int:
	if room or building or game._overlay_open():
		return -2
	var player: Vector3 = game.player.position
	var reach := Rect2(Vector2(player.x, player.z) - Vector2(0.05, 0.05), Vector2(0.1, 0.1))
	return greenhouse_at(reach)


func refresh_irrigation() -> void:
	var greenhouse := greenhouse_near_player()
	irrigation_button.visible = greenhouse != -2
	if greenhouse != -2:
		var installed := irrigation_active(greenhouse)
		irrigation_button.text = "Автополив включён · эта теплица" if installed else "Установить автополив · %d монет" % IRRIGATION_PRICE
		irrigation_button.disabled = installed or GameManager.money < IRRIGATION_PRICE


func install_irrigation() -> void:
	var greenhouse := greenhouse_near_player()
	if greenhouse == -2 or irrigation_active(greenhouse) or not GameManager.spend_money(IRRIGATION_PRICE):
		return
	if greenhouse == -1:
		starter_irrigation = true
	else:
		placed[greenhouse]["irrigation"] = true
	game.notice.text = "Автополив работает в этой теплице, пока игра открыта."
	game._save()
	refresh_irrigation()


func irrigation_active(greenhouse: int) -> bool:
	if greenhouse == -1:
		return starter_irrigation
	return greenhouse >= 0 and placed[greenhouse].get("irrigation", false)


func pot_status(bed: Dictionary) -> String:
	if not bed["watered"]:
		return "Полить"
	var seconds := ceili(float(bed["remaining"]))
	return "%d с" % seconds if seconds > 0 else "Готово"


func tend_pot(index: int) -> void:
	var item := placed[index]
	var bed: Dictionary = item.get("bed", {})
	item["bed"] = game.tend_bed(bed)
	redraw(index)
	game._save()


func fixed_state(id: String) -> Dictionary:
	var node: Node3D = game.yard.fixed[id]
	return {"id": id, "cell": Vector2(node.position.x, node.position.z), "rotation": posmod(roundi(node.rotation.y / (PI / 2.0)), 4)}


func fixed_bounds(state: Dictionary, local: Rect2) -> Rect2:
	var turn := -float(state["rotation"]) * PI / 2.0
	var center: Vector2 = state["cell"] + local.get_center().rotated(turn)
	var size := local.size
	if int(state["rotation"]) % 2:
		size = Vector2(size.y, size.x)
	return Rect2(center - size / 2.0, size)


func outside_obstacles(skip: String = "") -> Array:
	var result := GARDEN_OBSTACLES.duplicate()
	for id in FIXED_BOUNDS:
		if id == skip:
			continue
		var state := fixed_state(id)
		if id == "starter_glass":
			for wall in [Rect2(-2.95, -2.25, 5.9, 0.32), Rect2(-3, -2.15, 0.28, 4.4), Rect2(2.7, -2.15, 0.28, 4.4), Rect2(-2.7, 1.5, 5.3, 1.7)]:
				result.append(fixed_bounds(state, wall))
			for bed_index in game.yard.BEDS.size():
				var bed: Vector3 = game.yard.bed_position(bed_index)
				result.append(Rect2(Vector2(bed.x, bed.z) - Vector2(0.6, 0.6), Vector2(1.2, 1.2)))
		else:
			result.append(fixed_bounds(state, FIXED_BOUNDS[id]))
			result.append(fixed_bounds(state, FIXED_PASSAGES[id]))
	return result


func fixed_hit(cell: Vector2) -> String:
	if not room:
		for id in FIXED_BOUNDS:
			if fixed_bounds(fixed_state(id), FIXED_BOUNDS[id]).has_point(cell):
				return id
	return ""


func carried_indices(id: String) -> Array[int]:
	var contents: Array[int] = []
	if id == "starter_glass":
		var old_bounds := fixed_bounds(fixed_state(id), FIXED_BOUNDS[id])
		for index in placed.size():
			if not placed[index].get("room", false) and old_bounds.has_point(placed[index]["cell"]):
				contents.append(index)
	return contents


func fixed_placement_error(item: Dictionary) -> String:
	var id := String(item["id"])
	var edge := extent() - Vector2(0.65, 0.65)
	var land_bounds := Rect2(-edge, edge * 2.0)
	var contents := carried_indices(id)
	var bounds := fixed_bounds(item, FIXED_BOUNDS[id]).grow(0.32)
	var passage := fixed_bounds(item, FIXED_PASSAGES[id])
	for region in [bounds, passage]:
		if not land_bounds.encloses(region):
			return "Нужно место для постройки и прохода"
		for obstacle in outside_obstacles(id):
			if region.intersects(obstacle):
				return "Освободите постройку или проход"
		for other in FIXED_BOUNDS:
			if other != id and region.intersects(fixed_bounds(fixed_state(other), FIXED_BOUNDS[other])):
				return "Постройки не должны пересекаться"
		for index in placed.size():
			if placed[index]["id"] == "glasshouse" and region.intersects(glasshouse_entry(placed[index])):
				return "Оставьте место у входа в теплицу"
			if index not in contents and not placed[index].get("room", false) and region.intersects(area(placed[index]).grow(0.25)):
				return "Освободите мебель и растения"
	var player: Vector3 = game.player.position
	if bounds.has_point(Vector2(player.x, player.z)):
		return "Здесь стоит персонаж"
	return ""


func commit_fixed(item: Dictionary) -> void:
	var id := String(item["id"])
	var old := fixed_state(id)
	var change := int(item["rotation"]) - int(old["rotation"])
	for index in carried_indices(id):
		var cargo := placed[index]
		var offset: Vector2 = cargo["cell"] - old["cell"]
		cargo["cell"] = item["cell"] + offset.rotated(-change * PI / 2.0)
		cargo["rotation"] = posmod(int(cargo.get("rotation", 0)) + change, 4)
	apply_fixed(item)


func apply_fixed(item: Dictionary) -> void:
	var node: Node3D = game.yard.fixed[item["id"]]
	var cell: Vector2 = item["cell"]
	node.position = Vector3(cell.x, 0, cell.y)
	node.rotation.y = posmod(int(item["rotation"]), 4) * PI / 2.0


func tick(delta: float) -> void:
	for index in placed.size():
		var item := placed[index]
		if item["id"] == "pot" and item.has("bed") and not item["bed"].is_empty():
			var bed: Dictionary = item["bed"]
			if not item.get("room", false) and game.advance_bed(bed, delta, irrigation_active(greenhouse_at(area(item), false))):
				redraw(index)
				game._save()
			var status_label := models[index].get_node_or_null("CropStatus") as Label3D
			if status_label != null:
				status_label.text = pot_status(bed)
		if not Catalog.PLANTS.has(item["id"]):
			continue
		if not item.get("room", false) and can_water(index) and irrigation_active(greenhouse_at(area(item), false)):
			item["water"] = 25.0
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
	if building and path_mode:
		var cell := cursor_cell().snapped(Vector2.ONE)
		var valid := path_error(cell).is_empty()
		ghost.position = Vector3(cell.x, 0.06, cell.y)
		ghost.scale = Vector3.ONE
		ghost_material.albedo_color = Color("#8bd081") if valid else Color("#dc7572")
		ghost.show()
		status.text = "ЛКМ · убрать дорожку" if path_cells.has(cell) else ("ЛКМ · проложить дорожку" if valid else path_error(cell))
	elif building and not held.is_empty():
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
		var fixed_id := fixed_hit(cursor_cell())
		if hovered >= 0:
			status.text = item_name(placed[hovered]["id"]) + " · ЛКМ перенести"
		elif not fixed_id.is_empty():
			status.text = FIXED_NAMES[fixed_id] + " · ЛКМ перенести"
		else:
			status.text = "Выберите предмет на складе или нажмите на него в саду."


func hit(cell: Vector2) -> int:
	for index in placed.size():
		if placed[index].get("room", false) == room and area(placed[index]).grow(0.2).has_point(cell):
			return index
	return -1


func click() -> void:
	if path_mode:
		toggle_path(cursor_cell().snapped(Vector2.ONE))
		return
	if held.is_empty():
		moving = hit(cursor_cell())
		if moving >= 0:
			held = placed[moving].duplicate(true)
		else:
			moving_fixed = fixed_hit(cursor_cell())
			if not moving_fixed.is_empty():
				held = fixed_state(moving_fixed)
		return
	held["cell"] = cursor_cell()
	if not placement_error(held).is_empty():
		return
	if not moving_fixed.is_empty():
		commit_fixed(held)
		cancel()
		rebuild()
		game._save()
		return
	held["room"] = room
	if moving >= 0 and Catalog.PLANTS.has(held["id"]):
		held["age"] = placed[moving].get("age", 0.0)
		held["water"] = placed[moving].get("water", 0.0)
	if moving >= 0:
		if held["id"] == "glasshouse":
			var old := placed[moving]
			var change := int(held.get("rotation", 0)) - int(old.get("rotation", 0))
			for index in greenhouse_contents(moving):
				var crop_pot := placed[index]
				var offset: Vector2 = crop_pot["cell"] - old["cell"]
				crop_pot["cell"] = held["cell"] + offset.rotated(-change * PI / 2.0)
		if held["id"] == "pot":
			held["bed"] = placed[moving].get("bed", {})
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


func begin_paths() -> void:
	cancel()
	if room:
		status.text = "Дорожки можно прокладывать только в саду."
		return
	path_mode = true


func path_error(cell: Vector2) -> String:
	if room:
		return "Дорожки можно прокладывать только в саду"
	var edge := extent() - Vector2.ONE
	if not cell.is_finite() or absf(cell.x) > edge.x or absf(cell.y) > edge.y:
		return "За границей участка"
	if path_cells.has(cell):
		return ""
	var tile := Rect2(cell - Vector2(0.45, 0.45), Vector2(0.9, 0.9))
	var fixed_buildings := []
	for id in FIXED_BOUNDS:
		fixed_buildings.append(fixed_bounds(fixed_state(id), FIXED_BOUNDS[id]))
	for bounds in fixed_buildings:
		if tile.intersects(bounds):
			return "Здесь стоит постройка"
	for item in placed:
		if not item.get("room", false) and Catalog.ITEMS.get(item["id"], ["", ""])[1] == "Постройки" and tile.intersects(area(item)):
			return "Здесь стоит постройка"
	return ""


func add_path(cell: Vector2) -> void:
	path_cells[cell] = game.yard._box(paths, Vector3(cell.x, 0.025, cell.y), Vector3(0.94, 0.05, 0.94), Color("#e4c59f"))


func toggle_path(cell: Vector2) -> void:
	if not path_error(cell).is_empty():
		return
	if path_cells.has(cell):
		path_cells[cell].queue_free()
		path_cells.erase(cell)
	else:
		add_path(cell)
	game._save()


func cancel() -> void:
	path_mode = false
	held = {}
	moving = -1
	moving_fixed = ""
	ghost.hide()
	if stock_list != null:
		stock_list.select(0)


func store_held() -> void:
	if moving < 0:
		return
	if not greenhouse_contents(moving).is_empty():
		game.notice.text = "Сначала вынесите горшки из теплицы."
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
	if game._overlay_open():
		return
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
	if id == "glasshouse":
		collision.free()
	else:
		root.add_child(collision)
	models[index] = root
	draw_item(root, item, size)
	if id == "glasshouse":
		for panel in root.get_children():
			for body in panel.get_children():
				if body is StaticBody3D:
					body.collision_layer = root.collision_layer
	if Catalog.PLANTS.has(id):
		game.yard._sign(root, "", Vector3.UP * 1.95)
		root.get_child(-1).name = "WaterStatus"
	elif id == "pot" and not item.get("bed", {}).is_empty():
		var bed: Dictionary = item["bed"]
		var sprout := Node3D.new()
		root.add_child(sprout)
		sprout.position.y = 0.4
		var kind := int(bed["kind"])
		game.yard.draw_flower(sprout, game.bed_stage(bed), game.FLOWERS[kind]["color"], kind)
		game.yard._sign(root, pot_status(bed), Vector3.UP * 1.42)
		root.get_child(-1).name = "CropStatus"


func draw_item(root: Node3D, item: Dictionary, size: Vector2) -> void:
	var id := String(item["id"])
	if Catalog.PLANTS.has(id):
		plant_shape(root, id, stage(item, item.get("age", 0.0)), Color(item.get("planter", "#bb795e")))
		return
	var color := Color(item.get("paint", Catalog.ITEMS[id][4]))
	if id in ["cottage", "glasshouse"]:
		var glass := id == "glasshouse"
		var wall := Color(color, 0.55) if glass else color
		var roof := Color(item.get("roof", "#ad655b"))
		game.yard._box(root, Vector3(0, 0.12, 0), Vector3(size.x, 0.24, size.y), Color("#cba885"))
		for side in [-1, 1]:
			game.yard._box(root, Vector3(side * (size.x / 2 - 0.09), 1.0, 0), Vector3(0.18, 1.8, size.y), wall, glass and root is StaticBody3D)
			var panel: MeshInstance3D = game.yard._box(root, Vector3(0, 2.04, side * size.y / 4), Vector3(size.x + 0.13, 0.1, size.y * 0.54), Color(roof, 0.63) if glass else roof)
			panel.rotation.x = side * 0.32
		game.yard._box(root, Vector3(0, 1.0, -size.y / 2 + 0.09), Vector3(size.x, 1.8, 0.18), wall, glass and root is StaticBody3D)
		if not glass:
			game.yard._box(root, Vector3(0, 1.0, size.y / 2 - 0.09), Vector3(size.x, 1.8, 0.18), wall, glass and root is StaticBody3D)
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


func plant_shape(root: Node3D, id: String, phase: int, pot_color := Color("#bb795e")) -> void:
	var spec: Array = Catalog.PLANTS[id]
	var height: float = float(spec[3]) * [0.48, 0.73, 1.0][phase]
	var green := Color(spec[1])
	var accent := Color(spec[2])
	var habit: String = spec[5]
	game.yard._ball(root, Vector3(0, 0.18, 0), Vector3(0.53, 0.36, 0.53), pot_color)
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
	button(menu, "Магазин", func():
		if game.sale_confirmation.visible:
			return
		set_build(false)
		game.inventory.hide()
		book.hide()
		design.hide()
		shop.visible = not shop.visible)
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
	preview = make_preview(shop)
	preview_model = Node3D.new()
	preview.add_child(preview_model)
	shop_quantity = SpinBox.new()
	shop_quantity.min_value = 1
	shop_quantity.max_value = 20
	shop_quantity.prefix = "Количество"
	shop.add_child(shop_quantity)
	shop_quantity.value_changed.connect(func(_value): refresh_offer())
	purchase = ConfirmationDialog.new()
	purchase.title = "Подтвердите покупку"
	purchase.ok_button_text = "Купить"
	purchase.cancel_button_text = "Отмена"
	purchase.confirmed.connect(buy)
	screen.add_child(purchase)
	shop_text = Label.new()
	shop.add_child(shop_text)
	buy_button = button(shop, "Купить", confirm_purchase)
	offers.item_selected.connect(func(_index): update_shop_preview())
	shop_category.item_selected.connect(func(_index): list_offers())
	list_offers()
	button(menu, "Справочник", toggle_book)
	book = VBoxContainer.new()
	menu.add_child(book)
	book.hide()
	book_species = OptionButton.new()
	for id in Catalog.PLANTS:
		book_species.add_item(item_name(id))
		book_species.set_item_metadata(book_species.item_count - 1, id)
	book.add_child(book_species)
	book_species.item_selected.connect(func(_index): refresh_book())
	book_preview = make_preview(book)
	book_model = Node3D.new()
	book_preview.add_child(book_model)
	book_info = Label.new()
	book_info.custom_minimum_size.x = 275
	book_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	book.add_child(book_info)
	button(book, "Закрыть [Esc]", book.hide)
	layout = VBoxContainer.new()
	menu.add_child(layout)
	layout.hide()
	stock_list = OptionButton.new()
	layout.add_child(stock_list)
	stock_list.item_selected.connect(select_stock)
	update_stock()
	button(layout, "Повернуть [R]", rotate_held)
	button(layout, "Дорожки · добавить или убрать", begin_paths)
	button(layout, "Убрать выбранное на склад", store_held)
	button(layout, "Отмена [ПКМ]", cancel)
	status = Label.new()
	status.custom_minimum_size.x = 275
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(status)
	button(menu, "Дизайн", toggle_design)
	design = VBoxContainer.new()
	menu.add_child(design)
	design.hide()
	design_targets = OptionButton.new()
	design.add_child(design_targets)
	design_targets.item_selected.connect(func(_index): reset_design_colors())
	design_wall = make_paint_selector("Стены / корпус")
	design_roof = make_paint_selector("Крыша")
	design_preview = make_preview(design)
	design_model = Node3D.new()
	design_preview.add_child(design_model)
	design_price = Label.new()
	design.add_child(design_price)
	design_apply = button(design, "Оплатить и применить", apply_design)
	button(design, "Отмена [Esc]", design.hide)
	button(menu, "Ближайшее растение · компактность", compact)
	button(menu, "Из корзины на склад декора", prepare_flower)
	irrigation_button = button(menu, "Автополив", install_irrigation)
	irrigation_button.hide()


func button(parent: Control, label: String, callback: Callable) -> Button:
	var control := Button.new()
	control.text = label
	control.focus_mode = Control.FOCUS_NONE
	control.pressed.connect(callback)
	parent.add_child(control)
	return control


func prepare_flower() -> void:
	if game._overlay_open():
		return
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


func make_preview(parent: Control) -> SubViewport:
	var container := SubViewportContainer.new()
	container.custom_minimum_size = Vector2(280, 150)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(container)
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	container.add_child(viewport)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-50, -30, 0)
	viewport.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25, 145, 0)
	fill.light_energy = 0.65
	viewport.add_child(fill)
	var camera := Camera3D.new()
	camera.name = "PreviewCamera"
	viewport.add_child(camera)
	return viewport


func show_preview(viewport: SubViewport, model: Node3D, id: String, phase: int = 2) -> void:
	for child in model.get_children():
		model.remove_child(child)
		child.queue_free()
	var height := 1.0
	var size := Vector2(1.0, 1.0)
	if Catalog.PAINTS.has(id):
		game.yard._box(model, Vector3(0, 0.5, 0), Vector3(1.05, 0.8, 0.22), Color(Catalog.PAINTS[id]))
	elif Catalog.PLANTS.has(id):
		plant_shape(model, id, phase)
		height = float(Catalog.PLANTS[id][3]) * [0.48, 0.73, 1.0][phase] + 0.35
	else:
		size = Catalog.ITEMS[id][3]
		draw_item(model, {"id": id}, size)
		height = 2.2 if id in ["glasshouse", "cottage"] else 1.25
	var target := Vector3.UP * height * 0.5
	var camera := viewport.get_node("PreviewCamera") as Camera3D
	camera.position = target + Vector3(4, 3.2, 5)
	camera.look_at(target)
	camera.set_orthogonal(maxf(height * 1.35, size.length() * 0.82), 0.1, 25)


func update_shop_preview() -> void:
	var id := String(offers.get_selected_metadata())
	show_preview(preview, preview_model, id)
	refresh_offer()


func toggle_book() -> void:
	if game.sale_confirmation.visible or purchase.visible:
		return
	var opening := not book.visible
	set_build(false)
	shop.hide()
	design.hide()
	game.inventory.hide()
	book.visible = opening
	if opening:
		refresh_book()


func refresh_book() -> void:
	var id := String(book_species.get_selected_metadata())
	var known := discovered.has(id) or Catalog.FLOWER_IDS.has(id)
	var facts := {
		"tulip": "Луковичное растение с чашевидным цветком.",
		"daisy": "Соцветие состоит из множества мелких цветков.",
		"lavender": "Ароматное растение семейства яснотковых.",
		"robusta": "У каучуконосного фикуса крупные кожистые листья.",
		"tineke": "Кремовые участки образуют пёстрый рисунок листа.",
		"ruby": "Пёстрая разновидность с розовыми оттенками листьев.",
		"burgundy": "У этой разновидности тёмные листья с бордовым оттенком.",
		"benjamina": "У фикуса Бенджамина сравнительно мелкие заострённые листья.",
		"starlight": "У листьев белые или кремовые края.",
		"lyrata": "Листья напоминают по форме лиру.",
		"ginseng": "У комнатной формы часто видны утолщённые корни.",
		"audrey": "У бенгальского фикуса матовые листья со светлыми жилками.",
		"pumila": "Стелющийся фикус с мелкими листьями и цепляющимися побегами.",
	}
	show_preview(book_preview, book_model, id)
	book_info.text = "%s\nО природе · %s\nВ игре · %s" % [
		"Открыт" if known else "Не открыт · купите растение",
		facts[id],
		"Семя → рост → цветение в горшке" if Catalog.FLOWER_IDS.has(id) else "Молодой → подросший → взрослый. Для роста нужен полив.",
	]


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
	update_shop_preview()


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
	var cost := price(id) * int(shop_quantity.value)
	buy_button.disabled = GameManager.money < cost
	shop_text.text = "%d за шт. · всего %d монет%s" % [price(id), cost, " · не хватает монет" if buy_button.disabled else ""]
	land_button.disabled = land >= 2 or GameManager.money < LAND_COST
	land_button.text = "Участок расширен до предела" if land >= 2 else "Расширить участок · 60 монет"


func confirm_purchase() -> void:
	var id := String(offers.get_selected_metadata())
	var quantity := int(shop_quantity.value)
	purchase.dialog_text = "%s · %d шт. за %d монет?" % [item_name(id), quantity, quantity * price(id)]
	purchase.popup_centered()


func buy() -> void:
	var id := String(offers.get_selected_metadata())
	var quantity := int(shop_quantity.value)
	if not GameManager.spend_money(price(id) * quantity):
		return
	for index in quantity:
		stock.append({"id": id})
	if Catalog.PLANTS.has(id):
		discovered[id] = true
	refresh_offer()
	if moving < 0:
		cancel()
	update_stock()
	game.notice.text = "Покупка на складе."
	game._save()


func expand_land() -> void:
	if game._overlay_open():
		return
	if land < 2 and GameManager.spend_money(LAND_COST):
		land += 1
		draw_land()
		set_build(building)
		game._save()


func make_paint_selector(label: String) -> OptionButton:
	var choices := OptionButton.new()
	choices.add_item(label + " · без изменений")
	for paint_id in Catalog.PAINTS:
		choices.add_item(paint_id)
	design.add_child(choices)
	choices.item_selected.connect(func(_index): refresh_design())
	return choices


func toggle_design() -> void:
	if game.sale_confirmation.visible or purchase.visible:
		return
	var opening := not design.visible
	set_build(false)
	book.hide()
	shop.hide()
	game.inventory.hide()
	design.visible = opening
	if not opening:
		return
	design_targets.clear()
	design_targets.add_item("Цветочный дом")
	design_targets.set_item_metadata(0, -1)
	for index in placed.size():
		var item := placed[index]
		if Catalog.ITEMS.has(item["id"]):
			design_targets.add_item("%s · %s" % [item_name(item["id"]), item["cell"]])
			design_targets.set_item_metadata(design_targets.item_count - 1, index)
	design_targets.select(0)
	reset_design_colors()


func reset_design_colors() -> void:
	var index := int(design_targets.get_selected_metadata())
	design_wall.select(0)
	design_roof.select(0)
	design_roof.visible = index < 0 or placed[index]["id"] in ["cottage", "glasshouse"]
	refresh_design()


func design_paint_ids() -> Array[String]:
	var ids: Array[String] = []
	for choices in [design_wall, design_roof]:
		if choices.visible and choices.selected > 0:
			ids.append(choices.get_item_text(choices.selected))
	return ids


func design_order() -> Dictionary:
	var order := {"cost": 0, "credits": []}
	for paint_id in design_paint_ids():
		var found := false
		for index in stock.size():
			if stock[index]["id"] == paint_id and index not in order["credits"]:
				order["credits"].append(index)
				found = true
				break
		if not found:
			order["cost"] += price(paint_id)
	return order


func design_colors() -> Dictionary:
	var index := int(design_targets.get_selected_metadata())
	var sample := home_colors.duplicate() if index < 0 else placed[index].duplicate()
	if design_wall.selected > 0:
		sample["wall" if index < 0 else "paint"] = Catalog.PAINTS[design_wall.get_item_text(design_wall.selected)]
	if design_roof.visible and design_roof.selected > 0:
		sample["roof"] = Catalog.PAINTS[design_roof.get_item_text(design_roof.selected)]
	return sample


func refresh_design() -> void:
	for child in design_model.get_children():
		design_model.remove_child(child)
		child.queue_free()
	var sample := design_colors()
	var camera := design_preview.get_node("PreviewCamera") as Camera3D
	if int(design_targets.get_selected_metadata()) < 0:
		game.yard._house(design_model, Vector3.ZERO, Color(sample.get("wall", "#f8dec5")), Color(sample.get("roof", "#ad655b")))
		camera.position = Vector3(5, 5, 6)
		camera.look_at(Vector3.UP * 1.65)
		camera.set_orthogonal(5.4, 0.1, 25)
	else:
		var size: Vector2 = Catalog.ITEMS[sample["id"]][3]
		draw_item(design_model, sample, size)
		camera.position = Vector3(4, 3.2, 5)
		camera.look_at(Vector3.UP * (0.95 if design_roof.visible else 0.55))
		camera.set_orthogonal(maxf(1.7, size.length() * 0.9), 0.1, 25)
	var order := design_order()
	design_price.text = "К оплате · %d монет\nСо склада · %d банок" % [order["cost"], order["credits"].size()]
	design_apply.disabled = design_paint_ids().is_empty() or GameManager.money < order["cost"]


func apply_design() -> void:
	if design_paint_ids().is_empty():
		return
	var order := design_order()
	if not GameManager.spend_money(order["cost"]):
		return
	var index := int(design_targets.get_selected_metadata())
	if index < 0:
		home_colors = design_colors()
		apply_home_colors()
	else:
		placed[index] = design_colors()
		redraw(index)
	order["credits"].sort()
	order["credits"].reverse()
	for credit in order["credits"]:
		stock.remove_at(credit)
	update_stock()
	design.hide()
	game.notice.text = "Покраска применена."
	game._save()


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
	starter_irrigation = data.get("starter_irrigation", false) == true
	if data.get("discovered") is Dictionary:
		discovered = data["discovered"]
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
			if Catalog.PLANTS.has(id):
				discovered[id] = true
			if key == "stock" and (valid_item or Catalog.PAINTS.has(id)):
				stock.append(record)
			elif key == "placed" and valid_item and record.get("cell") is Vector2 and record["cell"].is_finite():
				placed.append(record)
	if data.get("fixed") is Array:
		for state in data["fixed"]:
			if state is Dictionary and FIXED_BOUNDS.has(state.get("id")) and state.get("cell") is Vector2 and state["cell"].is_finite():
				apply_fixed(state)
	if data.get("paths") is Array:
		for node in path_cells.values():
			node.queue_free()
		path_cells.clear()
		for cell in data["paths"]:
			if cell is Vector2 and cell.is_finite() and cell == cell.snapped(Vector2.ONE) and not path_cells.has(cell):
				var edge := extent() - Vector2.ONE
				if absf(cell.x) <= edge.x and absf(cell.y) <= edge.y:
					add_path(cell)
	draw_land()
	rebuild()
	update_stock()
	refresh_offer()


func snapshot() -> Dictionary:
	var fixed: Array[Dictionary] = []
	for id in FIXED_BOUNDS:
		fixed.append(fixed_state(id))
	return {"fixed": fixed, "land": land, "stock": stock, "placed": placed, "home_colors": home_colors, "paths": path_cells.keys(), "discovered": discovered, "starter_irrigation": starter_irrigation}
