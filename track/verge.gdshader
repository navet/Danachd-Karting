shader_type spatial;
#include "res://track/surface_noise.gdshaderinc"
varying vec2 position_xz;
void vertex() {
	position_xz = (MODEL_MATRIX * vec4(VERTEX,1)).xz;
}
void fragment() {
	float fine = field_noise(position_xz*16.0);
	float width = 0.06 + 0.39*field_noise(position_xz*1.15);
	if (abs(UV.x)-4.0 > width+(fine-0.5)*0.14) { discard; }
	ALBEDO = mix(vec3(0.16,0.125,0.07),vec3(0.26,0.24,0.15),fine);
	ROUGHNESS = 1.0;
}
