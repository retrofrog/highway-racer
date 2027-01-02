shader_type spatial;
// The land beside the road that rises and falls with it, and the strip between both directions.
#include "res://shaders/road.gdshaderinc"

uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 low_tint : source_color = vec3(0.3, 0.4, 0.2);      // Two colours of the land, for designed highways.
uniform vec3 high_tint : source_color = vec3(0.4, 0.5, 0.2);
uniform float painted = 0.0;                     // 1: these colours instead of the photograph of grass.
instance uniform float road_offset = 0.0;
instance uniform vec2 drop = vec2(0.0);       // How far below the road the land lies at both ends, under bridges.

uniform vec3 dirt_tint : source_color = vec3(0.45, 0.34, 0.24);

varying vec2 place;
uniform vec3 wild_tint : source_color = vec3(0.3, 0.42, 0.2);
varying float inner;                          // 1 between both roads.
varying float beside;                         // Metres past the edge of the dirt, below 0 on it.
varying float high;

float mid_at(float part, float wide, float s) {
	float from_edge = min(part, 1.0 - part) * wide;
	float turn = s * 6.2831853 / 4000.0;
	float shape = -1.0 + 2.7 * sin(turn * 9.0 + 0.7) + 1.6 * sin(turn * 23.0 + 2.0) + (0.5 + 0.5 * sin(turn * 5.0 + 1.0)) * 1.1 * sin(turn * 127.0 + 0.4) + 0.8 * sin(part * 6.2831853 + turn * 37.0);
	return smoothstep(3.0, 12.0, from_edge) * smoothstep(10.0, 34.0, wide) * shape;
}

void vertex() {
	bool middle = CUSTOM0.x > 1.5 && CUSTOM0.x < 2.5;
	float out_by = abs(VERTEX.x);
	float s = along_from + 20.0 - VERTEX.z;
	high = 0.0;
	inner = 0.0;
	if (middle) {
		// Rough land between both roads. The same as Route.mid_height() in scripts/route.gd.
		float wide = road_line(3.0, (20.0 - VERTEX.z) / 40.0) - road_line(2.0, (20.0 - VERTEX.z) / 40.0);
		high = mid_at(CUSTOM0.z, wide, s);
		NORMAL = normalize(vec3((mid_at(CUSTOM0.z - 0.02, wide, s) - mid_at(CUSTOM0.z + 0.02, wide, s)) / (0.04 * wide), 1.0, mid_at(CUSTOM0.z, wide, s + 1.0) - high));
		VERTEX.y += high;
		beside = min(CUSTOM0.z, 1.0 - CUSTOM0.z) * wide - 5.0;
		inner = 1.0;
	} else {
		beside = out_by - dirt_at(s, CUSTOM0.x < 0.5);
	}
	if (!middle) {
		bool left = CUSTOM0.x < 0.5;
		high = bank_at(out_by, s, left);
		vec2 slope = vec2(bank_at(out_by + 1.0, s, left) - high, bank_at(out_by, s + 1.0, left) - high);
		NORMAL = normalize(vec3(left ? slope.x : -slope.x, 1.0, slope.y));
		float edge = max(0.0, out_by - 84.0);
		VERTEX.y += high - edge * edge * 0.004;          // The outer edge drops away, so it always meets the ground behind it.
		VERTEX.y -= mix(drop.x, drop.y, (20.0 - VERTEX.z) / 40.0);
	}
	float x = across(CUSTOM0, VERTEX);
	place = vec2(x, VERTEX.z - road_offset);
	lay(x, VERTEX, NORMAL, TANGENT);
}

void fragment() {
	vec3 grass = texture(grass_tex, place / 8.0).rgb;
	float patches = texture(noise_tex, place * 5.0 / 800.0).r;
	float fine = texture(noise_tex, place * 31.0 / 800.0).r;
	vec3 flat_look = mix(low_tint, high_tint, smoothstep(0.42, 0.58, patches * 0.75 + fine * 0.25 + clamp(high * 0.02, -0.1, 0.15)));
	flat_look = mix(flat_look, wild_tint * (0.82 + 0.34 * smoothstep(0.35, 0.65, patches) + clamp(high * 0.035, -0.14, 0.12)), inner);
	ALBEDO = mix(grass, flat_look * (0.93 + 0.14 * fine), painted);
	// Dirt: bare and driven on, with stones, ruts along the road and an uneven end.
	float stones = texture(noise_tex, place * 90.0 / 800.0).r;
	float ruts = texture(noise_tex, vec2(place.x * 60.0, place.y * 1.5) / 800.0).r;
	vec3 dirt = dirt_tint * (0.80 + 0.30 * patches + 0.22 * (fine - 0.5) + 0.22 * (ruts - 0.5)) * (stones > 0.66 ? 1.18 : 1.0);
	ALBEDO = mix(dirt, ALBEDO, smoothstep(-0.9, 0.9, beside + (fine - 0.5) * 2.4 + (patches - 0.5) * 1.6));
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
