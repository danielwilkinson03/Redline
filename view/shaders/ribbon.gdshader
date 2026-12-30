shader_type spatial;
// Light ribbons and spray behind every car, drawn in one go. The graphics chip looks up
// the road's shape itself, so the ribbons cost the processor almost nothing.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;

// Row 0: road position. Row 1: direction to the right.
uniform sampler2D road_shape : filter_nearest, repeat_disable;
uniform int samples = 2;
uniform float step_m = 2.0;
uniform float half_width = 0.5;
uniform float height = 0.14;
uniform float rise = 0.0;
uniform float strength = 1.0;
uniform float far_width = 0.0045;
uniform float cloudy = 0.0;
uniform float moment = 0.0;

varying float fade;

vec3 road_at(float along, int row) {
	float spot = mod(along / step_m, float(samples));
	int low = int(spot) % samples;
	int high = (low + 1) % samples;
	return mix(texelFetch(road_shape, ivec2(low, row), 0).xyz,
			texelFetch(road_shape, ivec2(high, row), 0).xyz, fract(spot));
}

// The copy's place holds its data: x is meters along the lap, y is the ribbon's length.
// INSTANCE_CUSTOM holds meters right of center at the head, middle and tail.
void vertex() {
	float back = UV.y;
	float along = MODEL_MATRIX[3].x - back * MODEL_MATRIX[3].y;
	float side = back < 0.5
			? mix(INSTANCE_CUSTOM.x, INSTANCE_CUSTOM.y, back * 2.0)
			: mix(INSTANCE_CUSTOM.y, INSTANCE_CUSTOM.z, back * 2.0 - 1.0);
	vec3 across = road_at(along, 1);
	vec3 spot = road_at(along, 0) + across * side;
	// Never thinner than a sliver of the screen, so gaps still read from high above.
	float wide = max(half_width, far_width * length(CAMERA_POSITION_WORLD - spot));
	wide *= mix(1.0 - 0.75 * back, 0.6 + 1.6 * back, cloudy);
	spot += across * (UV.x * 2.0 - 1.0) * wide;
	spot.y += height + rise * back;
	// Low cameras sit inside their own car's ribbon, so it clears around the lens.
	float clear = smoothstep(4.0, 26.0, length(CAMERA_POSITION_WORLD - spot));
	fade = mix(0.12, 1.0, clear) * pow(1.0 - back, 1.3) * step(0.5, MODEL_MATRIX[3].y);
	VERTEX = (VIEW_MATRIX * vec4(spot, 1.0)).xyz;
}

void fragment() {
	float off = abs(UV.x * 2.0 - 1.0);
	float body = mix(0.55 * (1.0 - off * off) + 1.1 * smoothstep(0.45, 0.0, off), pow(1.0 - off, 1.5), cloudy);
	float puffs = 0.55 + 0.45 * sin(UV.y * 38.0 + moment * 17.0 + UV.x * 5.0) * sin(UV.y * 23.0 + moment * 11.0);
	float start = mix(1.0, smoothstep(0.0, 0.12, UV.y), cloudy);
	ALBEDO = COLOR.rgb * strength * COLOR.a * body * mix(1.0, puffs, cloudy) * start * fade;
}
