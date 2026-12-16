extends Node3D

# A small, collision-free service bay above the circuit, visible only in the garage.
const ORIGIN := Vector3(0, 32, 0)

func box(at: Vector3, dimensions: Vector3, colour: String) -> void:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	part(mesh, at, colour)

func part(mesh: PrimitiveMesh, at: Vector3, colour: String) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(colour)
	material.roughness = 0.82
	mesh.material = material
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.position = at
	add_child(item)

func _ready() -> void:
	position = ORIGIN
	box(Vector3(0,-0.042,0), Vector3(14,0.05,14), "1a2931")
	for x in range(-6, 6):
		for z in range(-6, 6):
			box(Vector3((x+0.5)*0.6,-0.01,(z+0.5)*0.6), Vector3(0.596,0.02,0.596),
				"52636d" if (x+z)%2 == 0 else "495a64")
	for side in [-1,1]:
		box(Vector3(side*1.14,0.002,0),Vector3(0.045,0.003,2.87),"ff621c")
		box(Vector3(0,0.002,side*1.45),Vector3(2.32,0.003,0.035),"ff621c")
		for end in [-1,1]:
			box(Vector3(side*1.045,0.003,end*1.33),Vector3(0.035,0.004,0.20),"ffe9c3")
	# Tool chest, drawer pulls and a pair of spare tyre stacks.
	box(Vector3(-1.82,0.45,0),Vector3(0.60,0.82,1.46),"082c45")
	box(Vector3(-1.82,0.88,0),Vector3(0.66,0.06,1.51),"b2b9bb")
	for i in 5:
		box(Vector3(-1.51,0.15+i*0.15,0),Vector3(0.024,0.13,1.38),"cf4315")
		box(Vector3(-1.48,0.19+i*0.15,0),Vector3(0.04,0.022,1.18),"cbd2d1")
	for side in [-1,1]:
		for i in 4:
			var tyre := TorusMesh.new()
			tyre.inner_radius = 0.09
			tyre.outer_radius = 0.21
			tyre.rings = 24
			tyre.ring_segments = 10
			var item := Vector3(-1.52,0.085+0.17*i,side*1.15)
			part(tyre,item,"22272b")
			get_child(-1).scale.y = 1.4
