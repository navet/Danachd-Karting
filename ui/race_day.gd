extends Control

# The project scales a 1280 x 720 canvas to the game window. The showroom
# camera frames the kart or circuit in the open part of this canvas.
const CREST := preload("res://ui/hmt_crest.svg")
const LIGHT_CREST := preload("res://ui/hmt_crest_light.svg")
const NAVY := Color("#06283d")
const ORANGE := Color("#fb4f14")
const CREAM := Color("#f7f3ed")
const PAPER := Color("#fffaf5")
const PALE := Color("#bfd0d5")
var driver: DriverProfile
const LOG_RECTS := [Rect2(858, 637, 374, 64), Rect2(48, 637, 122, 64), Rect2(188, 637, 145, 64),
	Rect2(808, 359, 398, 52), Rect2(808, 418, 398, 52)]
var trial: RefCounted
var balance := 0
var quick_drive := false
var career: RefCounted
var weekend_label := ""
var warning := ""

var log_open := false
var best_text := ""
var ghost_text := ""
var outline := PackedVector2Array()
var selected := 0
var heavy := system_face(["Arial Black", "Arial", "DejaVu Sans"], 900)
var bold := system_face(["Segoe UI", "Arial", "DejaVu Sans"], 700)
var regular := system_face(["Segoe UI", "Arial", "DejaVu Sans"], 400)

func system_face(names: PackedStringArray, weight: int) -> Font:
	var face := SystemFont.new()
	face.font_weight = weight
	face.font_names = names
	return face if not face.get_rids().is_empty() else ThemeDB.fallback_font

func prepare(race: Node3D, show_log: bool, quick := false) -> void:
	driver = race.driver
	trial = race.trial
	quick_drive = quick
	career = race.weekend.career
	weekend_label = "Qualifying, two heats and a final" if not race.weekend.started else race.weekend.next_session()
	balance = race.weekend.owner.data.cash
	warning = ""
	log_open = show_log
	selected = 0
	if log_open:
		var timing: LapTiming = race.timing
		best_text = race.hud.lap_time(timing.best_ms) if timing.best_ms else "No lap yet"
		ghost_text = "Ready" if timing.ghost_ms else "Set a lap"
		if not race.get_node("Ghost").enabled:
			ghost_text = "Off"
		elif timing.ghost_ms and timing.ghost_ms != timing.best_ms:
			ghost_text = race.hud.lap_time(timing.ghost_ms)
		if outline.is_empty():
			var line: PackedVector2Array = race.track.line
			var bounds := Rect2(line[0], Vector2.ZERO)
			for point in line:
				bounds = bounds.expand(point)
			for point in line:
				outline.append(Vector2(645, 494) + (point - bounds.get_center()) * 114.0 / bounds.size.x)
			outline.append(outline[0])
	queue_redraw()

func face(base: Font, spacing: int, skew := 0.0) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = base
	font.spacing_glyph = spacing
	font.variation_transform = Transform2D(Vector2(1, skew), Vector2.DOWN, Vector2.ZERO)
	return font

func place_button(button: Button, index: int) -> void:
	var box: Rect2 = LOG_RECTS[index] if log_open else title_rect(index)
	var secondary := log_open and index in [1, 2]
	button.position = box.position
	button.size = box.size
	if not log_open:
		button.text = button.text.to_upper()
	var blank := StyleBoxEmpty.new()
	blank.content_margin_left = 0 if secondary else 30
	if log_open and index >= 3:
		blank.content_margin_left = 0
		button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for state in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, blank)
	for suffix in ["", "_hover", "_focus", "_pressed", "_hover_pressed"]:
		button.add_theme_color_override("font" + suffix + "_color", NAVY if secondary else PAPER)
	button.focus_entered.connect(select_button.bind(index))
	if not log_open:
		button.focus_entered.connect(style_label.bind(button, true))
		button.focus_exited.connect(style_label.bind(button, false))
	add_child(button)
	style_label(button, index == 0)

func select_button(index: int) -> void:
	selected = index
	queue_redraw()

func style_label(button: Button, primary: bool) -> void:
	var font := face(heavy, -1, 0.15) if primary else face(bold, 1, 0.14)
	var pixels := 28 if primary else 24
	if log_open:
		pixels = 23 if primary else 22
		if not primary:
			font = face(bold, 0)
	button.add_theme_font_override("font", font)
	button.add_theme_font_size_override("font_size", pixels)

func text_at(x: float, y: float, value: String, px: int, tint: Color, font: Font, skew := 0.0, spacing := 0) -> void:
	draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(-skew, 1), Vector2(x, y)))
	draw_string(face(font, spacing), Vector2.ZERO, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func fade(box: Rect2, a: Color, b: Color, vertical := false) -> void:
	var corners := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)])
	draw_polygon(corners, PackedColorArray([a, a, b, b] if vertical else [a, b, b, a]))

func arrow(tip: Vector2) -> void:
	draw_line(tip - Vector2(25, 0), tip, PAPER, 3, true)
	draw_polyline([tip - Vector2(10, 10), tip, tip - Vector2(10, -10)], PAPER, 3, true)

func _draw() -> void:
	if log_open:
		draw_log()
	else:
		draw_title()

func title_rect(index: int) -> Rect2:
	return Rect2(53, 320 + index*54, 421, 50)

func draw_title() -> void:
	fade(Rect2(0, 0, 720, 720), Color("001829"), Color("00182900"))
	fade(Rect2(0, 0, 568, 720), Color("001c33f0"), Color("001c3300"))
	fade(Rect2(0, 496, 1280, 135), Color("031d3300"), Color("031d3388"), true)
	draw_texture_rect(LIGHT_CREST, Rect2(58, 46, 144, 66), false)
	text_at(218, 90, "HMT RACING", 18, PAPER, heavy, 0.16, 3)
	if quick_drive:
		text_at(51, 206, "QUICK", 90, PAPER, heavy, 0.2, -5)
		text_at(52, 284, "DRIVE", 90, ORANGE, heavy, 0.2, -5)
	else:
		text_at(51, 206, "HMT", 109, PAPER, heavy, 0.2, -7)
		text_at(52, 284, "KARTING", 85, ORANGE, heavy, 0.2, -5)
	var box := title_rect(selected)
	var cut := Vector2(15, 0)
	draw_colored_polygon([box.position + cut, Vector2(box.end.x, box.position.y), box.end - cut, Vector2(box.position.x, box.end.y)], ORANGE)
	arrow(Vector2(433, box.get_center().y))
	draw_rect(Rect2(0, 622, 1280, 98), NAVY)
	draw_rect(Rect2(0, 622, 1280, 4), ORANGE)
	var heading := "LARKHALL    /    CLUB MEETING"
	var detail_text := "Start your first race day in the paddock"
	match career.stage:
		career.Stage.READY: detail_text = "Next up    /    Qualifying   ·   2 flying laps"
		career.Stage.QUALIFYING: detail_text = "Resume qualifying    /    Entry paid"
		career.Stage.FINAL: detail_text = "Final    /    Starting P%d   ·   %d laps" % [career.position(), career.laps]
		career.Stage.FINISHED: detail_text = "Meeting complete    /    Finished P%d" % career.position()
	if quick_drive:
		heading = "QUICK DRIVE    /    LARKHALL"
		detail_text = ["%s   ·   %s   ·   Personal best & ghost" % [trial.layout_name(), trial.class_label()],
			"Solo   ·   With AI   ·   Watch AI", "Start P5 against seven rivals   ·   £%d entry" % preload("res://race/owner.gd").SINGLE,
			weekend_label, "Return to the main menu"][selected]
	elif selected:
		heading = ["", "QUICK DRIVE", "GARAGE", "SETTINGS", "QUIT GAME"][selected]
		detail_text = ["", "Time trials, practice, single races and full weekends",
			"Kart setup, driver profile and team finances", "Display, sound, camera and controller", "Close HMT Karting"][selected]
	text_at(60, 660, heading, 14, PALE, bold, 0, 2)
	text_at(59, 692, detail_text if warning.is_empty() else warning, 22, PAPER, bold)
	draw_string(bold, Vector2(740, 660), driver.driver_name.to_upper() + "    /    #" + str(driver.number), HORIZONTAL_ALIGNMENT_RIGHT, 474, 15, PALE)
	draw_string(heavy, Vector2(930, 694), "£%d" % balance, HORIZONTAL_ALIGNMENT_RIGHT, 284, 26, PAPER)

func draw_log() -> void:
	# Leave a window onto the live track between the header and footer.
	draw_rect(Rect2(0, 0, 1280, 110), CREAM)
	draw_rect(Rect2(0, 110, 48, 484), CREAM)
	draw_rect(Rect2(751, 110, 529, 484), CREAM)
	draw_rect(Rect2(0, 594, 1280, 126), CREAM)
	draw_rect(Rect2(48, 86, 1184, 3), NAVY)
	draw_texture_rect(CREST, Rect2(48, 16, 121, 56), false)
	text_at(186, 56, "HMT", 23, NAVY, heavy, 0.16, 2)
	text_at(258, 56, "KARTING", 23, ORANGE, heavy, 0.16, 2)
	draw_string(bold, Vector2(490, 55), "%s    /    %s    /    #%d" % [driver.driver_name.to_upper(), trial.class_label().to_upper(), driver.number], HORIZONTAL_ALIGNMENT_RIGHT, 742, 18, NAVY)
	fade(Rect2(48, 378, 703, 216), Color("06283d00"), Color("041d30f8"), true)
	text_at(83, 480, "SCOTLAND    /    %.2f KM" % (LarkhallTrack.LAP_METRES / 1000), 16, PAPER, bold, 0, 3)
	text_at(79, 549, "Larkhall", 65, PAPER, heavy, 0, -4)
	draw_polyline(outline, CREAM, 4, true)
	var tangent := (outline[5] - outline[-6]).normalized()
	if trial.layout_id == "larkhall_reverse":
		tangent = -tangent
	var start := outline[0]
	var base := start - tangent * 7
	var across := tangent.orthogonal() * 8
	draw_colored_polygon([start + tangent * 12, base + across, base - across], ORANGE)
	draw_rect(Rect2(782, 110, 450, 484), NAVY)
	text_at(819, 173, "TRACK LOG", 17, ORANGE, heavy, 0.15, 3)
	text_at(819, 250, "Personal best", 23, PALE, bold)
	text_at(814, 329, best_text, 76 if best_text.length() == 8 else 59, CREAM, bold, 0, -3)
	for i in [3, 4]:
		draw_rect(LOG_RECTS[i], ORANGE if selected == i else Color("143e56"))
	detail(512, "Ghost", ghost_text)
	var note := "↑ ↓  Select     ← →  Change"
	if trial.class_id == "honda_cadet":
		note = "Preview tune  /  Bambino model"
	if not warning.is_empty():
		note = warning
	text_at(820, 561, note, 17, PALE, bold)
	draw_rect(Rect2(48, 617, 1184, 2), NAVY)
	draw_rect(LOG_RECTS[0], ORANGE if selected == 0 else NAVY)
	arrow(Vector2(1201, 669))
	if selected in [1, 2]:
		var box: Rect2 = LOG_RECTS[selected]
		draw_rect(Rect2(box.position.x, 696, box.size.x - 28, 5), ORANGE)

func detail(y: float, label: String, value: String) -> void:
	text_at(820, y, label, 21, PALE, regular)
	draw_string(bold, Vector2(970, y), value, HORIZONTAL_ALIGNMENT_RIGHT, 224, 21, PAPER)
