shader_type spatial;
// Blocks with lit windows, brighter at street level.
render_mode unshaded;

uniform vec3 wall : source_color = vec3(0.1, 0.12, 0.2);
uniform vec3 window_light : source_color = vec3(1.0, 0.75, 0.4);
uniform float lit = 0.22;

varying vec3 world;
varying vec3 facing;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	COLOR = vec4(VERTEX.y + 0.5);
}

void fragment() {
	float roof = step(0.5, facing.y);
	float side_light = 0.55 + 0.3 * facing.x + 0.15 * facing.z;
	vec3 shown = wall * mix(side_light * mix(1.3, 0.7, COLOR.r), 0.5, roof);
	vec2 grid = vec2((world.x * facing.z + world.z * facing.x) / 3.2, world.y / 3.4);
	vec2 cell = floor(grid);
	vec2 inside = abs(fract(grid) - 0.5);
	float on = step(1.0 - lit, fract(sin(dot(cell, vec2(41.3, 289.1))) * 9173.7));
	float pane = step(inside.x, 0.28) * step(inside.y, 0.26);
	// Far windows blur into an even glow instead of flickering.
	float near = 1.0 - smoothstep(150.0, 320.0, length(CAMERA_POSITION_WORLD - world));
	ALBEDO = shown + window_light * (1.0 - roof) * mix(lit * 0.25, pane * on, near) * 0.8;
}
