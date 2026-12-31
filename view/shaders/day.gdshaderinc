// Shared by everything in the daylight view from above.

uniform sampler2D noise : hint_default_white, filter_linear_mipmap, repeat_enable;
// Shadows of the scenery, drawn once from straight above. White is sunlit.
uniform sampler2D shade : hint_default_white, filter_linear, repeat_disable;
// Where the shade picture lies: its corner (x, z) and its size in meters.
uniform vec4 shade_area = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 ground_low : source_color = vec3(0.45, 0.55, 0.32);
uniform vec3 ground_high : source_color = vec3(0.6, 0.66, 0.42);
uniform float wetness = 0.0;
// 0 is sunshine, 1 is a rain cloud.
uniform float cloud = 0.0;

const vec3 SUN = vec3(-0.48, 0.76, -0.43);

// Vertex colors arrive as they were painted, not as light.
vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, vec3(lessThan(c, vec3(0.04045))));
}

float shade_at(vec3 world) {
	vec2 spot = (world.xz - shade_area.xy) / shade_area.zw;
	vec2 inside = step(vec2(0.0), spot) * step(spot, vec2(1.0));
	return mix(1.0, texture(shade, spot).r, inside.x * inside.y);
}

vec3 ground_at(vec3 world) {
	float broad = texture(noise, world.xz * 0.0021).g;
	float fine = texture(noise, world.xz * 0.013).r;
	float mixed = smoothstep(0.25, 0.75, broad * 0.65 + fine * 0.35);
	return mix(ground_low, ground_high, mixed) * (0.94 + 0.12 * fine);
}

vec3 in_daylight(vec3 color, vec3 normal, float sunlit) {
	float facing = max(dot(normal, SUN), 0.0);
	float sun = facing * mix(1.0, 0.45, 1.0 - sunlit) * (1.0 - 0.72 * cloud);
	vec3 sky = mix(vec3(0.42, 0.46, 0.53), vec3(0.44, 0.49, 0.55), cloud) * (0.8 + 0.2 * normal.y);
	// A little muted, so the cars are the brightest things in the picture.
	color = mix(color, vec3(dot(color, vec3(0.3, 0.59, 0.11))), 0.16 + 0.2 * cloud);
	return color * (sky + vec3(0.8, 0.74, 0.62) * sun);
}
