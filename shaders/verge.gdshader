shader_type spatial;
// Off-road strip beside the asphalt: packed dirt near the road, grass further out, with tyre ruts.
#include "res://shaders/road.gdshaderinc"

uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
instance uniform float road_offset = 0.0;

varying vec3 flat_place;

varying float out_by;                // Metres from the edge of the asphalt.
varying float paved;                 // 1 in town, where there is a gutter instead of a shoulder.

void vertex() {
	float x = across(CUSTOM0, VERTEX);
	flat_place = vec3(x, 0.0, VERTEX.z);
	float f = (20.0 - VERTEX.z) / 40.0;
	out_by = x < 0.0 && CUSTOM0.x < 2.5 ? road_line(1.0, f) - x : x - road_line(4.0, f);
	paved = float(int(road_info.w + 0.5) >> 3 & 1);
	lay(x, VERTEX, NORMAL, TANGENT);
}

void fragment() {
	vec2 place = vec2(flat_place.x, flat_place.z - road_offset);
	float patches = texture(noise_tex, place * 13.0 / 800.0).r;
	float fine = texture(noise_tex, place * 100.0 / 800.0).r;
	float grassy = smoothstep(0.35, 0.75, out_by * 0.28 + (patches - 0.5) * 1.6 + (fine - 0.5) * 0.5 + 0.12);
	vec3 dirt = mix(vec3(0.27, 0.19, 0.12), vec3(0.42, 0.32, 0.21), fine) * (0.8 + 0.4 * patches);
	float ruts = smoothstep(0.35, 0.0, abs(out_by - 0.8 - patches * 0.6));
	dirt *= 1.0 - 0.25 * ruts;
	vec3 gutter = vec3(0.30, 0.29, 0.27) * (0.75 + 0.5 * fine);
	dirt = mix(dirt, gutter, paved);
	grassy *= 1.0 - paved;
	ALBEDO = mix(dirt, texture(grass_tex, place / 8.0).rgb, grassy);
	ROUGHNESS = 0.97;
	SPECULAR = 0.15;
}
