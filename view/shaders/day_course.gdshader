shader_type spatial;
// The road, kerbs, run-off and pit lane by day, seen from above. The sun and the shadows
// around the road are worked out here, so the overhead view needs no real lights.
// UV is meters right of the center line, meters along. UV2.x is half the road's width.
// COLOR: r is kerb, g is road, b is run-off that fades into the ground.
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://view/shaders/day.gdshaderinc"

uniform vec3 asphalt : source_color = vec3(0.24, 0.25, 0.28);
uniform vec3 kerb_color : source_color = vec3(0.82, 0.2, 0.17);
uniform vec3 gravel : source_color = vec3(0.72, 0.66, 0.54);
uniform float road_length = 2000.0;
// The start line is on the road, not in the pit lane.
uniform float start_line = 1.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float kerb = step(0.5, COLOR.r);
	float on_road = step(0.5, COLOR.g);
	float pixel = fwidth(UV.x) + 0.001;
	float half_width = UV2.x;
	float patches = texture(noise, UV * vec2(0.021, 0.013)).g;

	// Rubber darkens the middle, which also dries first after rain.
	float line = exp(-UV.x * UV.x / (half_width * half_width * 0.22));
	vec3 road = asphalt * (0.86 + 0.28 * patches) * (1.0 - 0.2 * line);
	float soaked = smoothstep(0.0, 0.75, wetness - line * 0.3 * (1.0 - wetness));
	float puddle = smoothstep(0.52, 0.72, texture(noise, UV * vec2(0.05, 0.017)).r + 0.1 * soaked);
	road = mix(road, vec3(0.035, 0.05, 0.085), soaked * 0.8);
	road = mix(road, vec3(0.34, 0.43, 0.54), soaked * puddle * 0.55);
	// White edge lines, never thinner than the screen can show.
	float edge = half_width - abs(UV.x);
	float wide = max(0.45, pixel * 0.9);
	road = mix(road, vec3(0.8, 0.82, 0.84), (1.0 - smoothstep(wide, wide + pixel, edge)) * min(1.0, 0.9 / pixel) * 0.85);
	float from_line = min(UV.y, road_length - UV.y);
	float checks = mod(floor(UV.x / 1.5) + floor((UV.y + 60.0) / 1.5), 2.0);
	road = mix(road, mix(vec3(checks * 0.85), vec3(0.85), smoothstep(0.6, 1.4, pixel)), start_line * step(from_line, 2.2));

	vec3 beside = mix(gravel * (0.92 + 0.16 * patches), ground_at(world), smoothstep(0.35, 1.0, UV2.y));
	beside = mix(ground_at(world), beside, COLOR.b);
	beside *= 1.0 - 0.3 * wetness;
	vec3 stripes = mix(vec3(0.86), kerb_color, step(0.5, fract(UV.y / 9.0)));

	vec3 shown = mix(beside, road, on_road);
	shown = mix(shown, stripes * (1.0 - 0.25 * wetness), kerb);
	ALBEDO = in_daylight(shown, vec3(0.0, 1.0, 0.0), shade_at(world));
}
