shader_type sky;
// Night sky: a glow along the horizon, fading up to stars, with cloud cover when it rains.


uniform vec3 high : source_color = vec3(0.02, 0.03, 0.07);
uniform vec3 low : source_color = vec3(0.12, 0.17, 0.28);
uniform vec3 glow : source_color = vec3(0.5, 0.25, 0.1);
uniform float cloud = 0.0;

void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 shown = mix(low, high, 1.0 - exp(-up * 4.5));
	shown += glow * 0.22 * exp(-up * 14.0);
	// Stars sit in a grid on the view direction, one in a few cells.
	vec3 grid = EYEDIR * 90.0;
	vec3 cell = floor(grid);
	float pick = fract(sin(dot(cell, vec3(12.99, 78.23, 37.72))) * 43758.5);
	float dot_size = length(fract(grid) - 0.5);
	float star = step(0.985, pick) * smoothstep(0.22, 0.05, dot_size) * smoothstep(0.05, 0.35, up);
	shown += vec3(0.75, 0.82, 1.0) * star * (1.0 - cloud) * fract(pick * 731.0);
	COLOR = mix(shown, low * 0.75, cloud * 0.6);
}
