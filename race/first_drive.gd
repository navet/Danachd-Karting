extends Node3D

@export var launch_menu := false
@export var settings_path := ""
var driver: DriverProfile
var trial := preload("res://race/trial_selection.gd").new()
var practice: Node
var sprint: Node
var weekend: RefCounted
var in_weekend := false
var in_career := false

@onready var track: LarkhallTrack = $Larkhall
@onready var kart: PlayerKart = $Kart
@onready var follow_camera = $Camera
@onready var timing: LapTiming = $LapTiming
@onready var hud = $Overlay/HUD

func _ready() -> void:
	weekend = preload("res://race/weekend.gd").new(settings_path.get_basename() + "_weekend.cfg" if not settings_path.is_empty() else "")
	driver = DriverProfile.new(settings_path.get_basename() + "_driver.cfg" if not settings_path.is_empty() else "")
	apply_driver(driver)
	kart.track = track
	follow_camera.target = kart
	timing.bind(kart, track)
	trial.bind(self)
	hud.trial = trial
	$Ghost.timing = timing
	hud.bind(kart, track, timing, $Ghost)
	$Overlay/HandlingPanel.bind(kart.setup)
	restart()
	$Overlay/Menus.bind(self, settings_path, launch_menu)

func apply_driver(profile: DriverProfile) -> void:
	driver = profile
	kart.model.apply_driver(driver)
	$Ghost.model.apply_driver(driver)
	hud.driver = driver

func _physics_process(_dt: float) -> void:
	if Input.is_action_just_pressed("reset_kart"):
		if sprint:
			sprint.recover(sprint.player, "Reset")
		else:
			restart()

func begin_sprint(laps: int, difficulty: int) -> void:
	sprint = preload("res://race/sprint.gd").new()
	add_child(sprint)
	if in_career:
		weekend.career.configure(sprint)
		laps = 2 if sprint.qualifying else weekend.career.laps
		difficulty = weekend.career.level
	elif in_weekend:
		weekend.configure(sprint)
		laps = 2 if sprint.qualifying else weekend.laps
		difficulty = weekend.level
	sprint.begin(self, laps, difficulty)
	sprint.classified.connect($Overlay/Menus.show_results)

func end_sprint() -> void:
	if sprint:
		sprint.finish()
		remove_child(sprint)
		sprint.queue_free()
		sprint = null

func begin_practice(mode: int) -> void:
	practice = preload("res://race/ai_practice.gd").new()
	add_child(practice)
	practice.begin(self, mode)

func end_practice() -> void:
	if practice:
		practice.finish()
		remove_child(practice)
		practice.queue_free()
		practice = null

func restart() -> void:
	weekend.owner.apply_to(kart, sprint != null or practice != null or trial.class_id == "bambino")
	if sprint:
		sprint.restart()
		return
	kart.place_at(track.spawn_pose)
	if practice:
		practice.restart()
	else:
		timing.reset_attempt()
	follow_camera.snap()
