extends Control

const INK := Color("#172d30")
const PAPER := Color("#fbf5df")
const MUTED := Color("#a9bab3")
const ACCENT := Color("#ff8942")
const RIVAL := Color("#58caff")
var kart: PlayerKart
var track: LarkhallTrack
var timing: LapTiming
var ghost: GhostKart
var outline := PackedVector2Array()
var pit_outline := PackedVector2Array()
var map_origin := Vector2.ZERO
var map_scale := 1.0
var bold := FontVariation.new()
var pad_active := false
var use_mph := true
var driver: DriverProfile
var trial: RefCounted
var practice: Node
var sprint: Node

func _ready() -> void:
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.65

func bind(driver: PlayerKart, circuit: LarkhallTrack, clock: LapTiming, replay: GhostKart) -> void:
	kart = driver
	track = circuit
	timing = clock
	ghost = replay
	var bounds := Rect2(track.line[0], Vector2.ZERO)
	for p in track.line:
		bounds = bounds.expand(p)
	map_scale = minf(124.0 / bounds.size.x, 118.0 / bounds.size.y)
	map_origin = Vector2(75, 72) - bounds.get_center() * map_scale
	for i in range(0, track.line.size(), 2):
		outline.append(map_origin + track.line[i] * map_scale)
	outline.append(outline[0])
	for p in track.features.pit_line:
		pit_outline.append(map_origin + p * map_scale)
	pad_active = not Input.get_connected_joypads().is_empty()

func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.22):
		pad_active = true
	elif event is InputEventKey and event.pressed:
		pad_active = false

func _process(_dt: float) -> void:
	queue_redraw()

func label(at: Vector2, value: String, pixels: int, colour: Color, heavy := false) -> void:
	draw_string(bold if heavy else ThemeDB.fallback_font, at, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, colour)

func lap_time(ms: int) -> String:
	return "%d:%02d.%03d" % [ms / 60000, (ms / 1000) % 60, ms % 1000]

func time_row(y: int, title: String, value: String, colour: Color) -> void:
	label(Vector2(12, y), title, 13, MUTED)
	draw_string(bold, Vector2(98, y), value, HORIZONTAL_ALIGNMENT_RIGHT, 116, 17, colour)

func display_speed(mps: float) -> int:
	return roundi(mps * (2.236936292 if use_mph else 3.6))

func _draw() -> void:
	if kart == null:
		return
	var margin := 22.0
	var watching: bool = practice != null and practice.watching
	var vehicle: PlayerKart = practice.rival if watching else kart
	var active_clock: LapTiming = timing
	if practice:
		active_clock = practice.rival_clock if watching else practice.player_clock
	elif sprint:
		active_clock = sprint.player.clock
		if sprint.live_driver:
			vehicle = sprint.live_driver.body
	var origin := Vector2(margin, margin)
	draw_set_transform(origin)
	if sprint:
		draw_race()
	else:
		draw_driver(watching)
	draw_set_transform(origin + Vector2(0, 64))
	draw_rect(Rect2(0, 0, 226, 81), INK)
	var current := "Cross line"
	if active_clock.state == LapTiming.State.RUNNING:
		current = lap_time(roundi(active_clock.elapsed*1000))
	elif active_clock.state == LapTiming.State.INVALID:
		current = "Lap invalid"
	if sprint and sprint.player.finished:
		current = "Finished"
	elif sprint and sprint.qualifying and sprint.player.void_lap:
		current = "Deleted"
	time_row(21, "Current lap", current, RIVAL if watching else ACCENT)
	time_row(47, "Last lap", lap_time(active_clock.last_ms) if active_clock.last_ms > 0 else "—", PAPER)
	time_row(72, "Session best" if practice or sprint else "Personal best", lap_time(active_clock.best_ms) if active_clock.best_ms > 0 else "—", PAPER)
	if practice:
		draw_practice()
	elif not sprint:
		draw_ghost()
	draw_instruments(margin, vehicle, watching)

func draw_driver(watching: bool) -> void:
	draw_rect(Rect2(0, 0, 226, 59), INK)
	draw_rect(Rect2(0, 0, 59, 59), RIVAL if watching else ACCENT)
	draw_string(bold, Vector2(0, 41), str(practice.number if watching else driver.number), HORIZONTAL_ALIGNMENT_CENTER, 59, 34, INK)
	draw_string(bold, Vector2(71, 21), "AI CAMERA" if watching else driver.driver_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 150, 13, MUTED)
	var venue := "Larkhall" if practice or trial.layout_id == "larkhall_track_a" else "Larkhall Rev"
	label(Vector2(70, 46), venue, 22, PAPER, true)
	if not practice and trial.class_id != "bambino":
		var y := 199 if timing.save_failed else 174
		draw_rect(Rect2(0, y, 226, 25), INK)
		label(Vector2(12, y+18), trial.class_label() + "   /   Preview", 14, ACCENT, true)

func draw_race() -> void:
	var mine = sprint.player
	var place: int = sprint.standings.find(mine)+1
	draw_rect(Rect2(0, 0, 226, 59), INK)
	draw_rect(Rect2(0, 0, 90, 59), ACCENT)
	label(Vector2(10, 40), "P%d" % place, 30, INK, true)
	label(Vector2(60, 40), "/8", 17, INK, true)
	label(Vector2(104, 21), "LARKHALL" if sprint.session_name == "Single Race" else sprint.session_name.to_upper(), 13, MUTED, true)
	label(Vector2(104, 48), "LAP  %d/%d" % [mini(mine.clock.completed+1, sprint.laps), sprint.laps], 21, PAPER, true)
	draw_rect(Rect2(0, 150, 226, 236), INK)
	if sprint.qualifying:
		time_row(171, "Qualifying", "Best lap", PAPER)
	else:
		time_row(171, "Race time", lap_time(roundi((mine.finish_time if mine.finished else sprint.elapsed)*1000)), PAPER)
	for i in sprint.standings.size():
		var entry = sprint.standings[i]
		var y: int = 199 + 25*i
		if entry == mine:
			draw_rect(Rect2(0, y-18, 226, 24), Color("37494a"))
		draw_rect(Rect2(33, y-13, 4, 14), entry.colour)
		label(Vector2(11, y), str(i+1), 14, MUTED, true)
		label(Vector2(43, y), str(entry.number), 14, PAPER, true)
		label(Vector2(73, y), "YOU" if entry == mine else entry.driver_name, 14, ACCENT if entry == mine else PAPER, true)
		if sprint.qualifying:
			var ms: int = entry.clock.best_ms
			draw_string(bold, Vector2(152, y), lap_time(ms) if ms else "—", HORIZONTAL_ALIGNMENT_RIGHT, 68, 12, PAPER)
		elif entry.penalty:
			label(Vector2(184, y), "+%ds" % entry.penalty, 13, ACCENT)
		elif entry.finished:
			label(Vector2(187, y), "FIN", 12, MUTED)
	draw_set_transform(Vector2(size.x/2 - 154, 31))
	if sprint.countdown > 0 or sprint.elapsed < 1:
		draw_rect(Rect2(0, 0, 308, 72), INK)
		var lit := floori((sprint.LIGHTS_OUT-sprint.countdown)/sprint.LIGHT_INTERVAL)
		for i in 5:
			var tint := Color("ff403b") if i < lit else Color("405557")
			draw_circle(Vector2(42+56*i, 36), 21, tint if sprint.countdown > 0 else Color("53ed96"), true, -1, true)
	elif sprint.notice_time > 0 or mine.finished:
		draw_rect(Rect2(0, 0, 308, 48), INK)
		var message: String = "FINISH    /    P%d" % place if mine.finished else sprint.notice
		if sprint.qualifying and mine.finished:
			message = sprint.notice
		draw_string(bold, Vector2(0, 32), message, HORIZONTAL_ALIGNMENT_CENTER, 308, 22, PAPER)

func draw_instruments(margin: float, vehicle: PlayerKart, watching: bool) -> void:
	draw_set_transform(Vector2(size.x - margin - 150, margin))
	draw_rect(Rect2(0, 0, 150, 146), INK)
	draw_polyline(pit_outline, Color("#d7aa70"), 1.5, true)
	draw_polyline(outline, MUTED, 2.5, true)
	if sprint and not sprint.qualifying:
		for entry in sprint.field:
			if entry != sprint.player and not entry.finished:
				map_kart(entry.body, entry.colour)
	if sprint and sprint.live_driver:
		map_kart(vehicle, sprint.live_driver.colour)
	elif not watching:
		map_kart(kart, ACCENT)
	if practice and practice.rival:
		map_kart(practice.rival, RIVAL)
	label(Vector2(8, 139), "1.14 KM", 10, PAPER, true)

	draw_set_transform(Vector2(margin, size.y - margin - 68))
	draw_rect(Rect2(0, 0, 180, 68), INK)
	label(Vector2(12, 44), "%03d" % display_speed(vehicle.velocity.length()), 38, PAPER, true)
	label(Vector2(99, 30), "MPH" if use_mph else "KM/H", 14, MUTED, true)
	label(Vector2(99, 49), vehicle.surface_name, 11, RIVAL if watching else ACCENT, true)
	draw_rect(Rect2(12, 56, 156, 4), Color("#44595b"))
	draw_rect(Rect2(12, 56, 156 * clampf(vehicle.velocity.length() / vehicle.setup.top_speed_mps, 0, 1), 4), RIVAL if watching else ACCENT)

	var controls := "LS   Steer     RT   Accelerate     LT   Brake     Y   Reset     Menu   Pause" if pad_active else "WASD / Arrows   Drive       R   Reset       F3   Tune       Esc   Pause"
	if sprint:
		controls = controls.replace("F3   Tune       ", "").replace("Reset", "Recover (lap deleted)" if sprint.qualifying else "Recover (+2s)")
		if sprint.player.finished:
			controls = "Menu   Pause" if pad_active else "Esc   Pause"
	if practice and practice.rival:
		var switch := "X" if pad_active else "G"
		if watching:
			controls = switch + "   Return to kart      " + ("Y   Reset     Menu   Pause" if pad_active else "R   Reset     Esc   Pause")
		else:
			controls = switch + "   Watch AI       " + controls
	var width := ThemeDB.fallback_font.get_string_size(controls, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 24
	draw_set_transform(Vector2(size.x - margin - width, size.y - margin - 33))
	draw_rect(Rect2(0, 0, width, 33), INK)
	label(Vector2(12, 22), controls, 15, PAPER)

func draw_ghost() -> void:
	draw_rect(Rect2(0, 81, 226, 25), INK)
	var ghost_status := "Set a lap"
	if not ghost.enabled:
		ghost_status = "Off"
	elif timing.ghost_ms > 0:
		ghost_status = lap_time(timing.ghost_ms)
	time_row(100, "X  Ghost" if pad_active else "G  Ghost", ghost_status, Color("#80dce5"))
	if timing.save_failed:
		draw_rect(Rect2(0, 106, 226, 25), INK)
		label(Vector2(12, 123), "Personal best could not be saved", 12, ACCENT)

func map_kart(body: PlayerKart, colour: Color) -> void:
	var at := map_origin + Vector2(body.global_position.x, body.global_position.z) * map_scale
	draw_circle(at, 5.5, INK, true, -1, true)
	draw_circle(at, 3.6, colour, true, -1, true)

func draw_practice() -> void:
	if not practice.rival:
		draw_rect(Rect2(0, 86, 226, 30), INK)
		label(Vector2(12, 107), "SOLO PRACTICE", 14, ACCENT, true)
		return
	draw_rect(Rect2(0, 86, 226, 108 if practice.pilot.started else 79), INK)
	label(Vector2(12, 107), "BLUE KART   #%d" % practice.number, 13, RIVAL, true)
	if not practice.pilot.started:
		label(Vector2(12, 132), "Follow the blue kart", 16, PAPER, true)
		label(Vector2(12, 153), "Accelerate to start", 14, MUTED)
		return
	var input: Vector3 = practice.pilot.controls
	var speed := display_speed(practice.rival.velocity.length())
	var action := "Brake" if input.z > 0.01 else ("Lift" if input.y < 0.35 else "Power")
	var colour := Color("#ff816e") if input.z > 0.01 else RIVAL
	draw_string(bold, Vector2(108, 107), "%d %s" % [speed, "MPH" if use_mph else "KM/H"], HORIZONTAL_ALIGNMENT_RIGHT, 106, 14, PAPER)
	label(Vector2(12, 132), action, 15, colour, true)
	label(Vector2(109, 132), "Steering", 15, MUTED, true)
	draw_rect(Rect2(12, 143, 90, 6), Color("#44595b"))
	draw_rect(Rect2(12, 143, 90 * maxf(input.y, input.z), 6), colour)
	draw_rect(Rect2(109, 143, 104, 6), Color("#44595b"))
	draw_rect(Rect2(158 + 49*input.x, 139, 6, 14), PAPER)
	var last: int = practice.player_clock.last_ms if practice.watching else practice.rival_clock.last_ms
	time_row(181, "Your last lap" if practice.watching else "AI last lap", lap_time(last) if last > 0 else "—", ACCENT if practice.watching else RIVAL)
