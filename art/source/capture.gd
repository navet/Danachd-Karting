extends SceneTree

func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	var race = load("res://race/first_drive.tscn").instantiate()
	race.settings_path = ""
	race.get_node("LapTiming").record_path = "user://art_capture_%d.cfg" % OS.get_process_id()
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(race)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	race.add_child(camera)
	var out := OS.get_cmdline_user_args()[0]
	var shots := ["grid","hairpin","paddock","kart","engine"]
	if "--driver" in OS.get_cmdline_user_args():
		shots = ["kart","engine","driver-left","driver-right","driver-top"]
	for shot in shots:
		var pixel := Vector2(573,558)
		if shot == "hairpin":
			pixel = Vector2(959,761)
		var i: int = race.track.features.nearest_sample(pixel)
		var p: Vector3 = race.track.world_point(race.track.line[i])
		var direction: Vector3 = race.track.world_point(race.track.line[i+1])-p
		race.kart.place_at(Transform3D(Basis.looking_at(direction),p))
		race.follow_camera.snap()
		race.get_node("Overlay").visible = shot == "grid"
		if shot == "grid":
			race.follow_camera.current = true
		else:
			camera.current = true
			var focus: Vector3
			if shot == "hairpin":
				focus = p - Vector3.RIGHT*6
				camera.size = 24
				camera.global_position = focus + Vector3(17, 32, 14)
			elif shot.begins_with("driver-"):
				focus = p + Vector3.UP*0.63
				camera.size = 1.24
				var view := Vector3(0, 1.0, -5.0)
				var lock := 0.42
				if shot == "driver-right":
					view = Vector3(-4.0, 1.25, -2.0)
					lock = -0.42
				elif shot == "driver-top":
					view = Vector3(0.2, 5, 1.5)
				camera.global_position = focus + race.kart.basis*view
				race.kart.set_physics_process(false)
				race.kart.model.set_steer(lock)
			elif shot in ["kart","engine"]:
				focus = p + Vector3.UP*0.48
				camera.size = 1.95
				var offset := Vector3(3.3,1.8,-4.5) if shot == "kart" else Vector3(3.7,2.9,3.8)
				camera.global_position = focus + race.kart.basis*offset
				race.kart.set_physics_process(false)
				race.kart.model.set_steer(0.0 if shot == "kart" else 0.34)
			else:
				focus = race.track.world_point(race.track.features.from_plan(Vector2(557,444)))
				camera.size = 69
				camera.global_position = focus + Vector3(20,48,55)
			camera.look_at(focus)
		for tick in 14:
			await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png(out.path_join(shot+".png")) != OK:
			quit(1)
			return
	quit()
