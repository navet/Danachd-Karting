extends "res://kart/ai_driver.gd"

# Lane targets are metres from the centreline, positive to the right.
var lane := 0.0
var commitment := 0.0
var tactic := "Line"
var launch_delay := 0.0
var lane_weight := 0.0
var slot := 0

func grid_start(station: int, side: float, delay: float) -> void:
	index = station
	furthest = station
	stalled = 0.0
	recoveries = 0
	started = true
	traffic_limit = INF
	lane = side
	lane_weight = 1.0
	commitment = 1.3
	tactic = "Grid"
	launch_delay = delay
	controls = Vector3.ZERO

func rescue() -> void:
	# The race director relocates a stranded driver at a verified checkpoint.
	started = false

func drive(dt: float) -> Vector3:
	if launch_delay > 0.0:
		launch_delay -= dt
		return Vector3.ZERO
	return super.drive(dt)

func plan(field: Array, dt: float) -> void:
	var me = field[slot]
	var n := line.size()
	var front = null
	var gap := 15.0
	var rear := 12.0
	var low := -2.18
	var high := 2.18
	var inside := 0.0
	traffic_limit = INF
	commitment = maxf(0.0, commitment-dt)
	# Compare station and lateral position rather than straight-line distance.
	# The two sides of a hairpin can be closer than the braking distance.
	for other in field:
		if other == me or other.finished or other.protection > 0:
			continue
		var delta := wrapf(other.station-me.station, -n*0.5, n*0.5)*2.0
		var across: float = other.side - me.side
		if absf(delta) < 3.4:
			if across > 0.0:
				high = minf(high, other.side-1.75)
			else:
				low = maxf(low, other.side+1.75)
		if delta > 0.0 and delta < gap and absf(across) < 1.85:
			front = other
			gap = delta
		elif delta < -2.4 and delta > -rear:
			rear = -delta
	low = clampf(low, -2.3, 2.3)
	high = clampf(high, -2.3, 2.3)
	if high < low:
		high = (high+low)*0.5
		low = high
	var road := kart.track.line
	var heading := road[(index+4)%n] - road[index]
	var turn := heading.angle_to(road[(index+11)%n]-road[(index+4)%n])
	inside = signf(turn) if absf(turn) > 0.15 else 0.0
	if commitment <= 0.0:
		tactic = "Line"
		if front and gap < 10.5 and (gap < 6.0 or kart.velocity.length() > front.body.velocity.length()+0.3):
			var left: float = front.side - 2.05
			var right: float = front.side + 2.05
			var prefer_left: bool = me.side < front.side if absf(me.side-front.side) > 0.4 else inside < 0
			if left >= low or right <= high:
				lane = left if left >= low and (prefer_left or right > high) else right
				tactic = "Pass"
				commitment = 1.25
		elif rear < 7.0 and inside != 0.0:
			# Commit once on corner entry. Leave room once a kart is alongside.
			lane = inside*1.22
			tactic = "Defend"
			commitment = 0.95
	var busy := high < 2.18 or low > -2.18
	if busy or commitment > 0.0:
		if tactic == "Line":
			lane = me.side
		lane = clampf(lane, low, high)
		lane_weight = move_toward(lane_weight, 1.0, dt*4.5)
	else:
		lane_weight = move_toward(lane_weight, 0.0, dt*1.6)
	if front and absf(front.side-me.side) < 1.48:
		# Leave braking room until the two kart widths have cleared.
		var closing := (gap-3.1)*1.65
		traffic_limit = maxf(0.0, front.body.velocity.length()+closing)

func aim_point(origin: Vector2, distance: float) -> Vector2:
	var target := super.aim_point(origin, distance)
	if lane_weight == 0.0:
		return target
	var road := kart.track.line
	var i := (index+roundi(distance*0.5))%road.size()
	var tangent := (road[(i+1)%road.size()]-road[i-1]).normalized()
	var right := Vector2(-tangent.y, tangent.x)
	return target + right*(lane-(target-road[i]).dot(right))*lane_weight
