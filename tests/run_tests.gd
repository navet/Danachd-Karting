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
	await test_menus()
	await test_trial_options()
	await test_owner()
	await test_paddock()
	await test_weekend()
	await test_ai_practice()
	await test_sprint()
	var race = FIRST_DRIVE.instantiate()
	var panel = race.get_node("Overlay/HandlingPanel")
	panel.profile_path = "user://test_handling_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	var record_path := "user://test_pb_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	race.get_node("LapTiming").record_path = record_path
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
	var low_yaw := settled_yaw(kart, 9, 0.3)
	var high_yaw := settled_yaw(kart, 15, 0.3)
	check(15.0 * low_yaw > 9.0 * high_yaw, "speed-sensitive steering widens the high-speed turn")
	var grip_limit := kart.setup.cornering_accel_mps2 / 15.0
	var spin_yaw := settled_yaw(kart, 15, 1.0)
	check(spin_yaw > grip_limit * 1.3, "too-sharp steering at speed spins the kart past grip")
	var base_oversteer: float = kart.setup.oversteer
	kart.setup.oversteer = 1.0
	var harder_yaw := settled_yaw(kart, 15, 1.0)
	check(harder_yaw > spin_yaw, "oversteer slider increases the spin")
	kart.setup.oversteer = base_oversteer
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
	await test_device_inputs(race)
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
	await test_tuner(panel, kart, record_path)
	await test_track_features(kart, track)
	race.restart()
	await drive_reference_lap(kart, track)
	check(race.timing.completed == 3 and race.timing.last_ms > 0 and race.timing.best_ms <= race.timing.last_ms, "three live finish crossings record three timed laps")
	await test_ghost(race)
	await test_lap_timing(race)
	test_legacy_ghost(race)
	if FileAccess.file_exists(record_path):
		DirAccess.remove_absolute(record_path)
	print("%d/%d checks passed" % [total - failures, total])
	quit(1 if failures else 0)

# Deterministic positions on the real racing line exercise sub-tick timing and
# record replacement independently of the reference driver's pace.
func sample_lap(clock: LapTiming, track: LarkhallTrack, dt: float) -> void:
	for i in range(1, track.line.size()):
		clock.advance(track.line[i], dt)
	clock.advance(track.line[0], dt)

func test_lap_timing(race) -> void:
	var track: LarkhallTrack = race.track
	var clock: LapTiming = race.timing
	var line := track.line[0]
	var direction := (track.line[1]-line).normalized()
	var side := direction.orthogonal()
	var last := clock.last_ms
	var best := clock.best_ms
	race.restart()
	check(clock.state == LapTiming.State.WAITING and clock.last_ms == last and clock.best_ms == best, "grid reset cancels only the current attempt")
	clock.advance(line-direction, STEP)
	clock.advance(line+direction*3, STEP)
	check(clock.state == LapTiming.State.RUNNING and is_equal_approx(clock.elapsed, STEP*0.75), "first forward crossing starts a flying lap at the interpolated instant")
	var before_pause := clock.elapsed
	paused = true
	for i in 8:
		await physics_frame
	paused = false
	check(clock.elapsed == before_pause, "lap clock freezes while driving is paused")
	clock.advance(line-direction, STEP)
	check(clock.state == LapTiming.State.INVALID and clock.last_ms == last and clock.best_ms == best, "reverse finish crossing invalidates the attempt")
	clock.advance(line, STEP)
	clock.advance(track.line[track.line.size()/2], STEP)
	check(clock.state == LapTiming.State.INVALID, "skipping ordered checkpoints invalidates the lap")
	clock.advance(line-direction, STEP)
	clock.advance(line, STEP)
	check(clock.state == LapTiming.State.RUNNING and clock.completed == 3, "an invalid lap can start fresh without posting a time")
	race.restart()
	clock.advance(line+side*7-direction, STEP)
	clock.advance(line+side*7+direction, STEP)
	check(clock.state == LapTiming.State.WAITING, "crossing beside the finish stripe cannot start the timer")
	race.restart()
	clock.advance(line, STEP)
	sample_lap(clock, track, 0.2)
	var fast := roundi(track.line.size()*0.2*1000)
	check(clock.last_ms == fast and clock.best_ms == fast and not clock.save_failed, "faster valid lap replaces the saved PB to the millisecond")
	var fast_replay := clock.best_ghost
	sample_lap(clock, track, 0.3)
	check(clock.best_ghost == fast_replay and clock.ghost_ms == fast, "slower attempt retains the faster recorded trajectory")
	check(clock.last_ms > fast and clock.best_ms == fast, "slower valid lap updates last and retains the faster PB")
	var fresh = FIRST_DRIVE.instantiate()
	fresh.get_node("LapTiming").record_path = clock.record_path
	fresh.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(fresh)
	check(fresh.timing.best_ms == fast and fresh.timing.last_ms == 0 and fresh.timing.state == LapTiming.State.WAITING, "a fresh time-trial session loads the saved layout PB")
	check(fresh.timing.best_ghost.frames == fast_replay.frames and fresh.timing.ghost_ms == fast, "a new session loads the exact saved ghost samples")
	fresh.queue_free()
	await process_frame

func test_ghost(race) -> void:
	var clock: LapTiming = race.timing
	var ghost: GhostKart = race.get_node("Ghost")
	var replay := clock.best_ghost
	check(clock.ghost_ms == clock.best_ms and replay.frames.size() > 100*GhostLap.STRIDE and absf(replay.duration()*1000-clock.best_ms) < 1, "live best lap records a complete timestamped ghost")
	if replay.frames.is_empty():
		return
	var forward := clock.directions[0]
	var start := replay.pose_at(0).origin
	var end := replay.pose_at(replay.frames.size()-GhostLap.STRIDE).origin
	check(absf(Vector2(start.x,start.z).dot(forward)) < 0.001 and absf(Vector2(end.x,end.z).dot(forward)) < 0.001, "both ghost endpoints lie on the interpolated finish crossing")
	var i := replay.offset_at(replay.duration()*0.5)
	var j := i+GhostLap.STRIDE
	clock.elapsed = (replay.frames[i]+replay.frames[j])*0.5
	ghost.update_playback()
	var replay_position := ghost.position
	tap_key(KEY_ESCAPE)
	for i_tick in 4:
		await physics_frame
	check(paused and ghost.position == replay_position and ghost.visible, "pausing keeps the active ghost at its recorded position")
	tap_key(KEY_ESCAPE)
	var midpoint := replay.pose_at(i).origin.lerp(replay.pose_at(j).origin, 0.5)
	check(ghost.visible and ghost.position.distance_to(midpoint)<0.001 and ghost.find_children("*", "CollisionObject3D", true, false).is_empty(), "visible ghost interpolates the recorded line without colliders")
	race.restart()
	await physics_frame
	await physics_frame
	check(not ghost.visible and clock.best_ghost == replay, "reset hides the ghost and keeps the recording")
	send_key(KEY_G, true)
	await physics_frame
	await physics_frame
	send_key(KEY_G, false)
	check(not ghost.enabled, "G disables playback")
	var x := InputEventJoypadButton.new()
	x.device = 1
	x.button_index = JOY_BUTTON_X
	x.pressed = true
	Input.parse_input_event(x)
	Input.flush_buffered_events()
	await physics_frame
	await physics_frame
	check(ghost.enabled, "Xbox X enables playback from another controller slot")
	x = x.duplicate()
	x.pressed = false
	Input.parse_input_event(x)
	Input.flush_buffered_events()

func test_legacy_ghost(race) -> void:
	var config := ConfigFile.new()
	config.set_value("time_trial", "best_ms", 100000)
	var path: String = race.timing.record_path + ".legacy"
	config.save(path)
	var fresh = FIRST_DRIVE.instantiate()
	fresh.get_node("LapTiming").record_path = path
	fresh.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(fresh)
	var clock: LapTiming = fresh.timing
	check(clock.best_ms == 100000 and clock.ghost_ms == 0, "legacy time-only PB loads without inventing a replay")
	clock.advance(fresh.track.line[0], STEP)
	sample_lap(clock, fresh.track, 0.2)
	check(clock.best_ms == 100000 and clock.ghost_ms == clock.last_ms and clock.ghost_ms > clock.best_ms, "first recorded lap supplies a ghost while preserving a faster historical PB")
	DirAccess.remove_absolute(path)
	fresh.queue_free()

func tap_pad(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 1
		event.button_index = button
		event.pressed = down
		root.push_input(event)

func tap_key(code: Key) -> void:
	send_key(code, true)
	send_key(code, false)

func test_menus() -> void:
	var prefix := "user://menu_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var race = load("res://race/main.tscn").instantiate()
	race.settings_path = prefix + ".cfg"
	race.get_node("LapTiming").record_path = prefix + "_pb.cfg"
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(race)
	var menus = race.get_node("Overlay/Menus")
	await process_frame
	check(paused and menus.showroom.current and not race.hud.visible and menus.rows.size() == 5 and menus.rows[0].has_focus() and menus.rows[0].text == "START CAREER", "five-item title opens on Start Career with the simulation paused")
	check(race.hud.use_mph and race.hud.display_speed(56.0 / 3.6) == 35, "default MPH display converts the Bambino top speed")
	tap_key(KEY_DOWN)
	tap_key(KEY_DOWN)
	tap_key(KEY_ENTER)
	tap_key(KEY_UP)
	tap_key(KEY_UP)
	tap_key(KEY_ENTER)
	await process_frame
	check(menus.page == menus.Page.GARAGE and race.driver.number == 42, "garage opens with the original driver")
	tap_pad(JOY_BUTTON_A)
	tap_pad(JOY_BUTTON_DPAD_UP)
	tap_pad(JOY_BUTTON_A)
	tap_key(KEY_DOWN)
	tap_key(KEY_RIGHT)
	tap_key(KEY_DOWN)
	tap_pad(JOY_BUTTON_DPAD_RIGHT)
	check(race.kart.model.nose_number.text == "43" and race.driver.number == 42, "unsaved number is visible only in preview")
	tap_pad(JOY_BUTTON_B)
	check(menus.page == menus.Page.WORKSHOP and menus.rows[6].has_focus() and race.kart.model.nose_number.text == "42", "profile cancel returns to Garage and restores the live model")
	tap_key(KEY_ENTER)
	tap_key(KEY_ENTER)
	for letter in "Alex":
		var event := InputEventKey.new()
		event.pressed = true
		event.unicode = letter.unicode_at(0)
		root.push_input(event)
	check(menus.editor.draft.driver_name == "Alex", "typing replaces the previous name in the garage")
	tap_key(KEY_ESCAPE)
	tap_key(KEY_ENTER)
	tap_pad(JOY_BUTTON_DPAD_UP)
	tap_key(KEY_ENTER)
	for field in 3:
		tap_key(KEY_DOWN)
		tap_key(KEY_RIGHT)
	tap_key(KEY_DOWN)
	tap_key(KEY_ENTER)
	var loaded := DriverProfile.new(race.driver.path)
	check(loaded.driver_name == "IMT Racing" and loaded.number == 43 and loaded.shell == "Orange" and loaded.stripe == "Navy", "driver name, number and both colours reload from the isolated garage")
	check(race.hud.driver.number == 43 and race.kart.model.rear_number.text == "43" and race.get_node("Ghost").model.nose_number.text == "43", "HUD, helmet and ghost use saved identity")
	var restored = load("res://race/main.tscn").instantiate()
	restored.settings_path = race.settings_path
	restored.get_node("LapTiming").record_path = prefix + "_pb.cfg"
	restored.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(restored)
	check(restored.driver.number == 43 and restored.kart.model.nose_number.text == "43" and restored.kart.model.helmet_paints["Pearl helmet"].albedo_color.is_equal_approx(DriverProfile.PALETTE.Orange), "fresh scene applies saved number and shell colour to the 3D model")
	restored.free()
	menus.rows[6].grab_focus()
	if FileAccess.file_exists(race.driver.path):
		DirAccess.remove_absolute(race.driver.path)
	tap_key(KEY_ESCAPE)
	tap_key(KEY_DOWN)
	tap_key(KEY_ENTER)
	await process_frame
	check(menus.page == menus.Page.SETTINGS and paused, "keyboard opens settings from the title")
	tap_key(KEY_RIGHT)
	check(not race.hud.use_mph and race.hud.display_speed(56.0 / 3.6) == 56, "keyboard changes the HUD to KM/H")
	if menus.page == menus.Page.SETTINGS:
		menus.change_setting("zoom", 1)
		menus.change_setting("quality", -1)
		menus.change_setting("shadows", 1)
		check(is_equal_approx(race.follow_camera.size, 31.0 / 1.05) and not race.get_node("Sun").shadow_enabled and not race.get_node("World").environment.ssao_enabled, "zoom, graphics and independent shadows apply to the live scene")
		var saved := GameSettings.new(race.settings_path)
		check(saved.values == menus.settings.values and not menus.settings.save_failed, "display settings reload from an isolated profile")
		tap_pad(JOY_BUTTON_DPAD_LEFT)
		check(race.hud.use_mph, "Xbox D-pad adjusts the selected setting")
		tap_pad(JOY_BUTTON_B)
		await process_frame
		check(menus.page == menus.Page.TITLE and menus.rows[3].has_focus(), "Xbox B returns focus to Settings")
		tap_pad(JOY_BUTTON_DPAD_UP)
		tap_pad(JOY_BUTTON_DPAD_UP)
		tap_pad(JOY_BUTTON_A)
		check(menus.page == menus.Page.QUICK_DRIVE and menus.rows[0].has_focus(), "Quick Drive focuses Time Trial")
		tap_pad(JOY_BUTTON_A)
	await process_frame
	check(paused and menus.page == menus.Page.TRACK_LOG and menus.rows[0].has_focus() and menus.showroom.size == 74.0, "Time Trial opens the Larkhall aerial track log with Start focused")
	check(menus.race_day.best_text == "No lap yet" and menus.race_day.ghost_text == "Set a lap", "fresh track log has no example times or ghost")
	tap_pad(JOY_BUTTON_DPAD_LEFT)
	tap_pad(JOY_BUTTON_A)
	await process_frame
	check(menus.page == menus.Page.SETTINGS and paused, "Xbox opens settings from the log")
	tap_pad(JOY_BUTTON_B)
	await process_frame
	check(menus.page == menus.Page.TRACK_LOG and menus.rows[2].has_focus() and menus.showroom.size == 74.0, "closing settings restores log camera and focus")
	tap_pad(JOY_BUTTON_B)
	check(menus.page == menus.Page.QUICK_DRIVE and menus.rows[0].has_focus() and menus.showroom.size < 3.0, "Xbox B backs out to Quick Drive with the live kart")
	tap_key(KEY_ENTER)
	tap_key(KEY_ESCAPE)
	check(menus.page == menus.Page.QUICK_DRIVE and paused, "Escape also returns from track log to Quick Drive")
	tap_key(KEY_ENTER)
	await process_frame
	tap_pad(JOY_BUTTON_A)
	await process_frame
	check(not paused and race.hud.visible and race.follow_camera.current, "Xbox D-pad and A launch the time trial")
	if paused:
		menus.start_trial()
	Input.action_press("throttle")
	for i in 118:
		await physics_frame
	Input.action_release("throttle")
	tap_pad(JOY_BUTTON_START)
	var elapsed: float = race.timing.elapsed
	var position: Vector3 = race.kart.position
	for i in 8:
		await physics_frame
	check(paused and elapsed > 0 and race.timing.elapsed == elapsed and race.kart.position == position and menus.page == menus.Page.PAUSE, "Xbox Menu pauses an active lap and freezes movement")
	tap_pad(JOY_BUTTON_DPAD_UP)
	tap_pad(JOY_BUTTON_DPAD_UP)
	tap_pad(JOY_BUTTON_A)
	await process_frame
	check(paused and menus.page == menus.Page.SETTINGS and race.timing.elapsed == elapsed, "settings opened from pause keep the active lap frozen")
	tap_key(KEY_ESCAPE)
	check(paused and menus.page == menus.Page.PAUSE, "closing pause settings returns to the pause menu")
	tap_key(KEY_ESCAPE)
	check(not paused and race.hud.visible, "Escape resumes the same trial")
	tap_key(KEY_ESCAPE)
	await process_frame
	tap_key(KEY_DOWN)
	tap_key(KEY_ENTER)
	check(not paused and race.kart.position == race.track.spawn_pose.origin and race.timing.state == LapTiming.State.WAITING, "pause restart returns to grid with a fresh clock")
	menus.show_page(menus.Page.PAUSE)
	await process_frame
	tap_pad(JOY_BUTTON_DPAD_UP)
	tap_pad(JOY_BUTTON_A)
	check(paused and menus.page == menus.Page.TITLE and menus.showroom.current, "Return to main menu restores the title camera")
	race.timing.best_ms = 92235
	tap_key(KEY_DOWN)
	tap_key(KEY_ENTER)
	tap_key(KEY_ENTER)
	check(menus.race_day.best_text == "1:32.235" and menus.race_day.ghost_text == "Set a lap", "track log displays a historical PB without a replay")
	tap_key(KEY_RIGHT)
	tap_key(KEY_ENTER)
	check(menus.page == menus.Page.QUICK_DRIVE, "Back returns to Quick Drive")
	race.timing.ghost_ms = 93509
	tap_key(KEY_ENTER)
	check(menus.race_day.ghost_text == "1:33.509", "track log distinguishes a slower recorded ghost from the best time")
	tap_key(KEY_ESCAPE)
	race.timing.ghost_ms = race.timing.best_ms
	tap_key(KEY_ENTER)
	check(menus.race_day.ghost_text == "Ready", "matching PB replay is ready")
	tap_key(KEY_ESCAPE)
	race.get_node("Ghost").enabled = false
	tap_key(KEY_ENTER)
	check(menus.race_day.ghost_text == "Off", "track log respects the driver's ghost toggle")
	paused = false
	race.queue_free()
	await process_frame
	if FileAccess.file_exists(prefix + ".cfg"):
		DirAccess.remove_absolute(prefix + ".cfg")

func test_trial_options() -> void:
	var prefix := "user://trial_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var race = load("res://race/main.tscn").instantiate()
	race.settings_path = prefix + ".cfg"
	race.get_node("LapTiming").record_path = prefix + "_pb.cfg"
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(race)
	var menus = race.get_node("Overlay/Menus")
	var clock: LapTiming = race.timing
	var track: LarkhallTrack = race.track
	var kart: PlayerKart = race.kart
	var forward := track.spawn_pose.basis.z
	await process_frame
	tap_key(KEY_DOWN)
	tap_key(KEY_DOWN)
	tap_key(KEY_DOWN)
	tap_key(KEY_ENTER)
	tap_key(KEY_UP)
	tap_key(KEY_UP)
	tap_key(KEY_ENTER)
	check(menus.page == menus.Page.CONTROLLER, "Settings opens the controller calibration page")
	if menus.page == menus.Page.CONTROLLER:
		send_axis(JOY_AXIS_LEFT_X, 0.5)
		var baseline := kart.steering_input()
		tap_key(KEY_RIGHT)
		check(kart.steering_input() > baseline and kart.steering_input() < 1, "sensitivity changes partial steering")
		send_axis(JOY_AXIS_LEFT_X, 1.0)
		check(is_equal_approx(kart.steering_input(), 1) and menus.settings.values.sensitivity == 6, "full lock is preserved without changing calibration")
		send_axis(JOY_AXIS_LEFT_X, 0.0)
		tap_pad(JOY_BUTTON_DPAD_DOWN)
		tap_pad(JOY_BUTTON_DPAD_RIGHT)
		tap_key(KEY_DOWN)
		tap_key(KEY_RIGHT)
		send_axis(JOY_AXIS_LEFT_X, 0.18)
		send_axis(JOY_AXIS_TRIGGER_RIGHT, 0.05)
		send_axis(JOY_AXIS_TRIGGER_LEFT, 0.05)
		check(is_zero_approx(kart.steering_input()) and Input.get_action_strength("brake") == 0 and Input.get_action_strength("throttle") == 0, "saved deadzones suppress small stick and trigger inputs")
		for axis in [JOY_AXIS_LEFT_X, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			send_axis(axis, 0)
		var prefs := GameSettings.new(race.settings_path)
		check(prefs.values.sensitivity == 6 and prefs.values.stick_zone == 4 and prefs.values.trigger_zone == 3, "controller preferences reload")
		tap_key(KEY_DOWN)
		tap_key(KEY_ENTER)
		check(kart.stick_sensitivity == 1 and is_equal_approx(InputMap.action_get_deadzone("steer_left"), 0.15) and is_equal_approx(InputMap.action_get_deadzone("brake"), 0.04), "controller defaults restore original input response")
		tap_pad(JOY_BUTTON_B)
		tap_pad(JOY_BUTTON_B)
		tap_key(KEY_UP)
		tap_key(KEY_UP)
		tap_key(KEY_ENTER)
		tap_key(KEY_ENTER)
	if menus.page != menus.Page.TRACK_LOG:
		menus.show_page(menus.Page.TRACK_LOG)
	var records := {}
	for i in 4:
		check(clock.best_ms == 0 and clock.ghost_ms == 0 and clock.completed == 0, "new combination %d starts with empty timing and ghost" % i)
		race.restart()
		clock.advance(track.line[0], STEP)
		sample_lap(clock, track, 0.21+i*0.01)
		check(clock.completed == 1 and clock.best_ms == clock.ghost_ms and clock.best_ms > 0, "valid lap and ghost in combination %d" % i)
		records[clock.record_path] = clock.best_ms
		if i == 0:
			tap_key(KEY_DOWN)
			tap_key(KEY_RIGHT)
			check(track.spawn_pose.basis.z.dot(forward) < -0.95 and menus.race_day.best_text == "No lap yet", "layout selector reverses spawn and refreshes the log")
		elif i == 1:
			tap_pad(JOY_BUTTON_DPAD_DOWN)
			tap_pad(JOY_BUTTON_DPAD_RIGHT)
			check(kart.setup.top_speed_mps > 56.0/3.6 and race.trial.class_id == "honda_cadet", "Xbox class selection applies the preview tune")
			var prefs := GameSettings.new(race.settings_path)
			check(prefs.layout_id == "larkhall_reverse" and prefs.class_id == "honda_cadet", "layout and class selection persist")
		elif i == 2:
			tap_key(KEY_UP)
			tap_key(KEY_LEFT)
		else:
			tap_key(KEY_DOWN)
			tap_key(KEY_LEFT)
	check(records.size() == 4 and clock.record_path == prefix + "_pb.cfg" and is_equal_approx(kart.setup.top_speed_mps, 56.0/3.6), "four distinct files and original Bambino slot restored")
	for layout: String in race.trial.LAYOUTS:
		for kart_class: String in race.trial.CLASSES:
			race.trial.select(race, layout, kart_class)
			check(clock.best_ms == records.get(clock.record_path) and clock.ghost_ms == clock.best_ms and is_equal_approx(clock.best_ghost.duration(), clock.best_ms/1000.0), "reload matching PB and ghost for %s %s" % [layout, kart_class])
	menus.start_trial()
	await drive_reference_lap(kart, track, 1)
	check(clock.completed == 1 and clock.state == LapTiming.State.RUNNING, "reverse Cadet lap passes the directional gates through live input")
	menus.settings.layout_id = race.trial.layout_id
	menus.settings.class_id = race.trial.class_id
	menus.settings.save()
	var active_path := clock.record_path
	var active_time := clock.best_ms
	race.queue_free()
	await process_frame
	var fresh = load("res://race/main.tscn").instantiate()
	fresh.settings_path = prefix + ".cfg"
	fresh.get_node("LapTiming").record_path = prefix + "_pb.cfg"
	fresh.get_node("Overlay/HandlingPanel").profile_path = ""
	root.add_child(fresh)
	check(fresh.timing.record_path == active_path and fresh.timing.best_ms == active_time and fresh.timing.ghost_ms == active_time and fresh.track.spawn_pose.basis.z.dot(forward) < -0.95, "fresh launch restores the chosen layout, class and correct record")
	fresh.queue_free()
	paused = false
	await process_frame
	for file: String in records.keys() + [prefix + ".cfg"]:
		if file.begins_with(prefix) and FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)

func test_ai_practice() -> void:
	var prefix := "user://ai_check_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var race = load("res://race/main.tscn").instantiate()
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	race.get_node("LapTiming").record_path = prefix + "_pb.cfg"
	race.settings_path = ""
	root.add_child(race)
	var menus = race.get_node("Overlay/Menus")
	var track: LarkhallTrack = race.track
	var player: PlayerKart = race.kart
	var original_layer := player.collision_layer
	race.trial.select(race, "larkhall_reverse", "honda_cadet")
	var original_pose := track.spawn_pose
	var original_speed := player.setup.top_speed_mps
	var original_file: String = race.timing.record_path
	race.timing.best_ms = 91234
	var saved_ghost: GhostLap = race.timing.best_ghost
	await process_frame
	tap_pad(JOY_BUTTON_DPAD_DOWN)
	tap_pad(JOY_BUTTON_A)
	tap_pad(JOY_BUTTON_DPAD_DOWN)
	tap_pad(JOY_BUTTON_A)
	await process_frame
	check(menus.page == menus.Page.PRACTICE and menus.rows[0].has_focus() and menus.rows[0].text == "Solo", "Practice defaults to Solo")
	tap_pad(JOY_BUTTON_B)
	check(menus.page == menus.Page.QUICK_DRIVE and menus.rows[1].has_focus(), "Back restores Practice in Quick Drive")
	tap_key(KEY_ENTER)
	tap_key(KEY_ENTER)
	check(race.practice != null and not race.practice.rival and not race.practice.rival_clock and not race.practice.pilot, "Solo runs without AI, a rival clock or a rival kart")
	menus.settings.apply_to_race(race)
	send_key(KEY_G, true)
	await physics_frame
	await physics_frame
	send_key(KEY_G, false)
	check(not race.practice.watching and race.follow_camera.target == player and race.get_node("Ghost").enabled, "Solo ignores the AI camera shortcut and preserves the ghost preference")
	var solo_clock: LapTiming = race.practice.player_clock
	solo_clock.advance(track.line[0], STEP)
	sample_lap(solo_clock, track, 0.18)
	check(solo_clock.completed == 1 and solo_clock.best_ms > 0 and solo_clock.record_path.is_empty() and race.timing.best_ms == 91234 and not FileAccess.file_exists(original_file), "Solo times a session lap without writing to the trial record")
	tap_key(KEY_ESCAPE)
	tap_key(KEY_UP)
	tap_key(KEY_UP)
	tap_key(KEY_ENTER)
	check(menus.page == menus.Page.QUICK_DRIVE and menus.rows[1].has_focus() and race.practice == null, "End practice returns to Quick Drive")
	tap_pad(JOY_BUTTON_A)
	tap_pad(JOY_BUTTON_DPAD_DOWN)
	tap_pad(JOY_BUTTON_A)
	await process_frame
	check(race.practice != null and not paused and race.practice.rival != null, "Xbox launches With AI from Quick Drive")
	if not race.practice:
		paused = false
		race.queue_free()
		await process_frame
		return
	var session = race.practice
	var rival: PlayerKart = session.rival
	var pilot = session.pilot
	var clock: LapTiming = session.rival_clock
	var grid := rival.global_transform
	for i in 10:
		await physics_frame
	check(not pilot.started and grid.is_equal_approx(rival.global_transform) and player.to_local(grid.origin).z < -2, "AI waits ahead for the player to start")
	check(track.spawn_pose.basis.z.dot(original_pose.basis.z) < -0.95 and player.setup != rival.setup and is_equal_approx(player.setup.top_speed_mps, rival.setup.top_speed_mps), "practice stages two independent Bambinos on forward Track A")
	check(not race.get_node("Ghost").is_physics_processing() and not race.timing.is_physics_processing(), "practice suspends time-trial timing and ghost playback")
	Input.action_press("throttle")
	for i in 120:
		await physics_frame
	Input.action_release("throttle")
	check(pilot.started and rival.velocity.length() > 8 and player.velocity.length() > 8 and clock.state == LapTiming.State.RUNNING, "both karts launch and cross the start line")
	tap_key(KEY_ESCAPE)
	var stopped := rival.position
	var frozen := clock.elapsed
	for i in 8:
		await physics_frame
	check(paused and rival.position == stopped and clock.elapsed == frozen, "practice pause freezes rival and its lap clock")
	tap_key(KEY_ESCAPE)
	send_key(KEY_G, true)
	await physics_frame
	await physics_frame
	send_key(KEY_G, false)
	check(session.watching and race.follow_camera.target == rival, "G switches the camera to the AI")
	var clean := true
	var braking := 0
	var left := false
	var right := false
	var best_speed := 0.0
	var largest_step := 0.0
	var previous := rival.position
	for tick in 11000:
		await physics_frame
		clean = clean and not rival.on_grass and not rival.get_slide_collision_count() and clock.state != LapTiming.State.INVALID
		if pilot.controls.z > 0.05:
			braking += 1
		left = left or pilot.controls.x < -0.1
		right = right or pilot.controls.x > 0.1
		best_speed = maxf(best_speed, rival.velocity.length())
		largest_step = maxf(largest_step, previous.distance_to(rival.position))
		previous = rival.position
		if clock.completed >= 2:
			break
	print("AI practice: ", clock.completed, " laps, last ", clock.last_ms, " ms, braking ticks ", braking)
	check(clock.completed == 2 and clock.last_ms < 95000 and clean, "AI completes two valid laps on tarmac without barrier contact")
	check(pilot.recoveries == 0 and largest_step < 0.30 and best_speed > 14 and best_speed <= rival.setup.top_speed_mps+0.01, "AI drives the full lap without warping or exceeding the Bambino limit")
	check(braking > 20 and left and right and player.velocity.is_zero_approx(), "AI uses both steering directions and pedal braking while the player is parked")
	check(clock.record_path.is_empty() and session.player_clock.record_path.is_empty() and clock.best_ms > 0 and clock.ghost_ms == 0, "practice clocks have session bests without persistent records")
	# Move the rival beyond the road edge on a clear stretch of the straight.
	pilot.index = 9
	pilot.place_on_line()
	rival.position += rival.basis.x * 5.2
	var displaced := rival.position
	var returned := false
	for i in 180:
		await physics_frame
		if i < 150 and track.is_on_road(rival.position):
			returned = true
	check(not track.is_on_road(displaced) and returned and pilot.recoveries == 0, "AI steers off the grass before the 2.5 second rescue timeout")
	check(track.is_on_road(rival.position) and pilot.index > 11 and rival.velocity.length() > 6, "AI accelerates away down the straight after rejoining")
	# Pin the kart in place for longer than the blocked timeout.
	var pinned := rival.global_transform
	for i in 180:
		rival.place_at(pinned)
		await physics_frame
		if pilot.recoveries > 0:
			break
	check(pilot.recoveries == 1 and clock.state == LapTiming.State.WAITING, "blocked rival is realigned and the interrupted lap discarded")
	for i in 80:
		await physics_frame
	check(rival.velocity.length() > 5 and track.is_on_road(rival.position), "recovered rival resumes driving")
	send_key(KEY_R, true)
	await physics_frame
	await physics_frame
	send_key(KEY_R, false)
	check(not session.watching and not pilot.started and rival.position.is_equal_approx(grid.origin) and player.position.is_equal_approx(track.spawn_pose.origin), "R resets both karts and restores player control")
	var view := InputEventJoypadButton.new()
	view.device = 1
	view.button_index = JOY_BUTTON_X
	for down in [true, false]:
		view.pressed = down
		Input.parse_input_event(view)
		Input.flush_buffered_events()
		await physics_frame
	check(session.watching and pilot.started and race.get_node("Ghost").enabled, "Xbox X starts an observation lap from the grid without toggling the saved ghost")
	tap_key(KEY_ESCAPE)
	tap_key(KEY_UP)
	tap_key(KEY_ENTER)
	await process_frame
	check(race.practice == null and race.follow_camera.target == player and player.collision_layer == original_layer and not player.controller.is_valid(), "leaving practice removes the rival and restores the player")
	check(track.spawn_pose.is_equal_approx(original_pose) and player.setup.top_speed_mps == original_speed and race.timing.best_ms == 91234 and race.timing.best_ghost == saved_ghost and race.timing.record_path == original_file and not FileAccess.file_exists(original_file), "practice preserves the previous class, layout, record and ghost")
	tap_key(KEY_DOWN)
	tap_key(KEY_ENTER)
	tap_key(KEY_ENTER)
	tap_key(KEY_ENTER)
	check(not paused and race.timing.is_physics_processing() and race.get_node("Ghost").is_physics_processing() and not race.in_career, "Quick Drive launches Time Trial after AI practice")
	paused = false
	race.queue_free()
	await process_frame

func test_owner() -> void:
	const Weekend = preload("res://race/weekend.gd")
	var prefix := "user://owner_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var race = load("res://race/main.tscn").instantiate()
	race.settings_path = prefix + ".cfg"
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	race.get_node("LapTiming").record_path = prefix + "_pb.cfg"
	root.add_child(race)
	await process_frame
	var ui = race.get_node("Overlay/Menus")
	var meeting = race.weekend
	var garage = meeting.owner
	var kart: PlayerKart = race.kart
	tap_key(KEY_DOWN)
	tap_key(KEY_DOWN)
	tap_pad(JOY_BUTTON_A)
	check(ui.page == ui.Page.WORKSHOP and ui.workshop.bay.visible and paused, "keyboard and Xbox open the 3D kart garage")
	tap_key(KEY_ENTER)
	tap_pad(JOY_BUTTON_A)
	check(ui.workshop.pending == "engine" and garage.data.cash == 1000, "engine purchase shows a quote before charging")
	tap_pad(JOY_BUTTON_B)
	check(garage.data.green == -1 and not FileAccess.file_exists(meeting.path), "cancelling keeps the original garage")
	tap_key(KEY_ENTER)
	tap_pad(JOY_BUTTON_A)
	var restored := Weekend.new(meeting.path)
	check(not restored.started and restored.owner.data.cash == 280 and restored.owner.motor() == "green" and restored.owner.data.ledger.size() == 2, "Green Tag purchase persists without starting a weekend")
	tap_key(KEY_ESCAPE)
	for i in 3:
		tap_key(KEY_DOWN)
	tap_pad(JOY_BUTTON_DPAD_LEFT)
	tap_key(KEY_DOWN)
	tap_key(KEY_RIGHT)
	tap_pad(JOY_BUTTON_B)
	restored = Weekend.new(meeting.path)
	check(restored.owner.data.pressure == 0 and restored.owner.data.width == 2 and not ui.workshop.bay.visible and ui.page == ui.Page.TITLE, "legal tyre and rear width changes survive leaving the bay")
	ui.start_trial()
	check(kart.power_factor == 1 and kart.corner_factor > 1 and kart.response_factor < 1 and kart.extra_drag > 0, "healthy Green Tag retains nominal output and applies garage handling choices")
	ui.open_title()
	ui.start_practice(ui.Practice.Mode.WITH_AI)
	check(kart.corner_factor > 1 and garage.data.cash == 280 and garage.condition() == 100, "AI practice shares setup without entry or wear")
	ui.open_title()
	var original := kart.setup
	original.brake_mps2 = 31.0
	ui.race_setup()
	ui.start_race()
	tap_key(KEY_F3)
	check(not paused and kart.setup != original and kart.setup.brake_mps2 == 17.5 and kart.corner_factor > 1, "race restricts tuning to garage settings and locks F3")
	var grid = race.sprint
	grid.restart()
	check(garage.data.cash == 245, "one £35 charge on entry, none on restart")
	grid.register_impact(1.5)
	grid.register_impact(5.0)
	grid.register_impact(4.0)
	grid.player.clock.completed = 5
	grid.player.clock.best_ms = 81234
	grid.player.penalty = 2
	grid.player.finished = true
	grid.complete = true
	grid.classified.emit()
	meeting.record(grid, false)
	restored = Weekend.new(meeting.path)
	var d := restored.owner.data
	check(d.cash == 265 and d.rounds == 1 and d.green_ms == 81234 and d.blue_ms == 0, "penalised P5 earns only family funds once and logs pace against the fitted engine")
	check(d.green == 95 and d.blue == 100 and d.tyres == 90 and d.chassis == 95, "five laps and one distinct hard impact wear the fitted parts on disk")
	ui.open_title()
	check(kart.setup == original and original.brake_mps2 == 31.0 and kart.power_factor < 1, "solo tune restored with engine wear")
	check(meeting.transaction("engine") == "" and garage.condition() == 100 and meeting.transaction("engine") == "" and garage.condition() == 95 and garage.data.cash == 265, "free engine swaps retain independent service condition")
	check(meeting.transaction("service") == "" and meeting.transaction("repairs") == "" and garage.data.cash == 130 and garage.condition() == 100 and garage.data.chassis == 100, "service and damage-based repair restore the fitted parts")
	check(meeting.transaction("tyres") != "" and meeting.start(5, 1) != "" and not meeting.started and garage.data.cash == 130 and garage.data.tyres == 90, "unaffordable entry and tyres leave funds and condition alone")
	ui.workshop.open(ui)
	ui.workshop.switch(ui, ui.workshop.Tab.BUDGET)
	tap_pad(JOY_BUTTON_A)
	tap_key(KEY_ENTER)
	check(garage.data.cash == 280 and garage.data.skipped == 1 and meeting.transaction("skip") != "", "skip once to recover a family allowance when short of entry money")
	check(meeting.transaction("tyres") == "" and meeting.transaction("tyres") != "", "new tyres cannot be charged twice at full condition")
	restored = Weekend.new(meeting.path)
	check(restored.owner.data.cash == 119 and restored.owner.data.tyres == 100 and restored.owner.condition() == 100 and restored.owner.data.skipped == 1, "maintenance, balance and skipped round reload together")
	ui.workshop.back(ui)
	ui.workshop.back(ui)
	meeting.start(3, 1, true)
	ui.weekend_menu()
	tap_key(KEY_ENTER)
	check(ui.page == ui.Page.WEEKEND and not ui.entry_error.is_empty() and race.sprint == null, "a shortfall blocks qualifying and displays the entry error")
	tap_key(KEY_DOWN)
	tap_pad(JOY_BUTTON_A)
	tap_pad(JOY_BUTTON_A)
	check(race.practice != null and not paused and garage.data.cash == 119, "free practice remains available immediately after a rejected entry")
	ui.open_title()
	var blocked := Weekend.new(prefix + "/no_folder.cfg")
	check(blocked.transaction("engine") != "" and blocked.owner.data.cash == 1000 and blocked.owner.data.green == -1 and blocked.start(3, 0) != "" and not blocked.started, "failed writes roll back purchase and meeting")
	var config := ConfigFile.new()
	config.load(meeting.path)
	config.erase_section("owner")
	config.erase_section_key("weekend", "started")
	config.save(meeting.path)
	restored = Weekend.new(meeting.path)
	check(restored.started and restored.owner.data.paid and restored.transaction("meeting") == "" and restored.owner.data.cash == 1000, "pre-garage weekend can resume with a complimentary entry")
	config.set_value("owner", "data", {"cash": -4})
	config.save(meeting.path)
	restored = Weekend.new(meeting.path)
	check(restored.damaged and restored.transaction("single") != "" and Weekend.new(meeting.path).damaged, "malformed wallet cannot be overwritten by a race fee")
	DirAccess.remove_absolute(meeting.path)
	paused = false
	race.queue_free()
	await process_frame

func test_paddock() -> void:
	const Weekend = preload("res://race/weekend.gd")
	const Career = preload("res://race/career.gd")
	var prefix := "user://paddock_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var race = load("res://race/main.tscn").instantiate()
	race.settings_path = prefix + ".cfg"
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	race.get_node("LapTiming").record_path = prefix + "_pb.cfg"
	root.add_child(race)
	await process_frame
	var ui = race.get_node("Overlay/Menus")
	var meeting = race.weekend
	var path: String = meeting.path
	# Leave a paid standalone weekend in progress, then run the club meeting.
	meeting.start(8, 2)
	var cash: int = meeting.owner.data.cash
	tap_pad(JOY_BUTTON_A)
	check(ui.page == ui.Page.PADDOCK and ui.workshop.bay.visible and meeting.career.stage == Career.Stage.READY and meeting.owner.data.cash == cash, "Start Career opens the paddock without charging")
	tap_key(KEY_DOWN)
	tap_key(KEY_DOWN)
	tap_key(KEY_LEFT)
	tap_key(KEY_DOWN)
	tap_pad(JOY_BUTTON_DPAD_LEFT)
	check(meeting.career.laps == 3 and meeting.career.level == 0 and meeting.laps == 8 and meeting.level == 2, "club meeting length and difficulty leave Quick Drive untouched")
	tap_key(KEY_DOWN)
	tap_key(KEY_ENTER)
	tap_pad(JOY_BUTTON_B)
	check(ui.page == ui.Page.PADDOCK and ui.rows[4].has_focus(), "Garage returns directly to its paddock action")
	tap_key(KEY_DOWN)
	tap_pad(JOY_BUTTON_A)
	check(ui.workshop.tab == ui.workshop.Tab.BUDGET, "team finances opens the shared ledger directly")
	tap_key(KEY_ESCAPE)
	check(ui.page == ui.Page.PADDOCK and ui.rows[5].has_focus(), "finances returns directly to paddock")
	tap_key(KEY_ESCAPE)
	check(ui.rows[0].text == "CONTINUE CAREER" and not ui.workshop.bay.visible, "title changes to Continue Career and hides the bay")
	tap_key(KEY_ENTER)
	tap_key(KEY_DOWN)
	tap_pad(JOY_BUTTON_A)
	tap_key(KEY_ESCAPE)
	check(ui.page == ui.Page.PADDOCK and ui.rows[1].has_focus() and meeting.career.stage == Career.Stage.READY, "cancelling practice restores the paddock without advancing the meeting")
	tap_pad(JOY_BUTTON_A)
	tap_key(KEY_DOWN)
	tap_key(KEY_DOWN)
	tap_key(KEY_ENTER)
	check(race.in_career and race.practice != null and not ui.workshop.bay.visible and meeting.owner.data.cash == cash, "club practice is free and stages the real circuit")
	for i in 35:
		await physics_frame
	check(race.practice.watching and race.follow_camera.target == race.practice.rival and race.practice.rival.velocity.length() > 0 and not race.kart.visible, "Watch AI launches the blue kart and its camera without pedal input")
	race.practice.set_watch(false)
	check(race.kart.visible and not race.kart.controller.is_valid() and race.follow_camera.target == race.kart, "watch session can hand control back to the driver")
	race.restart()
	check(race.practice.watching and race.practice.pilot.started, "Watch AI reset starts another observation lap")
	tap_key(KEY_ESCAPE)
	tap_key(KEY_UP)
	tap_key(KEY_UP)
	tap_key(KEY_ENTER)
	check(ui.page == ui.Page.PADDOCK and race.practice == null and not race.in_career and race.kart.visible and not race.kart.controller.is_valid(), "ending Watch AI restores the player and returns to the paddock")
	tap_key(KEY_ENTER)
	var grid = race.sprint
	check(grid != null and grid.qualifying and grid.laps == 2 and meeting.owner.data.cash == cash-140, "club entry buys two flying laps and the final")
	if grid:
		tap_key(KEY_ESCAPE)
		tap_key(KEY_UP)
		tap_key(KEY_UP)
		tap_key(KEY_ENTER)
		tap_key(KEY_ENTER)
		grid = race.sprint
		check(grid.qualifying and meeting.owner.data.cash == cash-140, "leaving qualifying and returning does not repay the entry")
		var order := [2,4,1,0,3,5,6,7]
		grid.standings.clear()
		for id in order:
			grid.standings.append(grid.field[id])
		grid.player.clock.completed = 2
		grid.complete = true
		grid.classified.emit()
		tap_pad(JOY_BUTTON_A)
		check(ui.page == ui.Page.PADDOCK and meeting.career.position() == 2 and meeting.owner.data.tyres == 96 and meeting.owner.data.paid, "qualifying earns P2 and applies wear without touching the standalone entry")
		race.weekend = Weekend.new(path)
		meeting = race.weekend
		ui.open_title()
		tap_key(KEY_ENTER)
		check(ui.rows[0].text.contains("P2") and meeting.career.stage == Career.Stage.FINAL, "Continue Career restores the saved final position")
		tap_pad(JOY_BUTTON_A)
		grid = race.sprint
		check(grid.start_order == order and grid.player.grid_index == 1 and grid.laps == 3 and grid.difficulty == 0 and grid.session_name == "Final", "club final starts directly from qualifying with the chosen options")
		grid.player.clock.completed = 3
		grid.complete = true
		grid.classified.emit()
		meeting.record(grid, false, true)
		var saved := Weekend.new(path)
		check(saved.career.stage == Career.Stage.FINISHED and saved.owner.data.cash == cash-140+100+60+20 and saved.owner.data.tyres == 90 and saved.owner.data.rounds == 1, "club final pays family, sponsor and P2 bonus once across reload")
		check(saved.started and saved.owner.data.paid and saved.next_session() == "Qualifying" and saved.laps == 8 and saved.level == 2, "career finish preserves a paid eight-lap Quick Drive weekend")
		tap_pad(JOY_BUTTON_B)
		check(ui.page == ui.Page.PADDOCK and ui.rows[0].text == "New meeting" and race.sprint == null, "final results return to a completed paddock")
		tap_key(KEY_ENTER)
		check(meeting.career.stage == Career.Stage.READY and meeting.career.order.is_empty() and meeting.owner.data.cash == saved.owner.data.cash, "new meeting clears the grid and keeps equipment and funds")
	var invalid := Career.new()
	check(not invalid.restore({"stage": Career.Stage.FINAL, "order": [0,0,2,3,4,5,6,7], "laps": 3, "level": 1}), "reject duplicate drivers in saved career grid")
	var broke := Weekend.new()
	broke.career_change("open")
	broke.owner.data.cash = 120
	check(broke.career_change("enter") != "" and broke.career.stage == Career.Stage.READY and broke.owner.data.cash == 120, "insufficient club funds leave the meeting and wallet unchanged")
	broke.owner.data.cash = 150
	broke.path = prefix + "/no_folder.cfg"
	check(broke.career_change("enter") != "" and broke.career.stage == Career.Stage.READY and broke.owner.data.cash == 150, "a failed career save rolls back the fee and grid")
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	paused = false
	race.queue_free()
	await process_frame

func test_weekend() -> void:
	var prefix := "user://weekend_test_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var race = load("res://race/main.tscn").instantiate()
	race.settings_path = prefix + ".cfg"
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	race.get_node("LapTiming").record_path = prefix + "_pb.cfg"
	root.add_child(race)
	var menus = race.get_node("Overlay/Menus")
	var meeting = race.weekend
	var voice = race.kart.engine_voice
	var loops := true
	for stream in voice.LOOPS:
		loops = loops and stream.loop_mode == AudioStreamWAV.LOOP_FORWARD and stream.get_length() > 1.9
	check(loops, "all four engine samples loop continuously")
	var idle: Vector4 = voice.update_tone(1, 0, 0, 0)
	var low: Vector4 = voice.update_tone(1, 0.4, 1, 0)
	var low_hz: float = voice.frequency
	var power: Vector4 = voice.update_tone(1, 1, 1, 0)
	var high_hz: float = voice.frequency
	var coast: Vector4 = voice.update_tone(1, 0.75, 0, 1)
	check(idle.x > 0 and low.y > 0.7 and power.z > 0.9 and coast.w > 0.5 and high_hz > low_hz and high_hz > voice.frequency, "two-stroke responds to load, speed and closed throttle")
	menus.settings.values.engine = 0
	menus.settings.apply_to_race(race)
	menus.settings.save()
	check(race.kart.engine_volume == 0 and GameSettings.new(race.settings_path).values.engine == 0, "engine mute persists in settings")
	await process_frame
	tap_key(KEY_DOWN)
	tap_key(KEY_ENTER)
	for i in 3:
		tap_key(KEY_DOWN)
	tap_pad(JOY_BUTTON_A)
	check(menus.page == menus.Page.MEETING_SETUP and not meeting.started, "Race Weekend opens with a fresh meeting")
	tap_key(KEY_DOWN)
	tap_key(KEY_LEFT)
	tap_key(KEY_DOWN)
	tap_key(KEY_RIGHT)
	tap_key(KEY_DOWN)
	tap_key(KEY_ENTER)
	tap_key(KEY_ESCAPE)
	check(menus.page == menus.Page.MEETING_SETUP and menus.rows[3].has_focus() and not meeting.started, "cancelling the practice choice leaves the weekend untouched")
	tap_key(KEY_ENTER)
	tap_key(KEY_ENTER)
	check(race.in_weekend and race.practice and not race.practice.rival and meeting.laps == 3 and meeting.level == 2, "Solo practice saves three laps and Expert difficulty")
	check(meeting.owner.data.cash == 1000 and not meeting.owner.data.paid, "optional weekend practice is free")
	tap_key(KEY_ESCAPE)
	tap_key(KEY_UP)
	tap_key(KEY_UP)
	tap_pad(JOY_BUTTON_A)
	check(paused and menus.page == menus.Page.WEEKEND and not race.practice and meeting.orders.is_empty(), "ending free practice goes to qualifying without awarding points")
	tap_key(KEY_ENTER)
	var grid = race.sprint
	if grid == null:
		check(false, "qualifying started")
		paused = false
		race.free()
		return
	check(grid.qualifying and grid.laps == 2 and grid.difficulty == 2 and grid.player.body.visible and not grid.field[0].body.visible, "qualifying uses two solo flying laps")
	grid.countdown = 0
	grid.release_grid()
	grid.update_pack(STEP)
	check(grid.contacts == 0 and grid.player.progress == -18, "equal qualifying run-ups with no contact or traffic planning")
	var road: PackedVector2Array = race.track.line
	for entry in grid.field:
		entry.clock.advance(road[0], STEP)
		for lap in 2:
			var dt := 0.14 + 0.002*int(entry.slot) + 0.001*lap
			if entry == grid.player and lap == 0:
				grid.recover(entry, "Reset")
			for i in range(1, road.size()):
				entry.clock.advance(road[i], dt)
			entry.body.position = LarkhallTrack.world_point(road[0])
			grid.score(entry, dt)
	check(grid.player.attempts[0] == 0 and grid.player.attempts[1] > 0 and grid.player.clock.best_ms == grid.player.attempts[1], "recovery deletes the faster attempt and retains only the clean qualifying time")
	grid.player.body.hide()
	grid.field[1].finished = false
	check(grid.watch_qualifying() and grid.live_driver == grid.field[1] and race.follow_camera.target == grid.field[1].body, "after qualifying the camera follows a remaining timed lap")
	grid.field[1].finished = true
	grid._physics_process(STEP)
	check(grid.complete and paused and meeting.orders.size() == 1 and meeting.orders[0] == meeting.FIELD, "the fastest valid times set the qualifying order")
	var path: String = meeting.path
	var restored = load("res://race/weekend.gd").new(path)
	check(restored.orders == meeting.orders and restored.times == meeting.times and restored.level == 2 and restored.laps == 3, "qualifying times, order and options survive reload")
	check(restored.owner.data.paid and restored.owner.data.cash == 860 and restored.owner.data.tyres == 96 and restored.owner.data.blue_ms == grid.player.attempts[1], "qualifying pays weekend entry once and saves wear and valid Blue Tag pace")
	# Re-enter through the results action and check each actual starting pose.
	var results := [[4, 1, 0, 2, 3, 5, 6, 7], [1, 4, 3, 0, 2, 5, 6, 7], [7, 3, 4, 0, 1, 2, 5, 6]]
	for i in 3:
		tap_pad(JOY_BUTTON_A)
		race.weekend = load("res://race/weekend.gd").new(path)
		meeting = race.weekend
		var order: Array = meeting.order_for_next()
		if i == 2:
			check(order == [1, 4, 0, 3, 2, 5, 6, 7] and meeting.points(4) == 3, "combined heat positions set final grid with qualifying tie-break")
		tap_pad(JOY_BUTTON_A)
		grid = race.sprint
		var correct := true
		for pos in 8:
			var entry = grid.standings[pos]
			correct = correct and entry.slot == order[pos] and entry.grid_index == pos and entry.station == road.size()-2-pos
		check(correct and not grid.qualifying and grid.laps == 3 and race.follow_camera.target == race.kart, "saved starting order, camera and grid positions for " + grid.session_name)
		grid.restart()
		grid.player.clock.completed = 3
		grid.player.finished = true
		grid.standings.clear()
		for id in results[i]:
			grid.standings.append(grid.field[id])
		grid.complete = true
		grid.classified.emit()
		check(meeting.orders.back() == results[i] and not meeting.save_failed, "classification saved after " + grid.session_name)
	restored = load("res://race/weekend.gd").new(path)
	check(not restored.owner.data.paid and restored.owner.data.cash == 1030 and restored.owner.data.rounds == 1 and restored.owner.data.tyres == 78, "one entry covers all sessions, then clean P3 final pays £100 family, £60 sponsor and £10 podium")
	tap_key(KEY_ENTER)
	check(menus.page == menus.Page.WEEKEND and meeting.order_for_next() == results[2] and meeting.orders.size() == 4, "the final alone determines weekend results")
	tap_key(KEY_ENTER)
	tap_key(KEY_ESCAPE)
	check(meeting.orders.size() == 4 and menus.page == menus.Page.WEEKEND, "backing out of a new weekend keeps the saved results")
	tap_key(KEY_ESCAPE)
	check(not race.in_weekend and race.sprint == null and race.timing.is_physics_processing() and not FileAccess.file_exists(prefix + "_pb.cfg"), "leaving the weekend restores solo modes without changing records")
	var bad := ConfigFile.new()
	bad.set_value("weekend", "version", 1)
	bad.set_value("weekend", "laps", 5)
	bad.set_value("weekend", "difficulty", 1)
	bad.set_value("weekend", "orders", [[0, 0, 2, 3, 4, 5, 6, 7]])
	bad.set_value("weekend", "times", [0, 0, 0, 0, 0, 0, 0, 0])
	bad.save(path)
	var broken = load("res://race/weekend.gd").new(path)
	check(broken.damaged and not broken.started, "corrupt weekend cannot stage duplicate karts")
	for file in [race.settings_path, path]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	paused = false
	race.queue_free()
	await process_frame

func test_sprint() -> void:
	var race = load("res://race/main.tscn").instantiate()
	race.settings_path = ""
	race.get_node("Overlay/HandlingPanel").profile_path = ""
	race.get_node("LapTiming").record_path = "user://sprint_%d_%d.cfg" % [OS.get_process_id(), Time.get_ticks_usec()]
	root.add_child(race)
	var menus = race.get_node("Overlay/Menus")
	race.trial.select(race, "larkhall_reverse", "honda_cadet")
	var saved_pose: Transform3D = race.track.spawn_pose
	var kart: PlayerKart = race.kart
	var saved_layer := kart.collision_layer
	var saved_speed := kart.setup.top_speed_mps
	var file: String = race.timing.record_path
	race.timing.best_ms = 87654
	var ghost: GhostLap = race.timing.best_ghost
	await process_frame
	tap_key(KEY_DOWN)
	tap_key(KEY_ENTER)
	tap_key(KEY_DOWN)
	tap_key(KEY_DOWN)
	tap_pad(JOY_BUTTON_A)
	check(menus.page == menus.Page.RACE_SETUP and menus.level == 1 and "5 laps" in menus.rows[1].text, "Single Race opens at five laps and Club difficulty")
	tap_pad(JOY_BUTTON_DPAD_DOWN)
	tap_pad(JOY_BUTTON_DPAD_RIGHT)
	check("8 laps" in menus.rows[1].text, "Xbox selects eight laps")
	tap_key(KEY_RIGHT)
	tap_key(KEY_DOWN)
	tap_key(KEY_LEFT)
	check("Rookie" in menus.rows[2].text, "keyboard selects Rookie")
	tap_pad(JOY_BUTTON_DPAD_LEFT)
	check("Expert" in menus.rows[2].text, "Xbox cycles to Expert")
	tap_key(KEY_LEFT)
	tap_key(KEY_UP)
	tap_key(KEY_UP)
	tap_key(KEY_ENTER)
	var grid = race.sprint
	check(grid != null and grid.laps == 3 and grid.difficulty == 1 and grid.field.size() == 8 and grid.standings[4] == grid.player, "three-lap Club grid starts the player in P5")
	if not grid:
		paused = false
		race.free()
		return
	var start := kart.position
	var numbers := {}
	for entry in grid.field:
		numbers[entry.number] = true
	check(numbers.size() == 8 and grid.player.number == race.driver.number and race.track.spawn_pose.basis.z.dot(saved_pose.basis.z) < -0.95, "eight distinct drivers on forward Track A")
	var a: PlayerKart = grid.field[0].body
	var b: PlayerKart = grid.field[1].body
	b.global_transform = a.global_transform
	b.position += a.basis.x * 1.1
	a.velocity = a.basis.x * 4
	grid.update_pack(STEP)
	check(grid.contacts == 1 and a.position.distance_to(b.position) >= 1.34 and b.velocity.length() > a.velocity.length(), "kart contact separates chassis and transfers closing speed")
	var one = grid.field[0]
	var two = grid.field[1]
	one.finished = true
	two.finished = true
	one.finish_time = 100
	two.finish_time = 101
	one.penalty = 2
	check(grid.ahead(two, one) and not grid.ahead(one, two), "two-second penalty reverses a one-second lead")
	grid.restart()
	Input.action_press("throttle")
	for tick in 150:
		await physics_frame
	check(kart.position == start and grid.countdown > 0 and grid.elapsed == 0 and a.velocity.is_zero_approx(), "red lights hold the field even at full throttle")
	tap_key(KEY_ESCAPE)
	var frozen: float = grid.countdown
	for tick in 8:
		await physics_frame
	check(paused and grid.countdown == frozen, "pause freezes the lights")
	tap_key(KEY_ESCAPE)
	for tick in 245:
		await physics_frame
	Input.action_release("throttle")
	check(grid.player.clock.state == LapTiming.State.RUNNING and kart.velocity.length() > 8 and grid.player.penalty == 0, "green releases the player's normal throttle and starts lap one")
	var gate: int = grid.player.clock.last_gate
	send_key(KEY_R, true)
	await physics_frame
	await physics_frame
	send_key(KEY_R, false)
	check(grid.player.penalty == 2 and grid.player.protection > 1 and grid.player.clock.last_gate == gate and kart.velocity.length() < 1, "R recovers at the last gate with temporary protection and a two-second penalty")
	kart.position += kart.basis.x*14
	await physics_frame
	await physics_frame
	check(grid.player.penalty == 4 and grid.player.clock.completed == 0 and race.track.is_on_road(kart.position), "leaving the checkpoint corridor triggers recovery without gaining a lap")
	one.pilot.stalled = 3
	one.pilot.furthest = (one.pilot.index+5)%race.track.line.size()
	await physics_frame
	await physics_frame
	check(one.penalty == 2 and one.protection > 1 and one.pilot.started, "blocked AI rejoins under the same recovery rules")
	tap_key(KEY_ESCAPE)
	tap_key(KEY_DOWN)
	tap_key(KEY_ENTER)
	check(not paused and grid.countdown > 3 and grid.player.penalty == 0 and grid.contacts == 0 and kart.position == start, "restart restages all drivers and clears penalties")
	# Drive the human entry through the same controller interface for a full race.
	var pilot = preload("res://kart/pack_driver.gd").new()
	pilot.slot = grid.player.slot
	pilot.prepare(kart)
	grid.player.pilot = pilot
	kart.controller = pilot.drive
	pilot.recovered.connect(grid.player.request_recovery)
	grid.restart()
	var passes := false
	var defended := false
	var changed := false
	for tick in 21000:
		await physics_frame
		if grid.complete:
			break
		if tick % 10 == 0:
			for entry in grid.field:
				passes = passes or entry.pilot.tactic == "Pass"
				defended = defended or entry.pilot.tactic == "Defend"
			changed = changed or grid.standings[4] != grid.player
	check(changed and passes and defended, "drivers attempt passes, defend corners and change position")
	check(grid.complete and paused and menus.page == menus.Page.RESULTS and grid.player.clock.completed == 3 and grid.player.finish_time > 0, "three real laps lead to the results screen")
	var ordered := true
	var clean := true
	for i in grid.standings.size():
		var entry = grid.standings[i]
		ordered = ordered and (i == 0 or grid.ahead(grid.standings[i-1], entry))
		clean = clean and entry.penalty == 0 and entry.clock.completed >= 2 and entry.clock.best_ms > 0 and entry.clock.record_path.is_empty()
	check(ordered and clean, "all eight karts complete multiple clean laps with sorted results and private clocks")
	print("Club race P", grid.standings.find(grid.player)+1, ", time ", grid.player.finish_time, ", contact steps ", grid.contacts)
	kart.controller = Callable()
	grid.player.pilot = null
	if grid.complete:
		tap_pad(JOY_BUTTON_A)
		check(not paused and kart.visible and not kart.controller.is_valid() and not grid.complete and grid.player.clock.completed == 0 and grid.countdown > 3, "Race again returns player control at the lights")
		tap_pad(JOY_BUTTON_START)
		tap_key(KEY_UP)
		tap_key(KEY_ENTER)
	else:
		menus.open_title()
	check(race.sprint == null and kart.collision_layer == saved_layer and not kart.held_on_grid and kart.setup.top_speed_mps == saved_speed and race.track.spawn_pose.is_equal_approx(saved_pose), "leaving the grid restores the previous Time Trial kart and direction")
	check(race.timing.record_path == file and race.timing.best_ms == 87654 and race.timing.best_ghost == ghost and not FileAccess.file_exists(file) and race.timing.is_physics_processing() and race.get_node("Ghost").is_physics_processing(), "racing leaves time-trial saves and ghost untouched")
	paused = false
	race.queue_free()
	await process_frame

func test_driver_rig(kart: PlayerKart) -> void:
	var arms := kart.model.find_children("Forearm*", "MeshInstance3D", true, false)
	var gloves := kart.model.find_children("Glove*", "MeshInstance3D", true, false)
	var wheel := kart.model.find_child("SteeringWheel", true, false) as Node3D
	var head := kart.model.find_child("Helmet",true,false) as Node3D
	var front := kart.model.find_child("FrontPivotL",true,false) as Node3D
	var aligned := arms.size() == 2 and gloves.size() == 2
	var gripping := wheel != null
	# Sample between the authored poses as well as on their keyframes.
	for i in 49:
		kart.model.set_steer(lerpf(-0.42, 0.42, i / 48.0))
		var grips := Vector2i.ZERO
		for glove: Node3D in gloves:
			var nearest := INF
			for arm: MeshInstance3D in arms:
				var wrist := arm.to_global(Vector3.UP * arm.get_aabb().end.y)
				nearest = minf(nearest, wrist.distance_to(glove.global_position))
			aligned = aligned and nearest < 0.01
			if wheel:
				var local := wheel.to_local(glove.global_position)
				if local.distance_to(Vector3.LEFT * 0.143) < 0.006:
					grips.x += 1
				if local.distance_to(Vector3.RIGHT * 0.143) < 0.006:
					grips.y += 1
		gripping = gripping and grips == Vector2i.ONE
	check(gripping, "one glove stays on each steering wheel grip throughout the turn")
	var head_angles: Array[float] = []
	for steer: float in [0.42,0.0,-0.42]:
		kart.model.set_steer(steer)
		aligned = aligned and is_equal_approx(front.rotation.y,steer)
		head_angles.append(head.rotation.y)
	check(aligned,"both gloves stay connected to the forearms and the front wheels reach both locks")
	check(head_angles[0] > 0.12 and absf(head_angles[1]) < 0.03 and head_angles[2] < -0.12,"driver looks into a turn and returns to centre")
	kart.model.set_steer(0.0)

func test_tuner(panel: PanelContainer, kart: PlayerKart, record_path: String) -> void:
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
	second_race.get_node("LapTiming").record_path = record_path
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
	legacy_race.get_node("LapTiming").record_path = record_path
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

func settled_yaw(kart: PlayerKart, speed: float, steer := 1.0) -> float:
	kart.place_at(Transform3D.IDENTITY)
	for i in 60:
		kart.velocity = -kart.basis.z * speed
		kart.drive_step(STEP, steer, 0.0, 0.0, false)
	return kart.yaw_rate

# Feed device events through Godot's InputMap before sampling the running kart.
func send_key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func send_axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 1
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func test_device_inputs(race) -> void:
	var kart: PlayerKart = race.kart
	race.restart()
	send_key(KEY_W, true)
	for i in 60:
		await physics_frame
	var speed := kart.velocity.length()
	send_key(KEY_D, true)
	for i in 4:
		await physics_frame
	check(speed > 4 and kart.steering > 0.2 and not race.hud.pad_active, "W and D move and steer the kart with keyboard hints")
	send_key(KEY_D, false)
	send_key(KEY_W, false)
	send_key(KEY_DOWN, true)
	for i in 12:
		await physics_frame
	check(kart.velocity.length() < speed-1.0, "Down-arrow braking slows the moving kart")
	send_key(KEY_DOWN, false)
	send_key(KEY_R, true)
	await physics_frame
	await physics_frame
	check(kart.position.distance_to(race.track.spawn_pose.origin) < 0.01, "R returns the kart to the grid")
	send_key(KEY_R, false)

	send_axis(JOY_AXIS_TRIGGER_RIGHT, 0.5)
	send_axis(JOY_AXIS_LEFT_X, -0.45)
	for i in 24:
		await physics_frame
	var half_throttle := Input.get_action_strength("throttle")
	check(half_throttle > 0.4 and half_throttle < 0.6 and kart.velocity.length() > 0.05 and kart.steering < -0.15 and kart.steering > -0.6 and race.hud.pad_active, "Xbox partial RT and left stick drive through controller slot 1")
	send_axis(JOY_AXIS_LEFT_X, 0.0)
	send_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	for i in 36:
		await physics_frame
	speed = kart.velocity.length()
	send_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	send_axis(JOY_AXIS_TRIGGER_LEFT, 0.5)
	for i in 8:
		await physics_frame
	var half_brake := Input.get_action_strength("brake")
	check(half_brake > 0.4 and half_brake < 0.6 and kart.velocity.length() < speed-0.5 and is_zero_approx(kart.steering), "Xbox half LT slows the kart with the stick centred")
	send_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	var button := InputEventJoypadButton.new()
	button.device = 1
	button.button_index = JOY_BUTTON_Y
	button.pressed = true
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	await physics_frame
	await physics_frame
	check(kart.position.distance_to(race.track.spawn_pose.origin) < 0.01, "Xbox Y resets from controller slot 1")
	button = button.duplicate()
	button.pressed = false
	Input.parse_input_event(button)
	Input.flush_buffered_events()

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
func drive_reference_lap(kart: PlayerKart, track: LarkhallTrack, laps := 3) -> void:
	var count := track.line.size()
	var progress := count - 4
	var finish := (laps+1) * count + 2 # First crossing starts the clock.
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
	check(progress >= finish, "%d Larkhall laps through normal driving input" % laps)
	check(all_on_road, "reference lap stays on tarmac through every hairpin")
