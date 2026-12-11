extends SceneTree

const FIRST_DRIVE = preload("res://race/first_drive.tscn")
const STEP := 1.0 / 60.0
var failures := 0
var total := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, description: String) -> void:
	total += 1
	if condition:
		print("PASS  ", description)
	else:
		failures += 1
		printerr("FAIL  ", description)

func run() -> void:
	var race = FIRST_DRIVE.instantiate()
	var panel = race.get_node("Overlay/HandlingPanel")
	panel.profile_path = "user://test_handling_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(race)
	var kart: PlayerKart = race.kart
	var track: LarkhallTrack = race.track
	var origin: Transform3D = track.spawn_pose
	check(kart.global_transform.is_equal_approx(origin) and track.is_on_road(origin.origin), "spawn on the start straight")
	check(track.line.size() > 100 and absf(track.lap_length - 1140.0) < 2.0, "full-scale Larkhall centreline")
	var largest_gap := 0.0
	for i in track.line.size():
		largest_gap = maxf(largest_gap, track.line[i].distance_to(track.line[(i + 1) % track.line.size()]))
	check(largest_gap < 2.1, "continuous track including the finish seam")
	var side := origin.basis.x
	check(track.is_on_road(origin.origin + side * 3.8) and not track.is_on_road(origin.origin + side * 4.3), "grass boundary follows tarmac")
	var camera: Camera3D = race.follow_camera
	check(camera.current and camera.projection == Camera3D.PROJECTION_ORTHOGONAL and camera.global_position.y > origin.origin.y, "active elevated orthographic camera")

	kart.place_at(Transform3D.IDENTITY)
	for i in 180:
		kart.drive_step(STEP, 0, 1, 0, false)
	var entry_speed := kart.velocity.length()
	check(entry_speed > 12 and entry_speed < kart.setup.top_speed_mps, "Bambino builds speed progressively")
	for i in 1200:
		kart.drive_step(STEP, 0, 1, 0, false)
	check(absf(kart.velocity.length() * 3.6 - 56.0) < 0.1, "Bambino reaches and holds 56 km/h")
	kart.velocity = Vector3.FORWARD * 15
	for i in 60:
		kart.drive_step(STEP, 0, 0, 0, false)
	var lift_speed := -kart.velocity.z
	check(absf(lift_speed - 7.35) < 0.05, "lifting at 54 km/h sheds about 27.5 km/h in one second")
	kart.velocity = Vector3.FORWARD * 15
	for i in 60:
		kart.drive_step(STEP, 0, 0.5, 0, false)
	check(-kart.velocity.z > lift_speed + 4.0, "partial trigger smoothly releases engine braking")
	kart.velocity = Vector3.FORWARD * 15
	kart.drive_step(STEP, 0, 0, 0.25, false)
	check(is_equal_approx(-kart.velocity.z, 15.0 - (7.0 + 0.25 * (17.5 - 7.0) + 0.65) * STEP), "quarter brake adds stopping force immediately above lift-off")
	kart.velocity = Vector3.FORWARD * 15
	var distance := 0.0
	for i in 150:
		kart.drive_step(STEP, 0, 0, 1, false)
		distance += kart.velocity.length() * STEP
	check(kart.velocity.length() < 0.001 and distance > 5.9 and distance < 6.2, "full brake from 54 km/h stops in about 6.1 m and holds")
	kart.place_at(Transform3D.IDENTITY)
	for i in 120:
		kart.drive_step(STEP, 1, 0, 0, false)
	check(kart.global_basis.is_equal_approx(Basis.IDENTITY), "stationary steering cannot spin the kart")
	var slow_yaw := settled_yaw(kart, 9)
	var fast_yaw := settled_yaw(kart, 15)
	check(slow_yaw > fast_yaw * 1.5 and fast_yaw > 0.4, "tight low-speed turns and reduced high-speed yaw")
	kart.place_at(Transform3D.IDENTITY)
	kart.drive_step(STEP, 1, 0, 0, false)
	check(kart.steering > 0.1 and kart.steering < 0.2, "steering responds in the first physics tick")
	kart.velocity = Vector3(3, 0, -10)
	for i in 9:
		kart.drive_step(STEP, 0, 0, 0, false)
	check(absf(kart.velocity.x) < 0.3 and -kart.velocity.z > 8.5, "recover over 90 percent of lateral slip within 150 ms")
	kart.place_at(Transform3D.IDENTITY)
	for i in 180:
		kart.drive_step(STEP, 0, 1, 0, true)
	check(kart.velocity.length() < entry_speed * 0.62, "grass costs acceleration")

	test_driver_rig(kart)
	test_bindings()
	race.restart()
	Input.action_press("throttle")
	for i in 60:
		await physics_frame
	Input.action_release("throttle")
	check(kart.global_position.distance_to(origin.origin) > 2.5, "gameplay input moves the physics body")
	Input.action_press("reset_kart")
	await physics_frame
	await physics_frame
	Input.action_release("reset_kart")
	check(kart.global_position.distance_to(origin.origin) < 0.01 and kart.velocity.is_zero_approx(), "reset action restores the kart and clears momentum")
	check(race.follow_camera.focus.distance_to(origin.origin) < 0.15, "camera snaps back on reset")
	await test_tuner(panel, kart)
	await test_track_features(kart, track)
	kart.place_at(track.spawn_pose)
	await drive_reference_lap(kart, track)
	print("%d/%d checks passed" % [total - failures, total])
	quit(1 if failures else 0)

func test_driver_rig(kart: PlayerKart) -> void:
	var arm := kart.model.find_child("Forearm",true,false) as MeshInstance3D
	var glove := kart.model.find_child("Glove",true,false) as Node3D
	var head := kart.model.find_child("Helmet",true,false) as Node3D
	var front := kart.model.find_child("FrontPivotL",true,false) as Node3D
	var aligned := true
	var head_angles: Array[float] = []
	for steer: float in [0.42,0.0,-0.42]:
		kart.model.set_steer(steer)
		var wrist := arm.to_global(Vector3.UP * arm.get_aabb().size.y * 0.5)
		aligned = aligned and wrist.distance_to(glove.global_position) < 0.045
		aligned = aligned and is_equal_approx(front.rotation.y,steer)
		head_angles.append(head.rotation.y)
	check(aligned,"imported driver's glove follows the forearm and front steering at both locks")
	check(head_angles[0] > 0.12 and absf(head_angles[1]) < 0.03 and head_angles[2] < -0.12,"driver looks into a turn and returns to centre")
	kart.model.set_steer(0.0)

func test_tuner(panel: PanelContainer, kart: PlayerKart) -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_F3
	key.pressed = true
	root.push_input(key)
	check(panel.visible and paused, "F3 opens tuning and pauses driving")
	var slider: HSlider = panel.get("sliders")["lift_off_mps2"]
	slider.value = 10
	check(is_equal_approx(kart.setup.lift_off_mps2, 10), "slider edits the active kart setup")
	kart.place_at(Transform3D.IDENTITY)
	kart.velocity = Vector3.FORWARD * 15
	kart.drive_step(STEP, 0, 0, 0, false)
	check(is_equal_approx(-kart.velocity.z, 15 - 10.65 * STEP), "adjusted lift-off value reaches the physics step")
	var brake_slider: HSlider = panel.get("sliders")["brake_mps2"]
	brake_slider.value = 22.0
	kart.velocity = Vector3.FORWARD * 15
	kart.drive_step(STEP, 0, 0, 1, false)
	check(is_equal_approx(-kart.velocity.z, 15 - 22.65 * STEP) and is_equal_approx(kart.setup.lift_off_mps2, 10), "brake slider changes pedal force independently of lift-off")
	var menu := InputEventJoypadButton.new()
	menu.button_index = JOY_BUTTON_START
	menu.pressed = true
	root.push_input(menu)
	check(not panel.visible and not paused, "Xbox Menu returns to driving")
	var second_race = FIRST_DRIVE.instantiate()
	var second_panel = second_race.get_node("Overlay/HandlingPanel")
	second_panel.profile_path = panel.get("profile_path")
	root.add_child(second_race)
	check(is_equal_approx(second_race.kart.setup.lift_off_mps2, 10), "profile reloads when a new session starts")
	check(is_equal_approx(second_race.kart.setup.brake_mps2, 22), "brake strength persists across sessions")
	second_panel.restore_defaults()
	check(is_equal_approx(second_race.kart.setup.brake_mps2, 17.5), "restore brings back the Bambino brake strength")
	check(is_equal_approx(second_race.kart.setup.lift_off_mps2, 7) and is_equal_approx(kart.setup.lift_off_mps2, 10), "restore uses the original defaults and each kart has an independent setup")
	var legacy := ConfigFile.new()
	legacy.load(panel.get("profile_path"))
	legacy.erase_section_key("handling", "brake_mps2")
	legacy.set_value("handling", "steer_rate", 11.25)
	legacy.save(panel.get("profile_path"))
	var legacy_race = FIRST_DRIVE.instantiate()
	legacy_race.get_node("Overlay/HandlingPanel").profile_path = panel.get("profile_path")
	root.add_child(legacy_race)
	check(is_equal_approx(legacy_race.kart.setup.steer_rate, 11.25) and is_equal_approx(legacy_race.kart.setup.brake_mps2, 17.5), "existing profiles retain their steering and gain the new brake default")
	legacy_race.queue_free()
	second_race.queue_free()
	await process_frame
	panel.call("restore_defaults")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(panel.get("profile_path")))
	kart.place_at(kart.track.spawn_pose)

func test_track_features(kart: PlayerKart, track: LarkhallTrack) -> void:
	var features = track.features
	test_start_bridge(track)
	await test_banked_hairpin(kart,track)
	test_barrier_clearance(track)
	var sample_index: int = features.nearest_sample(Vector2(880,372))
	var on_line := track.line[sample_index]
	var outward: Vector2 = (features.edge(sample_index, 1.0) - on_line).normalized()
	var across := track.world_point(outward)
	var entry := track.world_point(on_line + outward*2.0)
	kart.place_at(Transform3D(Basis.looking_at(across), entry))
	kart.velocity = across * 9.0
	Input.action_press("throttle")
	var touched := false
	var raised := false
	for tick in 40:
		await physics_frame
		touched = touched or kart.kerb_contact > 0
		raised = raised or kart.global_position.y > 0.01
		if (kart.position-entry).dot(across) > 4.3:
			break
	Input.action_release("throttle")
	check(touched and raised, "contact with a raised kerb lifts the kart model")
	check((kart.position-entry).dot(across) > 4.3 and kart.get_slide_collision_count() == 0, "Bambino can cross the kerb into runoff")
	check(features.paved_surface(on_line+outward*6.0) == "RUNOFF", "blue painted runoff has a paved footprint")

	var a: Vector2 = features.from_plan(Vector2(1126,565))
	var b: Vector2 = features.from_plan(Vector2(1070,642))
	var tangent := track.world_point((b-a).normalized())
	var normal := Vector3(tangent.z,0,-tangent.x)
	var wall_mid := track.world_point((a+b)*0.5)
	var approach := (tangent*0.8-normal*0.6).normalized()
	kart.place_at(Transform3D(Basis.looking_at(approach), wall_mid+normal*3.0))
	kart.velocity = approach*kart.setup.top_speed_mps
	Input.action_press("throttle")
	var hit_wall := false
	for tick in 40:
		await physics_frame
		if kart.get_slide_collision_count() > 0:
			hit_wall = kart.get_slide_collision(0).get_collider() == features.wall
			break
	check(hit_wall and (kart.position-wall_mid).dot(normal) > 0.35, "visible tyre stack stops penetration at racing speed")
	check(kart.velocity.dot(tangent) > 2 and absf(kart.velocity.dot(normal)) < 0.5, "glancing impact sheds normal speed and slides along the wall")
	Input.action_press("steer_left")
	for tick in 55:
		await physics_frame
	Input.action_release("steer_left")
	Input.action_release("throttle")
	check(kart.get_slide_collision_count() == 0 and (kart.position-wall_mid).dot(normal) > 1.1, "steering and throttle recover after a barrier hit")

	var path: PackedVector2Array = features.pit_line
	var pit_start := track.world_point(path[0])
	kart.place_at(Transform3D(Basis.looking_at(track.world_point(path[1])-pit_start), pit_start))
	var index := 0
	var saw_pits := false
	var clear := true
	for tick in 2400:
		var pos := Vector2(kart.position.x,kart.position.z)
		while index+1 < path.size() and pos.distance_squared_to(path[index+1]) < pos.distance_squared_to(path[index]):
			index += 1
		if index >= path.size()-2:
			break
		var local_target := kart.to_local(track.world_point(path[mini(index+5,path.size()-1)]))
		var cmd := clampf(2.4*atan2(local_target.x,-local_target.z),-1,1)
		Input.action_press("steer_left",maxf(-cmd,0))
		Input.action_press("steer_right",maxf(cmd,0))
		Input.action_press("throttle",clampf(5.0-kart.velocity.length(),0,1))
		await physics_frame
		saw_pits = saw_pits or kart.surface_name == "PIT LANE"
		clear = clear and not kart.on_grass and kart.get_slide_collision_count() == 0
	for action in ["steer_left","steer_right","throttle"]:
		Input.action_release(action)
	check(index >= path.size()-2 and saw_pits and clear, "drive from the last bend along the pits and rejoin without grass or wall contact")
	check(track.is_on_road(pit_start) and track.is_on_road(kart.position), "pit entry and exit connect to the race asphalt")

func test_start_bridge(track: LarkhallTrack) -> void:
	var deck := track.find_child("TimingDeck", true, false) as MeshInstance3D
	var crosses_under := deck != null
	if deck:
		var triangles := deck.mesh.generate_triangle_mesh()
		var to_mesh := deck.global_transform.affine_inverse()
		var camera_ray := root.get_camera_3d().global_basis.z * 12.0
		# Project the nose, tail and driver towards the actual driving camera.
		# At least one frame must hide all three between a clear approach and exit.
		for lane: float in [-2.5, 0.0, 2.5]:
			var covered := false
			for step in range(-16, 17):
				var any_hit := false
				var all_hit := true
				for along: float in [-0.95, 0.0, 0.95]:
					for side: float in [-0.55, 0.55]:
						var height := 0.9 if is_zero_approx(along) else 0.3
						var point := deck.to_global(Vector3(lane+side, height, step*0.25+along))
						var hit := triangles.intersect_segment(to_mesh*(point+camera_ray), to_mesh*point)
						any_hit = any_hit or not hit.is_empty()
						all_hit = all_hit and not hit.is_empty()
				if absi(step) == 16 and any_hit:
					crosses_under = false
				covered = covered or all_hit
			crosses_under = crosses_under and covered
	check(crosses_under, "kart passes completely behind the timing deck across the start straight")

	var piers := track.find_children("BridgePier*", "StaticBody3D", true, false)
	var clear := piers.size() == 2
	for pier in piers:
		var collider := pier.get_child(0) as CollisionShape3D
		var bounds := collider.shape.get_debug_mesh().get_aabb()
		var centre := collider.to_global(bounds.get_center())
		centre.y = 0.0
		var end := collider.global_basis.z * bounds.size.z * 0.5
		var half_width := bounds.size.x * 0.5
		clear = clear and (pier.collision_layer & 1) != 0
		clear = clear and path_clearance(centre-end, centre+end, track.line, track.HALF_WIDTH, true) > half_width
		clear = clear and path_clearance(centre-end, centre+end, track.features.pit_line, track.features.PIT_HALF_WIDTH, false) > half_width
	check(clear, "both solid bridge supports leave the racing and pit lanes clear")

func test_banked_hairpin(kart: PlayerKart, track: LarkhallTrack) -> void:
	var f = track.features
	var apex: int = f.nearest_sample(Vector2(964,773))
	var outer: Vector3 = f.road_vertex(apex,-track.HALF_WIDTH)
	var inner: Vector3 = f.road_vertex(apex,track.HALF_WIDTH)
	check(absf(outer.y-inner.y-0.42) < 0.02, "marked hairpin banks inward by three degrees at the apex")
	var entry: int = f.nearest_sample(Vector2(849,748))
	var exit_sample: int = f.nearest_sample(Vector2(857,846))
	var smooth_bank := true
	for i in range(entry,exit_sample):
		smooth_bank = smooth_bank and absf(f.road_vertex(i,-4).y-f.road_vertex(i+1,-4).y) < 0.09
	check(smooth_bank and f.road_vertex(entry,-4).y == 0 and f.road_vertex(exit_sample,-4).y == 0, "bank eases into level track at both ends")
	var tangent := track.world_point(track.line[apex+1]-track.line[apex-1])
	kart.place_at(Transform3D(Basis.looking_at(tangent),track.world_point(track.line[apex])))
	for tick in 12:
		await physics_frame
	check(absf(kart.position.y - (inner.y+outer.y)*0.5) < 0.025 and kart.model.rotation.z < -0.04 and kart.bank_accel > 0.35, "wheel contact lifts and leans the chassis and supplies inward acceleration")
	kart.place_at(track.spawn_pose)

func path_clearance(a: Vector3,b: Vector3,path: PackedVector2Array,width: float,closed: bool) -> float:
	var best := INF
	for i in range(path.size() if closed else path.size()-1):
		var points := Geometry3D.get_closest_points_between_segments(a,b,LarkhallTrack.world_point(path[i]),LarkhallTrack.world_point(path[(i+1)%path.size()]))
		best = minf(best,points[0].distance_to(points[1])-width)
	return best

func test_barrier_clearance(track: LarkhallTrack) -> void:
	var main_clearance := INF
	var pit_clearance := INF
	for child in track.features.wall.get_children():
		if child is CollisionShape3D:
			var half_length: float = child.shape.size.z * 0.5
			var mid := Vector3(child.position.x,0,child.position.z)
			var end: Vector3 = child.basis.z * half_length
			# 0.40 m covers both the visible tyre and the collision box.
			main_clearance = minf(main_clearance,path_clearance(mid-end,mid+end,track.line,track.HALF_WIDTH,true)-0.40)
			pit_clearance = minf(pit_clearance,path_clearance(mid-end,mid+end,track.features.pit_line,track.features.PIT_HALF_WIDTH,false)-0.40)
	print("Minimum tyre clearance: circuit %.2f m, pit lane %.2f m" % [main_clearance,pit_clearance])
	check(main_clearance > 0.15, "every tyre-wall segment clears the full racing surface")
	check(pit_clearance > 0.15, "every tyre-wall segment clears the full pit lane")

func settled_yaw(kart: PlayerKart, speed: float) -> float:
	kart.place_at(Transform3D.IDENTITY)
	for i in 60:
		kart.velocity = -kart.basis.z * speed
		kart.drive_step(STEP, 1.0, 0.0, 0.0, false)
	return kart.yaw_rate

func test_bindings() -> void:
	var key_sets := {
		"throttle": [KEY_W, KEY_UP], "brake": [KEY_S, KEY_DOWN],
		"steer_left": [KEY_A, KEY_LEFT], "steer_right": [KEY_D, KEY_RIGHT], "reset_kart": [KEY_R]
	}
	for action: String in key_sets:
		var bound: Array[int] = []
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				bound.append(event.physical_keycode)
		check(key_sets[action].all(func(key): return key in bound), "keyboard bindings for " + action)
	var axes := {"throttle": [JOY_AXIS_TRIGGER_RIGHT, 1], "brake": [JOY_AXIS_TRIGGER_LEFT, 1],
		"steer_left": [JOY_AXIS_LEFT_X, -1], "steer_right": [JOY_AXIS_LEFT_X, 1]}
	for action: String in axes:
		var matches := false
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadMotion and event.axis == axes[action][0] and signf(event.axis_value) == axes[action][1]:
				matches = true
		check(matches, "Xbox axis and direction for " + action)
	var reset_button := false
	for event in InputMap.action_get_events("reset_kart"):
		if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_Y:
			reset_button = true
	check(reset_button, "Xbox Y resets")

# Exercise the actual input, physics and track together at a conservative pace.
# Unwrapped sample indices ensure a shortcut cannot satisfy this check.
func drive_reference_lap(kart: PlayerKart, track: LarkhallTrack) -> void:
	var count := track.line.size()
	var progress := count - 4
	var finish := progress + 3 * count
	var all_on_road := true
	for tick in 40500:
		var point := Vector2(kart.position.x, kart.position.z)
		while point.distance_squared_to(track.line[(progress + 1) % count]) < point.distance_squared_to(track.line[progress % count]):
			progress += 1
			if progress >= finish:
				break
		if progress >= finish:
			break
		var target := LarkhallTrack.world_point(track.line[(progress + 2) % count])
		var local_target := kart.to_local(target)
		var heading_error := atan2(local_target.x, -local_target.z)
		var turn := clampf(heading_error * 2.2, -1.0, 1.0)
		Input.action_press("steer_left", maxf(-turn, 0.0))
		Input.action_press("steer_right", maxf(turn, 0.0))
		Input.action_press("throttle", clampf((8.0 - kart.velocity.length()) * 0.8, 0.0, 1.0))
		await physics_frame
		all_on_road = all_on_road and not kart.on_grass
	for action in ["throttle", "steer_left", "steer_right"]:
		Input.action_release(action)
	check(progress >= finish, "three consecutive Larkhall laps through normal driving input")
	check(all_on_road, "reference lap stays on tarmac through every hairpin")
