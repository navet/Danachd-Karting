class_name GhostKart
extends Node3D

var enabled := true
var timing: LapTiming
var model := preload("res://kart/kart_model.gd").new()
var previous_time := INF

func _ready() -> void:
	hide()
	process_physics_priority = 2
	add_child(model)
	model.set_process(false)
	var tint := StandardMaterial3D.new()
	tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	tint.albedo_color = Color(0.16, 0.84, 0.95, 0.38)
	tint.roughness = 0.8
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = tint
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _physics_process(_dt: float) -> void:
	if Input.is_action_just_pressed("toggle_ghost"):
		enabled = not enabled
	update_playback()

func update_playback() -> void:
	var was_visible := visible
	visible = enabled and timing != null and timing.state == LapTiming.State.RUNNING and timing.ghost_ms > 0 and timing.elapsed <= timing.best_ghost.duration()
	if not visible:
		return
	var replay := timing.best_ghost
	var time := timing.elapsed
	var a := replay.offset_at(time)
	var b := mini(a+GhostLap.STRIDE, replay.frames.size()-GhostLap.STRIDE)
	var mix := inverse_lerp(replay.frames[a], replay.frames[b], time) if a != b else 0.0
	global_transform = replay.pose_at(a).interpolate_with(replay.pose_at(b), mix)
	model.set_steer(lerpf(replay.frames[a+8], replay.frames[b+8], mix))
	if not was_visible or time < previous_time:
		reset_physics_interpolation()
	previous_time = time
