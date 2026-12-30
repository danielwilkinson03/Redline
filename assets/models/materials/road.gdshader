shader_type spatial;
// Road and pit lane. UV = (-1 left edge to 1 right edge, metres along the lap),
// UV2 = (half width in metres, where the racing line runs), COLOR.rgb = baked
// floodlight, COLOR.a = 0 where the edge line stops for the pit entry and exit.
render_mode diffuse_burley, specular_schlick_ggx, shadows_disabled;

uniform sampler2D noise : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 asphalt : source_color = vec3(0.235, 0.25, 0.285);
uniform vec3 line_color : source_color = vec3(0.92, 0.94, 0.97);
// 0 = dry, 1 = soaked. Set by TrackModel.set_wetness().
uniform float wetness : hint_range(0.0, 1.0) = 0.0;
// 0 = green track, 1 = a dark, rubbered-in racing line.
uniform float rubber : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	float across = UV.x * UV2.x;
	vec3 grain = texture(noise, vec2(across, UV.y) * 0.16).rgb;
	float fine = texture(noise, vec2(across, UV.y) * vec2(0.61, 0.43)).b;
	float patches = texture(noise, vec2(across, UV.y) * 0.017).g;

	vec3 col = asphalt * (0.84 + 0.14 * grain.r + 0.24 * patches);
	float off_line = (UV.x - UV2.y) * 2.6;
	float on_line = exp(-off_line * off_line);
	col *= 1.0 - 0.42 * rubber * on_line;

	// White edge lines, softened by pixel size so they don't shimmer from afar
	float edge = (1.0 - abs(UV.x)) * UV2.x;
	float aa = fwidth(edge) + 0.001;
	float line = (smoothstep(0.10 - aa, 0.10 + aa, edge) - smoothstep(0.32 - aa, 0.32 + aa, edge)) * step(0.5, COLOR.a);

	// Water: darker and shinier, pooling in the low patches, drying on the line first
	float puddle = smoothstep(0.50, 0.95, patches + wetness * 0.30 - on_line * 0.18);
	float wet = clamp(wetness * (0.55 + 0.75 * puddle), 0.0, 1.0);
	col *= 1.0 - 0.62 * wet;
	col = mix(col, line_color, line * (1.0 - 0.3 * wet));

	vec3 light = COLOR.rgb;
	ALBEDO = col * light;
	ROUGHNESS = mix(0.88, 0.16, wet);
	SPECULAR = mix(0.25, 0.75, wet);
	// Floodlights shimmering in standing water
	vec3 pool = light * light * light;
	EMISSION = vec3(0.42, 0.62, 0.92) * pool * wet * puddle * (0.05 + 0.13 * mix(grain.b, fine, 0.5));
}
