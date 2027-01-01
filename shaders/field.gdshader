shader_type spatial;
// Grass beside the road that rises and falls with it.
#include "res://shaders/road.gdshaderinc"

uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
instance uniform float road_offset = 0.0;

varying vec2 place;

void vertex() {
	float out_by = max(0.0, abs(VERTEX.x) - 84.0);
	VERTEX.y -= out_by * out_by * 0.004;          // The outer edge drops away, so it always meets the ground behind it.
	float x = across(CUSTOM0, VERTEX);
	place = vec2(x, VERTEX.z - road_offset);
	lay(x, VERTEX, NORMAL, TANGENT);
}

void fragment() {
	ALBEDO = texture(grass_tex, place / 8.0).rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
