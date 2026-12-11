class_name KartSetup
extends Resource

@export_group("Powertrain")
@export var top_speed_mps := 56.0 / 3.6
@export var drive_mps2 := 7.8
@export var brake_mps2 := 17.5
@export var lift_off_mps2 := 7.0
@export var rolling_drag_mps2 := 0.65
@export_group("Handling")
@export var steering_reference_mps := 27.5
@export var low_speed_angle_deg := 30.0
@export var high_speed_angle_deg := 9.0
@export var wheelbase_m := 1.08
@export var cornering_accel_mps2 := 25.0
@export var slip_recovery_per_sec := 16.0
@export var oversteer := 0.4
@export var steer_rate := 10.25
@export var grass_grip := 0.52
