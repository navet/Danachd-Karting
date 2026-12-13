extends SceneTree

func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	var race = load("res://race/main.tscn").instantiate()
	var record := "user://trial_capture_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	race.settings_path = ""
	race.get_node("LapTiming").record_path = record
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(race)
	var menus = race.get_node("Overlay/Menus")
	menus.start_trial()
	var pilot = preload("res://kart/ai_driver.gd").new()
	pilot.prepare(race.kart)
	pilot.index = race.track.line.size()-4
	pilot.furthest = pilot.index
	pilot.started = true
	race.kart.controller = pilot.drive
	var clock: LapTiming = race.timing
	var hairpin: int = race.track.features.nearest_sample(Vector2(959, 761))
	var crossed := false
	var turned := false
	for tick in 7000:
		await physics_frame
		if not crossed and clock.state == LapTiming.State.RUNNING:
			await shot("start-line-crossing")
			crossed = true
			RenderingServer.render_loop_enabled = false
		if not turned and pilot.index == hairpin:
			RenderingServer.render_loop_enabled = true
			await shot("time-trial")
			turned = true
			RenderingServer.render_loop_enabled = false
		if clock.completed > 0:
			break
	RenderingServer.render_loop_enabled = true
	if FileAccess.file_exists(record):
		DirAccess.remove_absolute(record)
	if clock.ghost_ms == 0 or not turned or not crossed:
		push_error("Time Trial capture did not complete a clean lap")
		quit(1)
		return
	# Lift on the next lap to leave room to see the actual replay.
	pilot.traffic_limit = 11.0
	for tick in 134:
		await physics_frame
	await shot("pb-ghost")
	menus.show_page(menus.Page.PAUSE)
	await shot("pause")
	menus.open_handling()
	await shot("handling")
	quit()

func shot(name: String) -> void:
	for tick in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var out := OS.get_cmdline_user_args()[0]
	if root.get_texture().get_image().save_png(out.path_join(name+".png")) != OK:
		quit(1)
	print("Captured ", name)
