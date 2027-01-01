shader_type spatial;
#include "res://shaders/road.gdshaderinc"
// Wet asphalt with puddles and painted lines. One mesh covers one 40 m chunk.

uniform sampler2D albedo_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D puddle_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wetness : hint_range(0.0, 1.0) = 0.62;
uniform float clean = 0.0;            // 1: the smooth, even asphalt of designed highways.
uniform vec3 smooth_color : source_color = vec3(0.19, 0.18, 0.22);
uniform float lamp_light = 0.0;       // Pools of light under the street lamps at night.

// Metres along the road. The pattern repeats every 800 m, the length of all chunks together.
instance uniform float road_offset = 0.0;

varying vec3 local;

varying float part;             // 0 at the left edge of this side of the road, 1 at the right.
varying float wide;
varying float oncoming;
varying float lamp_off;         // Metres from the row of street lamps.

void vertex() {
	// Measured before bending, so lines and puddles follow the road.
	float x = across(CUSTOM0, VERTEX);
	float f = (20.0 - VERTEX.z) / 40.0;
	local = vec3(x, 0.0, VERTEX.z);
	oncoming = step(2.5, CUSTOM0.x);
	part = UV.x;
	wide = oncoming > 0.5 ? road_line(4.0, f) - road_line(3.0, f) : road_line(2.0, f) - road_line(1.0, f);
	lamp_off = x - (road_info.z > 1.5 ? (road_line(2.0, f) + road_line(3.0, f)) * 0.5 : road_line(0.0, f));
	lay(x, VERTEX, NORMAL, TANGENT);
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

	float lanes = max(1.0, oncoming > 0.5 ? road_info.y : road_info.x);
	float lane_width = wide / lanes;
	float from_left = part * wide;
	float lane = clamp(floor(part * lanes), 0.0, lanes - 1.0);
	float in_lane = from_left - (lane + 0.5) * lane_width;
	bool shared = road_info.z > 0.5 && road_info.z < 1.5;      // Both directions on one road.
	float on_road = 1.0;
	// Tyres polish two tracks in each lane.
	float tracks = smoothstep(0.45, 0.0, abs(abs(in_lane) - 0.8));
	base *= 1.0 - tracks * 0.18;

	// What years of trucks leave behind: cracks filled with tar, patches, and oil along the middle of each lane.
	vec2 street = vec2(local.x, local.z - road_offset);
	float web = abs(texture(puddle_tex, street * 21.0 / 800.0 + 0.13).r - 0.5);
	float where = texture(puddle_tex, street * 5.0 / 800.0 + 0.47).r;
	float crack = (1.0 - smoothstep(0.004, 0.012, web)) * smoothstep(0.52, 0.60, where);
	float seam = 1.0 - smoothstep(0.015, 0.045, abs(abs(in_lane + 0.22 * sin(street.y * 0.11)) - lane_width * 0.5 + 0.28));
	vec2 cell = floor(vec2(lane + oncoming * 7.0, street.y / 16.0));
	float luck = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	vec2 inside = vec2(abs(in_lane) - 1.35, abs(fract(street.y / 16.0) - 0.5) * 16.0 - 2.5 - luck * 3.0);
	float from_patch = max(inside.x, inside.y);
	float patch_ = step(0.84, luck);
	base *= mix(1.0, 0.74, patch_ * (1.0 - smoothstep(-0.02, 0.02, from_patch)));
	base *= 1.0 - 0.5 * patch_ * (1.0 - smoothstep(0.02, 0.06, abs(from_patch)));
	base *= 1.0 - 0.62 * max(crack, seam * 0.6 * smoothstep(0.35, 0.55, where));
	base *= 1.0 - 0.16 * smoothstep(0.55, 0.0, abs(in_lane));
	base *= 0.86 + 0.28 * texture(puddle_tex, street * 2.0 / 800.0 + 0.21).r;

	base = mix(base, smooth_color * (0.94 + 0.10 * grain) * (1.0 - tracks * 0.06), clean);
	crack *= 1.0 - clean;
	// Painted lines, slightly worn.
	float from_line = abs(in_lane) - lane_width * 0.5;
	float dash = step(abs(fract((local.z + 20.0) / 10.0) - 0.5), 0.2);
	float border = min(from_left, wide - from_left);           // To the nearest edge of this side.
	float inner = stripe(from_line, mix(0.06, 0.085, clean)) * dash * step(1.0, border);
	// The line between the directions is yellow, dashed on the straight, solid and double where nobody may overtake.
	float to_centre = oncoming > 0.5 ? from_left : wide - from_left;
	float tight = smoothstep(0.006, 0.010, abs(bend_near(20.0 - local.z)));
	float centre = shared ? max(stripe(to_centre - 0.13, 0.055) * tight, stripe(to_centre, 0.06) * dash * (1.0 - tight)) : 0.0;
	float outer = (oncoming > 0.5) ? wide - from_left : from_left;
	float edge = max(stripe(outer - 0.18, 0.06), shared ? 0.0 : stripe(wide - outer - 0.18, 0.06));
	float paint = max(max(inner, edge), centre) * smoothstep(0.02, 0.10, grain + 0.05) * (1.0 - 0.75 * crack) * mix(0.70 + 0.30 * smoothstep(0.38, 0.52, where), 1.0, clean);

	// Water collects in low spots, wheel tracks and along the edges.
	vec2 road = vec2(local.x, local.z - road_offset);
	float depth = mix(texture(puddle_tex, road * 13.0 / 800.0).r, texture(puddle_tex, road * 31.0 / 800.0 + 0.37).r, 0.35);
	depth += (texture(puddle_tex, road * 3.0 / 800.0 + 0.71).r - 0.5) * 0.35;
	depth += tracks * 0.05 + smoothstep(0.9, 0.0, border) * 0.10;
	float level = mix(1.1, 0.36, wetness);
	float puddle = smoothstep(level, level + 0.14, depth);

	vec3 color = mix(base, mix(vec3(0.72, 0.70, 0.64), vec3(0.78, 0.50, 0.06), step(0.01, centre)), paint * 0.9);
	ALBEDO = color * mix(1.0, 0.55, max(puddle, wetness * 0.35));
	ROUGHNESS = mix(mix(0.85, 0.05, wetness), 0.03, puddle);
	SPECULAR = 0.7;
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = mix(0.16, 0.0, puddle) * (1.0 - 0.75 * clean);
	// Cat-eyes between the dashes light up in the headlights.
	float along = fract((local.z + 15.0) / 10.0) - 0.5;
	float stud = (1.0 - smoothstep(0.05, 0.07, abs(from_line))) * (1.0 - smoothstep(0.004, 0.007, abs(along))) * step(1.0, border);
	ALBEDO = mix(ALBEDO, vec3(0.75, 0.72, 0.62), stud);
	EMISSION = vec3(1.0, 0.80, 0.45) * stud * min(lamp_light, 1.5) * 1.6;
	if (lamp_light > 0.0) {
		vec2 from_lamp = vec2(lamp_off, local.z);
		float pool = exp(-from_lamp.x * from_lamp.x / 90.0 - from_lamp.y * from_lamp.y / 95.0);
		EMISSION += color * vec3(1.0, 0.74, 0.42) * pool * lamp_light * 3.5;
	}
}
