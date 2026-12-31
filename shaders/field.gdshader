shader_type spatial;
// Grass beside the road that rises and falls with it.
#include "res://shaders/bend.gdshaderinc"

uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
instance uniform float road_offset = 0.0;

varying vec2 place;

void vertex() {
	place = vec2(VERTEX.x, VERTEX.z - road_offset);
	// The outer edge drops away, so it always meets the ground behind it.
	float out_by = max(0.0, abs(VERTEX.x - 7.2) - 80.0);
	VERTEX.y -= out_by * out_by * 0.004;
	bend(VERTEX, NORMAL, TANGENT);
}

void fragment() {
	ALBEDO = texture(grass_tex, place / 8.0).rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
