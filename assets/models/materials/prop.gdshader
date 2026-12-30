shader_type spatial;
// Everything that isn't a car or the road: garages, crew, scenery, barriers.
// Vertex colours carry the surface colour, baked shading and glow (alpha).
render_mode diffuse_burley, specular_schlick_ggx, shadows_disabled;

instance uniform vec4 primary : source_color = vec4(0.85, 0.87, 0.9, 1.0);
instance uniform vec4 secondary : source_color = vec4(0.12, 0.14, 0.18, 1.0);
instance uniform vec4 ribbon : source_color = vec4(0.1, 0.8, 1.0, 1.0);

uniform float glow_strength = 1.6;

varying flat int slot;

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, vec3(lessThan(c, vec3(0.04045))));
}

void vertex() {
	slot = int(UV.x + 0.5);
	COLOR.rgb = to_linear(COLOR.rgb);
	if (slot == 0) {
		COLOR.rgb *= primary.rgb;
	} else if (slot == 1) {
		COLOR.rgb *= secondary.rgb;
	} else if (slot == 2) {
		COLOR.rgb *= ribbon.rgb;
	}
}

void fragment() {
	ALBEDO = COLOR.rgb * (1.0 - COLOR.a);
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	EMISSION = COLOR.rgb * COLOR.a * glow_strength;
}
