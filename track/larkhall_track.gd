class_name LarkhallTrack
extends Node3D

# Hand-plotted Track A centreline in the overhead reference's image coordinates.
# +X runs right and +Z down. The first point is on the start straight.
const PLAN := [
	Vector2(610, 567), Vector2(720, 595), Vector2(768, 607), Vector2(792, 604),
	Vector2(823, 589), Vector2(883, 554), Vector2(913, 531), Vector2(925, 502),
	Vector2(925, 481), Vector2(917, 452), Vector2(879, 374), Vector2(837, 296),
	Vector2(822, 262), Vector2(808, 246), Vector2(786, 235), Vector2(698, 204),
	Vector2(560, 145), Vector2(464, 103), Vector2(448, 98), Vector2(431, 100),
	Vector2(416, 113), Vector2(403, 151), Vector2(387, 179), Vector2(363, 191),
	Vector2(342, 188), Vector2(319, 176), Vector2(303, 155), Vector2(295, 131),
	Vector2(295, 107), Vector2(306, 84), Vector2(333, 57), Vector2(371, 35),
	Vector2(422, 18), Vector2(472, 13), Vector2(526, 18), Vector2(582, 31),
	Vector2(656, 61), Vector2(754, 125), Vector2(817, 175), Vector2(896, 266),
	Vector2(976, 382), Vector2(1023, 469), Vector2(1042, 524), Vector2(1048, 565),
	Vector2(1043, 601), Vector2(1033, 619), Vector2(1017, 630), Vector2(969, 642),
	Vector2(835, 662), Vector2(713, 682), Vector2(687, 683), Vector2(660, 676),
	Vector2(600, 649), Vector2(526, 614), Vector2(504, 606), Vector2(488, 607),
	Vector2(479, 617), Vector2(480, 637), Vector2(492, 653), Vector2(550, 703),
	Vector2(607, 752), Vector2(637, 773), Vector2(661, 780), Vector2(691, 779),
	Vector2(817, 754), Vector2(910, 738), Vector2(936, 739), Vector2(953, 750),
	Vector2(964, 773), Vector2(961, 794), Vector2(945, 809), Vector2(913, 826),
	Vector2(845, 850), Vector2(673, 885), Vector2(618, 891), Vector2(590, 884),
	Vector2(566, 866), Vector2(555, 844), Vector2(542, 786), Vector2(535, 762),
	Vector2(515, 736), Vector2(459, 687), Vector2(400, 637), Vector2(374, 610),
	Vector2(363, 587), Vector2(362, 565), Vector2(372, 545), Vector2(389, 532),
	Vector2(410, 526), Vector2(434, 530)
]
const LAYOUT_ID := "larkhall_track_a"
const LAP_METRES := 1140.0
const HALF_WIDTH := 4.0
const BRIDGE_PLAN := Vector2(652, 555)
var line := PackedVector2Array()
var lap_length := 0.0
var spawn_pose: Transform3D
var features := preload("res://track/larkhall_features.gd").new()

func _ready() -> void:
	var curve := Curve2D.new()
	curve.bake_interval = 2.0
	for i in PLAN.size() + 1:
		var at: Vector2 = PLAN[i % PLAN.size()]
		var prev: Vector2 = PLAN[posmod(i - 1, PLAN.size())]
		var after: Vector2 = PLAN[(i + 1) % PLAN.size()]
		var tangent := (after - prev).normalized()
		curve.add_point(at, -tangent * at.distance_to(prev) / 3.0, tangent * at.distance_to(after) / 3.0)
	var raw_length := curve.get_baked_length()
	var count := 570
	for i in count:
		line.append((curve.sample_baked(raw_length * i / count, true) - PLAN[0]) * (LAP_METRES / raw_length))
	for i in line.size():
		lap_length += line[i].distance_to(line[(i + 1) % line.size()])
	add_child(features)
	features.build(line, PLAN[0], LAP_METRES / raw_length, HALF_WIDTH)
	build_surface()
	build_start_line()
	build_markers()
	select_direction(false)

func select_direction(reverse: bool) -> void:
	# Leave the physical kerbs, tyre barriers and banking in their original
	# positions. Gate zero stays on the stripe in either direction.
	line = features.centre
	if reverse:
		line = PackedVector2Array([features.centre[0]])
		for i in range(features.centre.size()-1, 0, -1):
			line.append(features.centre[i])
	var start_index := line.size() - 4
	var start := world_point(line[start_index])
	spawn_pose = Transform3D(Basis.looking_at(world_point(line[start_index + 1]) - start, Vector3.UP), start)

static func world_point(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x, y, p.y)

func timing_half_width(index: int) -> float:
	# The transponder at kart centre can ride the raised kerb. The finish gate
	# covers only the chequered stripe, keeping the adjacent pit exit separate.
	return HALF_WIDTH if index == 0 else HALF_WIDTH + 0.95

func is_on_road(location: Vector3) -> bool:
	var position_2d := Vector2(location.x, location.z)
	var radius_sq := HALF_WIDTH * HALF_WIDTH
	for i in line.size():
		var start := line[i]
		# Bound the candidate set before projecting onto the two-metre segments.
		if absf(start.x - position_2d.x) > HALF_WIDTH + 3.0 or absf(start.y - position_2d.y) > HALF_WIDTH + 3.0:
			continue
		var near := Geometry2D.get_closest_point_to_segment(position_2d, start, line[(i + 1) % line.size()])
		if near.distance_squared_to(position_2d) <= radius_sq:
			return true
	return false

func build_surface() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(4000, 4000)
	var grass := ShaderMaterial.new()
	grass.shader = preload("res://track/grass.gdshader")
	plane.material = grass
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.mesh = plane
	ground.position.y = -0.035
	add_child(ground)
	var asphalt := ShaderMaterial.new()
	asphalt.shader = preload("res://track/asphalt.gdshader")
	add_ribbon(-HALF_WIDTH, HALF_WIDTH, 0.0, asphalt, true)
	add_ribbon(-HALF_WIDTH-2.9, -HALF_WIDTH, -0.012, grass, true, true)
	add_ribbon(-HALF_WIDTH-6.0, -HALF_WIDTH-2.9, -0.012, grass, true, true)
	var earth := ShaderMaterial.new()
	earth.shader = preload("res://track/verge.gdshader")
	for sign_side: float in [-1.0,1.0]:
		var edge := sign_side * HALF_WIDTH
		var shoulder := edge + sign_side * 0.55
		add_ribbon(minf(edge,shoulder),maxf(edge,shoulder),-0.005,earth,false,false,true)
	add_ribbon(-HALF_WIDTH + 0.08, -HALF_WIDTH + 0.20, 0.012, material(Color("#dddccb")))
	add_ribbon(HALF_WIDTH - 0.20, HALF_WIDTH - 0.08, 0.012, material(Color("#dddccb")))

func add_ribbon(inner: float, outer: float, y: float, finish: Material, contact := false, bank_only := false, shoulder := false) -> void:
	var left := PackedVector3Array()
	var right := PackedVector3Array()
	for i in line.size():
		left.append(features.road_vertex(i, inner, y))
		right.append(features.road_vertex(i, outer, y))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rubber := PackedVector2Array()
	for i in line.size():
		var approach := line[i] - line[posmod(i-5,line.size())]
		var departure := line[(i+5)%line.size()] - line[i]
		var turn := approach.angle_to(departure)
		rubber.append(Vector2(clampf(turn*2.3,-1.85,1.85), clampf(0.18+absf(turn)*1.65,0.18,1.0)))
	for i in line.size():
		var j := (i + 1) % line.size()
		if shoulder and features.paved_surface(features.edge(i,(outer+inner)*0.5)) != "GRASS":
			continue
		if bank_only and features.bank_weight[i] == 0 and features.bank_weight[j] == 0:
			continue
		if y > 0.0 and features.in_pit_lane(Vector2((left[i].x + left[j].x) * 0.5, (left[i].z + left[j].z) * 0.5)):
			continue
		for corner in [0, 1, 2, 2, 1, 3]:
			var index := i if corner % 2 == 0 else j
			var outside: bool = corner >= 2
			surface.set_uv(Vector2(outer if outside else inner, (i + corner % 2)*LAP_METRES/line.size()))
			surface.set_uv2(rubber[index])
			surface.add_vertex(right[index] if outside else left[index])
	var mesh_instance := MeshInstance3D.new()
	surface.generate_normals()
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh_instance.mesh = surface.commit()
	mesh_instance.material_override = finish
	add_child(mesh_instance)
	if contact:
		var body := StaticBody3D.new()
		body.collision_layer = 4
		body.collision_mask = 0
		var collider := CollisionShape3D.new()
		collider.shape = mesh_instance.mesh.create_trimesh_shape()
		body.add_child(collider)
		add_child(body)

func build_start_line() -> void:
	var tangent := (line[1] - line[0]).normalized()
	var normal := Vector2(-tangent.y, tangent.x)
	var light := material(Color("#f0efdb"))
	var dark := material(Color("#232b2e"))
	for row in 2:
		for col in 16:
			var tile := MeshInstance3D.new()
			var mesh_tile := BoxMesh.new()
			mesh_tile.size = Vector3(0.5, 0.022, 0.5)
			tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tile.mesh = mesh_tile
			tile.material_override = light if (row + col) % 2 == 0 else dark
			tile.position = world_point(line[0] + normal * (-3.75 + 0.5 * col) + tangent * (0.5 * row), 0.016)
			tile.rotation.y = atan2(-tangent.x, -tangent.y)
			add_child(tile)

static func material(colour: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = colour
	result.roughness = 1.0
	return result

# Staggered marks leading to the timing line.
func build_markers() -> void:
	var chalk := material(Color("#d8d1af"))
	for i in range(2, 10):
		var index := line.size() - i
		var p := line[index]
		var direction := (line[index + 1] - p).normalized()
		var normal := Vector2(-direction.y, direction.x)
		var offset := 1.5 if i % 2 == 0 else -1.5
		var front := MeshInstance3D.new()
		var stripe := BoxMesh.new()
		stripe.size = Vector3(1.70, 0.02, 0.12)
		front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		front.mesh = stripe
		front.material_override = chalk
		front.position = world_point(p + normal * offset + direction * 1.18, 0.018)
		front.rotation.y = atan2(-direction.x, -direction.y)
		add_child(front)
		for side in [-1, 1]:
			var edge := MeshInstance3D.new()
			var leg := BoxMesh.new()
			leg.size = Vector3(0.10, 0.02, 0.7)
			edge.mesh = leg
			edge.material_override = chalk
			edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			edge.position = Vector3(side * 0.8, 0, 0.4)
			front.add_child(edge)

