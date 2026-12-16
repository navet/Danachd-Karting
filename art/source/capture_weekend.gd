extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var file := "user://meeting_preview_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	var race = load("res://race/main.tscn").instantiate()
	race.settings_path = ""
	race.get_node("LapTiming").record_path = file+".trial"
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(race)
	var menus = race.get_node("Overlay/Menus")
	race.weekend = load("res://race/weekend.gd").new(file)
	var career := "--career" in OS.get_cmdline_user_args()
	if career:
		menus.open_paddock()
		menus.paddock.adjust("laps", -1, menus)
	else:
		menus.quick_drive(3)
		await shot("weekend-menu")
		menus.weekend_menu()
		menus.change_race("laps", -1)
		await shot("weekend-setup")
	for stage in range(2 if career else 4):
		if career:
			menus.enter_club()
		else:
			menus.enter_weekend()
		var grid = race.sprint
		var pilot = load("res://kart/pack_driver.gd").new()
		pilot.prepare(race.kart)
		pilot.slot = grid.player.slot
		grid.player.pilot = pilot
		pilot.recovered.connect(grid.player.request_recovery)
		race.kart.controller = pilot.drive
		grid.restart()
		print("Starting ", grid.session_name, " grid ", grid.start_order)
		var live_shot := false
		RenderingServer.render_loop_enabled = false
		for tick in 22500:
			await physics_frame
			if grid.complete:
				break
			if grid.live_driver and not live_shot:
				live_shot = true
				await shot("qualifying-live")
				RenderingServer.render_loop_enabled = false
			if stage == 0 and tick == 6100:
				await shot("qualifying-drive")
				RenderingServer.render_loop_enabled = false
		RenderingServer.render_loop_enabled = true
		if not grid.complete or race.weekend.save_failed:
			printerr("FAIL session ", stage, " at ", grid.elapsed)
			quit(1)
			return
		print("Results ", race.weekend.career.order if career else race.weekend.orders, " P", grid.standings.find(grid.player)+1)
		if career:
			await shot("club-session-%d" % stage)
			menus.open_paddock()
			var reload = load("res://race/weekend.gd").new(file)
			if reload.damaged or reload.career.snapshot() != race.weekend.career.snapshot() or reload.owner.data != race.weekend.owner.data:
				printerr("FAIL career reload")
				quit(1)
				return
			race.weekend = reload
			menus.open_title()
			await shot("club-continue-%d" % stage)
			menus.open_paddock()
			await shot("club-paddock-%d" % stage)
			continue
		await shot("session-%d" % stage)
		menus.weekend_menu()
		var restored = load("res://race/weekend.gd").new(file)
		if restored.orders != race.weekend.orders or restored.orders.size() != stage+1:
			printerr("FAIL reload")
			quit(1)
			return
		race.weekend = restored
		await shot("standings-%d" % stage)
		if "--qualifying-only" in OS.get_cmdline_user_args():
			break
	DirAccess.remove_absolute(file)
	quit()

func shot(title: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	RenderingServer.render_loop_enabled = true
	for tick in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var out := OS.get_cmdline_user_args()[0]
	if root.get_texture().get_image().save_png(out.path_join(title+".png")) != OK:
		quit(1)
