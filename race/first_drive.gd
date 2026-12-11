extends Node3D

@onready var track: LarkhallTrack = $Larkhall
@onready var kart: PlayerKart = $Kart
@onready var follow_camera = $Camera
@onready var hud = $Overlay/HUD

func _ready() -> void:
	kart.track = track
	follow_camera.target = kart
	hud.bind(kart, track)
	$Overlay/HandlingPanel.bind(kart.setup)
	restart()

func _physics_process(_dt: float) -> void:
	if Input.is_action_just_pressed("reset_kart"):
		restart()

func restart() -> void:
	kart.place_at(track.spawn_pose)
	follow_camera.snap()
