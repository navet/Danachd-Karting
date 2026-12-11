shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://track/surface_noise.gdshaderinc"
uniform vec4 meadow : source_color = vec4(0.48,0.57,0.34,1);
uniform vec4 clover : source_color = vec4(0.34,0.47,0.31,1);
varying vec2 field_position;
void vertex() {
	field_position = (MODEL_MATRIX * vec4(VERTEX,1)).xz;
}
void fragment() {
	vec2 p = field_position;
	float clouds = field_noise(p*0.12)*0.5 + field_noise(p*0.43)*0.32 + field_noise(p*2.3)*0.18;
	float mowing = smoothstep(-0.7,0.7,sin(dot(p,vec2(0.66,0.48))));
	float flecks = field_noise(p*8.0) - 0.5;
	ALBEDO = mix(clover.rgb,meadow.rgb,clamp(clouds+0.10*(mowing-0.5),0.0,1.0))*(1.0+flecks*0.075);
	ROUGHNESS = 1.0;
}
