extends Node
## GameManager - Главный менеджер игры
## Управляет глобальным состоянием игры: деньги, уровень, счет

# Сигналы для уведомления других узлов об изменениях
signal money_changed(new_amount: int)
signal level_changed(new_level: int)
signal score_changed(new_score: int)

# Константы для баланса игры
const STARTING_MONEY := 100
const MONEY_PER_SALE := 25
const SCORE_PER_SALE := 10
const SCORE_FOR_LEVEL_UP := 100

# Переменные состояния игры
var money: int = STARTING_MONEY
var level: int = 1
var score: int = 0
var is_game_active: bool = false
var garden_save: Dictionary = {}

# Путь для сохранения данных
const SAVE_PATH := "user://game_save.dat"
const BACKUP_PATH := "user://game_save.bak"
const PREVIOUS_PATH := "user://../0.2/game_save.dat"
const PREVIOUS_BACKUP := "user://../0.2/game_save.bak"
const LEGACY_PATH := "user://../../Godot/app_userdata/Flower Shop/game_save.dat"


func _ready() -> void:
	"""Инициализация менеджера игры при запуске"""
	is_game_active = true
	print("GameManager initialized")
	print("Starting money: ", money)


func add_money(amount: int) -> void:
	"""Добавить деньги (например, после продажи)"""
	money += amount
	money_changed.emit(money)
	print("Money added: ", amount, " | Total: ", money)


func spend_money(amount: int) -> bool:
	"""Потратить деньги (возвращает true если успешно)"""
	if amount >= 0 and money >= amount:
		money -= amount
		money_changed.emit(money)
		print("Money spent: ", amount, " | Remaining: ", money)
		return true
	else:
		print("Not enough money! Need: ", amount, " | Have: ", money)
		return false


func add_score(points: int) -> void:
	"""Добавить очки и проверить повышение уровня"""
	score += points
	
	# Проверка на повышение уровня
	var new_level := (score / SCORE_FOR_LEVEL_UP) + 1
	if new_level > level:
		level = new_level
		level_changed.emit(level)
		print("Level up! Now at level: ", level)
	
	score_changed.emit(score)


func reset_game() -> void:
	"""Сбросить игру к начальным значениям"""
	money = STARTING_MONEY
	level = 1
	score = 0
	garden_save.clear()
	is_game_active = true
	
	money_changed.emit(money)
	level_changed.emit(level)
	score_changed.emit(score)
	print("Game reset")


func save_game(garden: Dictionary = garden_save) -> bool:
	"""Сохранить текущее состояние игры"""
	var save_data := {
		"version": 3,
		"money": money,
		"level": level,
		"score": score,
		"garden": garden
	}
	
	var temp_path := SAVE_PATH + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file:
		var written := file.store_var(save_data)
		file.close()
		if not written:
			return false
		if not _read_save(SAVE_PATH).is_empty():
			var backup_temp := BACKUP_PATH + ".tmp"
			if DirAccess.copy_absolute(SAVE_PATH, backup_temp) != OK:
				return false
			if DirAccess.rename_absolute(backup_temp, BACKUP_PATH) != OK:
				return false
		if DirAccess.rename_absolute(temp_path, SAVE_PATH) != OK:
			return false
		garden_save = garden.duplicate(true)
		print("Game saved")
		return true
	else:
		print("Failed to save game")
		return false


func load_game() -> bool:
	"""Загрузить сохраненное состояние игры"""
	var save_data: Dictionary = {}
	for path in [SAVE_PATH, BACKUP_PATH, SAVE_PATH + ".tmp", PREVIOUS_PATH, PREVIOUS_BACKUP, LEGACY_PATH]:
		save_data = _read_save(path)
		if not save_data.is_empty():
			break
	if not save_data.is_empty():
		var saved_garden: Variant = save_data.get("garden", {})
		garden_save = saved_garden if saved_garden is Dictionary else {}
		
		money = maxi(0, save_data.get("money", STARTING_MONEY))
		level = save_data.get("level", 1)
		score = save_data.get("score", 0)
		
		money_changed.emit(money)
		level_changed.emit(level)
		score_changed.emit(score)
		
		print("Game loaded: Money=", money, " Level=", level, " Score=", score)
		return true
	else:
		print("Failed to load game")
		return false


func _read_save(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() < 8:
		return {}
	var bytes := file.get_32()
	if bytes != file.get_length() - 4:
		return {}
	file.seek(0)
	var data: Variant = file.get_var()
	if file.get_error() != OK or not data is Dictionary:
		return {}
	for key in ["money", "score", "level"]:
		if data.has(key) and not data[key] is int:
			return {}
	if not data.has("money") or data.get("version", 1) not in [1, 2, 3]:
		return {}
	return data


func get_current_state() -> Dictionary:
	"""Вернуть текущее состояние игры в виде словаря"""
	return {
		"money": money,
		"level": level,
		"score": score,
		"is_active": is_game_active
	}
