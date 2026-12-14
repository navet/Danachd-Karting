extends SceneTree

# Record Godot's game mix directly. Run in real time without --fixed-fps.
func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	var race = load("res://race/main.tscn").instantiate()
	race.settings_path = ""
	race.get_node("LapTiming").record_path = "user://audio_test_%d.cfg" % OS.get_process_id()
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(race)
	var menus = race.get_node("Overlay/Menus")
	menus.open_settings()
	for tick in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var out := OS.get_cmdline_user_args()[0]
	root.get_texture().get_image().save_png(out.path_join("engine-settings.png"))
	menus.leave_settings()
	var effect := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, effect)
	effect.set_recording_active(true)
	menus.start_trial()
	await create_timer(1.2).timeout
	Input.action_press("throttle")
	await create_timer(3.45).timeout
	Input.action_release("throttle")
	await create_timer(0.85).timeout
	Input.action_press("brake")
	await create_timer(0.75).timeout
	Input.action_release("brake")
	menus.open_title()
	await create_timer(0.7).timeout
	menus.start_race()
	await create_timer(1).timeout
	Input.action_press("throttle")
	await create_timer(5.7).timeout
	Input.action_release("throttle")
	menus.open_title()
	await create_timer(0.4).timeout
	effect.set_recording_active(false)
	var recording := effect.get_recording()
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0)-1)
	print("Engine capture ", recording.get_length(), " s / ", recording.mix_rate, " Hz")
	quit(recording.save_to_wav(out.path_join("two-stroke.wav")))
