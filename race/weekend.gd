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
var owner := preload("res://race/owner.gd").new()
var career := preload("res://race/career.gd").new()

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
	var active = config.get_value("weekend", "started", true)
	if active is not bool or (not active and not history.is_empty()):
		return false
	if config.has_section_key("career", "meeting") and not career.restore(config.get_value("career", "meeting")):
		return false
	if config.has_section_key("owner", "data"):
		if not owner.restore(config.get_value("owner", "data")):
			return false
		if owner.data.paid and (not active or history.size() == 4):
			return false
		if not owner.data.paid and history.size() in [1, 2, 3]:
			return false
	else:
		# Grant entry to an unfinished pre-garage weekend.
		owner.data.paid = active and history.size() < 4
	laps = length
	level = difficulty
	orders = history
	times = bests
	started = active
	return true

func career_change(action: String, step := 1) -> String:
	if damaged:
		return "Save unreadable. Check the weekend file."
	var previous := career.snapshot()
	var wallet := owner.data.duplicate(true)
	var error := career.change(action, owner, step)
	if error:
		return error
	save()
	if save_failed:
		career.restore(previous)
		owner.data = wallet
		return "Save failed. No changes made."
	return ""

func transaction(action: String, step := 1) -> String:
	if damaged:
		return "Save unreadable. Check the weekend file."
	if action == "meeting" and owner.data.paid:
		return ""
	var before := owner.data.duplicate(true)
	var problem := owner.transact(action, step)
	if not problem.is_empty():
		return problem
	save()
	if save_failed:
		owner.data = before
		return "Save failed. No changes made."
	return ""

func start(length: int, difficulty: int, practice := false) -> String:
	if damaged:
		return "Save unreadable. Check the weekend file."
	var before := owner.data.duplicate(true)
	owner.data.paid = false
	if not practice:
		var problem := owner.transact("meeting")
		if not problem.is_empty():
			owner.data = before
			return problem
	var previous := [laps, level, orders, times, started]
	laps = length
	level = difficulty
	orders = []
	times = []
	started = true
	save()
	if save_failed:
		owner.data = before
		laps = previous[0]
		level = previous[1]
		orders = previous[2]
		times = previous[3]
		started = previous[4]
		return "Save failed. No changes made."
	return ""

func save() -> void:
	if path.is_empty() or damaged:
		return
	var config := ConfigFile.new()
	config.set_value("weekend", "version", 1)
	config.set_value("weekend", "started", started)
	config.set_value("owner", "data", owner.data)
	config.set_value("career", "meeting", career.snapshot())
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

func record(grid: Node, meeting := true, club := false) -> void:
	if not grid.complete or grid.settled or damaged:
		return
	if club:
		if not career.record(grid):
			return
	elif meeting:
		if not owner.data.paid or orders.size() >= 4 or grid.session_name != next_session():
			return
		var order := []
		for entry in grid.standings:
			order.append(entry.slot)
		if orders.is_empty():
			for entry in grid.field:
				times.append(entry.clock.best_ms)
		orders.append(order)
		if grid.session_name == "Final":
			owner.data.paid = false
	grid.receipt = owner.classify(grid, meeting or club)
	grid.settled = true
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
