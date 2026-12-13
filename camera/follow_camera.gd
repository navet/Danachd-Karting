extends Camera3D

var target: PlayerKart
var focus := Vector3.ZERO
const OFFSET := Vector3(0, 33, 22)

func _ready() -> void:
	projection = PROJECTION_ORTHOGONAL
	set_zoom_percent(100)
	current = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func set_zoom_percent(percent: int) -> void:
	size = 31.0 * 100.0 / clampi(percent, 75, 150)

func snap() -> void:
	focus = target.global_position
	update_view()

func _process(dt: float) -> void:
	if target == null:
		return
	var position_now := target.get_global_transform_interpolated().origin
	var ahead := target.velocity.limit_length(24.0) * 0.29
	focus = focus.lerp(position_now + ahead, 1.0 - exp(-10.0 * dt))
	update_view()

func update_view() -> void:
	global_position = focus + OFFSET
	look_at(focus, Vector3.UP)
