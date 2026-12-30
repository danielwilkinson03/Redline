shader_type spatial;
// The road at night. Floodlight pools, wet reflections and paint are worked out here, so
// the track needs no real lights. UV is meters right of the center line, meters along.
render_mode unshaded, cull_disabled;

uniform float lamp_gap = 36.0;
uniform float lamp_side = 9.0;
uniform float road_length = 2000.0;
uniform float wetness = 0.0;
uniform float paint = 1.0;
uniform vec3 asphalt : source_color = vec3(0.21, 0.22, 0.26);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.82, 0.58);
uniform vec3 night : source_color = vec3(0.25, 0.32, 0.55);
uniform vec3 kerb_color : source_color = vec3(0.85, 0.12, 0.12);
uniform vec3 ground : source_color = vec3(0.05, 0.07, 0.1);
uniform vec3 accent : source_color = vec3(1.0, 0.5, 0.2);

// COLOR: r is kerb, g is road, b is open ground, and a below a half is the lit barrier.
// UV2.x is half the road's width.
varying vec3 world;
varying vec3 right;
varying vec3 ahead;

float grain(vec2 p) {
	return fract(sin(dot(floor(p), vec2(12.9898, 78.233))) * 43758.5453);
}

float soft_grain(vec2 p) {
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(p), grain(p + vec2(1.0, 0.0)), f.x),
			mix(grain(p + vec2(0.0, 1.0)), grain(p + vec2(1.0, 1.0)), f.x), f.y);
}

// Light from the nearest lamp on each side. Lamps alternate sides of the road.
float lamps(vec2 spot, float spread) {
	float pair = lamp_gap * 2.0;
	vec2 right_lamp = vec2(spot.x - lamp_side, mod(spot.y + lamp_gap * 0.5, pair) - lamp_gap);
	vec2 left_lamp = vec2(spot.x + lamp_side, mod(spot.y - lamp_gap * 0.5, pair) - lamp_gap);
	return exp(-dot(right_lamp, right_lamp) / spread) + exp(-dot(left_lamp, left_lamp) / spread);
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	right = normalize((MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz);
	ahead = normalize(cross(vec3(0.0, 1.0, 0.0), right));
}

void fragment() {
	float kerb = step(0.5, COLOR.r);
	float on_road = step(0.5, COLOR.g);
	float close = 1.0 - smoothstep(60.0, 160.0, length(CAMERA_POSITION_WORLD - world));

	vec3 base = asphalt * mix(0.62, 1.0, on_road);
	float patches = soft_grain(UV * vec2(0.5, 0.12));
	base *= 0.86 + 0.28 * patches + (grain(UV * 9.0) - 0.5) * 0.16 * close;
	// Rubber laid down where the cars run.
	base *= 1.0 - 0.22 * on_road * smoothstep(3.6, 1.2, abs(UV.x));

	float half_width = UV2.x;
	float edge = on_road * smoothstep(half_width - 0.42, half_width - 0.32, abs(UV.x)) * paint;
	base = mix(base, vec3(0.75, 0.78, 0.85), edge);
	float from_line = min(UV.y, road_length - UV.y);
	float line = on_road * paint * step(from_line, 1.2);
	float checks = mod(floor(UV.x / 0.6) + floor((UV.y + 60.0) / 0.6), 2.0);
	base = mix(base, vec3(checks * 0.9), line);
	base = mix(base, mix(vec3(0.8), kerb_color, step(0.5, fract(UV.y / 5.0))), kerb);
	base = mix(base, ground, COLOR.b);

	float pool = lamps(UV, 170.0);
	vec3 light = night * 0.85 + lamp_color * pool * 2.1;
	float soaked = wetness * mix(0.5, 1.0, on_road);
	vec3 shown = base * light * (1.0 - 0.45 * soaked);

	if (soaked > 0.01) {
		// Follow the view off the wet road up to lamp height and see which lamp is there.
		vec3 view = normalize(world - CAMERA_POSITION_WORLD);
		float ripple = (soft_grain(UV * vec2(2.4, 1.3)) - 0.5) * 0.12;
		vec3 bounce = vec3(view.x + ripple, max(-view.y, 0.12), view.z + ripple);
		vec3 reach = bounce * (8.0 / bounce.y);
		float mirror = lamps(UV + vec2(dot(reach, right), dot(reach, ahead)), 14.0);
		float glancing = 0.25 + 0.75 * pow(1.0 - clamp(-view.y, 0.0, 1.0), 2.0);
		float puddle = smoothstep(0.35, 0.75, patches);
		shown += lamp_color * mirror * glancing * soaked * (0.35 + 0.9 * puddle);
		shown += night * 0.10 * glancing * soaked * puddle;
	}
	float barrier = step(COLOR.a, 0.5);
	shown = mix(shown, accent * mix(0.10, 1.0, step(0.72, UV2.y) * step(0.12, fract(UV.y / 6.0))), barrier);
	ALBEDO = shown;
}
