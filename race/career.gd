extends RefCounted

# The opening club meeting has its own grid and entry, independent of Quick Drive.
const Sprint = preload("res://race/sprint.gd")
const Grid = preload("res://race/race_grid.gd")
enum Stage { NEW, READY, QUALIFYING, FINAL, FINISHED }

var stage := Stage.NEW
var laps := 5
var level := 1
var order: Array = []

func snapshot() -> Dictionary:
	return {"stage": stage, "laps": laps, "level": level, "order": order.duplicate()}

func restore(saved: Variant) -> bool:
	if saved is not Dictionary or saved.get("stage") is not int or saved.stage not in Stage.values():
		return false
	if saved.get("laps") is not int or saved.laps not in Sprint.LENGTHS:
		return false
	if saved.get("level") is not int or saved.level < 0 or saved.level >= Sprint.DIFFICULTIES.size():
		return false
	if saved.get("order") is not Array:
		return false
	var size := Grid.NUMBERS.size() if saved.stage >= Stage.FINAL else 0
	if saved.order.size() != size:
		return false
	for id in size:
		if saved.order[id] is not int or saved.order.count(id) != 1:
			return false
	stage = saved.stage
	laps = saved.laps
	level = saved.level
	order = saved.order.duplicate()
	return true

func position() -> int:
	return order.find(Grid.PLAYER_SLOT) + 1

func change(action: String, owner: RefCounted, step: int) -> String:
	if action == "open" and stage in [Stage.NEW, Stage.FINISHED]:
		stage = Stage.READY
		order.clear()
		return ""
	if stage != Stage.READY:
		return "Meeting already in progress"
	match action:
		"enter":
			if owner.data.cash < owner.WEEKEND:
				return "Need £%d more. Open Team finances." % (owner.WEEKEND-owner.data.cash)
			owner.post("Larkhall club entry", -owner.WEEKEND)
			stage = Stage.QUALIFYING
		"laps":
			laps = Sprint.LENGTHS[posmod(Sprint.LENGTHS.find(laps)+step, Sprint.LENGTHS.size())]
		"level":
			level = posmod(level+step, Sprint.DIFFICULTIES.size())
		_: return "Unknown meeting option"
	return ""

func configure(grid: Node) -> void:
	grid.qualifying = stage == Stage.QUALIFYING
	grid.session_name = "Qualifying" if grid.qualifying else "Final"
	grid.start_order = order.duplicate()

func record(grid: Node) -> bool:
	if stage not in [Stage.QUALIFYING, Stage.FINAL] or grid.qualifying != (stage == Stage.QUALIFYING):
		return false
	order.clear()
	for entry in grid.standings:
		order.append(entry.slot)
	stage = Stage.FINAL if grid.qualifying else Stage.FINISHED
	return true
