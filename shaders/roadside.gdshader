shader_type spatial;
// Plain material for kerbs, hedges, poles and cables that follow the road.
#include "res://shaders/bend.gdshaderinc"

uniform vec3 color : source_color = vec3(0.5);
uniform float roughness = 0.8;
uniform float metallic = 0.0;
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_strength = 0.0;

void vertex() {
	bend(VERTEX, NORMAL, TANGENT);
}

void fragment() {
	ALBEDO = color;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	EMISSION = glow * glow_strength;
}
