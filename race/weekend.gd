extends RefCounted

# Driver IDs are the stable slots in RaceGrid, independent of starting position.
const Grid = preload("res://race/race_grid.gd")
const Sprint = preload("res://race/sprint.gd")
const SESSIONS := ["Qualifying", "Heat 1", "Heat 2", "Final", "Weekend complete"]
const FIELD := [0, 1, 2, 3, 4, 5, 6, 7]
var path: String
var laps := 5
var level := 1
var started := false
var orders: Array = []
var times: Array = []
var save_failed := false
var damaged := false

func _init(file: String = "") -> void:
	path = file
	if not file.is_empty() and FileAccess.file_exists(file):
		damaged = not restore()

func restore() -> bool:
	var config := ConfigFile.new()
	if config.load(path) != OK or config.get_value("weekend", "version", 0) != 1:
		return false
	var length = config.get_value("weekend", "laps", 0)
	var difficulty = config.get_value("weekend", "difficulty", -1)
	var history = config.get_value("weekend", "orders", [])
	var bests = config.get_value("weekend", "times", [])
	if length is not int or length not in Sprint.LENGTHS or difficulty is not int or difficulty < 0 or difficulty >= Sprint.DIFFICULTIES.size():
		return false
	if history is not Array or history.size() > 4 or bests is not Array:
		return false
	for order in history:
		if order is not Array or order.size() != FIELD.size():
			return false
		for id in FIELD:
			if order.count(id) != 1 or order[id] is not int:
				return false
	if bests.size() != (0 if history.is_empty() else FIELD.size()):
		return false
	for ms in bests:
		if ms is not int or ms < 0:
			return false
	laps = length
	level = difficulty
	orders = history
	times = bests
	started = true
	return true

func start(length: int, difficulty: int) -> void:
	laps = length
	level = difficulty
	orders.clear()
	times.clear()
	started = true
	damaged = false
	save()

func save() -> void:
	if path.is_empty():
		return
	var config := ConfigFile.new()
	config.set_value("weekend", "version", 1)
	config.set_value("weekend", "laps", laps)
	config.set_value("weekend", "difficulty", level)
	config.set_value("weekend", "orders", orders)
	config.set_value("weekend", "times", times)
	var temp := "%s.%d.tmp" % [path, OS.get_process_id()]
	var result := config.save(temp)
	if result == OK:
		result = DirAccess.rename_absolute(temp, path)
	save_failed = result != OK
	if save_failed and FileAccess.file_exists(temp):
		DirAccess.remove_absolute(temp)

func record(grid: Node) -> void:
	if not grid.complete or orders.size() >= 4 or grid.session_name != next_session():
		return
	var order := []
	for entry in grid.standings:
		order.append(entry.slot)
	if orders.is_empty():
		for entry in grid.field:
			times.append(entry.clock.best_ms)
	orders.append(order)
	save()

func next_session() -> String:
	return SESSIONS[orders.size()]

func points(id: int) -> int:
	return orders[1].find(id)+orders[2].find(id)+2

func final_order(a: int, b: int) -> bool:
	if points(a) != points(b):
		return points(a) < points(b)
	return orders[0].find(a) < orders[0].find(b)

func order_for_next() -> Array:
	if orders.is_empty():
		return FIELD.duplicate()
	if orders.size() == 3:
		var order := FIELD.duplicate()
		order.sort_custom(final_order)
		return order
	return orders.back().duplicate()

func configure(grid: Node) -> void:
	grid.session_name = next_session()
	grid.qualifying = orders.is_empty()
	grid.start_order = order_for_next()
