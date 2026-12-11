extends PanelContainer

# The controls map directly to the live kart resource and to the saved profile.
const CONTROLS := {
	"lift_off_mps2": ["Lift-off braking", "m/s²", 0.0, 12.0, 0.25],
	"brake_mps2": ["Brake strength", "m/s²", 12.5, 25.0, 0.5],
	"steer_rate": ["Steering response", "/s", 2.0, 16.0, 0.25],
	"slip_recovery_per_sec": ["Lateral grip recovery", "/s", 4.0, 32.0, 0.5],
	"cornering_accel_mps2": ["Cornering grip", "m/s²", 10.0, 30.0, 0.5],
	"oversteer": ["Oversteer", "", 0.0, 1.0, 0.05],
}
var profile_path := "user://handling.cfg"
var setup: KartSetup
var defaults: KartSetup
var sliders := {}
var values := {}
var status := Label.new()

func bind(live_setup: KartSetup) -> void:
	setup = live_setup
	defaults = live_setup.duplicate() as KartSetup
	var profile := ConfigFile.new()
	if not profile_path.is_empty() and FileAccess.file_exists(profile_path) and profile.load(profile_path) == OK:
		for key: String in CONTROLS:
			var saved: Variant = profile.get_value("handling", key, defaults.get(key))
			if (saved is int or saved is float) and is_finite(float(saved)):
				setup.set(key, clampf(saved, CONTROLS[key][2], CONTROLS[key][3]))

	var style := StyleBoxFlat.new()
	style.bg_color = Color("#172d30")
	style.set_content_margin_all(20.0)
	add_theme_stylebox_override("panel", style)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 340.0
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var title := Label.new()
	title.text = "Bambino kart handling"
	title.add_theme_font_size_override("font_size", 24)
	column.add_child(title)
	for key: String in CONTROLS:
		var definition: Array = CONTROLS[key]
		var row := HBoxContainer.new()
		column.add_child(row)
		var name_label := Label.new()
		name_label.text = definition[0]
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var readout := Label.new()
		readout.modulate = Color("#ffb479")
		row.add_child(readout)
		values[key] = readout
		var slider := HSlider.new()
		slider.min_value = definition[2]
		slider.max_value = definition[3]
		slider.step = definition[4]
		slider.custom_minimum_size.y = 24
		slider.focus_mode = Control.FOCUS_ALL
		column.add_child(slider)
		sliders[key] = slider
		slider.value_changed.connect(change_value.bind(key))
		set_slider(key, setup.get(key))

	var actions := HBoxContainer.new()
	column.add_child(actions)
	var restore := Button.new()
	restore.text = "Restore defaults"
	restore.pressed.connect(restore_defaults)
	actions.add_child(restore)
	var resume := Button.new()
	resume.text = "Save & drive"
	resume.pressed.connect(close_panel)
	actions.add_child(resume)
	column.add_child(status)
	status.text = "Driving paused   ·   F3 / Menu to resume"

func set_slider(key: String, value: float) -> void:
	var slider: HSlider = sliders[key]
	slider.set_value_no_signal(value)
	change_value(slider.value, key)

func change_value(value: float, key: String) -> void:
	setup.set(key, value)
	var unit: String = CONTROLS[key][1]
	values[key].text = str(value) if unit.is_empty() else "%s %s" % [str(value), unit]

func restore_defaults() -> void:
	for key: String in CONTROLS:
		set_slider(key, defaults.get(key))

func _input(event: InputEvent) -> void:
	if setup == null:
		return
	var key_toggle: bool = event is InputEventKey and event.keycode == KEY_F3 and event.pressed and not event.echo
	var pad_toggle: bool = event is InputEventJoypadButton and event.button_index == JOY_BUTTON_START and event.pressed
	if key_toggle or pad_toggle:
		get_viewport().set_input_as_handled()
		if visible:
			close_panel()
		else:
			show()
			get_tree().paused = true
			sliders.lift_off_mps2.grab_focus()

func close_panel() -> void:
	var profile := ConfigFile.new()
	for key: String in CONTROLS:
		profile.set_value("handling", key, setup.get(key))
	if not profile_path.is_empty() and profile.save(profile_path) != OK:
		push_warning("Could not save the local kart settings. They still apply to this drive.")
	hide()
	get_tree().paused = false
