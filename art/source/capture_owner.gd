extends SceneTree

func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	var race = load("res://race/main.tscn").instantiate()
	race.settings_path = ""
	race.get_node("LapTiming").record_path = "user://owner_capture_%d.cfg" % OS.get_process_id()
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(race)
	var ui = race.get_node("Overlay/Menus")
	var garage = ui.workshop
	var out := OS.get_cmdline_user_args()[0]
	for shot in ["title", "kart-garage", "chassis", "engines", "review", "budget", "single", "meeting", "entry", "race"]:
		match shot:
			"kart-garage": garage.open(ui)
			"chassis": ui.rows[2].grab_focus()
			"engines": garage.switch(ui, garage.Tab.ENGINES)
			"review": garage.review(ui, "engine")
			"budget":
				garage.confirm(ui)
				garage.switch(ui, garage.Tab.BUDGET)
			"single":
				garage.back(ui)
				garage.back(ui)
				ui.race_setup()
			"meeting": ui.weekend_menu()
			"entry":
				ui.open_practice()
				ui.start_practice(ui.Practice.Mode.SOLO)
				ui.weekend_menu()
			"race": ui.enter_weekend()
		for tick in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(out.path_join(shot + ".png")) != OK:
			quit(1)
			return
	quit()
