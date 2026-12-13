extends Control

enum Page { DRIVE, TITLE, TRACK_LOG, PAUSE, SETTINGS, HANDLING }
const INK := Color("#10282b")
const PANEL := Color("#1b3738")
const PAPER := Color("#fff5da")
const ORANGE := Color("#ff883e")
const MUTED := Color("#afc5bd")

var race: Node3D
var settings: GameSettings
var tuner: PanelContainer
var page := Page.DRIVE
var settings_parent := Page.TITLE
var showroom := Camera3D.new()
var race_day := preload("res://ui/race_day.gd").new()
var time := 0.0
var pad := false
var column := VBoxContainer.new()
var rows: Array[Button] = []
var bold := FontVariation.new()
var logo := FontVariation.new()
var setting_labels := {}
var menu_width := 440.0

func bind(session: Node3D, profile: String, title: bool) -> void:
	race = session
	tuner = race.get_node("Overlay/HandlingPanel")
	tuner.closed.connect(resume)
	pad = not Input.get_connected_joypads().is_empty()
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.6
	logo.base_font = ThemeDB.fallback_font
	logo.variation_embolden = 1.4
	showroom.projection = Camera3D.PROJECTION_ORTHOGONAL
	showroom.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	race.add_child(showroom)
	add_child(race_day)
	race_day.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	race_day.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(column)
	column.add_theme_constant_override("separation", 7)
	resized.connect(layout)
	settings = GameSettings.new(profile)
	settings.apply_to_race(race)
	if not profile.is_empty():
		settings.apply_display(get_window())
	if title:
		open_title()
	else:
		hide()

func _process(dt: float) -> void:
	if showroom.current and page != Page.TRACK_LOG:
		time += dt
		frame_kart()

func frame_kart() -> void:
	var kart: PlayerKart = race.kart
	var focus := kart.position + Vector3.UP * 0.41
	var angle := 0.77 + sin(time * 0.22) * 0.16
	var offset := Vector3(sin(angle), 0.375 + sin(time * 0.16)*0.055, -cos(angle))
	frame_showroom(focus, kart.basis * offset, 2.28, Vector2(876, 340))

func frame_showroom(focus: Vector3, offset: Vector3, height: float, at: Vector2) -> void:
	showroom.global_position = focus + offset.normalized() * maxf(6.0, height * 1.6)
	showroom.look_at(focus)
	showroom.size = height
	var shift := Vector2(640, 360) - at
	showroom.global_position += (showroom.basis.x * shift.x - showroom.basis.y * shift.y) * height / 720

func open_title() -> void:
	race.restart()
	# Stage the kart by the first striped kerb while the simulation is paused.
	var track: LarkhallTrack = race.track
	var index: int = track.features.nearest_sample(Vector2(805, 600))
	var position_2d: Vector2 = track.features.edge(index, -2.16)
	var direction := track.world_point(track.line[index+1] - track.line[index-1])
	race.kart.place_at(Transform3D(Basis.looking_at(direction), track.world_point(position_2d)))
	race.kart.model.set_steer(0.20)
	race.get_node("Ghost").hide()
	race.timing.last_ms = 0
	race.timing.completed = 0
	showroom.current = true
	time = 0.0
	show_page(Page.TITLE)

func start_trial() -> void:
	race.restart()
	race.kart.model.set_steer(0.0)
	race.follow_camera.current = true
	resume()

func resume() -> void:
	page = Page.DRIVE
	hide()
	race.hud.show()
	race.hud.pad_active = pad
	get_tree().paused = false

func open_settings() -> void:
	settings_parent = page
	show_page(Page.SETTINGS)

func leave_settings() -> void:
	show_page(settings_parent)
	var settings_row := { Page.TITLE: 1, Page.TRACK_LOG: 2, Page.PAUSE: 3 }
	rows[settings_row[settings_parent]].grab_focus()

func open_handling() -> void:
	page = Page.HANDLING
	get_tree().paused = true
	hide()
	tuner.open_panel()

func show_page(next: Page) -> void:
	page = next
	get_tree().paused = true
	show()
	race.hud.hide()
	for row in rows:
		row.get_parent().remove_child(row)
		row.queue_free()
	rows.clear()
	setting_labels.clear()
	race_day.visible = page in [Page.TITLE, Page.TRACK_LOG]
	column.visible = not race_day.visible
	if race_day.visible:
		race_day.prepare(race, page == Page.TRACK_LOG)
	match page:
		Page.TITLE:
			frame_kart()
			add_button("Time Trial", show_page.bind(Page.TRACK_LOG))
			add_button("Settings", open_settings)
			add_button("Quit Game", get_tree().quit)
		Page.TRACK_LOG:
			var track: LarkhallTrack = race.track
			var corner := track.world_point(track.features.from_plan(Vector2(480, 566)))
			frame_showroom(corner, Vector3(0.3, 1.6, 1), 74.0, Vector2(395, 370))
			add_button("Start Time Trial", start_trial)
			add_button("Back", show_page.bind(Page.TITLE))
			add_button("Settings", open_settings)
		Page.PAUSE:
			add_button("Resume", resume)
			add_button("Restart", start_trial)
			add_button("Kart handling", open_handling)
			add_button("Settings", open_settings)
			add_button("Return to main menu", open_title)
		Page.SETTINGS:
			for key: String in GameSettings.OPTIONS:
				add_setting(key)
			add_button("Back", leave_settings)
	for i in rows.size():
		rows[i].focus_neighbor_top = rows[i].get_path_to(rows[posmod(i-1, rows.size())])
		rows[i].focus_neighbor_bottom = rows[i].get_path_to(rows[(i+1)%rows.size()])
		if page == Page.TRACK_LOG:
			rows[i].focus_neighbor_left = rows[i].focus_neighbor_top
			rows[i].focus_neighbor_right = rows[i].focus_neighbor_bottom
	rows[0].grab_focus()
	layout()

func layout() -> void:
	queue_redraw()
	if race_day.visible:
		return
	menu_width = 510.0 if page == Page.SETTINGS else 430.0
	column.position = Vector2(54, size.y*0.5 - (196 if page == Page.SETTINGS else 92))
	column.size = Vector2(menu_width-110, 0)

func style(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_content_margin_all(0)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.set_corner_radius_all(3)
	return box

func add_button(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.mouse_entered.connect(button.grab_focus)
	button.pressed.connect(action)
	if race_day.visible:
		race_day.place_button(button, rows.size())
		rows.append(button)
		return button
	button.custom_minimum_size.y = 49 if page == Page.SETTINGS else 55
	button.add_theme_font_override("font", bold)
	button.add_theme_font_size_override("font_size", 18 if page == Page.SETTINGS else 21)
	for state in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		var active: bool = state in ["focus", "pressed", "hover_pressed"]
		button.add_theme_stylebox_override(state, style(ORANGE if active else PANEL))
		if active:
			button.add_theme_color_override("font_"+state+"_color", INK)
	button.add_theme_color_override("font_color", PAPER)
	button.focus_entered.connect(button.add_theme_color_override.bind("font_hover_color", INK))
	button.focus_exited.connect(button.add_theme_color_override.bind("font_hover_color", PAPER))
	column.add_child(button)
	rows.append(button)
	return button

func add_setting(key: String) -> void:
	var row := add_button(GameSettings.OPTIONS[key][0], change_setting.bind(key, 1))
	var value := Label.new()
	value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(value)
	value.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	value.offset_left = 187
	value.offset_right = -10
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.add_theme_font_size_override("font_size", 17)
	value.add_theme_font_override("font", bold)
	row.focus_entered.connect(value.add_theme_color_override.bind("font_color", INK))
	row.focus_exited.connect(value.add_theme_color_override.bind("font_color", PAPER))
	setting_labels[key] = value
	update_setting_label(key)
	row.gui_input.connect(setting_input.bind(key, row))

func setting_input(event: InputEvent, key: String, row: Button) -> void:
	var value: Label = setting_labels[key]
	var midpoint := value.position.x + value.size.x * 0.5
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.position.x < midpoint:
		row.accept_event()
		change_setting(key, -1)
	elif event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		row.accept_event()
		change_setting(key, -1 if event.is_action_pressed("ui_left", true) else 1)

func change_setting(key: String, direction: int) -> void:
	settings.change(key, direction)
	update_setting_label(key)
	if key == "vsync":
		settings.apply_vsync()
	elif key in ["display", "resolution"]:
		settings.apply_display(get_window())
	else:
		settings.apply_to_race(race)
	queue_redraw()

func update_setting_label(key: String) -> void:
	var text: String = GameSettings.OPTIONS[key][1][settings.values[key]]
	setting_labels[key].text = "‹    %s    ›" % text

func _input(event: InputEvent) -> void:
	var previous_pad := pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.35):
		pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		pad = false
	if previous_pad != pad:
		queue_redraw()
	var tune: bool = event is InputEventKey and event.keycode == KEY_F3 and event.is_pressed() and not event.is_echo()
	var menu: bool = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START and event.is_pressed()
	if page == Page.DRIVE and event is InputEventJoypadButton and event.button_index == JOY_BUTTON_B:
		return
	if not (tune or menu or event.is_action_pressed("ui_cancel")):
		return
	get_viewport().set_input_as_handled()
	match page:
		Page.DRIVE:
			if tune:
				open_handling()
			else:
				show_page(Page.PAUSE)
		Page.PAUSE:
			if tune:
				open_handling()
			else:
				resume()
		Page.SETTINGS:
			leave_settings()
		Page.TRACK_LOG:
			show_page(Page.TITLE)
		Page.HANDLING:
			tuner.close_panel()

func word(at: Vector2, text: String, pixels: int, color: Color, font: Font = bold) -> void:
	if font == logo:
		draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(-0.17, 1), at))
		draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)
		draw_set_transform_matrix(Transform2D.IDENTITY)
	else:
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)

func _draw() -> void:
	if race_day.visible:
		return
	if not showroom.current:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.08, 0.09, 0.40))
	var edge := menu_width
	var height := size.y
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(edge+48,0),Vector2(edge-28,height),Vector2(0,height)]), INK)
	draw_line(Vector2(edge+48,0),Vector2(edge-28,height),ORANGE,5,true)
	var center := size.y*0.5
	if page == Page.PAUSE:
		word(Vector2(54,center-188),"LARKHALL   /   TIME TRIAL",16,ORANGE)
		word(Vector2(51,center-123),"Paused",54,PAPER,logo)
	elif page == Page.SETTINGS:
		word(Vector2(53,center-235),"Settings",48,PAPER,logo)
		if settings.save_failed:
			word(Vector2(54,center+281),"Could not save settings",16,ORANGE)
	var hint := "D-pad   Navigate       A   Select" if pad else "↑ ↓   Navigate       Enter   Select"
	if page == Page.SETTINGS:
		hint = "D-pad   Change       B   Back" if pad else "← →   Change       Esc   Back"
	word(Vector2(55,height-36), hint, 15, MUTED)
