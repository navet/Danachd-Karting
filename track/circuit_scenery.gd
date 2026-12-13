extends Node3D

const TRAILER := preload("res://art/models/track/team_trailer.glb")
const TERRACE := preload("res://art/models/track/terrace.glb")
const BIRCH := preload("res://art/models/track/birch.glb")
const PINE := preload("res://art/models/track/scots_pine.glb")
const AWNING := preload("res://art/models/track/pit_awning.glb")
const VAN := preload("res://art/models/track/service_van.glb")
const MARSHAL := preload("res://art/models/track/marshal_post.glb")
const BOARD := preload("res://art/models/track/club_board.glb")
const FLAG := preload("res://art/models/track/club_flag.glb")
const BRIDGE := preload("res://art/models/track/timing_bridge.glb")

func place(scene: PackedScene, point: Vector2, yaw := 0.0, size := 1.0) -> Node3D:
	var instance := scene.instantiate() as Node3D
	instance.position = Vector3(point.x,0,point.y)
	instance.rotation.y = yaw
	instance.scale = Vector3.ONE*size
	add_child(instance)
	return instance

# Allow for the full width of each visual prop, including at bends and pit merges.
func clear_of_lanes(f, p: Vector2, radius: float) -> bool:
	for i in f.centre.size():
		var a: Vector2 = f.centre[i]
		if a.distance_squared_to(p) > pow(f.road_half+radius+3.0,2):
			continue
		var near := Geometry2D.get_closest_point_to_segment(p,a,f.centre[(i+1)%f.centre.size()])
		if p.distance_to(near) < f.road_half+radius:
			return false
	for i in range(1,f.pit_line.size()):
		var near := Geometry2D.get_closest_point_to_segment(p,f.pit_line[i-1],f.pit_line[i])
		if p.distance_to(near) < f.PIT_HALF_WIDTH+radius:
			return false
	for zone in f.access_roads + f.runoffs:
		if Geometry2D.is_point_in_polygon(p,zone):
			return false
		for i in zone.size():
			if p.distance_to(Geometry2D.get_closest_point_to_segment(p,zone[i],zone[(i+1)%zone.size()])) < radius:
				return false
	return true

func trackside(f, pixel: Vector2, scene: PackedScene, radius: float) -> void:
	var target: Vector2 = f.from_plan(pixel)
	var nearest: Vector2 = f.centre[f.nearest_sample(pixel)]
	var outward := (target-nearest).normalized()
	for step in 18:
		var spot := target+outward*(step*0.5)
		if clear_of_lanes(f,spot,radius):
			var facing := nearest-spot
			place(scene,spot,atan2(facing.x,facing.y))
			return

func populate(f) -> void:
	# The timing gantry sits just past the start line, level with the end of the
	# first red tyre band on the turn-one outer wall.
	var bridge_index: int = f.nearest_sample(LarkhallTrack.BRIDGE_PLAN)
	var tangent: Vector2 = (f.centre[(bridge_index + 1) % f.centre.size()] - f.centre[bridge_index]).normalized()
	place(BRIDGE,f.centre[bridge_index],atan2(-tangent.x,-tangent.y))
	for site in [Vector2(400,450),Vector2(435,458),Vector2(469,464),Vector2(540,484),Vector2(589,492),
			Vector2(371,301),Vector2(412,311),Vector2(606,379),Vector2(645,391)]:
		place(AWNING,f.from_plan(site),-0.24)
	for site in [Vector2(412,424),Vector2(470,437),Vector2(561,458),Vector2(609,469),
			Vector2(326,310),Vector2(447,341),Vector2(527,367),Vector2(662,412),Vector2(701,425)]:
		place(VAN,f.from_plan(site),-0.25)
	for pixel: Vector2 in [Vector2(384,362),Vector2(512,404),Vector2(601,425),Vector2(696,452)]:
		place(TRAILER,f.from_plan(pixel),1.30)
	for pixel: Vector2 in [Vector2(489,491),Vector2(450,481),Vector2(951,722)]:
		trackside(f,pixel,TERRACE,3.85)
	for pixel: Vector2 in [Vector2(864,575),Vector2(776,278),Vector2(382,206),Vector2(985,674),
			Vector2(1001,793),Vector2(590,832),Vector2(429,580)]:
		trackside(f,pixel,MARSHAL,1.55)
	for pixel: Vector2 in [Vector2(511,492),Vector2(532,497),Vector2(803,630),Vector2(971,698),
			Vector2(982,718),Vector2(1002,758),Vector2(386,217),Vector2(399,207)]:
		trackside(f,pixel,BOARD,2.0)
	for pixel: Vector2 in [Vector2(610,522),Vector2(628,527),Vector2(648,531),Vector2(670,537)]:
		if clear_of_lanes(f,f.from_plan(pixel),0.5):
			place(FLAG,f.from_plan(pixel),-0.55)
	var rng := RandomNumberGenerator.new()
	rng.seed = 420731
	var groves := [Vector2(222,85),Vector2(300,4),Vector2(430,-52),Vector2(610,-30),
		Vector2(796,56),Vector2(905,173),Vector2(995,284),Vector2(1072,402),Vector2(1114,534),
		Vector2(1100,672),Vector2(1047,787),Vector2(985,871),Vector2(833,930),Vector2(676,960),
		Vector2(537,919),Vector2(476,824),Vector2(408,748),Vector2(319,657),Vector2(272,583),
		Vector2(196,493),Vector2(161,408),Vector2(74,292),Vector2(240,172)]
	var planted := PackedVector2Array()
	for grove: Vector2 in groves:
		for attempt in 15:
			var site: Vector2 = f.from_plan(grove) + Vector2(rng.randf_range(-13,13),rng.randf_range(-12,12))
			if Geometry2D.is_point_in_polygon(site,f.apron):
				continue
			var free := true
			for p in f.centre:
				if site.distance_squared_to(p) < 95.0:
					free = false
					break
			if free:
				for p in planted:
					if site.distance_squared_to(p) < 12.0:
						free = false
						break
			if free:
				planted.append(site)
				place(PINE if rng.randf()<0.32 else BIRCH,site,rng.randf_range(0,TAU),rng.randf_range(0.66,1.21))
	plant_verges(f,rng)

func plant_verges(f,rng: RandomNumberGenerator) -> void:
	var blade := SurfaceTool.new()
	blade.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 7:
		var yaw := rng.randf_range(0,TAU)
		var base := Vector3(rng.randf_range(-0.26,0.26),0,rng.randf_range(-0.24,0.24))
		var width := Vector3(cos(yaw),0,sin(yaw))*0.040
		var tip := base + Vector3(-width.z*1.4,rng.randf_range(0.13,0.32),width.x*1.4)
		for point in [base-width,tip,base+width]:
			blade.set_normal(Vector3.UP)
			blade.add_vertex(point)
	var tuft := blade.commit()
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color("#85985c")
	leaf.cull_mode = BaseMaterial3D.CULL_DISABLED
	tuft.surface_set_material(0,leaf)
	var transforms: Array[Transform3D] = []
	for i in range(0,f.centre.size(),5):
		for side: float in [-1.0,1.0]:
			var patch: Vector2 = f.edge(i,side*rng.randf_range(8.0,10.5))
			if f.paved_surface(patch) != "GRASS" or not clear_of_lanes(f,patch,1.6):
				continue
			for j in 10:
				var p := patch + Vector2(rng.randf_range(-1,1),rng.randf_range(-1,1))
				var basis := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*rng.randf_range(0.70,1.15))
				transforms.append(Transform3D(basis,Vector3(p.x,0,p.y)))
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = tuft
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i,transforms[i])
	var grass := MultiMeshInstance3D.new()
	grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass.multimesh = batch
	add_child(grass)
