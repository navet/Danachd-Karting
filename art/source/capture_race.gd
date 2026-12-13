extends SceneTree

func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	var race = load("res://race/main.tscn").instantiate()
	race.settings_path = ""
	race.get_node("LapTiming").record_path = "user://race_preview_%d.cfg" % OS.get_process_id()
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(race)
	var menus = race.get_node("Overlay/Menus")
	menus.rows[2].grab_focus()
	await shot("race-menu")
	menus.race_setup()
	await shot("race-setup")
	menus.change_race("laps", -1)
	menus.start_race()
	var grid = race.sprint
	var pilot = load("res://kart/pack_driver.gd").new()
	pilot.prepare(race.kart)
	pilot.slot = grid.player.slot
	grid.player.pilot = pilot
	pilot.recovered.connect(grid.player.request_recovery)
	race.kart.controller = pilot.drive
	grid.restart()
	for tick in 150:
		await physics_frame
	await shot("race-grid")
	for tick in 270:
		await physics_frame
	await shot("race-pack")
	# A closer gameplay view of the opening battle at turn one.
	race.follow_camera.set_zoom_percent(140)
	for tick in 120:
		await physics_frame
	await shot("race-corner")
	race.follow_camera.set_zoom_percent(100)
	# Keep the full physics simulation for genuine finish times.
	RenderingServer.render_loop_enabled = false
	for tick in 22000:
		await physics_frame
		if grid.player.finished and not RenderingServer.render_loop_enabled:
			RenderingServer.render_loop_enabled = true
			await shot("race-finish")
		if grid.complete:
			break
	RenderingServer.render_loop_enabled = true
	if not grid.complete:
		quit(1)
		return
	await shot("race-results")
	quit()

func shot(name: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var out := OS.get_cmdline_user_args()[0]
	if root.get_texture().get_image().save_png(out.path_join(name+".png")) != OK:
		quit(1)
	print("Captured ", name)
