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
	for shot in ["title", "quick-drive", "career-paddock", "kart-garage", "garage", "garage-rear", "track-log", "trial-options", "settings", "controller"]:
		if shot == "quick-drive":
			menus.quick_drive()
		if shot == "career-paddock":
			menus.leave_quick_drive()
			menus.open_paddock()
		if shot == "kart-garage":
			menus.workshop.open(menus)
		if shot == "garage":
			menus.show_page(menus.Page.GARAGE)
			menus.edit_field("shell", 3)
			menus.edit_field("number", 1)
		if shot == "garage-rear":
			menus.rows[6].grab_focus()
			menus.toggle_view()
		if shot == "track-log":
			menus.leave_garage(false)
			menus.workshop.back(menus)
			menus.open_title()
			menus.quick_drive()
			menus.show_page(menus.Page.TRACK_LOG)
		if shot == "trial-options":
			menus.rows[4].grab_focus()
			menus.change_trial("layout", 1)
			menus.change_trial("class", 1)
		if shot == "settings":
			menus.open_settings()
		if shot == "controller":
			menus.show_page(menus.Page.CONTROLLER)
		for tick in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(out.path_join(shot + ".png")) != OK:
			quit(1)
			return
	quit()
