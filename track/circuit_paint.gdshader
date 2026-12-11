shader_type spatial;
#include "res://track/surface_noise.gdshaderinc"
varying vec3 paint_color;
varying vec2 ground;
void vertex() {
	paint_color = COLOR.rgb;
	ground = (MODEL_MATRIX * vec4(VERTEX,1)).xz;
}
void fragment() {
	float grain = field_noise(ground*10.0);
	float chips = smoothstep(0.73,0.89,grain)*0.25;
	ALBEDO = mix(paint_color,vec3(0.14,0.15,0.14),chips)*(0.88+0.18*grain);
	ROUGHNESS = 0.89;
}
