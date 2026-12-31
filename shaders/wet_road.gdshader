shader_type spatial;
#include "res://shaders/bend.gdshaderinc"
// Wet asphalt with puddles and painted lines. One mesh covers one 40 m chunk.

uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D puddle_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wetness : hint_range(0.0, 1.0) = 0.62;
uniform float lane_width = 3.6;
uniform float lanes = 4.0;
uniform float lamp_light = 0.0;       // Pools of light under the street lamps at night.
uniform float lamp_x = 11.6;

// Metres along the road. The pattern repeats every 800 m, the length of all chunks together.
instance uniform float road_offset = 0.0;

varying vec3 local;

uniform float road_width = 18.4;
uniform float chunk_length = 40.0;

void vertex() {
	// Measured before bending, so lines and puddles follow the road.
	local = vec3((UV.x - 0.5) * road_width, 0.0, (UV.y - 0.5) * chunk_length);
	bend(VERTEX, NORMAL, TANGENT);
}

// Antialiased stripe of half width w centred on zero.
float stripe(float d, float w) {
	float aa = max(fwidth(d), 0.0001);
	return clamp((w - abs(d)) / aa + 0.5, 0.0, 1.0) * clamp(2.0 * w / aa, 0.0, 1.0);
}

void fragment() {
	vec2 uv = local.xz / 8.0;
	vec3 base = texture(albedo_tex, uv).rgb;
	float grain = texture(albedo_tex, uv * 2.0).g;

	float road_half = lanes * lane_width * 0.5;
	float in_lane = (fract((local.x + road_half) / lane_width) - 0.5) * lane_width;
	// Tyres polish two tracks in each lane.
	float tracks = smoothstep(0.45, 0.0, abs(abs(in_lane) - 0.8)) * step(abs(local.x), road_half);
	base *= 1.0 - tracks * 0.18;

	// Painted lines, slightly worn.
	float from_line = abs(in_lane) - lane_width * 0.5;
	float dash = step(abs(fract((local.z + 20.0) / 10.0) - 0.5), 0.2);
	float inner = stripe(from_line, 0.075) * dash * step(abs(local.x), road_half - 1.0);
	float edge = stripe(abs(local.x) - road_half, 0.10);
	float paint = max(inner, edge) * smoothstep(0.02, 0.10, grain + 0.05);

	// Water collects in low spots, wheel tracks and along the edges.
	vec2 road = vec2(local.x, local.z - road_offset);
	float depth = mix(texture(puddle_tex, road * 13.0 / 800.0).r, texture(puddle_tex, road * 31.0 / 800.0 + 0.37).r, 0.35);
	depth += (texture(puddle_tex, road * 3.0 / 800.0 + 0.71).r - 0.5) * 0.35;
	depth += tracks * 0.05 + smoothstep(road_half - 0.6, road_half + 1.4, abs(local.x)) * 0.10;
	float level = mix(1.1, 0.36, wetness);
	float puddle = smoothstep(level, level + 0.14, depth);

	vec3 color = mix(base, vec3(0.72, 0.70, 0.64), paint * 0.9);
	ALBEDO = color * mix(1.0, 0.55, max(puddle, wetness * 0.35));
	ROUGHNESS = mix(mix(0.85, 0.05, wetness), 0.03, puddle);
	SPECULAR = 0.7;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = mix(0.16, 0.0, puddle);
	if (lamp_light > 0.0) {
		vec2 from_lamp = vec2(local.x - lamp_x + 2.5, local.z);
		float pool = exp(-from_lamp.x * from_lamp.x / 90.0 - from_lamp.y * from_lamp.y / 95.0);
		EMISSION = color * vec3(1.0, 0.74, 0.42) * pool * lamp_light * 3.5;
	}
}
