shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// A mountain on the horizon, seen through kilometres of air.
uniform vec3 air : source_color = vec3(0.7, 0.8, 0.9);      // Colour of the sky low down.
uniform vec3 light : source_color = vec3(1.0);
uniform vec3 sun = vec3(0.4, 0.6, 0.3);
uniform vec3 foot : source_color = vec3(0.25, 0.35, 0.27);
uniform vec3 rocks : source_color = vec3(0.48, 0.45, 0.42);
uniform float snow_line = 2.0;       // Share of its height where snow begins.
uniform float clearness = 0.5;       // 0: lost in the haze.

varying vec3 up;
varying float high;

void vertex() {
	up = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	high = COLOR.r;
}

void fragment() {
	vec3 ground = mix(foot, rocks, smoothstep(0.35, 0.75, high + up.x * 0.06));
	ground = mix(ground, vec3(0.90, 0.94, 1.0), smoothstep(snow_line - 0.03, snow_line + 0.05, high + up.y * 0.10 - 0.06));
	vec3 lit = ground * light * (0.48 + 0.85 * max(dot(up, normalize(sun)), 0.0));
	float seen = clearness * smoothstep(-0.02, 0.35, high);          // The foot lies deepest in the haze.
	ALBEDO = mix(air, lit, seen);
}
