extends Node3D

# Coordinates are hand-plotted in the same overhead reference frame as the circuit.
const KERBS := [
	[Vector2(800,602), Vector2(899,543), -1, false],
	[Vector2(925,481), Vector2(848,315), 1, true],
	[Vector2(824,267), Vector2(787,235), -1, false],
	[Vector2(426,105), Vector2(388,178), 1, true],
	[Vector2(377,184), Vector2(319,176), 1, false],
	[Vector2(1017,630), Vector2(836,662), -1, true],
	[Vector2(502,606), Vector2(481,636), -1, false],
	[Vector2(492,653), Vector2(554,707), 1, false],
	[Vector2(945,743), Vector2(947,807), -1, true],
	[Vector2(915,826), Vector2(797,860), -1, false],
	[Vector2(611,890), Vector2(565,865), 1, false],
	[Vector2(375,610), Vector2(385,535), 1, false]
]
const WALLS := [
	[Vector2(279,513),Vector2(353,461),Vector2(374,462),Vector2(558,506)],
	[Vector2(352,525),Vector2(377,511),Vector2(390,508),Vector2(400,506)],
	[Vector2(607,522),Vector2(625,543),Vector2(651,555),Vector2(752,579),Vector2(776,581),Vector2(867,528),Vector2(876,514),Vector2(878,479),Vector2(775,261),Vector2(758,253),Vector2(462,130),Vector2(438,137)],
	[Vector2(427,151),Vector2(411,183),Vector2(394,202),Vector2(375,214),Vector2(350,220),Vector2(324,216),Vector2(303,207)],
	[Vector2(266,120),Vector2(271,85),Vector2(301,54),Vector2(351,19),Vector2(408,-6),Vector2(491,-16),Vector2(592,4),Vector2(663,32),Vector2(769,101),Vector2(830,149),Vector2(904,233),Vector2(988,354),Vector2(1047,453),Vector2(1076,534)],
	[Vector2(1126,565),Vector2(1070,642),Vector2(1040,661),Vector2(1013,670),Vector2(970,677)],
	[Vector2(1019,744),Vector2(1008,716),Vector2(990,701),Vector2(967,695),Vector2(920,692),Vector2(744,717),Vector2(732,725),Vector2(689,722)],
	[Vector2(1010,793),Vector2(978,830),Vector2(949,843),Vector2(863,877),Vector2(683,912),Vector2(629,918),Vector2(602,915),Vector2(576,904),Vector2(548,883),Vector2(530,858),Vector2(514,797),Vector2(506,773),Vector2(484,747),Vector2(377,655),Vector2(346,624)],
	[Vector2(411,607),Vector2(425,564),Vector2(463,564),Vector2(524,574),Vector2(582,600),Vector2(598,612),Vector2(620,613),Vector2(715,643),Vector2(749,644),Vector2(788,638),Vector2(914,594)],
	[Vector2(433,634),Vector2(490,681),Vector2(532,719),Vector2(563,753),Vector2(589,794),Vector2(612,822),Vector2(661,837),Vector2(704,835),Vector2(789,818),Vector2(837,799)],
	[Vector2(866,293),Vector2(902,349),Vector2(946,422),Vector2(975,489),Vector2(992,520)]
]
const PIT := [Vector2(362,575),Vector2(348,554),Vector2(327,536),Vector2(328,526),Vector2(355,501),Vector2(379,491),Vector2(392,491),Vector2(548,527),Vector2(577,535),Vector2(606,552),Vector2(637,574),Vector2(674,584)]
const PADDOCK := [Vector2(280,517),Vector2(244,483),Vector2(219,352),Vector2(99,350),Vector2(117,255),Vector2(151,214),Vector2(220,204),Vector2(284,224),Vector2(341,224),Vector2(381,216),Vector2(402,202),Vector2(429,158),Vector2(444,141),Vector2(461,136),Vector2(752,257),Vector2(771,267),Vector2(874,479),Vector2(871,512),Vector2(860,526),Vector2(772,577),Vector2(754,579),Vector2(649,555),Vector2(625,546),Vector2(598,532),Vector2(388,485),Vector2(369,486),Vector2(325,519),Vector2(309,532)]
const ACCESS_LINKS := [
	[Vector2(577,535),Vector2(579,515),Vector2(575,491)],
	[Vector2(529,23),Vector2(529,48),Vector2(515,81),Vector2(505,121)],
	[Vector2(706,682),Vector2(677,690),Vector2(661,704),Vector2(654,725),Vector2(657,747),Vector2(668,764),Vector2(690,778)]
]
const PIT_HALF_WIDTH := 2.25
var pit_line := PackedVector2Array()
var access_roads: Array[PackedVector2Array] = []
var apron := PackedVector2Array()
var runoffs: Array[PackedVector2Array] = []
var centre := PackedVector2Array()
var reference_origin: Vector2
var metres_per_pixel: float
var road_half: float
var bank_weight := PackedFloat32Array()
const BANK_ANGLE := 3.0
var paint := SurfaceTool.new()
var kerbs := SurfaceTool.new()
var wall := StaticBody3D.new()

func build(line: PackedVector2Array, origin: Vector2, scale_factor: float, width: float) -> void:
	centre = line
	reference_origin = origin
	metres_per_pixel = scale_factor
	road_half = width
	# The lower-right return hairpin is a right-hander. Raise its outside (left) edge.
	var entry := nearest_sample(Vector2(849,748))
	var apex_in := nearest_sample(Vector2(933,739))
	var apex_out := nearest_sample(Vector2(954,802))
	var exit_index := nearest_sample(Vector2(857,846))
	bank_weight.resize(centre.size())
	for i in range(entry, exit_index + 1):
		bank_weight[i] = smoothstep(entry,apex_in,i) * (1.0-smoothstep(apex_out,exit_index,i))
	paint.begin(Mesh.PRIMITIVE_TRIANGLES)
	kerbs.begin(Mesh.PRIMITIVE_TRIANGLES)
	wall.name = "TyreWalls"
	add_child(wall)
	for section in KERBS:
		build_kerb(section)
	build_pits()
	build_walls()
	var scenery := preload("res://track/circuit_scenery.gd").new()
	add_child(scenery)
	scenery.populate(self)
	add_surface(paint, "PitAndRunoff")
	var kerb_mesh := add_surface(kerbs, "Kerbs")
	var kerb_body := StaticBody3D.new()
	kerb_body.name = "KerbContact"
	kerb_body.collision_layer = 2
	kerb_body.collision_mask = 0
	var contact := CollisionShape3D.new()
	contact.shape = kerb_mesh.create_trimesh_shape()
	kerb_body.add_child(contact)
	add_child(kerb_body)

func from_plan(point: Vector2) -> Vector2:
	return (point - reference_origin) * metres_per_pixel

func nearest_sample(pixel: Vector2) -> int:
	var p := from_plan(pixel)
	var best := 0
	for i in centre.size():
		if centre[i].distance_squared_to(p) < centre[best].distance_squared_to(p):
			best = i
	return best

func edge(i: int, offset: float) -> Vector2:
	var n := centre.size()
	var direction := (centre[(i+1)%n] - centre[posmod(i-1,n)]).normalized()
	return centre[i] + Vector2(-direction.y, direction.x) * offset

func road_vertex(i: int, offset: float, lift := 0.0) -> Vector3:
	var rise := maxf(road_half-offset,0.0) * tan(deg_to_rad(BANK_ANGLE))
	# Carry the crossfall through the blue runoff, then return to level grass.
	if offset < -road_half-2.9:
		rise = (2.0*road_half+2.9) * tan(deg_to_rad(BANK_ANGLE)) * clampf((offset+road_half+6.0)/3.1,0.0,1.0)
	return xyz(edge(i,offset), lift + rise * bank_weight[i])

func build_kerb(section: Array) -> void:
	var i := nearest_sample(section[0])
	var end := nearest_sample(section[1])
	var side: float = section[2]
	var strip := 0
	while i != end:
		var j := (i + 1) % centre.size()
		var inside := side * (road_half - 0.22)
		var ridge := side * (road_half + 0.58)
		var outside := side * (road_half + 0.95)
		var color := Color("#bd413e") if strip % 2 == 0 else Color("#ede7ce")
		var height := 0.115 if strip % 2 == 0 else 0.09
		quad(kerbs, road_vertex(i,inside,0.025), road_vertex(j,inside,0.025), road_vertex(j,ridge,height), road_vertex(i,ridge,height), color)
		quad(kerbs, road_vertex(i,ridge,height), road_vertex(j,ridge,height), road_vertex(j,outside,0.018), road_vertex(i,outside,0.018), color)
		if section[3]:
			var far_edge := side * (road_half + 2.9)
			var zone := PackedVector2Array([edge(i,outside), edge(j,outside), edge(j,far_edge), edge(i,far_edge)])
			runoffs.append(zone)
			quad(paint,road_vertex(i,outside,0.003),road_vertex(j,outside,0.003),road_vertex(j,far_edge,0.003),road_vertex(i,far_edge,0.003),Color("#5583ad"))
		i = j
		strip += 1

func in_pit_lane(point: Vector2) -> bool:
	for i in range(1, pit_line.size()):
		var nearest := Geometry2D.get_closest_point_to_segment(point, pit_line[i-1], pit_line[i])
		if point.distance_squared_to(nearest) <= PIT_HALF_WIDTH * PIT_HALF_WIDTH:
			return true
	return false

func paved_surface(point: Vector2) -> String:
	if in_pit_lane(point):
		return "PIT LANE"
	for road in access_roads:
		if Geometry2D.is_point_in_polygon(point, road):
			return "ACCESS"
	if Geometry2D.is_point_in_polygon(point, apron):
		return "PADDOCK"
	for zone in runoffs:
		if Geometry2D.is_point_in_polygon(point, zone):
			return "RUNOFF"
	return "GRASS"

func build_pits() -> void:
	for p: Vector2 in PADDOCK:
		apron.append(from_plan(p))
	var triangles := Geometry2D.triangulate_polygon(apron)
	for i in range(0, triangles.size(), 3):
		triangle(paint,xyz(apron[triangles[i]],-0.021),xyz(apron[triangles[i+1]],-0.021),xyz(apron[triangles[i+2]],-0.021),Color("#606466"))
	var curve := Curve2D.new()
	curve.bake_interval = 0.7
	for i in PIT.size():
		var p := from_plan(PIT[i])
		var a := from_plan(PIT[maxi(0,i-1)])
		var b := from_plan(PIT[mini(PIT.size()-1,i+1)])
		var tangent := (b-a).normalized()
		curve.add_point(p,-tangent*p.distance_to(a)/3.0,tangent*p.distance_to(b)/3.0)
	pit_line = curve.get_baked_points()
	for i in range(1, pit_line.size()):
		var a := pit_line[i-1]
		var b := pit_line[i]
		var prev := pit_line[maxi(0,i-2)]
		var next := pit_line[mini(i+1,pit_line.size()-1)]
		var na := (b-prev).normalized().orthogonal() * PIT_HALF_WIDTH
		var nb := (next-a).normalized().orthogonal() * PIT_HALF_WIDTH
		quad(paint,xyz(a-na,-0.01),xyz(a+na,-0.01),xyz(b+nb,-0.01),xyz(b-nb,-0.01),Color("#4c5357"))
		quad(paint,xyz(a+na,0.012),xyz(a+na*0.94,0.012),xyz(b+nb*0.94,0.012),xyz(b+nb,0.012),Color("#e4c270"))
	for path in ACCESS_LINKS:
		for i in range(1,path.size()):
			var a := from_plan(path[i-1])
			var b := from_plan(path[i])
			var prev := from_plan(path[maxi(0,i-2)])
			var next := from_plan(path[mini(i+1,path.size()-1)])
			var na := (b-prev).normalized().orthogonal() * 2.2
			var nb := (next-a).normalized().orthogonal() * 2.2
			var zone := PackedVector2Array([a-na,a+na,b+nb,b-nb])
			access_roads.append(zone)
			quad(paint,xyz(zone[0],-0.018),xyz(zone[1],-0.018),xyz(zone[2],-0.018),xyz(zone[3],-0.018),Color("#596165"))
	# Pit boxes face the pit wall along the assembly lane.
	var lane_direction := Vector2(156,36).normalized()
	for i in 7:
		var box_start := from_plan(Vector2(398,493)) + lane_direction * (i * 4.4)
		var across := lane_direction.orthogonal()
		var left := box_start + across * 1.65
		stripe(left, left+lane_direction*2.8, 0.09, 0.023)
		stripe(left, left-across, 0.09, 0.023)
	paint_word("PIT IN", Vector2(340,515), Vector2(27,-25))
	paint_word("OUT", Vector2(590,543), Vector2(29,17))
	for row in 2:
		var first := from_plan(Vector2(340 - 16*row,278 + 72*row))
		var bay_direction := Vector2(1,0.32).normalized()
		var depth := -bay_direction.orthogonal() * 5.2
		for i in 16:
			var p := first + bay_direction*(2.65*i)
			stripe(p, p + depth, 0.075, -0.012)
		stripe(first+depth, first+depth+bay_direction*39.75, 0.10, -0.012)
	building(Vector2(685,528), Vector3(19,2.1,5), 0.24, preload("res://art/models/track/race_control.glb"))
	building(Vector2(182,258), Vector3(13,2.2,9), 0.04, preload("res://art/models/track/clubhouse.glb"))
	building(Vector2(349,407), Vector3(13,1.7,6), 0.20, preload("res://art/models/track/workshop.glb"))

func stripe(a: Vector2,b: Vector2,width: float,height: float) -> void:
	var side := (b-a).normalized().orthogonal() * width * 0.5
	quad(paint,xyz(a-side,height),xyz(a+side,height),xyz(b+side,height),xyz(b-side,height),Color("#e8dfc4"))

func paint_word(word: String, pixel: Vector2, direction: Vector2) -> void:
	var marking := Label3D.new()
	marking.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marking.text = word
	marking.font_size = 64
	marking.pixel_size = 0.018
	marking.outline_size = 0
	marking.modulate = Color("#f2dc9d")
	marking.position = xyz(from_plan(pixel),0.04)
	marking.rotation = Vector3(-PI/2,atan2(-direction.x,-direction.y),0)
	add_child(marking)

func building(pixel: Vector2, size: Vector3, angle: float, art: PackedScene) -> void:
	var body := StaticBody3D.new()
	body.position = xyz(from_plan(pixel),size.y/2.0)
	body.rotation.y = -angle
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	var pavilion := art.instantiate() as Node3D
	pavilion.position.y = -size.y/2.0
	body.add_child(pavilion)
	add_child(body)

func build_walls() -> void:
	var stacks: Array[Transform3D] = []
	for path in WALLS:
		for i in range(1,path.size()):
			var a := from_plan(path[i-1])
			var b := from_plan(path[i])
			var length := a.distance_to(b)
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.72,0.68,length+0.12)
			var col := CollisionShape3D.new()
			col.shape = shape
			col.position = xyz((a+b)*0.5,0.34)
			col.rotation.y = atan2(b.x-a.x,b.y-a.y)
			wall.add_child(col)
			var count := maxi(1,ceili(length/0.72))
			for k in count:
				var point := a.lerp(b,(k+0.5)/count)
				for layer in 3:
					stacks.append(Transform3D(Basis().scaled(Vector3(1,0.8,1)),xyz(point,0.10+layer*0.19)))
	var tyre := wall_tyre()
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.use_colors = true
	multi.mesh = tyre
	multi.instance_count = stacks.size()
	for i in stacks.size():
		multi.set_instance_transform(i,stacks[i])
		var group := floori(i/21.0) % 15
		var tint := Color("#393e3c")
		if group in [3,4]:
			tint = Color("#b2afa2")
		elif group in [5,6]:
			tint = Color("#a54939")
		multi.set_instance_color(i,tint.srgb_to_linear())
	var tyres := MultiMeshInstance3D.new()
	tyres.multimesh = multi
	wall.add_child(tyres)

# The tyre profile includes the dark inner well, rounded shoulder and tread seam.
func wall_tyre() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var profile := [Vector2(0.17,-0.10), Vector2(0.29,-0.13), Vector2(0.38,-0.10),
		Vector2(0.40,-0.064),Vector2(0.40,-0.01),Vector2(0.391,0.0),Vector2(0.40,0.012),
		Vector2(0.40,0.067),Vector2(0.37,0.105),Vector2(0.29,0.133),Vector2(0.17,0.105)]
	for side in 14:
		for band in profile.size():
			for corner in [0,2,1,1,2,3]:
				var angle: float = TAU*(side+corner%2)/14.0
				var section: Vector2 = profile[(band+int(corner>=2))%profile.size()]
				surface.add_vertex(Vector3(cos(angle)*section.x,section.y,sin(angle)*section.x))
	surface.generate_normals()
	var result := surface.commit()
	var rubber := StandardMaterial3D.new()
	rubber.cull_mode = BaseMaterial3D.CULL_DISABLED
	rubber.vertex_color_use_as_albedo = true
	rubber.roughness = 0.94
	result.surface_set_material(0,rubber)
	return result

static func xyz(p: Vector2, height: float) -> Vector3:
	return Vector3(p.x,height,p.y)

static func triangle(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,color: Color) -> void:
	var normal := (b-a).cross(c-a)
	if normal.y > 0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	for vertex in [a,b,c]:
		surface.set_normal(-normal.normalized())
		surface.set_color(color.srgb_to_linear())
		surface.add_vertex(vertex)

static func quad(surface: SurfaceTool,a: Vector3,b: Vector3,c: Vector3,d: Vector3,color: Color) -> void:
	triangle(surface,a,b,c,color)
	triangle(surface,a,c,d,color)

func add_surface(surface: SurfaceTool, label: String) -> ArrayMesh:
	var mesh := surface.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://track/circuit_paint.gdshader")
	mesh.surface_set_material(0,mat)
	var instance := MeshInstance3D.new()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.name = label
	instance.mesh = mesh
	add_child(instance)
	return mesh
