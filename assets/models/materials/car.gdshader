shader_type spatial;
// The race car. One draw call per car: the paint slot in UV.x picks which team
// colour tints a surface, and the wheel number in UV2.x spins and steers wheels.
render_mode diffuse_burley, specular_schlick_ggx, shadows_disabled;

instance uniform vec4 primary : source_color = vec4(0.85, 0.87, 0.9, 1.0);
instance uniform vec4 secondary : source_color = vec4(0.12, 0.14, 0.18, 1.0);
instance uniform vec4 ribbon : source_color = vec4(0.1, 0.8, 1.0, 1.0);
instance uniform vec4 tire_band : source_color = vec4(1.0, 1.0, 1.0, 1.0);
// Radians. Wheel spin wraps at TAU; steer is positive to the right.
instance uniform float wheel_spin = 0.0;
instance uniform float steer = 0.0;
// Bits 1, 2, 4, 8 hide the front left, front right, rear left, rear right wheel.
instance uniform int wheels_off = 0;

uniform float glow_strength = 1.7;

varying flat int slot;

// Wheel centres in Godot axes. Keep in step with WHEELS in tools/blender/build_car.py.
const vec3 WHEEL[4] = vec3[4](vec3(-0.80, 0.34, -1.55), vec3(0.80, 0.34, -1.55),
		vec3(-0.78, 0.36, 1.60), vec3(0.78, 0.36, 1.60));

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, vec3(lessThan(c, vec3(0.04045))));
}

void vertex() {
	slot = int(UV.x + 0.5);
	int wheel = int(UV2.x + 0.5) - 1;
	if (wheel >= 0) {
		vec3 centre = WHEEL[wheel];
		vec3 p = VERTEX - centre;
		float c = cos(wheel_spin);
		float s = sin(wheel_spin);
		mat3 spin = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, c, -s), vec3(0.0, s, c));
		p = spin * p;
		NORMAL = spin * NORMAL;
		if (wheel < 2) {
			float cs = cos(steer);
			float ss = sin(steer);
			mat3 turn = mat3(vec3(cs, 0.0, ss), vec3(0.0, 1.0, 0.0), vec3(-ss, 0.0, cs));
			p = turn * p;
			NORMAL = turn * NORMAL;
		}
		VERTEX = centre + p * (((wheels_off >> wheel) & 1) == 1 ? 0.0 : 1.0);
	}
	COLOR.rgb = to_linear(COLOR.rgb);
}

void fragment() {
	vec3 base = COLOR.rgb;
	float rough = 0.55;
	if (slot == 0) {
		base *= primary.rgb;
		rough = 0.28;
	} else if (slot == 1) {
		base *= secondary.rgb;
		rough = 0.32;
	} else if (slot == 2) {
		base *= ribbon.rgb;
	} else if (slot == 4) {
		// Deepened, because these thin glowing rings wash out to white
		base *= pow(tire_band.rgb, vec3(2.2));
	}
	// Glowing parts ignore the scene's light, so ribbon colours stay true.
	ALBEDO = base * (1.0 - COLOR.a);
	ROUGHNESS = rough;
	SPECULAR = 0.5;
	EMISSION = base * COLOR.a * glow_strength;
}
