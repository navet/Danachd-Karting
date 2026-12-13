extends Node3D

@export var launch_menu := false
@export var settings_path := ""

@onready var track: LarkhallTrack = $Larkhall
@onready var kart: PlayerKart = $Kart
@onready var follow_camera = $Camera
@onready var timing: LapTiming = $LapTiming
@onready var hud = $Overlay/HUD

func _ready() -> void:
	kart.track = track
	follow_camera.target = kart
	timing.bind(kart, track)
	$Ghost.timing = timing
	hud.bind(kart, track, timing, $Ghost)
	$Overlay/HandlingPanel.bind(kart.setup)
	restart()
	$Overlay/Menus.bind(self, settings_path, launch_menu)

func _physics_process(_dt: float) -> void:
	if Input.is_action_just_pressed("reset_kart"):
		restart()

func restart() -> void:
	kart.place_at(track.spawn_pose)
	timing.reset_attempt()
	follow_camera.snap()
