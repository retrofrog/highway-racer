shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// A mountain on the horizon, seen through kilometres of air.
uniform vec3 air : source_color = vec3(0.7, 0.8, 0.9);      // Colour of the sky low down.
uniform vec3 light : source_color = vec3(1.0);
uniform vec3 sun = vec3(0.4, 0.6, 0.3);
uniform float clearness = 0.5;       // 0: lost in the haze.

varying vec3 up;
varying float high;

void vertex() {
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	high = COLOR.r;
}

void fragment() {
	vec3 forest = vec3(0.05, 0.10, 0.06);
	vec3 rock = vec3(0.20, 0.17, 0.15);
	vec3 ground = mix(forest, rock, smoothstep(0.55, 0.80, high));
	vec3 lit = ground * light * (0.35 + 0.9 * max(dot(up, normalize(sun)), 0.0));
	float seen = clearness * smoothstep(-0.02, 0.35, high);          // The foot lies deepest in the haze.
	ALBEDO = mix(air, lit, seen);
}
