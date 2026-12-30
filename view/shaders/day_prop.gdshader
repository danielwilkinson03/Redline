shader_type spatial;
// Buildings, trees, barriers and garages by day. The models carry dark night colors, so
// they are brightened here without changing their hue. Lit windows become plain glass.
render_mode unshaded, shadows_disabled;

#include "res://view/shaders/day.gdshaderinc"

instance uniform vec4 primary : source_color = vec4(0.85, 0.87, 0.9, 1.0);
instance uniform vec4 secondary : source_color = vec4(0.12, 0.14, 0.18, 1.0);
instance uniform vec4 ribbon : source_color = vec4(0.1, 0.8, 1.0, 1.0);

// 1 for the strips beside the road, which lie on the ground.
uniform float beside_road = 0.0;

varying vec3 world;
varying vec3 facing;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, vec3(lessThan(c, vec3(0.04045))));
}

void vertex() {
	int slot = int(UV.x + 0.5);
	COLOR.rgb = to_linear(COLOR.rgb);
	float bright = max(COLOR.r, max(COLOR.g, COLOR.b));
	COLOR.rgb *= pow(max(bright, 0.002), 0.42) * 0.8 / max(bright, 0.002);
	// Night colors lean to blue and purple, which daylight would turn garish.
	COLOR.rgb = mix(COLOR.rgb, vec3(dot(COLOR.rgb, vec3(0.3, 0.6, 0.1))) * vec3(1.12, 1.0, 0.86), 0.42);
	if (slot == 0) {
		COLOR.rgb *= primary.rgb;
	} else if (slot == 1) {
		COLOR.rgb *= secondary.rgb;
	} else if (slot == 2) {
		COLOR.rgb *= ribbon.rgb;
	}
	COLOR.rgb = mix(COLOR.rgb, vec3(0.42, 0.47, 0.52), COLOR.a * 0.75);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 normal = normalize(facing);
	vec3 base = COLOR.rgb;
	float sunlit = 1.0;
	if (beside_road > 0.5) {
		base = mix(base, ground_at(world), step(0.7, normal.y));
		sunlit = shade_at(world);
	}
	ALBEDO = in_daylight(base * (1.0 - 0.2 * wetness), normal, sunlit);
}
