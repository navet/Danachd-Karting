class_name GhostLap
extends RefCounted

# Each sample holds seconds, world position, orientation quaternion and steering angle.
const STRIDE := 9
const INTERVAL := 0.05
var frames := PackedFloat32Array()

func duration() -> float:
	return frames[frames.size()-STRIDE] if not frames.is_empty() else 0.0

func append(time: float, pose: Transform3D, steer: float, boundary := false) -> void:
	if not frames.is_empty():
		var gap := time - duration()
		if not boundary and gap < INTERVAL - 0.00001:
			return
		if gap < 0.00001:
			frames.resize(frames.size()-STRIDE)
	var q := pose.basis.get_rotation_quaternion()
	frames.append_array(PackedFloat32Array([time, pose.origin.x, pose.origin.y, pose.origin.z, q.x, q.y, q.z, q.w, steer]))

func pose_at(i: int) -> Transform3D:
	var q := Quaternion(frames[i+4], frames[i+5], frames[i+6], frames[i+7])
	return Transform3D(Basis(q.normalized()), Vector3(frames[i+1], frames[i+2], frames[i+3]))

# Find the sample at or immediately before the requested time.
func offset_at(time: float) -> int:
	var low := 0
	var high := frames.size() / STRIDE - 1
	while low < high:
		var mid := (low+high+1) / 2
		if frames[mid*STRIDE] <= time:
			low = mid
		else:
			high = mid-1
	return low*STRIDE

func restore(data: Variant, time_ms: int) -> bool:
	if not data is String or data.is_empty() or time_ms <= 0:
		return false
	var bytes := Marshalls.base64_to_raw(data)
	if bytes.size() < 2*STRIDE*4 or bytes.size() % (STRIDE*4) != 0:
		return false
	var samples := bytes.to_float32_array()
	if samples[0] != 0 or absf(samples[samples.size()-STRIDE]*1000 - time_ms) > 1.0:
		return false
	for i in range(0, samples.size(), STRIDE):
		for j in STRIDE:
			if not is_finite(samples[i+j]):
				return false
		if i > 0 and samples[i] <= samples[i-STRIDE]:
			return false
		var q := Quaternion(samples[i+4], samples[i+5], samples[i+6], samples[i+7])
		if absf(q.length_squared()-1.0) > 0.01:
			return false
	frames = samples
	return true
