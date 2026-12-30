shader_type spatial;
// One flat patch under each car: contact shadow, ribbon-coloured underglow,
// headlight pool ahead and tail-light spill behind. Replaces real-time shadows
// and lights, which a phone can't afford for a full field.
render_mode unshaded, blend_premul_alpha, depth_draw_never, shadows_disabled;

instance uniform vec4 ribbon : source_color = vec4(0.1, 0.8, 1.0, 1.0);
instance uniform float braking = 0.0;

varying vec2 p;	// metres: x right, y ahead of the car's centre

void vertex() {
	p = vec2(VERTEX.x, -VERTEX.z);
}

void fragment() {
	vec2 d = abs(p) - vec2(0.62, 2.0);
	float box = length(max(d, vec2(0.0)));
	float shade = 0.78 * (1.0 - smoothstep(0.0, 0.75, box));
	float under = exp(-box * box * 1.6) * 0.16;

	float ahead = p.y - 2.5;
	float spread = 0.45 + max(ahead, 0.0) * 0.26;
	float beam = smoothstep(0.0, 1.2, ahead) * exp(-ahead * 0.28) * exp(-(p.x * p.x) / (spread * spread)) * 0.26;

	vec2 t = p - vec2(0.0, -2.9);
	float tail = exp(-dot(t, t) * 1.1) * (0.10 + 0.55 * braking);

	float rim = 1.0 - smoothstep(0.80, 1.0, max(abs(p.x) / 3.5, abs(p.y - 3.5) / 8.0));
	ALBEDO = (ribbon.rgb * under + vec3(0.90, 0.95, 1.0) * beam + vec3(1.0, 0.10, 0.07) * tail) * rim;
	ALPHA = shade * rim;
}
