shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Blades of grass beside the road. One mesh per stretch; they bend with the road, sway a little, and sink into the
// ground before they are too far away to matter.
#include "res://shaders/road.gdshaderinc"

uniform float reach = 95.0;
uniform vec3 tint : source_color = vec3(0.0);       // Not black: the colour of the blades on a designed highway.

varying float tip;
varying float kind;

void vertex() {
	tip = UV.y;
	kind = UV.x;
	float low = VERTEX.y;
	VERTEX.y += bank_at(abs(VERTEX.x), along_from + 20.0 - VERTEX.z, CUSTOM0.x < 0.5);
	float x = across(CUSTOM0, VERTEX);
	lay(x, VERTEX, NORMAL, TANGENT);
	vec3 seen = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float near = 1.0 - smoothstep(reach * 0.55, reach, length(seen));
	VERTEX.y -= low * (1.0 - near) + (1.0 - near) * 0.05;
	float sway = sin(TIME * 2.1 + VERTEX.x * 1.7 + VERTEX.z * 0.9 + kind * 6.0);
	VERTEX.x += sway * 0.05 * tip * tip;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec3 root = mix(vec3(0.050, 0.075, 0.018), vec3(0.085, 0.085, 0.025), kind);
	vec3 top = mix(vec3(0.120, 0.190, 0.045), vec3(0.24, 0.225, 0.095), kind * kind);
	if (tint.r + tint.g > 0.01) {
		root = tint * 0.72;
		top = tint * (1.0 + 0.25 * kind);
	}
	ALBEDO = mix(root, top, tip);
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	BACKLIGHT = vec3(0.10, 0.14, 0.03) * tip;
}
