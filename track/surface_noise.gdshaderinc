float grain_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float field_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(grain_hash(cell), grain_hash(cell+vec2(1,0)), f.x),
		mix(grain_hash(cell+vec2(0,1)), grain_hash(cell+vec2(1,1)), f.x), f.y);
}
