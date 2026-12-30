shader_type canvas_item;
// Makes the view from above look like a photograph of a small model: sharp in the middle
// and soft toward the edges. Rain falls across the picture here too, because real drops
// would be too small to see from so high.

uniform float strength = 0.0;
// The sharp part of the picture: its middle and how far it reaches each way, 0 to 1.
uniform vec2 sharp_middle = vec2(0.5);
uniform vec2 sharp_reach = vec2(0.5);
uniform float rain = 0.0;
uniform float moment = 0.0;
// Width over height.
uniform float shape = 0.8;

const int TAPS = 12;

float streaks(vec2 spot, float size, float speed) {
	vec2 grid = vec2(spot.x * shape + spot.y * 0.12, spot.y) * size;
	grid.y *= 0.16;
	float column = floor(grid.x);
	float luck = fract(sin(column * 91.7) * 4375.5);
	grid.y -= moment * speed * (0.8 + 0.4 * luck) - luck * 17.0;
	float drop = fract(sin(dot(vec2(column, floor(grid.y)), vec2(12.99, 78.23))) * 43758.5);
	vec2 inside = fract(grid);
	return step(1.0 - 0.35 * rain, drop) * smoothstep(0.5, 0.42, abs(inside.x - 0.5) * 4.0)
			* smoothstep(0.0, 0.5, inside.y) * step(inside.y, 0.55);
}

void fragment() {
	vec2 off = abs(UV - sharp_middle) / max(sharp_reach, vec2(0.01));
	float soft = smoothstep(0.85, 1.6, length(off)) * strength;
	vec3 shown = texture(TEXTURE, UV).rgb;
	if (soft > 0.02) {
		float turn = 0.0;
		for (int i = 1; i <= TAPS; i++) {
			turn += 2.39996;
			vec2 away = vec2(cos(turn), sin(turn) * shape) * sqrt(float(i) / float(TAPS)) * soft * 0.011;
			shown += texture(TEXTURE, UV + away).rgb;
		}
		shown /= float(TAPS + 1);
	}
	if (rain > 0.02) {
		float falling = streaks(UV, 60.0, 5.0) + 0.6 * streaks(UV + 0.37, 95.0, 4.0);
		shown += vec3(0.75, 0.82, 0.9) * falling * 0.16 * smoothstep(0.0, 0.3, rain);
	}
	COLOR = vec4(shown, 1.0);
}
