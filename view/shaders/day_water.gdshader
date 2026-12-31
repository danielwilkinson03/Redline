shader_type spatial;
// Water by day, with slow bright ripples. It turns gray under rain clouds.
render_mode unshaded, shadows_disabled;

#include "res://view/shaders/day.gdshaderinc"

uniform vec3 deep : source_color = vec3(0.19, 0.44, 0.53);
uniform vec3 light : source_color = vec3(0.36, 0.63, 0.68);
uniform float moment = 0.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float a = texture(noise, world.xz * 0.009 + vec2(moment * 0.004, moment * 0.002)).b;
	float b = texture(noise, world.xz * 0.014 - vec2(moment * 0.003, moment * 0.005)).b;
	float broad = texture(noise, world.xz * 0.0011).g;
	vec3 base = mix(deep, light, smoothstep(0.3, 0.9, broad * 0.6 + (a + b) * 0.25));
	base = mix(base, vec3(0.3, 0.38, 0.43), cloud * 0.6);
	ALBEDO = in_daylight(base, vec3(0.0, 1.0, 0.0), shade_at(world));
}
