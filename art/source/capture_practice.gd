extends SceneTree

func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	var race = load("res://race/main.tscn").instantiate()
	race.settings_path = ""
	race.get_node("LapTiming").record_path = "user://practice_preview_%d.cfg" % OS.get_process_id()
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(race)
	var menus = race.get_node("Overlay/Menus")
	menus.quick_drive(1)
	await shot("ai-menu")
	menus.open_practice()
	await shot("practice")
	menus.start_practice(menus.Practice.Mode.SOLO)
	await shot("practice-solo")
	menus.end_quick_practice()
	menus.open_practice()
	menus.start_practice(menus.Practice.Mode.WITH_AI)
	await shot("ai-grid")
	Input.action_press("throttle")
	for tick in 171:
		await physics_frame
	Input.action_release("throttle")
	await shot("ai-follow")
	menus.end_quick_practice()
	menus.open_practice()
	menus.start_practice(menus.Practice.Mode.WATCH_AI)
	for tick in 1600:
		await physics_frame
		if race.practice.pilot.controls.z > 0.10:
			await shot("ai-braking")
			quit()
			return
	quit(1)

func shot(name: String) -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var out := OS.get_cmdline_user_args()[0]
	if root.get_texture().get_image().save_png(out.path_join(name+".png")) != OK:
		quit(1)
