extends SceneTree

func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	var race = load("res://race/first_drive.tscn").instantiate()
	root.add_child(race)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	race.add_child(camera)
	var out := OS.get_cmdline_user_args()[0]
	for shot in ["grid","hairpin","paddock","kart","engine"]:
		var pixel := Vector2(573,558)
		if shot == "hairpin":
			pixel = Vector2(959,761)
		var i: int = race.track.features.nearest_sample(pixel)
		var p: Vector3 = race.track.world_point(race.track.line[i])
		var direction: Vector3 = race.track.world_point(race.track.line[i+1])-p
		race.kart.place_at(Transform3D(Basis.looking_at(direction),p))
		race.follow_camera.snap()
		race.get_node("Overlay").visible = shot in ["grid","hairpin"]
		if shot in ["grid","hairpin"]:
			race.follow_camera.current = true
		else:
			camera.current = true
			var focus: Vector3
			if shot in ["kart","engine"]:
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
