shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_test_disabled, depth_draw_never, cull_disabled;
// Smears every pixel along the way it really moved on screen: near things a lot, the horizon not at all.
// The player's own car (or cockpit) moves with the camera, so it stays sharp.

uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 step_back;          // How far the world moved past during the exposure, in camera space.
uniform float turn;              // How far the camera turned during the exposure, in radians.
uniform mat4 to_car;             // Camera space to the car's own space.
uniform float tall = 1.7;         // Height of the car and its cockpit.
uniform float most = 0.045;       // Longest smear, as a share of the screen.

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

vec3 view_place(vec2 uv, mat4 inv_projection) {
	vec4 p = inv_projection * vec4(uv * 2.0 - 1.0, texture(depth_tex, uv).r, 1.0);
	return p.xyz / p.w;
}

bool own_car(vec3 view) {
	vec3 p = (to_car * vec4(view, 1.0)).xyz;
	return abs(p.x) < 1.18 && p.z > -2.6 && p.z < 3.6 && p.y > 0.05 && p.y < tall;
}

void fragment() {
	vec3 here = view_place(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec4 sharp = textureLod(screen_tex, SCREEN_UV, 0.0);
	vec2 smear = vec2(0.0);
	if (!own_car(here)) {
		vec3 before = here - step_back;
		before.x += before.z * turn;
		before.z = min(before.z, -0.3);
		vec4 q = PROJECTION_MATRIX * vec4(before, 1.0);
		smear = (q.xy / q.w) * 0.5 + 0.5 - SCREEN_UV;
		float size = length(smear);
		smear *= min(1.0, most / max(size, 0.0001));
	}
	if (length(smear) < 0.0015) {
		discard;      // Nothing to smear: the far distance, the sky and the own car.
	}
	vec3 sum = sharp.rgb;
	float count = 1.0;
	// Evenly spread noise, so the smear is smooth instead of grainy.
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	for (int i = 1; i <= 8; i++) {
		vec2 uv = SCREEN_UV + smear * (float(i) + jitter) / 8.0;
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			continue;
		}
		if (own_car(view_place(uv, INV_PROJECTION_MATRIX))) {
			continue;
		}
		sum += textureLod(screen_tex, uv, 0.0).rgb;
		count += 1.0;
	}
	ALBEDO = sum / count;
	ALPHA = clamp(length(smear) * 700.0, 0.0, 1.0);
}
