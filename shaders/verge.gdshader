shader_type spatial;
// The emergency lane beside the lanes: older, darker asphalt with dust along its outer edge.
#include "res://shaders/road.gdshaderinc"

uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
instance uniform float road_offset = 0.0;

uniform float clean = 0.0;
uniform vec3 smooth_color : source_color = vec3(0.17, 0.16, 0.20);

varying vec3 flat_place;
varying float out_by;                // Metres from the lanes.

void vertex() {
	float x = across(CUSTOM0, VERTEX);
	flat_place = vec3(x, 0.0, VERTEX.z);
	float f = (20.0 - VERTEX.z) / 40.0;
	out_by = x < 0.0 && CUSTOM0.x < 2.5 ? road_line(1.0, f) - x : x - road_line(road_info.y > 0.5 ? 4.0 : 2.0, f);
	lay(x, VERTEX, NORMAL, TANGENT);
}

void fragment() {
	vec2 place = vec2(flat_place.x, flat_place.z - road_offset);
	float patches = texture(noise_tex, place * 13.0 / 800.0).r;
	float fine = texture(noise_tex, place * 100.0 / 800.0).r;
	vec3 tar = texture(albedo_tex, flat_place.xz / 8.0).rgb * (0.66 + 0.30 * patches);
	float dust = smoothstep(1.6, 3.2, out_by + (patches - 0.5) * 1.4 + (fine - 0.5) * 0.5) * 0.55;
	ALBEDO = mix(mix(tar, vec3(0.34, 0.29, 0.22) * (0.7 + 0.6 * fine), dust), smooth_color * (0.90 + 0.12 * fine), clean);
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
}
