class_name GameSettings
extends RefCounted

const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160)]
const OPTIONS := {
	"units": ["Speed units", ["MPH", "KM/H"], 0],
	"display": ["Display", ["Windowed", "Fullscreen"], 0],
	"resolution": ["Resolution", ["1280 × 720", "1920 × 1080", "2560 × 1440", "3840 × 2160"], 0],
	"quality": ["Graphics", ["Low", "Medium", "High", "Ultra"], 2],
	"shadows": ["Shadows", ["Off", "Low", "High"], 2],
	"zoom": ["Camera zoom", ["75%", "80%", "85%", "90%", "95%", "100%", "105%", "110%", "115%", "120%", "125%", "130%", "135%", "140%", "145%", "150%"], 5],
	"vsync": ["VSync", ["Off", "On"], 1],
	"engine": ["Engine volume", ["Off", "10%", "20%", "30%", "40%", "50%", "60%", "70%", "80%", "90%", "100%"], 7],
	"sensitivity": ["Stick sensitivity", ["50%", "60%", "70%", "80%", "90%", "100%", "110%", "120%", "130%", "140%", "150%"], 5],
	"stick_zone": ["Stick deadzone", ["0%", "5%", "10%", "15%", "20%", "25%", "30%"], 3],
	"trigger_zone": ["Trigger deadzone", ["0%", "2%", "4%", "6%", "8%", "10%", "12%", "14%", "16%", "18%", "20%"], 2],
}
const CONTROLLER := ["sensitivity", "stick_zone", "trigger_zone"]
var layout_id := "larkhall_track_a"
var class_id := "bambino"
var values := {}
var path: String
var save_failed := false

func _init(profile: String) -> void:
	path = profile
	var config := ConfigFile.new()
	if not path.is_empty() and FileAccess.file_exists(path) and config.load(path) != OK:
		config.clear()
	for key: String in OPTIONS:
		var default_index: int = OPTIONS[key][2]
		var index: Variant = config.get_value("game", key, default_index)
		values[key] = index if index is int and index >= 0 and index < OPTIONS[key][1].size() else default_index
	var trial := preload("res://race/trial_selection.gd")
	var layout: Variant = config.get_value("trial", "layout", layout_id)
	var kart_class: Variant = config.get_value("trial", "class", class_id)
	if layout is String and trial.LAYOUTS.has(layout):
		layout_id = layout
	if kart_class is String and trial.CLASSES.has(kart_class):
		class_id = kart_class

func change(key: String, direction: int) -> void:
	var count: int = OPTIONS[key][1].size()
	var next: int = values[key] + direction
	values[key] = clampi(next, 0, count-1) if key in ["zoom", "engine"] or key in CONTROLLER else posmod(next, count)
	save()

func save() -> void:
	if path.is_empty():
		return
	var config := ConfigFile.new()
	config.set_value("trial", "layout", layout_id)
	config.set_value("trial", "class", class_id)
	for option: String in values:
		config.set_value("game", option, values[option])
	var temp := "%s.%d.tmp" % [path, OS.get_process_id()]
	var result := config.save(temp)
	if result == OK:
		result = DirAccess.rename_absolute(temp, path)
	save_failed = result != OK
	if save_failed:
		if FileAccess.file_exists(temp):
			DirAccess.remove_absolute(temp)
		push_warning("Settings could not be saved: %s" % error_string(result))

func apply_to_race(race: Node) -> void:
	race.kart.engine_volume = values.engine * 0.1
	if race.practice and race.practice.rival:
		race.practice.rival.engine_volume = race.kart.engine_volume
	race.kart.stick_sensitivity = (50 + 10 * values.sensitivity) / 100.0
	for action in ["steer_left", "steer_right"]:
		InputMap.action_set_deadzone(action, values.stick_zone * 0.05)
	for action in ["throttle", "brake"]:
		InputMap.action_set_deadzone(action, values.trigger_zone * 0.02)
	race.hud.use_mph = values.units == 0
	race.follow_camera.set_zoom_percent(75 + values.zoom * 5)
	var environment: Environment = race.get_node("World").environment
	environment.ssao_enabled = values.quality >= 2
	var sun: DirectionalLight3D = race.get_node("Sun")
	sun.shadow_enabled = values.shadows > 0
	sun.directional_shadow_max_distance = 65.0 if values.shadows == 1 else 110.0
	sun.shadow_blur = 0.25 if values.shadows == 1 else 0.9
	var viewport := race.get_viewport()
	viewport.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_2X, Viewport.MSAA_4X][values.quality]
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if values.quality == 0 else Viewport.SCREEN_SPACE_AA_DISABLED

func apply_display(window: Window) -> void:
	if DisplayServer.get_name() == "headless" or window.is_embedded() or Engine.is_embedded_in_editor():
		return
	var requested: Vector2i = RESOLUTIONS[values.resolution]
	if values.display == 1:
		window.mode = Window.MODE_FULLSCREEN
	else:
		window.mode = Window.MODE_WINDOWED
		var area := DisplayServer.screen_get_usable_rect(window.current_screen)
		var available := area.size - Vector2i(24, 64)
		var fit := minf(1.0, minf(float(available.x)/requested.x, float(available.y)/requested.y))
		window.size = Vector2i(Vector2(requested)*fit)
		window.position = area.position + (area.size-window.size)/2
	# Keep the interface native even when the 3D resolution exceeds the screen.
	window.scaling_3d_scale = clampf(float(requested.y)/maxi(window.size.y, 1), 0.25, 2.0)
	apply_vsync()

func apply_vsync() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if values.vsync else DisplayServer.VSYNC_DISABLED)
