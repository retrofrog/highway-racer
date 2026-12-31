shader_type spatial;
// Off-road strip beside the asphalt: packed dirt near the road, grass further out, with tyre ruts.
#include "res://shaders/bend.gdshaderinc"

uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float road_edge = 10.0;      // Distance of the asphalt edge from the middle of the road.
instance uniform float road_offset = 0.0;

varying vec3 flat_place;

void vertex() {
	flat_place = VERTEX;
	bend(VERTEX, NORMAL, TANGENT);
}

void fragment() {
	vec2 place = vec2(flat_place.x, flat_place.z - road_offset);
	float out_by = abs(flat_place.x) - road_edge;
	float patches = texture(noise_tex, place * 13.0 / 800.0).r;
	float fine = texture(noise_tex, place * 100.0 / 800.0).r;
	float grassy = smoothstep(0.35, 0.75, out_by * 0.10 + (patches - 0.5) * 1.6 + (fine - 0.5) * 0.5 + 0.12);
	vec3 dirt = mix(vec3(0.27, 0.19, 0.12), vec3(0.42, 0.32, 0.21), fine) * (0.8 + 0.4 * patches);
	float ruts = smoothstep(0.35, 0.0, abs(abs(out_by - 2.6 - patches) - 0.85));
	dirt *= 1.0 - 0.25 * ruts;
	ALBEDO = mix(dirt, texture(grass_tex, place / 8.0).rgb, grassy);
	ROUGHNESS = 0.97;
	SPECULAR = 0.15;
}
