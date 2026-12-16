class_name PlayerKart
extends CharacterBody3D

const MODEL = preload("res://kart/kart_model.gd")

@export var setup: KartSetup = preload("res://kart/club_setup.tres")
var track: LarkhallTrack
var steering := 0.0
var stick_sensitivity := 1.0
# Optional fixed-step input source. X is signed steering, Y throttle, Z brake.
var controller: Callable
var held_on_grid := false
var power_factor := 1.0
var corner_factor := 1.0
var response_factor := 1.0
var extra_drag := 0.0
var wall_impact := 0.0
var engine_voice := preload("res://audio/engine_voice.gd").new()
var engine_volume := 0.7
var engine_throttle := 0.0
var engine_brake := 0.0
var yaw_rate := 0.0
var on_grass := false
var model: Node3D
var surface_name := "TARMAC"
var kerb_contact := 0.0
var contact_roll := 0.0
var contact_pitch := 0.0
var bank_accel := 0.0
var probe := PhysicsRayQueryParameters3D.new()
const WHEEL_POSITIONS := [Vector3(-0.56,0,-0.61),Vector3(0.56,0,-0.61),Vector3(-0.56,0,0.63),Vector3(0.56,0,0.63)]

func _ready() -> void:
	setup = setup.duplicate() as KartSetup
	probe.collision_mask = 2 | 4
	collision_mask = 1
	motion_mode = MOTION_MODE_FLOATING
	var collider := CollisionShape3D.new()
	var hull := BoxShape3D.new()
	hull.size = Vector3(1.34, 0.60, 1.96)
	collider.shape = hull
	collider.position.y = 0.36
	add_child(collider)
	model = MODEL.new()
	add_child(model)
	add_child(engine_voice)

func steering_input() -> float:
	var command := Input.get_axis("steer_left", "steer_right")
	# Curve only the intermediate input. Digital and full-stick lock stay at 1.
	return signf(command) * pow(absf(command), 1.0 / stick_sensitivity)

func _physics_process(dt: float) -> void:
	wall_impact = 0.0
	if held_on_grid:
		engine_throttle = 0.0 if controller.is_valid() else Input.get_action_strength("throttle") * 0.58
		engine_brake = 0.0
		return
	var input: Vector3
	if controller.is_valid():
		input = controller.call(dt)
	else:
		input = Vector3(steering_input(), Input.get_action_strength("throttle"), Input.get_action_strength("brake"))
	var command := input.x
	var gas := input.y
	var brake := input.z
	engine_throttle = gas
	engine_brake = brake
	read_surface()
	on_grass = surface_name == "GRASS"
	drive_step(dt, command, gas, brake, on_grass)
	var incoming := velocity
	if move_and_slide():
		for index in get_slide_collision_count():
			var normal := get_slide_collision(index).get_normal()
			var impact := -incoming.dot(normal)
			wall_impact = maxf(wall_impact, impact)
			if impact > 0.0:
				velocity = velocity.slide(normal) * (1.0 - clampf(impact * 0.025, 0.0, 0.35))
		# The front wheels can scrub the nose away from a wall under power.
		if gas > 0.0 and velocity.length() < 1.0:
			rotate_y(-command * gas * 1.8 * dt)
	var lean_weight := 1.0 - exp(-28.0 * dt)
	model.rotation.x = lerpf(model.rotation.x, contact_pitch, lean_weight)
	model.rotation.z = lerpf(model.rotation.z, contact_roll, lean_weight)
	model.set_steer(-steering * 0.42)

func read_surface() -> void:
	kerb_contact = 0.0
	contact_pitch = 0.0
	contact_roll = 0.0
	bank_accel = 0.0
	surface_name = "TARMAC"
	if track == null:
		return
	if not track.is_on_road(global_position):
		surface_name = track.features.paved_surface(Vector2(position.x,position.z))
	var space := get_world_3d().direct_space_state
	var total_height := 0.0
	var across := 0.0
	var fore_aft := 0.0
	for wheel: Vector3 in WHEEL_POSITIONS:
		var point := to_global(wheel)
		probe.from = point + Vector3.UP
		probe.to = point - Vector3.UP
		var hit := space.intersect_ray(probe)
		if hit.is_empty():
			continue
		if hit.collider.collision_layer & 2:
			kerb_contact += 0.25
		var height: float = hit.position.y
		total_height += height
		across += signf(wheel.x) * height
		fore_aft -= signf(wheel.z) * height
	global_position.y = total_height * 0.25
	contact_roll = atan(across / (2.0 * 1.12))
	contact_pitch = atan(fore_aft / (2.0 * 1.24))
	if kerb_contact == 0.0:
		bank_accel = -9.81 * sin(contact_roll)
	if kerb_contact > 0:
		surface_name = "KERB"

# Input is normalized. Heading -Z is forward, positive input turns right.
func drive_step(dt: float, command: float, gas: float, brake: float, grass: bool) -> void:
	steering = move_toward(steering, command, setup.steer_rate * dt)
	var forward := -transform.basis.z
	var right := transform.basis.x
	var speed := maxf(0.0, velocity.dot(forward))
	var fraction := clampf(speed / setup.top_speed_mps, 0.0, 1.0)
	var grip := setup.grass_grip if grass else 1.0 - 0.22 * kerb_contact
	var drag := setup.rolling_drag_mps2 + extra_drag + 1.4 * kerb_contact + (speed * 0.30 if grass else 0.0)
	var thrust := gas * (1.0 - brake) * setup.drive_mps2 * power_factor * (1.0 - 0.75 * fraction * fraction) * grip
	# Blend from natural lift-off to full pedal braking across the trigger's travel.
	var lift := 1.0 - gas
	var retardation := lerpf(setup.lift_off_mps2 * lift * lift, setup.brake_mps2, brake)
	speed = clampf(speed + (thrust - retardation * grip - drag) * dt, 0.0, setup.top_speed_mps)
	var side_speed := velocity.dot(right) * exp(-setup.slip_recovery_per_sec * grip * dt)
	side_speed += bank_accel * dt * minf(speed, 1.0)
	velocity = (forward * speed + right * side_speed).limit_length(setup.top_speed_mps)

	var steering_fraction := clampf(speed / setup.steering_reference_mps, 0.0, 1.0)
	var angle := deg_to_rad(lerpf(setup.low_speed_angle_deg, setup.high_speed_angle_deg, steering_fraction))
	var desired_yaw := speed * tan(angle * steering) * response_factor / setup.wheelbase_m
	var grip_limit := setup.cornering_accel_mps2 * grip * corner_factor / maxf(speed, 1.0)
	var excess := absf(desired_yaw) - grip_limit
	if excess > 0.0:
		# Turning harder than the rear tyres can hold: the tail steps out and the
		# kart over-rotates. Oversteer scales how far past grip it is allowed to go.
		desired_yaw = signf(desired_yaw) * (grip_limit + excess * setup.oversteer)
	yaw_rate = lerpf(yaw_rate, desired_yaw, 1.0 - exp(-3.0 * setup.steer_rate * dt))
	rotate_y(-yaw_rate * dt)

func place_at(pose: Transform3D) -> void:
	engine_voice.reset()
	engine_throttle = 0
	engine_brake = 0
	global_transform = pose
	velocity = Vector3.ZERO
	steering = 0.0
	yaw_rate = 0.0
	on_grass = false
	kerb_contact = 0.0
	surface_name = "TARMAC"
	contact_pitch = 0
	contact_roll = 0
	bank_accel = 0
	model.rotation.x = 0
	model.rotation.z = 0
	reset_physics_interpolation()
