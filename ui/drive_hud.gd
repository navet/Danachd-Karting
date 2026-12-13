extends Control

const INK := Color("#172d30")
const PAPER := Color("#fbf5df")
const MUTED := Color("#a9bab3")
const ACCENT := Color("#ff8942")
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
	var origin := Vector2(margin, margin)
	draw_set_transform(origin)
	draw_rect(Rect2(0, 0, 226, 59), INK)
	draw_rect(Rect2(0, 0, 59, 59), ACCENT)
	label(Vector2(8, 41), "42", 34, INK, true)
	label(Vector2(71, 21), "HMT KARTING", 13, MUTED, true)
	label(Vector2(70, 46), "Larkhall", 24, PAPER, true)

	draw_set_transform(origin + Vector2(0, 64))
	draw_rect(Rect2(0, 0, 226, 81), INK)
	var current := "Cross line"
	if timing.state == LapTiming.State.RUNNING:
		current = lap_time(roundi(timing.elapsed*1000))
	elif timing.state == LapTiming.State.INVALID:
		current = "Lap invalid"
	time_row(21, "Current lap", current, ACCENT)
	time_row(47, "Last lap", lap_time(timing.last_ms) if timing.last_ms > 0 else "—", PAPER)
	time_row(72, "Personal best", lap_time(timing.best_ms) if timing.best_ms > 0 else "—", PAPER)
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

	draw_set_transform(Vector2(size.x - margin - 150, margin))
	draw_rect(Rect2(0, 0, 150, 146), INK)
	draw_polyline(pit_outline, Color("#d7aa70"), 1.5, true)
	draw_polyline(outline, MUTED, 2.5, true)
	var at := map_origin + Vector2(kart.global_position.x, kart.global_position.z) * map_scale
	draw_circle(at, 5.5, INK, true, -1, true)
	draw_circle(at, 3.6, ACCENT, true, -1, true)
	label(Vector2(8, 139), "1.14 KM", 10, PAPER, true)

	draw_set_transform(Vector2(margin, size.y - margin - 68))
	draw_rect(Rect2(0, 0, 180, 68), INK)
	label(Vector2(12, 44), "%03d" % display_speed(kart.velocity.length()), 38, PAPER, true)
	label(Vector2(99, 30), "MPH" if use_mph else "KM/H", 14, MUTED, true)
	label(Vector2(100, 49), kart.surface_name, 11, ACCENT, true)
	draw_rect(Rect2(12, 56, 156, 4), Color("#44595b"))
	draw_rect(Rect2(12, 56, 156 * clampf(kart.velocity.length() / kart.setup.top_speed_mps, 0, 1), 4), ACCENT)

	var controls := "LS   Steer     RT   Accelerate     LT   Brake     Y   Reset     Menu   Pause" if pad_active else "WASD / Arrows   Drive       R   Reset       F3   Tune       Esc   Pause"
	var width := ThemeDB.fallback_font.get_string_size(controls, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 24
	draw_set_transform(Vector2(size.x - margin - width, size.y - margin - 33))
	draw_rect(Rect2(0, 0, width, 33), INK)
	label(Vector2(12, 22), controls, 15, PAPER)
