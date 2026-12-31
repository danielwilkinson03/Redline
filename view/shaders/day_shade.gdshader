shader_type spatial;
// Flattens a piece of scenery along the sunlight, to draw its shadow on the ground.
render_mode unshaded, cull_disabled, skip_vertex_transform, shadows_disabled;

// Meters a shadow reaches east and south for each meter of height.
uniform vec2 reach = vec2(0.63, 0.57);

void vertex() {
	vec3 spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	spot.xz += reach * clamp(spot.y - MODEL_MATRIX[3].y, 0.0, 60.0);
	spot.y = 0.0;
	VERTEX = (VIEW_MATRIX * vec4(spot, 1.0)).xyz;
}

void fragment() {
	ALBEDO = vec3(0.0);
}
