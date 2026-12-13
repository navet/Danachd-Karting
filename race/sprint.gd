extends "res://race/race_grid.gd"

signal classified

const LENGTHS := [3, 5, 8]
const DIFFICULTIES := ["Rookie", "Club", "Expert"]
const PACE_SCALE := [0.83, 0.956, 1.035]
const LIGHT_INTERVAL := 0.55
const LIGHTS_OUT := 3.6
const RECOVERY_SECONDS := 2
var laps := 5
var difficulty := 1
var standings: Array[Entry] = []
var countdown := 0.0
var elapsed := 0.0
var complete := false
var notice := ""
var notice_time := 0.0
var bridge: Vector3
var straight: Vector3

func begin(session: Node3D, length: int, level: int) -> void:
	laps = length
	difficulty = level
	build_grid(session, PACE_SCALE[level])
	var deck: int = race.track.features.nearest_sample(LarkhallTrack.BRIDGE_PLAN)
	bridge = LarkhallTrack.world_point(race.track.line[deck])
	straight = (bridge-LarkhallTrack.world_point(race.track.line[0])).normalized()
	race.hud.sprint = self

func restart() -> void:
	for entry in field:
		if entry.finished:
			entry.body.controller = entry.pilot.drive if entry.pilot else Callable()
	stage()
	standings.assign(field)
	countdown = LIGHTS_OUT
	elapsed = 0
	complete = false
	notice_time = 0
	race.follow_camera.snap()

func _physics_process(dt: float) -> void:
	if complete:
		return
	if countdown > 0.0:
		countdown = maxf(0, countdown-dt)
		if countdown == 0.0:
			release_grid()
		return
	elapsed += dt
	notice_time = maxf(0, notice_time-dt)
	update_pack(dt)
	for entry in field:
		if not entry.finished:
			score(entry, dt)
		elif entry.body.visible and ((bridge-entry.body.position).dot(straight) <= 0 or elapsed-entry.finish_time > 3.0):
			entry.body.held_on_grid = true
			entry.body.velocity = Vector3.ZERO
			entry.body.hide()
	standings.sort_custom(ahead)
	if player.finished:
		# Keep the line open through any penalty that could change the player's place.
		var all_home: bool = standings.back().finished
		var delay := 1.0 if all_home else maxf(4.0, player.penalty)
		if elapsed >= player.finish_time + delay:
			complete = true
			classified.emit()

func score(entry: Entry, dt: float) -> void:
	var clock := entry.clock
	var point := Vector2(entry.body.position.x, entry.body.position.z)
	var n: int = race.track.line.size()
	var crossed := clock.state == LapTiming.State.RUNNING
	var gate := clock.last_gate
	var lap_elapsed := clock.elapsed
	clock.advance(point, dt)
	# A trial may start fresh at the stripe after a shortcut. In a race
	# only a crossing after the final gate may start the next lap.
	if crossed and gate > 0 and clock.last_gate == 0 and gate + LapTiming.GATE_STRIDE < n:
		clock.state = LapTiming.State.INVALID
		clock.last_gate = gate
	if clock.state == LapTiming.State.INVALID or entry.stranded:
		var reason := "Blocked" if entry.stranded else "Track limits"
		clock.elapsed = lap_elapsed+dt
		recover(entry, reason)
		return
	if clock.state == LapTiming.State.WAITING:
		# The first crossing starts lap one. A driver who misses the stripe
		# cannot gain places by driving around it or reversing off the grid.
		entry.progress = wrapf(entry.station, -n*0.5, n*0.5)
		if entry.progress > 1.0 or entry.progress < -15 or absf(entry.side) > 5.0:
			recover(entry, "Missed start")
		return
	# Unwrap the station near the finish using the last validated gate.
	var partial := clock.last_gate + wrapf(entry.station-clock.last_gate, -n*0.5, n*0.5)
	entry.progress = clock.completed*n + clampf(partial, 0, n)
	if crossed and clock.completed == laps:
		entry.finish_time = elapsed-clock.elapsed
		entry.finished = true
		entry.progress = laps*n
		# Clear the stripe under power. Retire from view under the timing bridge.
		entry.body.controller = run_out.bind(entry.body)

func run_out(_dt: float, body: PlayerKart) -> Vector3:
	var steer := clampf(body.basis.x.dot(straight)*2.0, -1.0, 1.0)
	return Vector3(steer, 0.85, 0)

func recover(entry: Entry, reason: String) -> void:
	if countdown > 0 or complete or entry.finished:
		return
	var clock := entry.clock
	var waiting := clock.state == LapTiming.State.WAITING
	var index: int = race.track.line.size()-2-entry.slot if waiting else clock.last_gate
	var destination := pose(index, 0.0)
	for side: float in [0.0, 1.95, -1.95]:
		var candidate := pose(index, side)
		if clear_of_pack(entry, candidate.origin):
			destination = candidate
			break
	entry.body.place_at(destination)
	entry.station = index
	entry.locate()
	entry.protection = 1.5
	entry.stranded = false
	entry.penalty += RECOVERY_SECONDS
	clock.previous = Vector2(destination.origin.x, destination.origin.z)
	if not waiting:
		clock.state = LapTiming.State.RUNNING
	entry.progress = -2-entry.slot if waiting else clock.completed*race.track.line.size()+index
	if entry.pilot:
		entry.pilot.grid_start(index, entry.side, 0.0)
	if entry == player:
		race.follow_camera.snap()
		notice = "%s   +%d s" % [reason, RECOVERY_SECONDS]
		notice_time = 2.5

func ahead(a: Entry, b: Entry) -> bool:
	if a.finished != b.finished:
		return a.finished
	if a.finished:
		if a.adjusted() != b.adjusted():
			return a.adjusted() < b.adjusted()
		if a.finish_time != b.finish_time:
			return a.finish_time < b.finish_time
	elif a.progress != b.progress:
		return a.progress > b.progress
	return a.slot < b.slot

func finish() -> void:
	if player.finished:
		player.body.controller = Callable()
	race.hud.sprint = null
	super.finish()
