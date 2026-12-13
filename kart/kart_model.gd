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
var nose_number := TextMesh.new()
var rear_number := TextMesh.new()
var helmet_paints := {}
@onready var kart := get_parent() as CharacterBody3D

func _ready() -> void:
	var assembly := BAMBINO.instantiate()
	add_child(assembly)
	var helmet := assembly.find_child("Helmet", true, false) as MeshInstance3D
	for i in helmet.mesh.get_surface_count():
		var source := helmet.mesh.surface_get_material(i)
		if source.resource_name in ["Pearl helmet", "Helmet lacquer"]:
			var paint := source.duplicate() as StandardMaterial3D
			helmet.set_surface_override_material(i, paint)
			helmet_paints[source.resource_name] = paint
	# Align the lettering with the sloping shield and the animated helmet shell.
	mount_number(assembly, nose_number, Vector3(0, 0.487, -0.555), Vector3(0, 2, -1).normalized(), 0.110)
	mount_number(helmet, rear_number, Vector3(0, -0.012, 0.206), Vector3(0, -0.12, 1).normalized(), 0.038)
	apply_driver(DriverProfile.new())
	for side in ["L","R"]:
		kingpins.append(assembly.find_child("FrontPivot"+side,true,false))
		for axle in ["Front","Rear"]:
			wheels.append(assembly.find_child(axle+"Wheel"+side,true,false))
	player = assembly.find_child("AnimationPlayer",true,false)
	steer_clip = player.get_animation("DriverSteer")
	player.play("DriverSteer")
	player.pause()
	set_steer(0.0)

func mount_number(parent: Node3D, digits: TextMesh, center: Vector3, normal: Vector3, height: float) -> void:
	var font := SystemFont.new()
	font.font_names = ["Arial Black", "Arial", "DejaVu Sans"]
	font.font_weight = 900
	digits.font = font if not font.get_rids().is_empty() else ThemeDB.fallback_font
	digits.font_size = 96
	digits.depth = 0.0
	digits.text = "42"
	digits.material = StandardMaterial3D.new()
	var plate := MeshInstance3D.new()
	plate.mesh = digits
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(plate)
	plate.transform = Transform3D(Basis.looking_at(-normal), center)
	plate.scale *= height / digits.get_aabb().size.y

func apply_driver(driver: DriverProfile) -> void:
	nose_number.text = str(driver.number)
	rear_number.text = nose_number.text
	nose_number.material.albedo_color = Color("203e42")
	var base: Color = DriverProfile.PALETTE[driver.shell]
	rear_number.material.albedo_color = Color("0b2945") if base.get_luminance() > 0.5 else Color("fff6e4")
	helmet_paints["Pearl helmet"].albedo_color = base
	helmet_paints["Helmet lacquer"].albedo_color = DriverProfile.PALETTE[driver.stripe]

func paint_body(colour: Color) -> void:
	var chassis := find_child("Chassis", true, false) as MeshInstance3D
	for i in chassis.mesh.get_surface_count():
		var source := chassis.mesh.surface_get_material(i)
		if source.resource_name == "Tangerine enamel":
			var enamel := source.duplicate() as StandardMaterial3D
			enamel.albedo_color = colour
			chassis.set_surface_override_material(i, enamel)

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
