extends Node3D

const BEDS := [Vector3(2.4, 0, -2.0), Vector3(4.0, 0, -2.0), Vector3(5.6, 0, -2.0)]
const CREAM := Color("#f8dec5")
const WOOD := Color("#a77557")
const GREEN := Color("#83a96e")
const FRAME := Color("#edf0cc")

var home_wall: MeshInstance3D
var home_roof: Array[MeshInstance3D] = []
var flowers: Array[Node3D] = []


func build(counter: Vector3) -> void:
	var sky := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#e8e2cf")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#fff1df")
	environment.ambient_light_energy = 0.65
	sky.environment = environment
	add_child(sky)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-57, -30, 0)
	sun.light_color = Color("#fff1d9")
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	add_child(sun)
	_box(self, Vector3(0, -0.55, 0), Vector3(19.2, 0.8, 13.2), Color("#9c775c"))
	_box(self, Vector3(0, -0.2, 0), Vector3(19.2, 0.4, 13.2), GREEN)
	for index in 12:
		var step := Vector3(-4.3 + index * 0.78, 0.015, 2.4 + sin(index * 0.65) * 0.22)
		_box(self, step, Vector3(0.69, 0.045, 0.82), Color("#e4c59f")).rotation.y = sin(index) * 0.12
	_house()
	_greenhouse()
	_box(self, counter + Vector3(0, 0.4, 0), Vector3(1.7, 0.8, 0.65), WOOD, true)
	_box(self, counter + Vector3(0, 0.82, 0), Vector3(1.84, 0.1, 0.79), CREAM)
	_sign(self, "Прилавок", counter + Vector3(0, 1.1, 0.16))
	for point in [Vector3(-8.1, 0, -4.5), Vector3(8, 0, -4.3), Vector3(8.35, 0, 3.8), Vector3(-7.3, 0, 4.1)]:
		_tree(point)
	for index in 15:
		var x := -8.0 + index * 1.15
		_box(self, Vector3(x, 0.44, -6.0), Vector3(0.12, 0.88, 0.12), CREAM)
	_box(self, Vector3(0, 0.52, -6.0), Vector3(16.2, 0.09, 0.09), CREAM)
	for index in 18:
		var position := Vector3(-7.4 + index * 0.83, 0.08, 4.7 + sin(index * 1.3) * 0.38)
		_ball(self, position, Vector3(0.16, 0.12, 0.16), Color("#f2c0bc") if index % 2 == 0 else Color("#ffedba"))


func _house() -> void:
	var center := Vector3(-4.5, 0, -2.9)
	home_wall = _box(self, center + Vector3(0, 1.36, 0), Vector3(5.0, 2.72, 3.8), CREAM, true)
	_box(self, center + Vector3(0, 0.13, 0), Vector3(5.18, 0.26, 3.96), Color("#d0a691"))
	for side in [-1, 1]:
		var roof := _box(self, center + Vector3(0, 3.15, side * 0.98), Vector3(5.55, 0.16, 2.45), Color("#ad655b"))
		roof.rotation.x = side * 0.45
		home_roof.append(roof)
		_box(self, center + Vector3(side * 2.48, 2.7, 0), Vector3(0.1, 0.22, 3.8), WOOD)
	_box(self, center + Vector3(-1.5, 3.44, -0.55), Vector3(0.52, 1.18, 0.67), Color("#98746b"))
	_box(self, center + Vector3(0, 0.88, 1.94), Vector3(0.94, 1.76, 0.12), Color("#618a76"))
	_box(self, center + Vector3(0.31, 0.91, 2.02), Vector3(0.08, 0.08, 0.07), Color("#ffdd8f"))
	for x in [-1.6, 1.6]:
		var window_center := center + Vector3(x, 1.46, 1.93)
		_box(self, window_center, Vector3(0.93, 0.94, 0.15), WOOD)
		_box(self, window_center + Vector3(0, 0, 0.09), Vector3(0.74, 0.73, 0.05), Color("#ffe4a3"))
		_box(self, window_center + Vector3(0, 0, 0.13), Vector3(0.06, 0.75, 0.05), CREAM)
		_box(self, window_center + Vector3(0, -0.45, 0.18), Vector3(1.05, 0.21, 0.36), Color("#a66f54"))
		for index in 5:
			_ball(self, window_center + Vector3(-0.4 + index * 0.2, -0.3, 0.18), Vector3(0.19, 0.19, 0.19), Color("#dfa0b3"))
	_sign(self, "Цветочный дом", center + Vector3(0, 2.28, 2.03))


func _greenhouse() -> void:
	_box(self, Vector3(4, 0.02, -2.55), Vector3(5.9, 0.08, 4.5), Color("#d8caab"))
	for x in [1.15, 4.0, 6.85]:
		for z in [-4.7, -0.4]:
			_box(self, Vector3(x, 1.18, z), Vector3(0.095, 2.35, 0.095), FRAME)
		for side in [-1, 1]:
			var rafter := _box(self, Vector3(x, 2.71, -2.55 + side * 1.07), Vector3(0.095, 0.1, 2.28), FRAME)
			rafter.rotation.x = side * 0.34
	for z in [-4.7, -0.4]:
		_box(self, Vector3(4, 2.35, z), Vector3(5.8, 0.1, 0.1), FRAME)
	_box(self, Vector3(4, 3.08, -2.55), Vector3(5.8, 0.1, 0.1), FRAME)
	var glass := Color(0.58, 0.82, 0.77, 0.19)
	_box(self, Vector3(4, 1.2, -4.7), Vector3(5.6, 2.22, 0.035), glass, true)
	_box(self, Vector3(6.85, 1.2, -2.55), Vector3(0.06, 2.22, 4.25), glass, true)
	_box(self, Vector3(1.15, 1.2, -2.55), Vector3(0.06, 2.22, 4.25), glass, true)
	for side in [-1, 1]:
		var roof := _box(self, Vector3(4, 2.72, -2.55 + side * 1.07), Vector3(5.65, 0.035, 2.23), glass)
		roof.rotation.x = side * 0.34
	_sign(self, "Теплица", Vector3(4, 2.1, -0.39))
	for bed in BEDS:
		_box(self, bed + Vector3(0, 0.22, 0), Vector3(1.1, 0.39, 0.82), Color("#b4775d"), true)
		_box(self, bed + Vector3(0, 0.43, 0), Vector3(1.12, 0.1, 0.85), Color("#ca9371"))
		_box(self, bed + Vector3(0, 0.486, 0), Vector3(0.94, 0.018, 0.68), Color("#634d3c"))
		var flower := Node3D.new()
		flower.position = bed + Vector3(0, 0.49, 0)
		add_child(flower)
		flowers.append(flower)


func make_player() -> CharacterBody3D:
	var player := CharacterBody3D.new()
	player.position = Vector3(0.6, 0, 2.8)
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_child(player)
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.18
	capsule.radius = 0.24
	collider.position.y = 0.64
	collider.shape = capsule
	player.add_child(collider)
	_ball(player, Vector3(0, 0.55, 0), Vector3(0.59, 0.69, 0.48), Color("#526e87"))
	_ball(player, Vector3(0, 1.01, 0), Vector3(0.45, 0.45, 0.44), Color("#efbb97"))
	_ball(player, Vector3(0, 1.21, 0), Vector3(0.64, 0.12, 0.6), Color("#e5b97b"))
	_ball(player, Vector3(0, 1.26, 0), Vector3(0.43, 0.22, 0.43), Color("#e5b97b"))
	return player


func show_flower(index: int, stage: int, color: Color, kind := 0) -> void:
	var plant := flowers[index]
	for child in plant.get_children():
		plant.remove_child(child)
		child.queue_free()
	if stage == 0:
		return
	var height: float = [0.0, 0.16, 0.45, 0.83][stage]
	_box(plant, Vector3(0, height / 2.0, 0), Vector3(0.065, height, 0.065), Color("#528255"))
	_ball(plant, Vector3(-0.095, height * 0.55, 0), Vector3(0.22, 0.11, 0.12), Color("#75a55f"))
	_ball(plant, Vector3(0.087, height * 0.7, 0), Vector3(0.2, 0.11, 0.12), Color("#8ab363"))
	if stage != 3:
		return
	match kind:
		0:
			_ball(plant, Vector3(0, height + 0.08, 0), Vector3(0.33, 0.33, 0.3), color)
			_ball(plant, Vector3(0.11, height + 0.16, 0), Vector3(0.17, 0.23, 0.24), color.lightened(0.12))
		1:
			for petal in 6:
				var angle := TAU * petal / 6.0
				_ball(plant, Vector3(cos(angle) * 0.14, height, sin(angle) * 0.14), Vector3(0.2, 0.13, 0.2), color)
			_ball(plant, Vector3(0, height + 0.05, 0), Vector3(0.16, 0.12, 0.16), Color("#efbd73"))
		2:
			for tier in 5:
				var width := 0.25 - tier * 0.033
				_ball(plant, Vector3(0, height - 0.16 + tier * 0.09, 0), Vector3(width, 0.14, width), color.lightened(tier * 0.055))


func _tree(at: Vector3) -> void:
	_box(self, at + Vector3(0, 0.62, 0), Vector3(0.23, 1.24, 0.23), WOOD, true)
	_ball(self, at + Vector3(0, 1.65, 0), Vector3(1.75, 1.83, 1.75), Color("#7d9d70"))
	_ball(self, at + Vector3(-0.43, 1.63, 0.16), Vector3(1.07, 1.13, 1.08), Color("#99b77d"))


func _sign(parent: Node3D, words: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = words
	label.font_size = 36
	label.pixel_size = 0.0075
	label.modulate = Color("#fff5d9")
	label.outline_modulate = Color("#354538")
	label.outline_size = 8
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(label)
	label.position = at


func _box(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color, solid := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var instance := _mesh(parent, at, mesh, color)
	if solid:
		instance.create_trimesh_collision()
	return instance


func _ball(parent: Node3D, at: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 10
	mesh.rings = 5
	var instance := _mesh(parent, at, mesh, color)
	instance.scale = dimensions
	return instance


func _mesh(parent: Node3D, at: Vector3, shape: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.86
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var instance := MeshInstance3D.new()
	instance.mesh = shape
	instance.material_override = material
	parent.add_child(instance)
	instance.position = at
	return instance
