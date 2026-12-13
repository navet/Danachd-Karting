extends RefCounted

signal recovered

# Work in the track's XZ plane. One line point per centreline station keeps
# progress local even at the closely spaced hairpins in the south infield.
var line := PackedVector2Array()
var speeds := PackedFloat32Array()
var kart: PlayerKart
var index := 0
var started := false
var controls := Vector3.ZERO
var target_speed := 0.0
var stalled := 0.0
var furthest := 0
var recoveries := 0
var traffic_limit := INF

func prepare(body: PlayerKart) -> void:
	kart = body
	line.clear()
	speeds.clear()
	var road := kart.track.line
	var n := road.size()
	var bends := PackedFloat32Array()
	for i in n:
		var approach := road[i] - road[i-4]
		var exit := road[(i+4)%n] - road[i]
		bends.append(clampf(approach.angle_to(exit) * 1.8, -1.0, 1.0))
	# Set up wide before a bend, clip the inside, then open the exit. Smooth
	# the transitions without pulling the line past the edge of the asphalt.
	for i in n:
		var tangent := (road[(i+1)%n] - road[i-1]).normalized()
		var offset := 1.9*bends[i] - 1.10*bends[(i+9)%n] - 0.95*bends[i-9]
		line.append(road[i] + Vector2(-tangent.y, tangent.x)*clampf(offset, -1.9, 1.9))
	for pass_index in 5:
		var smooth := PackedVector2Array()
		for i in n:
			var p := (line[i-1] + 2.0*line[i] + line[(i+1)%n])*0.25
			smooth.append(road[i] + (p-road[i]).limit_length(2.05))
		line = smooth

	# Local curvature gives a cornering limit. Propagate braking distances
	# backwards around the closed loop, including the start/finish seam.
	for i in n:
		var a := line[i] - line[i-2]
		var b := line[(i+2)%n] - line[i]
		var curvature := 2.0*absf(a.cross(b)) / maxf(0.001, a.length()*b.length()*(a+b).length())
		var limit := sqrt(kart.setup.cornering_accel_mps2*0.56 / maxf(curvature, 0.001))
		speeds.append(minf(kart.setup.top_speed_mps * 0.96, limit))
	var deceleration := kart.setup.brake_mps2 * 0.68
	for j in 2*n:
		var i := n-1-j%n
		var next := (i+1)%n
		var distance := line[i].distance_to(line[next])
		speeds[i] = minf(speeds[i], sqrt(speeds[next]*speeds[next] + 2.0*deceleration*distance))

func reset() -> void:
	started = false
	stalled = 0.0
	recoveries = 0
	target_speed = 0.0
	controls = Vector3.ZERO
	index = line.size()-2
	place_on_line()

func place_on_line() -> void:
	furthest = index
	var forward := line[(index+1)%line.size()] - line[index]
	kart.place_at(Transform3D(Basis.looking_at(LarkhallTrack.world_point(forward)), LarkhallTrack.world_point(line[index])))
	kart.model.set_steer(0.0)

func locate(point: Vector2) -> Vector2:
	var distance := INF
	var nearest := point
	var previous := index
	for offset in range(-4, 6):
		var i := posmod(previous+offset, line.size())
		var p := Geometry2D.get_closest_point_to_segment(point, line[i], line[(i+1)%line.size()])
		if point.distance_squared_to(p) < distance:
			index = i
			nearest = p
			distance = point.distance_squared_to(p)
	return nearest

func aim_point(origin: Vector2, distance: float) -> Vector2:
	var i := index
	while distance > 0.0:
		i = (i+1)%line.size()
		var segment := origin.distance_to(line[i])
		if segment >= distance:
			return origin.lerp(line[i], distance / segment)
		distance -= segment
		origin = line[i]
	return origin

func drive(dt: float) -> Vector3:
	if not started:
		return Vector3.ZERO
	var position := Vector2(kart.position.x, kart.position.z)
	var nearest := locate(position)
	var speed := kart.velocity.length()
	var error := position.distance_to(nearest)
	# Crossing the same station back and forth against a wall is not progress.
	var advanced := posmod(index-furthest, line.size())
	if advanced > 0 and advanced < line.size()/2 and error < 4.0:
		furthest = index
		stalled = 0
	else:
		stalled += dt
	# A verge excursion normally needs only steering and reduced speed.
	# Rescue a blocked or spun kart after sustained lack of forward progress.
	if stalled > 2.5:
		rescue()
		stalled = 0
		recoveries += 1
		recovered.emit()
		controls = Vector3.ZERO
		return controls

	var aim := aim_point(nearest, 2.9 + speed*0.24)
	var local := kart.to_local(LarkhallTrack.world_point(aim, kart.position.y))
	var angle := deg_to_rad(lerpf(kart.setup.low_speed_angle_deg, kart.setup.high_speed_angle_deg,
		clampf(speed / kart.setup.steering_reference_mps, 0.0, 1.0)))
	var steer := atan(2.0*kart.setup.wheelbase_m*local.x / maxf(local.length_squared(), 0.01)) / angle
	if local.z > 0:
		steer = 1.0 if local.x >= 0 else -1.0

	var next := (index+1)%line.size()
	var segment := maxf(0.01, line[index].distance_to(line[next]))
	var fraction := nearest.distance_to(line[index])/segment
	target_speed = minf(traffic_limit, lerpf(speeds[index], speeds[next], fraction))
	if error > 2.6 or kart.on_grass:
		target_speed = minf(target_speed, 6.0)
	var planned := (speeds[next]*speeds[next] - speeds[index]*speeds[index]) / (2.0*segment)
	var acceleration := minf(planned, 0.0) + (target_speed-speed)*4.0
	controls = pedals(clampf(steer, -1.0, 1.0), speed, acceleration)
	return controls

func rescue() -> void:
	place_on_line()

func pedals(steer: float, speed: float, acceleration: float) -> Vector3:
	# Coasting already slows the Bambino. Only ask for brake beyond lift-off.
	var setup := kart.setup
	var force := acceleration + setup.rolling_drag_mps2
	if force < -setup.lift_off_mps2:
		var brake := (-force-setup.lift_off_mps2) / maxf(0.01, setup.brake_mps2-setup.lift_off_mps2)
		return Vector3(steer, 0.0, clampf(brake, 0.0, 1.0))
	var ratio := speed / setup.top_speed_mps
	var power := setup.drive_mps2 * (1.0 - 0.75*ratio*ratio)
	# Solve the shared quadratic lift-off curve for the required throttle.
	var b := power + 2.0*setup.lift_off_mps2
	var c := force + setup.lift_off_mps2
	var throttle := 2.0*c / (b + sqrt(maxf(0.0, b*b-4.0*setup.lift_off_mps2*c)))
	return Vector3(steer, clampf(throttle, 0.0, 1.0), 0.0)
