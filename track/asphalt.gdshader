shader_type spatial;
#include "res://track/surface_noise.gdshaderinc"
uniform vec4 stone : source_color = vec4(0.345,0.365,0.38,1.0);
varying vec2 world_xz;
void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX,1)).xz;
}
void fragment() {
	float patch = field_noise(world_xz*0.33)-0.5;
	float grain = field_noise(world_xz*13.0)-0.5;
	float drift = 0.09*sin(UV.y*0.42) + 0.14*sin(UV.y*0.16);
	float d = UV.x-UV2.x-drift;
	float groove = exp(-d*d*0.60);
	float streaks = exp(-pow((abs(d)-0.55)*5.3,2.0));
	float second = exp(-pow((abs(d+0.58+0.25*sin(UV.y*0.11))-0.57)*8.0,2.0));
	float breakup = smoothstep(0.25,0.70,field_noise(vec2(UV.x*3.7,UV.y*0.20)));
	float grit = (field_noise(world_xz*110.0)-0.5) * (1.0-smoothstep(0.002,0.04,length(fwidth(world_xz))));
	float rubber = UV2.y*(0.14*groove + 0.32*streaks*breakup + 0.16*second*breakup);
	float marbles = smoothstep(0.74,0.88,field_noise(world_xz*7.0))*smoothstep(2.6,3.75,abs(UV.x));
	ALBEDO = stone.rgb*(1.0+0.18*patch+0.14*grain+0.16*grit-rubber-0.16*marbles);
	ROUGHNESS = 0.90 - 0.14*groove*UV2.y;
	SPECULAR = 0.20;
}
