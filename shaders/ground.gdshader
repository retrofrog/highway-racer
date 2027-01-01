shader_type spatial;
// One large plane that stays under the player while the grass texture moves. Every point takes the height of the
// parts of the road nearest to it, a little lower, so the land rolls along with the road.
uniform vec4 nodes[22];

uniform sampler2D grass_tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 origin;
uniform float heading;

uniform float water = 0.0;          // 1: the sea, seen from a long bridge.
uniform sampler2D waves : repeat_enable, filter_linear_mipmap_anisotropic;

uniform vec3 low_tint : source_color = vec3(0.3, 0.4, 0.2);
uniform vec3 high_tint : source_color = vec3(0.4, 0.5, 0.2);
uniform float painted = 0.0;

varying vec2 place;

void vertex() {
	float sum = 0.0;
	float weight = 0.0;
	float nearest = 1e9;
	for (int i = 0; i < 22; i++) {
		vec2 away = VERTEX.xz - nodes[i].xz;
		float d = dot(away, away);
		float w = 1.0 / (d * d + 100.0);
		sum += nodes[i].y * w;
		weight += w;
		nearest = min(nearest, d);
	}
	VERTEX.y = sum / weight - 1.2 - 5.0 * max(water, smoothstep(140.0, 0.0, sqrt(nearest)));
	float c = cos(heading);
	float s = sin(heading);
	place = vec2(c * VERTEX.x + s * VERTEX.z, -s * VERTEX.x + c * VERTEX.z) + origin;
}

void fragment() {
	ALBEDO = mix(texture(grass_tex, place / 8.0).rgb, mix(low_tint, high_tint, smoothstep(0.42, 0.58, texture(waves, place / 160.0).r)), painted);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	if (water > 0.5) {
		float a = texture(waves, place / 31.0 + TIME * vec2(0.010, 0.006)).r;
		float b = texture(waves, place / 13.0 - TIME * vec2(0.008, 0.013)).r;
		ALBEDO = mix(vec3(0.010, 0.085, 0.13), vec3(0.03, 0.20, 0.24), a * b * 1.6);
		ROUGHNESS = 0.16 + 0.25 * b;
		SPECULAR = 0.55;
	}
}
