class_name LapTiming
extends Node

enum State { WAITING, RUNNING, INVALID }
const GATE_STRIDE := 4
const NO_CROSSING := -1.0

var state := State.WAITING
var elapsed := 0.0
var last_ms := 0
var best_ms := 0
var completed := 0
var save_failed := false
var record_path: String
var track: LarkhallTrack
var kart: PlayerKart
var previous := Vector2.ZERO
var last_gate := 0
var directions := PackedVector2Array()

func bind(driver: PlayerKart, circuit: LarkhallTrack) -> void:
	kart = driver
	track = circuit
	process_physics_priority = 1 # Sample the position after the kart moves.
	for i in range(0, track.line.size(), GATE_STRIDE):
		var before := track.line[posmod(i-1, track.line.size())] if i > 0 else track.line[0]
		directions.append((track.line[(i+1) % track.line.size()] - before).normalized())
	if record_path.is_empty():
		record_path = "user://%s_pb.cfg" % track.LAYOUT_ID
	best_ms = read_record()
	reset_attempt()

func reset_attempt() -> void:
	state = State.WAITING
	last_gate = 0
	elapsed = 0.0
	previous = Vector2(kart.position.x, kart.position.z)

func _physics_process(dt: float) -> void:
	if kart:
		advance(Vector2(kart.position.x, kart.position.z), dt)

# Fraction through this physics step, restricted to the finite width of the gate.
func crossing(start: Vector2, end: Vector2, index: int, reverse := false) -> float:
	var forward := directions[index / GATE_STRIDE]
	var centre := track.line[index]
	var a := (start-centre).dot(forward)
	var b := (end-centre).dot(forward)
	if reverse:
		if a < 0.0 or b >= 0.0:
			return NO_CROSSING
	elif a >= 0.0 or b < 0.0:
		return NO_CROSSING
	var fraction := -a / (b-a)
	if absf((start.lerp(end, fraction)-centre).cross(forward)) > track.timing_half_width(index):
		return NO_CROSSING
	return fraction

func advance(point: Vector2, dt: float) -> void:
	var start := previous
	previous = point
	var next := last_gate + GATE_STRIDE
	if next >= track.line.size():
		next = 0
	var finish := crossing(start, point, 0)
	if finish != NO_CROSSING:
		if state == State.RUNNING and next == 0:
			last_ms = maxi(1, roundi((elapsed + dt*finish)*1000))
			completed += 1
			if best_ms == 0 or last_ms < best_ms:
				best_ms = last_ms
				save_record()
		state = State.RUNNING
		last_gate = 0
		elapsed = dt*(1.0-finish)
		return
	if state != State.RUNNING:
		return
	if crossing(start, point, last_gate, true) != NO_CROSSING or not in_current_section(point):
		state = State.INVALID
		elapsed = 0.0
		return
	if next != 0 and crossing(start, point, next) != NO_CROSSING:
		last_gate = next
	elapsed += dt

func in_current_section(point: Vector2) -> bool:
	# Include the segments adjoining each gate for karts turning on its outside edge.
	for offset in range(-1, GATE_STRIDE+1):
		var i := (last_gate + offset + track.line.size()) % track.line.size()
		var j := (i+1) % track.line.size()
		var nearest := Geometry2D.get_closest_point_to_segment(point, track.line[i], track.line[j])
		var width := track.timing_half_width(i)
		if point.distance_squared_to(nearest) <= width*width:
			return true
	return false

func read_record() -> int:
	var config := ConfigFile.new()
	if FileAccess.file_exists(record_path) and config.load(record_path) == OK:
		var value: Variant = config.get_value("time_trial", "best_ms", 0)
		if value is int and value > 0:
			return value
	return 0

func save_record() -> void:
	# Recheck the on-disk best before replacing a record from another session.
	var existing := read_record()
	if existing > 0 and existing <= best_ms:
		best_ms = existing
		save_failed = false
		return
	var config := ConfigFile.new()
	config.set_value("time_trial", "best_ms", best_ms)
	var temp := "%s.%d.tmp" % [record_path, OS.get_process_id()]
	var result := config.save(temp)
	if result == OK:
		result = DirAccess.rename_absolute(temp, record_path)
	save_failed = result != OK
	if save_failed:
		if FileAccess.file_exists(temp):
			DirAccess.remove_absolute(temp)
		push_warning("Could not save the Larkhall personal best: %s" % error_string(result))
