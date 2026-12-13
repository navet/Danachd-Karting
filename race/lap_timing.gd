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
var ghost_ms := 0
var best_ghost := GhostLap.new()
var recording := GhostLap.new()
var previous_pose := Transform3D.IDENTITY
var previous_steer := 0.0
var directions := PackedVector2Array()

func bind(driver: PlayerKart, circuit: LarkhallTrack, persistent := true) -> void:
	kart = driver
	track = circuit
	process_physics_priority = 1 # Sample the position after the kart moves.
	if persistent:
		select_record(record_path if not record_path.is_empty() else "user://%s_pb.cfg" % track.LAYOUT_ID)
	else:
		select_record("")

func select_record(path: String) -> void:
	record_path = path
	last_ms = 0
	completed = 0
	best_ms = 0
	ghost_ms = 0
	best_ghost = GhostLap.new()
	save_failed = false
	directions.clear()
	for i in range(0, track.line.size(), GATE_STRIDE):
		var before := track.line[posmod(i-1, track.line.size())] if i > 0 else track.line[0]
		directions.append((track.line[(i+1) % track.line.size()] - before).normalized())
	if not record_path.is_empty():
		merge_saved_record()
	reset_attempt()

func reset_attempt() -> void:
	state = State.WAITING
	last_gate = 0
	elapsed = 0.0
	previous = Vector2(kart.position.x, kart.position.z)
	previous_pose = kart.model.global_transform
	previous_steer = kart.model.last_steer
	recording = GhostLap.new()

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
	var prior_pose := previous_pose
	var prior_steer := previous_steer
	var pose := kart.model.global_transform
	pose.origin.x = point.x
	pose.origin.z = point.y
	previous_pose = pose
	previous_steer = kart.model.last_steer
	var next := last_gate + GATE_STRIDE
	if next >= track.line.size():
		next = 0
	var finish := crossing(start, point, 0)
	if finish != NO_CROSSING:
		var crossing_pose := prior_pose.interpolate_with(pose, finish)
		var crossing_steer := lerpf(prior_steer, previous_steer, finish)
		if state == State.RUNNING and next == 0:
			last_ms = maxi(1, roundi((elapsed + dt*finish)*1000))
			completed += 1
			if record_path.is_empty():
				best_ms = last_ms if best_ms == 0 else mini(last_ms, best_ms)
			elif ghost_ms == 0 or last_ms < ghost_ms or save_failed:
				recording.append(elapsed + dt*finish, crossing_pose, crossing_steer, true)
				update_record()
		recording = GhostLap.new()
		if not record_path.is_empty():
			recording.append(0.0, crossing_pose, crossing_steer)
		state = State.RUNNING
		last_gate = 0
		elapsed = dt*(1.0-finish)
		if not record_path.is_empty():
			recording.append(elapsed, pose, previous_steer)
		return
	if state != State.RUNNING:
		return
	if crossing(start, point, last_gate, true) != NO_CROSSING or not in_current_section(point):
		state = State.INVALID
		recording = GhostLap.new()
		elapsed = 0.0
		return
	if next != 0 and crossing(start, point, next) != NO_CROSSING:
		last_gate = next
	elapsed += dt
	if not record_path.is_empty():
		recording.append(elapsed, pose, previous_steer)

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

func merge_saved_record() -> void:
	var config := ConfigFile.new()
	if not FileAccess.file_exists(record_path) or config.load(record_path) != OK:
		return
	var value: Variant = config.get_value("time_trial", "best_ms", 0)
	if value is int and value > 0 and (best_ms == 0 or value < best_ms):
		best_ms = value
	var saved_ms: Variant = config.get_value("ghost_v1", "lap_ms", 0)
	if saved_ms is int and saved_ms > 0 and (ghost_ms == 0 or saved_ms < ghost_ms):
		var replay := GhostLap.new()
		if replay.restore(config.get_value("ghost_v1", "samples", ""), saved_ms):
			ghost_ms = saved_ms
			best_ghost = replay

func update_record() -> void:
	merge_saved_record()
	if ghost_ms == 0 or last_ms < ghost_ms:
		ghost_ms = last_ms
		best_ghost = recording
		if best_ms == 0 or last_ms < best_ms:
			best_ms = last_ms
	elif not save_failed:
		return
	# Replace time and replay together so an interrupted write keeps the prior lap.
	var config := ConfigFile.new()
	config.set_value("time_trial", "best_ms", best_ms)
	config.set_value("ghost_v1", "lap_ms", ghost_ms)
	config.set_value("ghost_v1", "samples", Marshalls.raw_to_base64(best_ghost.frames.to_byte_array()))
	var temp := "%s.%d.tmp" % [record_path, OS.get_process_id()]
	var result := config.save(temp)
	if result == OK:
		result = DirAccess.rename_absolute(temp, record_path)
	save_failed = result != OK
	if save_failed:
		if FileAccess.file_exists(temp):
			DirAccess.remove_absolute(temp)
		push_warning("Could not save the Larkhall personal best: %s" % error_string(result))
