extends Node3D

const BAMBINO := preload("res://art/models/kart/bambino_42.glb")
const TYRE_RADIUS := 0.192
const MAX_VISUAL_STEER := 0.42
var kingpins: Array[Node3D] = []
var wheels: Array[Node3D] = []
var player: AnimationPlayer
var steer_clip: Animation
var last_steer := INF
var spin := 0.0
@onready var kart := get_parent() as CharacterBody3D

func _ready() -> void:
	var assembly := BAMBINO.instantiate()
	add_child(assembly)
	for side in ["L","R"]:
		kingpins.append(assembly.find_child("FrontPivot"+side,true,false))
		for axle in ["Front","Rear"]:
			wheels.append(assembly.find_child(axle+"Wheel"+side,true,false))
	player = assembly.find_child("AnimationPlayer",true,false)
	steer_clip = player.get_animation("DriverSteer")
	player.play("DriverSteer")
	player.pause()
	set_steer(0.0)

func set_steer(angle: float) -> void:
	if is_equal_approx(last_steer,angle) and is_finite(last_steer):
		return
	last_steer = angle
	for pivot in kingpins:
		pivot.rotation.y = angle
	# Blender authored left, centre and right poses over one second.
	var fraction := clampf(0.5 - angle/(2.0*MAX_VISUAL_STEER),0.0,1.0)
	player.seek(steer_clip.length*fraction,true)

func _process(dt: float) -> void:
	var signed_speed := kart.velocity.dot(-kart.global_basis.z)
	spin = fmod(spin - signed_speed*dt/TYRE_RADIUS, TAU)
	for wheel in wheels:
		wheel.rotation.x = spin
