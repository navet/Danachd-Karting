extends Control

enum Page { DRIVE, TITLE, TRACK_LOG, PAUSE, SETTINGS, HANDLING, GARAGE, CONTROLLER, RACE_SETUP, RESULTS, MEETING_SETUP, WEEKEND, WORKSHOP, QUICK_DRIVE, PADDOCK, PRACTICE }
const Practice = preload("res://race/ai_practice.gd")
var practice_parent := Page.QUICK_DRIVE
var practice_row := 1
var paddock := preload("res://ui/paddock.gd").new()
const Career = preload("res://race/career.gd")
var workshop := preload("res://ui/workshop.gd").new()
var entry_error := ""
const WeekendView = preload("res://ui/weekend_view.gd")
const Sprint = preload("res://race/sprint.gd")
var length_index := 1
var level := 1
var editor := preload("res://ui/driver_editor.gd").new()
const INK := Color("#06283d")
const PANEL := Color("#143e56")
const PAPER := Color("#fffaf5")
const ORANGE := Color("#ff883e")
const MUTED := Color("#bfd0d5")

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
	race.trial.select(race, settings.layout_id, settings.class_id)
	settings.apply_to_race(race)
	if not profile.is_empty():
		settings.apply_display(get_window())
	if title:
		open_title()
	else:
		hide()

func _process(dt: float) -> void:
	if page == Page.CONTROLLER:
		queue_redraw()
	if showroom.current and page != Page.TRACK_LOG:
		time += dt
		frame_kart()

func frame_kart() -> void:
	var kart: PlayerKart = race.kart
	if page == Page.PADDOCK:
		frame_showroom(kart.position + Vector3.UP*0.5, Vector3(0.82+0.08*sin(time*0.28),0.55,-0.86), 2.62, Vector2(918,274))
		return
	if page == Page.WORKSHOP:
		workshop.frame(self, kart)
		return
	var focus := kart.position + Vector3.UP * 0.41
	var angle := 0.77 + sin(time * 0.22) * 0.16
	if page == Page.GARAGE:
		focus += Vector3.UP * 0.19
		var view := Vector3(sin(angle), 0.52, -cos(angle))
		if editor.rear_view:
			view = Vector3(sin(angle-0.48), 0.46, 1)
		frame_showroom(focus, kart.basis * view, 1.85, Vector2(902, 339))
		return
	var offset := Vector3(sin(angle), 0.375 + sin(time * 0.16)*0.055, -cos(angle))
	frame_showroom(focus, kart.basis * offset, 2.28, Vector2(876, 340))

func frame_showroom(focus: Vector3, offset: Vector3, height: float, at: Vector2) -> void:
	showroom.global_position = focus + offset.normalized() * maxf(6.0, height * 1.6)
	showroom.look_at(focus)
	showroom.size = height
	var shift := Vector2(640, 360) - at
	showroom.global_position += (showroom.basis.x * shift.x - showroom.basis.y * shift.y) * height / 720

func open_title() -> void:
	if workshop.bay:
		workshop.bay.hide()
	race.end_sprint()
	race.end_practice()
	race.in_weekend = false
	race.in_career = false
	race.restart()
	# Stage the kart by the first striped kerb while the simulation is paused.
	var track: LarkhallTrack = race.track
	var index: int = track.features.nearest_sample(Vector2(805, 600))
	var position_2d: Vector2 = track.features.edge(index, -2.16)
	var direction := track.world_point(track.features.centre[index+1] - track.features.centre[index-1])
	race.kart.place_at(Transform3D(Basis.looking_at(direction), track.world_point(position_2d)))
	race.kart.model.set_steer(0.20)
	race.get_node("Ghost").hide()
	race.timing.last_ms = 0
	race.timing.completed = 0
	showroom.current = true
	time = 0.0
	show_page(Page.TITLE)

func quick_drive(index := 0) -> void:
	show_page(Page.QUICK_DRIVE)
	rows[index].grab_focus()

func leave_quick_drive() -> void:
	show_page(Page.TITLE)
	rows[1].grab_focus()

func open_paddock(focus := "") -> void:
	if race.weekend.damaged:
		race_day.warning = "Save unreadable. Check the weekend file."
		race_day.queue_redraw()
		return
	if race.weekend.career.stage == Career.Stage.NEW:
		var problem: String = race.weekend.career_change("open")
		if problem:
			race_day.warning = problem
			race_day.queue_redraw()
			return
	if race.in_career:
		race.end_sprint()
		race.end_practice()
		race.in_career = false
		race.restart()
	race.get_node("Ghost").hide()
	showroom.current = true
	workshop.stage(self)
	show_page(Page.PADDOCK)
	for row in rows:
		if row.text == focus:
			row.grab_focus()
			break

func new_meeting() -> void:
	entry_error = race.weekend.career_change("open")
	if entry_error:
		queue_redraw()
	else:
		open_paddock()

func enter_club() -> void:
	entry_error = ""
	if race.weekend.career.stage == Career.Stage.READY:
		entry_error = race.weekend.career_change("enter")
	elif race.weekend.save_failed:
		race.weekend.save()
		if race.weekend.save_failed:
			entry_error = "Save failed. Try again before racing."
	if entry_error:
		queue_redraw()
		return
	race.in_career = true
	start_race()

func open_practice() -> void:
	practice_parent = page
	practice_row = maxi(0, rows.find(get_viewport().gui_get_focus_owner()))
	show_page(Page.PRACTICE)

func leave_practice_menu() -> void:
	show_page(practice_parent)
	rows[practice_row].grab_focus()

func start_practice(mode: Practice.Mode) -> void:
	# Choosing Back must never replace an existing weekend or charge an entry.
	if practice_parent == Page.MEETING_SETUP:
		entry_error = race.weekend.start(Sprint.LENGTHS[length_index], level, true)
		if entry_error:
			queue_redraw()
			return
	race.in_weekend = practice_parent in [Page.MEETING_SETUP, Page.WEEKEND]
	race.in_career = practice_parent == Page.PADDOCK
	race.begin_practice(mode)
	start_trial()

func end_quick_practice() -> void:
	open_title()
	quick_drive(1)

func start_race() -> void:
	if not race.in_weekend and not race.in_career:
		entry_error = race.weekend.transaction("single")
		if not entry_error.is_empty():
			queue_redraw()
			return
	if not race.sprint:
		race.begin_sprint(Sprint.LENGTHS[length_index], level)
	start_trial()

func show_results() -> void:
	race.weekend.record(race.sprint, race.in_weekend, race.in_career)
	show_page(Page.RESULTS)

func weekend_menu() -> void:
	if race.in_weekend:
		open_title()
	show_page(Page.WEEKEND if race.weekend.started else Page.MEETING_SETUP)

func leave_weekend() -> void:
	if page == Page.MEETING_SETUP and race.weekend.started:
		show_page(Page.WEEKEND)
	else:
		quick_drive(3)

func enter_weekend() -> void:
	entry_error = ""
	if page == Page.MEETING_SETUP:
		entry_error = race.weekend.start(Sprint.LENGTHS[length_index], level)
	else:
		entry_error = race.weekend.transaction("meeting")
	if not entry_error.is_empty():
		queue_redraw()
		return
	if race.weekend.save_failed:
		race.weekend.save()
		if race.weekend.save_failed:
			entry_error = "Retry save before continuing"
			queue_redraw()
			return
	race.in_weekend = true
	start_race()

func race_setup() -> void:
	if race.sprint:
		open_title()
	show_page(Page.RACE_SETUP)

func leave_setup() -> void:
	quick_drive(2)

func change_race(key: String, step: int) -> void:
	if key == "laps":
		length_index = posmod(length_index+step, Sprint.LENGTHS.size())
	else:
		level = posmod(level+step, Sprint.DIFFICULTIES.size())
	rows[1].text = "Race length          ‹   %d laps   ›" % Sprint.LENGTHS[length_index]
	rows[2].text = "Difficulty                ‹   %s   ›" % Sprint.DIFFICULTIES[level]

func start_trial() -> void:
	if workshop.bay:
		workshop.bay.hide()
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
	var settings_row := { Page.TITLE: 3, Page.TRACK_LOG: 2, Page.PAUSE: 3 }
	rows[settings_row[settings_parent]].grab_focus()

func open_handling() -> void:
	if race.sprint:
		return
	page = Page.HANDLING
	get_tree().paused = true
	hide()
	tuner.open_panel()

func show_page(next: Page) -> void:
	entry_error = ""
	page = next
	get_tree().paused = true
	show()
	race.hud.hide()
	for row in rows:
		row.get_parent().remove_child(row)
		row.queue_free()
	rows.clear()
	setting_labels.clear()
	race_day.visible = page in [Page.TITLE, Page.TRACK_LOG, Page.QUICK_DRIVE]
	column.visible = not race_day.visible
	if race_day.visible:
		race_day.prepare(race, page == Page.TRACK_LOG, page == Page.QUICK_DRIVE)
	match page:
		Page.TITLE:
			frame_kart()
			add_button("Start Career" if race.weekend.career.stage == Career.Stage.NEW else "Continue Career", open_paddock)
			add_button("Quick Drive", quick_drive)
			add_button("Garage", workshop.open.bind(self))
			add_button("Settings", open_settings)
			add_button("Quit Game", get_tree().quit)
		Page.PADDOCK:
			paddock.build(self)
			frame_kart()
		Page.QUICK_DRIVE:
			frame_kart()
			add_button("Time Trial", show_page.bind(Page.TRACK_LOG))
			add_button("Practice", open_practice)
			add_button("Single Race", race_setup)
			add_button("Race Weekend", weekend_menu)
			add_button("Back", leave_quick_drive)
		Page.PRACTICE:
			for mode in Practice.Mode.values():
				add_button(Practice.LABELS[mode], start_practice.bind(mode)).focus_entered.connect(queue_redraw)
			add_button("Back", leave_practice_menu).focus_entered.connect(queue_redraw)
		Page.WORKSHOP:
			workshop.build(self)
			frame_kart()
		Page.WEEKEND:
			if race.weekend.orders.size() < 4:
				var fee := "" if race.weekend.owner.data.paid else "   £%d" % race.weekend.owner.WEEKEND
				add_button("Start " + race.weekend.next_session() + fee, enter_weekend)
			if race.weekend.orders.is_empty():
				add_button("Practice", open_practice)
			if race.weekend.save_failed:
				add_button("Retry save", retry_weekend_save)
			add_button("New weekend", show_page.bind(Page.MEETING_SETUP))
			add_button("Quick Drive", leave_weekend)
		Page.RACE_SETUP, Page.MEETING_SETUP:
			var weekend := page == Page.MEETING_SETUP
			if weekend:
				add_button("Start qualifying    £%d" % race.weekend.owner.WEEKEND, enter_weekend)
			else:
				add_button("Start race    £%d" % race.weekend.owner.SINGLE, start_race)
			for key: String in ["laps", "level"]:
				var button := add_button("", change_race.bind(key, 1))
				button.gui_input.connect(field_input.bind(button, key))
			if weekend:
				add_button("Practice", open_practice)
				add_button("Back", leave_weekend)
			else:
				add_button("Back", leave_setup)
			change_race("laps", 0)
		Page.RESULTS:
			if race.in_career:
				add_button("Back to paddock", open_paddock)
				if race.weekend.save_failed:
					add_button("Retry save", retry_weekend_save)
			elif race.in_weekend:
				add_button("Weekend standings", weekend_menu)
				if race.weekend.save_failed:
					add_button("Retry save", retry_weekend_save)
			else:
				add_button("Race again    £%d" % race.weekend.owner.SINGLE, start_race)
				add_button("Race setup", race_setup)
				if race.weekend.save_failed:
					add_button("Retry save", retry_weekend_save)
			add_button("Main menu", open_title)
		Page.GARAGE:
			editor.open(race.driver)
			frame_kart()
			add_button("Driver name", edit_name)
			for key: String in ["number", "shell", "stripe"]:
				var button := add_button("", edit_field.bind(key, 1))
				button.gui_input.connect(field_input.bind(button, key))
			add_button("Save profile", leave_garage.bind(true))
			add_button("Cancel", leave_garage.bind(false))
			add_button("View rear", toggle_view)
			refresh_driver()
		Page.TRACK_LOG:
			var track: LarkhallTrack = race.track
			var corner := track.world_point(track.features.from_plan(Vector2(480, 566)))
			frame_showroom(corner, Vector3(0.3, 1.6, 1), 74.0, Vector2(395, 370))
			add_button("Start Time Trial", start_trial)
			add_button("Back", quick_drive)
			add_button("Settings", open_settings)
			for key: String in ["layout", "class"]:
				var button := add_button("", change_trial.bind(key, 1))
				button.gui_input.connect(field_input.bind(button, key))
			refresh_trial()
		Page.PAUSE:
			add_button("Resume", resume)
			add_button("Restart", start_trial)
			var handling := add_button("Class setup locked" if race.sprint else "Kart handling", open_handling)
			handling.disabled = race.sprint != null
			add_button("Settings", open_settings)
			if race.in_career:
				add_button("End practice" if race.practice else "Leave session", open_paddock)
			elif race.in_weekend:
				add_button("End practice" if race.practice else "Leave session", weekend_menu)
			elif race.practice:
				add_button("End practice", end_quick_practice)
			add_button("Return to main menu", open_title)
		Page.SETTINGS:
			for key: String in GameSettings.OPTIONS:
				if key not in GameSettings.CONTROLLER:
					add_setting(key)
			add_button("Controller    ›", show_page.bind(Page.CONTROLLER))
			add_button("Back", leave_settings)
		Page.CONTROLLER:
			for key: String in GameSettings.CONTROLLER:
				add_setting(key)
			add_button("Restore defaults", reset_controls)
			add_button("Back", leave_controller)
	for i in rows.size():
		rows[i].focus_neighbor_top = rows[i].get_path_to(rows[posmod(i-1, rows.size())])
		rows[i].focus_neighbor_bottom = rows[i].get_path_to(rows[(i+1)%rows.size()])
		if page == Page.TRACK_LOG:
			if i < 3:
				rows[i].focus_neighbor_left = rows[i].get_path_to(rows[posmod(i-1, 3)])
				rows[i].focus_neighbor_right = rows[i].get_path_to(rows[(i+1)%3])
				rows[i].focus_neighbor_top = rows[i].get_path_to(rows[4])
				rows[i].focus_neighbor_bottom = rows[i].get_path_to(rows[3])
			elif i == 3:
				rows[i].focus_neighbor_top = rows[i].get_path_to(rows[0])
	if page == Page.PAUSE and race.sprint:
		rows[1].focus_neighbor_bottom = rows[1].get_path_to(rows[3])
		rows[3].focus_neighbor_top = rows[3].get_path_to(rows[1])
	rows[workshop.selection if page == Page.WORKSHOP else 0].grab_focus()
	layout()

func retry_weekend_save() -> void:
	race.weekend.save()
	show_page(page)

func layout() -> void:
	queue_redraw()
	if race_day.visible:
		return
	menu_width = 510.0 if page in [Page.SETTINGS, Page.CONTROLLER] else 430.0
	column.position = Vector2(54, 164 if page in [Page.SETTINGS, Page.CONTROLLER] else 268)
	if page == Page.PADDOCK:
		menu_width = 554
		column.position = Vector2(54, 244)
	elif page == Page.WORKSHOP:
		menu_width = 554
		column.position = Vector2(54, workshop.top())
	elif page in [Page.RESULTS, Page.WEEKEND]:
		menu_width = 414
		column.position = Vector2(925, 334 if page == Page.WEEKEND else 370)
		if rows.size() > 3:
			for row in rows:
				row.custom_minimum_size.y = 43
	elif page in [Page.RACE_SETUP, Page.MEETING_SETUP, Page.PRACTICE]:
		menu_width = 530
		column.position.y = 239
	elif page == Page.GARAGE:
		menu_width = 530
		column.position.y = 182
	column.size = Vector2(menu_width-110, 0)

func refresh_trial() -> void:
	rows[3].text = "‹    Layout     /     %s    ›" % race.trial.layout_name()
	rows[4].text = "‹    Class     /     %s    ›" % race.trial.class_label()

func change_trial(key: String, step: int) -> void:
	var trial = race.trial
	var layout: String = trial.layout_id
	var kart_class: String = trial.class_id
	if key == "layout":
		var choices: Array = trial.LAYOUTS.keys()
		layout = choices[posmod(choices.find(layout)+step, choices.size())]
	else:
		var choices: Array = trial.CLASSES.keys()
		kart_class = choices[posmod(choices.find(kart_class)+step, choices.size())]
	if trial.select(race, layout, kart_class):
		settings.layout_id = layout
		settings.class_id = kart_class
		settings.save()
		var focus := race_day.selected
		race_day.prepare(race, true)
		race_day.selected = focus
		refresh_trial()
		if settings.save_failed:
			race_day.warning = "Could not save trial selection"
	else:
		race_day.warning = "Unsaved lap. Retry before switching."
	race_day.queue_redraw()

func reset_controls() -> void:
	for key: String in GameSettings.CONTROLLER:
		settings.values[key] = GameSettings.OPTIONS[key][2]
		update_setting_label(key)
	settings.apply_to_race(race)
	settings.save()

func leave_controller() -> void:
	show_page(Page.SETTINGS)
	rows[-2].grab_focus()

func edit_name() -> void:
	editor.begin_name()
	refresh_driver()

func toggle_view() -> void:
	editor.rear_view = not editor.rear_view
	rows[6].text = "View front" if editor.rear_view else "View rear"
	frame_kart()

func edit_field(key: String, direction: int) -> void:
	editor.change(key, direction)
	race.kart.model.apply_driver(editor.draft)
	refresh_driver()

func field_input(event: InputEvent, button: Button, key: String) -> void:
	var change := change_trial if page == Page.TRACK_LOG else edit_field
	if page == Page.PADDOCK:
		change = paddock.adjust.bind(self)
	if page == Page.WORKSHOP:
		change = workshop.adjust.bind(self)
	if page in [Page.RACE_SETUP, Page.MEETING_SETUP]:
		change = change_race
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		button.accept_event()
		change.call(key, -1 if event.is_action_pressed("ui_left", true) else 1)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.position.x < button.size.x * 0.5:
		button.accept_event()
		change.call(key, -1)

func refresh_driver() -> void:
	var profile := editor.draft
	var name_text := profile.driver_name
	if editor.editing:
		name_text = name_text.insert(editor.cursor, "│")
	rows[0].text = "Name     " + name_text
	rows[1].text = "Race number      ‹  %d  ›" % profile.number
	rows[2].text = "Helmet shell       ‹  %s  ›" % profile.shell
	rows[3].text = "Helmet stripe      ‹  %s  ›" % profile.stripe
	for row in rows:
		row.add_theme_font_size_override("font_size", 18)
	queue_redraw()

func leave_garage(save: bool) -> void:
	if save:
		if not editor.draft.save():
			editor.message = "Could not save profile. Try again."
			queue_redraw()
			return
		race.apply_driver(editor.draft)
	else:
		race.kart.model.apply_driver(race.driver)
	workshop.switch(self, workshop.Tab.KART, 6)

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
	var compact := page in [Page.SETTINGS, Page.CONTROLLER, Page.WORKSHOP, Page.PADDOCK]
	button.custom_minimum_size.y = 40 if page == Page.SETTINGS else (45 if compact else 55)
	button.add_theme_font_override("font", bold)
	button.add_theme_font_size_override("font_size", 18 if compact else 21)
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
	if page == Page.CONTROLLER and event is InputEventJoypadMotion:
		# The live meters read Input directly. Moving the stick to test its
		# response must not also operate the focused setting or navigation.
		get_viewport().set_input_as_handled()
		return
	if page == Page.GARAGE and editor.editing:
		if event is InputEventMouseButton and event.pressed:
			editor.draft.driver_name = editor.draft.driver_name.strip_edges()
			if editor.draft.driver_name.is_empty():
				editor.draft.driver_name = editor.original
			editor.editing = false
		elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
			editor.name_input(event)
			get_viewport().set_input_as_handled()
		refresh_driver()
		return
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
		Page.CONTROLLER:
			leave_controller()
		Page.TRACK_LOG:
			quick_drive()
		Page.QUICK_DRIVE:
			leave_quick_drive()
		Page.PRACTICE:
			leave_practice_menu()
		Page.PADDOCK:
			open_title()
		Page.RACE_SETUP:
			leave_setup()
		Page.MEETING_SETUP, Page.WEEKEND:
			leave_weekend()
		Page.RESULTS:
			if race.in_career:
				open_paddock()
			else:
				open_title()
		Page.GARAGE:
			leave_garage(false)
		Page.WORKSHOP:
			workshop.back(self)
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
	if page == Page.PADDOCK:
		paddock.draw(self)
		return
	if page == Page.WORKSHOP:
		workshop.draw(self)
		return
	if page == Page.RESULTS:
		draw_results()
		return
	if page == Page.WEEKEND:
		WeekendView.standings(self, race.weekend)
		return
	if page in [Page.GARAGE, Page.RACE_SETUP, Page.MEETING_SETUP, Page.PRACTICE]:
		draw_rect(Rect2(0, 0, 530, 720), race_day.NAVY)
		draw_rect(Rect2(530, 0, 6, 720), race_day.ORANGE)
		if page == Page.PRACTICE:
			draw_practice_menu()
			return
		if page == Page.MEETING_SETUP:
			WeekendView.briefing(self, race.weekend)
		elif page == Page.RACE_SETUP:
			draw_briefing()
		else:
			race_day_header()
		if page != Page.GARAGE:
			var balance := "Available   £%d" % race.weekend.owner.data.cash
			word(Vector2(54, 222), entry_error if entry_error else balance, 16, ORANGE)
		return
	if not showroom.current:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.08, 0.09, 0.40))
	var edge := menu_width
	var height := size.y
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(edge+48,0),Vector2(edge-28,height),Vector2(0,height)]), INK)
	draw_line(Vector2(edge+48,0),Vector2(edge-28,height),ORANGE,5,true)
	var center := size.y*0.5
	if page == Page.PAUSE:
		var mode: String = race.trial.layout_name().to_upper()
		if race.sprint:
			mode = race.sprint.session_name.to_upper()
		elif race.practice:
			mode = "PRACTICE   /   " + Practice.LABELS[race.practice.mode].to_upper()
		word(Vector2(54,center-188),"LARKHALL   /   " + mode,16,ORANGE)
		word(Vector2(51,center-123),"Paused",54,PAPER,logo)
	elif page in [Page.SETTINGS, Page.CONTROLLER]:
		word(Vector2(53,center-235),"Controller" if page == Page.CONTROLLER else "Settings",48,PAPER,logo)
		if page == Page.CONTROLLER:
			draw_response(478, "Steering", race.kart.steering_input(), true)
			draw_response(528, "Throttle", Input.get_action_strength("throttle"))
			draw_response(578, "Brake", Input.get_action_strength("brake"))
		if settings.save_failed:
			word(Vector2(54,center+281),"Could not save settings",16,ORANGE)
	var hint := "D-pad   Navigate       A   Select" if pad else "↑ ↓   Navigate       Enter   Select"
	if page in [Page.SETTINGS, Page.CONTROLLER]:
		hint = "D-pad   Change       B   Back" if pad else "← →   Change       Esc   Back"
	word(Vector2(55,height-36), hint, 15, MUTED)

func draw_practice_menu() -> void:
	word(Vector2(54,77), "LARKHALL    /    TRACK A    /    BAMBINO", 17, ORANGE)
	word(Vector2(49,148), "Practice", 53, PAPER, logo)
	word(Vector2(54,197), "Free running    /    No wear    /    Session timing", 17, race_day.PALE)
	var choice := rows.find(get_viewport().gui_get_focus_owner())
	var help := [
		["Track to yourself", "Try a new setup or work on your braking."],
		["Follow the blue kart", "Accelerate to start. Kart contact is off."],
		["Ride along", "Watch the AI steer, accelerate and brake."],
		["Back", "Return without starting a session."],
	]
	word(Vector2(54,523), help[choice][0], 20, ORANGE)
	word(Vector2(54,554), help[choice][1], 17, PAPER)
	if choice in [Practice.Mode.WITH_AI, Practice.Mode.WATCH_AI]:
		word(Vector2(54,582), ("Xbox X" if pad else "G") + "   Switch between karts", 16, MUTED)
	if entry_error or (practice_parent == Page.MEETING_SETUP and race.weekend.started):
		word(Vector2(54,620), entry_error if entry_error else "Starting practice replaces the saved weekend.", 16, ORANGE)
	word(Vector2(54,670), "D-pad   Navigate      A   Select      B   Back" if pad else "↑ ↓   Navigate      Enter   Select      Esc   Back", 16, MUTED)

func draw_briefing() -> void:
	word(Vector2(54, 77), "LARKHALL    /    TRACK A    /    BAMBINO", 17, ORANGE)
	word(Vector2(49, 148), "Single Race", 53, PAPER, logo)
	word(Vector2(54, 197), "8 karts     /     You start P5 in #%d" % race.driver.number, 20, race_day.PALE)
	word(Vector2(54, 505), "Finish penalty-free for £15 in sponsorship.", 17, PAPER)
	word(Vector2(54, 540), "START ON GREEN", 16, ORANGE)
	word(Vector2(54, 574), "Hold the throttle as the lights fill.", 17, PAPER)
	word(Vector2(54, 605), "Each reset or missed gate adds 2 seconds.", 17, PAPER)
	var hint := "D-pad   Change      A   Select      B   Back" if pad else "← →   Change       Enter   Select       Esc   Back"
	word(Vector2(54, 670), hint, 16, race_day.PALE)

func draw_results() -> void:
	var grid = race.sprint
	var navy := race_day.NAVY
	draw_rect(Rect2(0, 0, 1280, 720), race_day.CREAM)
	draw_rect(Rect2(875, 0, 405, 720), navy)
	draw_rect(Rect2(875, 0, 6, 720), race_day.ORANGE)
	word(Vector2(46, 67), "LARKHALL    /    TRACK A    /    BAMBINO", 18, navy)
	word(Vector2(42, 136), grid.session_name if race.in_weekend or race.in_career else "Race results", 52, navy, logo)
	for heading in [[64, "POS"], [131, "KART"], [220, "DRIVER"], [428, "BEST LAP"], [573, "LAP 1" if grid.qualifying else "PENALTY"], [704, "LAP 2" if grid.qualifying else "TOTAL"]]:
		word(Vector2(heading[0], 190), heading[1], 15, navy)
	for i in grid.standings.size():
		var entry = grid.standings[i]
		var y: int = 205 + 54*i
		var mine: bool = entry == grid.player
		var tint := PAPER if mine else navy
		draw_rect(Rect2(46, y, 780, 51), navy if mine else Color.WHITE)
		draw_rect(Rect2(46, y, 7, 51), entry.colour)
		word(Vector2(72, y+33), str(i+1), 19, tint)
		word(Vector2(131, y+33), "#%d" % entry.number, 18, ORANGE if mine else navy)
		draw_string(bold, Vector2(220, y+33), entry.driver_name, HORIZONTAL_ALIGNMENT_LEFT, 196, 18, tint)
		var best: String = race.hud.lap_time(entry.clock.best_ms) if entry.clock.best_ms else "—"
		word(Vector2(428, y+33), best, 18, tint)
		if grid.qualifying:
			for lap in 2:
				var ms: int = entry.attempts[lap]
				word(Vector2(573+131*lap, y+33), race.hud.lap_time(ms) if ms else "Deleted", 18, tint)
			continue
		word(Vector2(573, y+33), "+%d s" % entry.penalty if entry.penalty else "—", 18, tint)
		var result: String = race.hud.lap_time(roundi(entry.adjusted()*1000)) if entry.finished else "On lap %d" % (entry.clock.completed+1)
		word(Vector2(704, y+33), result, 18, tint)
	var note := "Totals include penalties. Karts still racing are ranked by distance."
	if grid.qualifying:
		note = "Best valid lap sets the %s grid. Drivers without a time start at the back." % ("final" if race.in_career else "Heat 1")
	word(Vector2(46, 678), note, 16, navy)
	WeekendView.save_status(self, race.weekend)
	word(Vector2(925, 342), entry_error if entry_error else grid.receipt, 15, ORANGE)
	word(Vector2(1100, 110), "£%d" % race.weekend.owner.data.cash, 26, PAPER)
	draw_texture_rect(race_day.LIGHT_CREST, Rect2(925, 57, 155, 72), false)
	word(Vector2(925, 202), "%d LAPS    /    %s" % [grid.laps, Sprint.DIFFICULTIES[grid.difficulty].to_upper()], 18, ORANGE)
	word(Vector2(919, 305), "P%d" % (grid.standings.find(grid.player)+1), 94, PAPER, logo)
	var destination := "Paddock" if race.in_career else "Main menu"
	word(Vector2(925, 670), ("A   Select      B   " if pad else "Enter   Select     Esc   ") + destination, 16, race_day.PALE)

func draw_response(y: int, caption: String, value: float, signed_axis := false) -> void:
	word(Vector2(55, y), caption, 17, PAPER)
	draw_rect(Rect2(156, y-12, 216, 9), PANEL)
	var start := 264 if signed_axis else 156
	var length := value * (108 if signed_axis else 216)
	draw_rect(Rect2(start + minf(0, length), y-12, absf(length), 9), ORANGE)
	if signed_axis:
		draw_rect(Rect2(263, y-16, 2, 17), PAPER)
	word(Vector2(385, y), "%d%%" % roundi(value*100), 16, MUTED)

func race_day_header() -> void:
	word(Vector2(54, 76), "HMT RACING   /   #%d" % editor.draft.number, 18, ORANGE)
	word(Vector2(49, 145), "Driver profile", 48, PAPER, logo)
	for i in 2:
		var colour := editor.draft.shell if i == 0 else editor.draft.stripe
		draw_circle(Vector2(496, 333+62*i), 12, DriverProfile.PALETTE[colour], true, -1, true)
	var hint := "D-pad   Change      A   Select      B   Back" if pad else "← →   Change       Enter   Select       Esc   Back"
	if editor.editing:
		hint = "↑ ↓   Letter    ← →   Move    X   Delete    A   Done" if pad else "Type name     Ctrl+A   Clear     Enter   Done"
	word(Vector2(54, 636), editor.message, 17, ORANGE)
	word(Vector2(54, 670), hint, 16, MUTED)
