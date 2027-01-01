shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// The glare round the lamps of a car at night. Four squares that always face you: white in front, red behind.
// The corner is in UV, where the lamp points is in the normal, its colour in the vertices.

varying float seen;
varying vec2 corner;

void vertex() {
	corner = UV * 2.0 - 1.0;
	vec3 lamp = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 points = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float away = length(lamp);
	float facing = max(0.0, dot(points, -lamp / away));
	seen = pow(facing, 3.0) * smoothstep(2.0, 9.0, away);
	float size = 0.24 + away * 0.0085;
	lamp *= 1.0 - 0.35 / max(away, 1.0);
	lamp.xy += corner * size;
	POSITION = PROJECTION_MATRIX * vec4(lamp, 1.0);
}

void fragment() {
	float d = length(corner);
	float core = exp(-d * d * 26.0);
	float ring = max(0.0, 1.0 - d) * max(0.0, 1.0 - d) * 0.22;
	float streak = exp(-abs(corner.y) * 26.0) * max(0.0, 1.0 - abs(corner.x)) * 0.20;
	ALBEDO = COLOR.rgb * (core + ring + streak) * seen * 2.4;
}
