extends Node

# Session-only clocks and a separate rival. The time-trial clock stays bound
# to the chosen record, including a PB that has not yet reached disk.
var race: Node3D
var rival := PlayerKart.new()
var pilot := preload("res://kart/ai_driver.gd").new()
var player_clock := LapTiming.new()
var rival_clock := LapTiming.new()
var watching := false
var number := 7
var previous_layer: int
var previous_speed: float
var previous_drive: float

func begin(session: Node3D) -> void:
	race = session
	process_physics_priority = -1
	var player: PlayerKart = race.kart
	previous_layer = player.collision_layer
	previous_speed = player.setup.top_speed_mps
	previous_drive = player.setup.drive_mps2
	player.setup.top_speed_mps = race.trial.bambino_speed
	player.setup.drive_mps2 = race.trial.bambino_drive
	race.timing.set_physics_process(false)
	race.get_node("Ghost").set_physics_process(false)
	race.get_node("Ghost").hide()
	race.track.select_direction(false)
	rival.name = "PracticeBambino"
	rival.track = race.track
	rival.engine_volume = player.engine_volume
	# Practice stays non-contact. Single Race resolves pairs in race_grid.gd.
	player.collision_layer = 0
	rival.collision_layer = 0
	add_child(rival)
	var profile := DriverProfile.new()
	number = 17 if race.driver.number == 7 else 7
	profile.number = number
	profile.shell = "Lime"
	profile.stripe = "Navy"
	rival.model.apply_driver(profile)
	rival.model.paint_body(Color("159eff"))
	pilot.prepare(rival)
	rival.controller = pilot.drive
	add_child(player_clock)
	add_child(rival_clock)
	player_clock.bind(player, race.track, false)
	rival_clock.bind(rival, race.track, false)
	pilot.recovered.connect(rival_clock.reset_attempt)
	race.hud.practice = self

func restart() -> void:
	pilot.reset()
	player_clock.reset_attempt()
	rival_clock.reset_attempt()
	set_watch(false)

func _physics_process(_dt: float) -> void:
	if Input.is_action_just_pressed("toggle_ghost"):
		set_watch(not watching)
	if Input.get_action_strength("throttle") > 0.01 or watching:
		pilot.started = true

func park(_dt: float) -> Vector3:
	return Vector3(0, 0, 1)

func set_watch(enabled: bool) -> void:
	watching = enabled
	race.kart.controller = park if enabled else Callable()
	race.follow_camera.target = rival if enabled else race.kart
	race.follow_camera.snap()

func finish() -> void:
	set_watch(false)
	race.kart.collision_layer = previous_layer
	race.kart.setup.top_speed_mps = previous_speed
	race.kart.setup.drive_mps2 = previous_drive
	race.track.select_direction(race.trial.layout_id == "larkhall_reverse")
	race.timing.set_physics_process(true)
	race.get_node("Ghost").set_physics_process(true)
	race.hud.practice = null
	rival.controller = Callable()
