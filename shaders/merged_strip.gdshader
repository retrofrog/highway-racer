shader_type spatial;
render_mode cull_back;
// Kerbs, hedges, poles, cables and posts of one stretch of road in one piece, bent with it. See merged.gdshader.
#include "res://shaders/road.gdshaderinc"

void vertex() {
	float x = across(CUSTOM0, VERTEX);
	lay(x, VERTEX, NORMAL, TANGENT);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = clamp(UV.y, 0.05, 1.0);
	EMISSION = COLOR.rgb * UV.x * 10.0;
}
