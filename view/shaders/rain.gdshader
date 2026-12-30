shader_type spatial;
// Falling streaks in a box that moves with the camera. They wrap around, so a few
// hundred look endless.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;

uniform float moment = 0.0;
uniform float amount = 0.0;
// Bigger when the camera is higher, so streaks stay visible from above.
uniform float reach = 30.0;

varying float fade;

void vertex() {
	vec3 seed = MODEL_MATRIX[3].xyz;
	vec3 falling = vec3(seed.x + moment * 0.05, seed.y - moment * 1.1, seed.z);
	vec3 from_camera = (fract(falling - CAMERA_POSITION_WORLD / reach) - 0.5) * reach;
	vec3 spot = CAMERA_POSITION_WORLD + from_camera;
	vec3 down = normalize(vec3(0.05, -1.0, 0.0));
	vec3 across = normalize(cross(down, from_camera + vec3(0.001)));
	spot += down * VERTEX.y * reach * 0.045 + across * VERTEX.x * reach * 0.0007;
	float far_off = length(from_camera) / reach;
	fade = smoothstep(0.05, 0.2, far_off) * smoothstep(0.75, 0.4, far_off);
	VERTEX = (VIEW_MATRIX * vec4(spot, 1.0)).xyz;
}

void fragment() {
	ALBEDO = vec3(0.55, 0.65, 0.85) * amount * fade * 0.4;
}
