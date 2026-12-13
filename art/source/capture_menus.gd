extends SceneTree

func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	var race = load("res://race/main.tscn").instantiate()
	race.settings_path = ""
	race.get_node("LapTiming").record_path = "user://menu_capture_%d.cfg" % OS.get_process_id()
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(race)
	var menus = race.get_node("Overlay/Menus")
	var out := OS.get_cmdline_user_args()[0]
	for shot in ["title", "track-log"]:
		if shot == "track-log":
			menus.rows[0].pressed.emit()
		for tick in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(out.path_join(shot + ".png")) != OK:
			quit(1)
			return
	quit()
