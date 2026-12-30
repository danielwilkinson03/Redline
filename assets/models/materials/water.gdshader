shader_type spatial;
// Still harbour water at night: two sliding noise layers make moving glints.
render_mode unshaded, shadows_disabled;

uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 deep : source_color = vec3(0.03, 0.055, 0.095);
uniform vec3 glint : source_color = vec3(0.24, 0.42, 0.52);

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float a = texture(noise, world * 0.013 + vec2(TIME * 0.006, TIME * 0.003)).b;
	float b = texture(noise, world * 0.019 - vec2(TIME * 0.004, TIME * 0.007)).b;
	float swell = texture(noise, world * 0.0011 + vec2(TIME * 0.001)).g;
	float g = smoothstep(0.60, 1.0, a * 0.5 + b * 0.5 + (swell - 0.5) * 0.35);
	ALBEDO = mix(deep, glint, g * 0.32);
}
