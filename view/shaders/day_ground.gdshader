shader_type spatial;
// Open ground by day. The track models carry night colors, so only their hue is kept,
// which is enough to show paths, snow, fields and river beds.
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://view/shaders/day.gdshaderinc"

// How much of the model's own hue shows.
uniform float keep_hue = 0.3;
// The model's usual ground color, which should come out as plain ground.
uniform vec3 usual : source_color = vec3(0.2, 0.25, 0.2);

varying vec3 world;

void vertex() {
	COLOR.rgb = to_linear(COLOR.rgb);
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 up = normalize(cross(dFdy(world), dFdx(world)));
	up *= sign(up.y);
	vec3 base = ground_at(world);
	vec3 own = COLOR.rgb / max(max(COLOR.r, max(COLOR.g, COLOR.b)), 0.001);
	vec3 plain = usual / max(max(usual.r, max(usual.g, usual.b)), 0.001);
	base *= mix(vec3(1.0), clamp(own / max(plain, vec3(0.05)), 0.6, 1.5), keep_hue);
	base *= 1.0 - 0.28 * wetness;
	ALBEDO = in_daylight(base, up, shade_at(world));
}
