extends Node

const Pilot = preload("res://kart/pack_driver.gd")
const PLAYER_SLOT := 4
const CONTACT_TRANSFER := 0.56
const NUMBERS := [7, 23, 11, 88, 0, 16, 55, 31]
const NAMES := ["M. Reid", "E. Fraser", "K. MacLeod", "A. Scott", "", "J. Bell", "L. Ross", "S. Grant"]
const COLOURS := ["159eff", "ed2349", "ffd42a", "7746de", "ff6715", "14cc99", "f142a0", "c1ea29"]
const PACE := [0.981, 0.957, 0.994, 0.961, 1.0, 1.012, 0.975, 1.003]

class Entry:
	var body: PlayerKart
	var pilot: Pilot
	var number: int
	var driver_name: String
	var colour: Color
	var slot: int
	var grid_index: int
	var attempts: Array[int] = []
	var void_lap := false
	var station: float
	var side: float
	var protection := 0.0
	var finished := false
	var finish_time := 0.0
	var penalty := 0
	var progress := 0.0
	var clock: LapTiming
	var stranded := false

	func adjusted() -> float:
		return finish_time + penalty

	func request_recovery() -> void:
		stranded = true

	# Project onto nearby segments, keeping parallel track sections separate.
	func locate() -> void:
		var road := body.track.line
		var point := Vector2(body.position.x, body.position.z)
		var closest := INF
		var start := floori(station)
		for offset in range(-3, 4):
			var i := posmod(start+offset, road.size())
			var segment := road[(i+1)%road.size()]-road[i]
			var t := clampf((point-road[i]).dot(segment)/segment.length_squared(), 0, 1)
			var delta := point-road[i]-segment*t
			if delta.length_squared() < closest:
				closest = delta.length_squared()
				station = fposmod(i+t, road.size())
				side = segment.normalized().cross(delta)

var race: Node3D
var field: Array[Entry] = []
var player: Entry
var contacts := 0
var player_layer: int
var previous_setup: KartSetup
var impacts := 0
var impact_cooldown := 0.0
var start_order: Array = []
var qualifying := false

func start_station(entry: Entry) -> int:
	# Solo qualifying gives every kart the same 36 m run to the line.
	return race.track.line.size() - (18 if qualifying else 2+entry.grid_index)

func build_grid(session: Node3D, pace: float) -> void:
	race = session
	process_physics_priority = 2 # Resolve the field after all eight kart steps.
	player_layer = race.kart.collision_layer
	previous_setup = race.kart.setup
	race.kart.setup = preload("res://kart/club_setup.tres").duplicate()
	race.timing.set_physics_process(false)
	race.get_node("Ghost").set_physics_process(false)
	race.get_node("Ghost").hide()
	race.track.select_direction(false)
	for slot in NUMBERS.size():
		var entry := Entry.new()
		field.append(entry)
		entry.slot = slot
		entry.colour = Color(COLOURS[slot])
		if slot == PLAYER_SLOT:
			player = entry
			entry.body = race.kart
			entry.number = race.driver.number
			entry.driver_name = race.driver.driver_name
		else:
			entry.number = NUMBERS[slot] if race.driver.number != NUMBERS[slot] else 90
			entry.driver_name = NAMES[slot]
			entry.body = PlayerKart.new()
			entry.body.name = "Rival%d" % entry.number
			entry.body.track = race.track
			add_child(entry.body)
			var driver := DriverProfile.new()
			driver.number = entry.number
			driver.shell = ["Lime", "Pearl", "Navy", "Sky", "Pearl", "Mint", "Black", "Violet"][slot]
			driver.stripe = "Navy" if slot%2 == 0 else "Scarlet"
			entry.body.model.apply_driver(driver)
			entry.body.model.paint_body(entry.colour)
			entry.pilot = Pilot.new()
			entry.pilot.slot = slot
			entry.pilot.prepare(entry.body)
			for i in entry.pilot.speeds.size():
				entry.pilot.speeds[i] = minf(entry.body.setup.top_speed_mps, entry.pilot.speeds[i]*pace*PACE[slot])
			entry.body.controller = entry.pilot.drive
			entry.pilot.recovered.connect(entry.request_recovery)
		# Layer 1 is scenery. Resolve kart pairs symmetrically after movement.
		entry.body.collision_layer = 0
		entry.clock = LapTiming.new()
		add_child(entry.clock)
		entry.clock.bind(entry.body, race.track, false)
		entry.clock.set_physics_process(false)

func pose(index: int, side: float) -> Transform3D:
	var road: PackedVector2Array = race.track.line
	var forward := LarkhallTrack.world_point(road[(index+1)%road.size()]-road[index])
	var basis := Basis.looking_at(forward)
	return Transform3D(basis, LarkhallTrack.world_point(road[index])+basis.x*side)

func stage() -> void:
	contacts = 0
	impacts = 0
	impact_cooldown = 0
	for entry in field:
		entry.grid_index = entry.slot if start_order.is_empty() else start_order.find(entry.slot)
		var i := start_station(entry)
		entry.side = 1.5 if entry.grid_index%2 == 0 else -1.5
		if qualifying:
			entry.side = 0
		entry.attempts.clear()
		entry.void_lap = false
		entry.station = i
		entry.progress = i-race.track.line.size()
		entry.finished = false
		entry.stranded = false
		entry.finish_time = 0
		entry.penalty = 0
		entry.protection = 0
		entry.body.held_on_grid = true
		entry.body.visible = not qualifying or entry == player
		entry.body.place_at(pose(i, entry.side))
		entry.body.model.set_steer(0.0)
		entry.clock.select_record("")
		if entry.pilot:
			entry.pilot.grid_start(i, entry.side, 0.08 + (entry.slot*7%5)*0.045)
			if qualifying:
				entry.pilot.lane_weight = 0

func release_grid() -> void:
	for entry in field:
		entry.body.held_on_grid = false

func register_impact(speed: float) -> void:
	if not player.finished and impact_cooldown <= 0 and speed > 2.5:
		impacts += 1
		impact_cooldown = 0.6

func update_pack(dt: float) -> void:
	impact_cooldown -= dt
	register_impact(player.body.wall_impact)
	if qualifying:
		for entry in field:
			if not entry.finished:
				entry.locate()
		return
	for entry in field:
		if entry.finished:
			continue
		for j in range(entry.slot+1, field.size()):
			var other := field[j]
			if other.finished or entry.protection > 0 or other.protection > 0:
				continue
			var before := player.body.velocity
			if resolve_contact(entry.body, other.body):
				contacts += 1
				if entry == player or other == player:
					register_impact(before.distance_to(player.body.velocity) / CONTACT_TRANSFER)
	for entry in field:
		if not entry.finished:
			entry.locate()
			if entry.protection > 0:
				entry.protection = maxf(0.0, entry.protection-dt)
				if entry.protection == 0 and not clear_of_pack(entry, entry.body.position):
					entry.protection = 0.15
	for entry in field:
		if entry.pilot and not entry.finished:
			entry.pilot.plan(field, dt)

func clear_of_pack(entry: Entry, point: Vector3) -> bool:
	if qualifying:
		return true
	for other in field:
		if entry != other and not other.finished and point.distance_squared_to(other.body.position) < 2.4*2.4:
			return false
	return true

# Oriented chassis rectangles in the road plane. Separate along the minimum
# overlap axis and exchange just the closing component of velocity.
static func resolve_contact(a: PlayerKart, b: PlayerKart) -> bool:
	var separation := b.position-a.position
	if separation.length_squared() > 6.0:
		return false
	var depth := INF
	var normal := Vector3.ZERO
	for axis: Vector3 in [a.basis.x, a.basis.z, b.basis.x, b.basis.z]:
		var radius := 0.67*(absf(axis.dot(a.basis.x))+absf(axis.dot(b.basis.x)))
		radius += 0.98*(absf(axis.dot(a.basis.z))+absf(axis.dot(b.basis.z)))
		var along := separation.dot(axis)
		var overlap := radius-absf(along)
		if overlap <= 0:
			return false
		if overlap < depth:
			depth = overlap
			normal = axis if along >= 0 else -axis
	var push := normal * (depth*0.5+0.002)
	a.move_and_collide(-push)
	b.move_and_collide(push)
	var closing := (a.velocity-b.velocity).dot(normal)
	if closing > 0:
		var impulse := normal*closing*CONTACT_TRANSFER
		a.velocity = (a.velocity-impulse).limit_length(a.setup.top_speed_mps)
		b.velocity = (b.velocity+impulse).limit_length(b.setup.top_speed_mps)
	return true

func finish() -> void:
	race.kart.held_on_grid = false
	race.kart.show()
	race.kart.collision_layer = player_layer
	race.kart.setup = previous_setup
	race.track.select_direction(race.trial.layout_id == "larkhall_reverse")
	race.timing.set_physics_process(true)
	race.get_node("Ghost").set_physics_process(true)
