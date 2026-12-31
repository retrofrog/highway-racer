shader_type spatial;
// One large plane that stays under the player while the grass texture moves.

uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 origin;
uniform float heading;

varying vec2 place;

void vertex() {
	float c = cos(heading);
	float s = sin(heading);
	place = vec2(c * VERTEX.x + s * VERTEX.z, -s * VERTEX.x + c * VERTEX.z) + origin;
}

void fragment() {
	ALBEDO = texture(grass_tex, place / 8.0).rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
