shader_type sky;

uniform sampler2D cloud_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 top_color : source_color = vec3(0.20, 0.40, 0.70);
uniform vec3 middle_color : source_color = vec3(0.55, 0.66, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.93, 0.80, 0.62);
uniform vec3 sun_color : source_color = vec3(1.0, 0.62, 0.30);
uniform vec3 cloud_dark : source_color = vec3(0.52, 0.53, 0.58);
uniform vec3 cloud_light : source_color = vec3(1.0, 0.92, 0.80);
uniform float cloud_cover = 0.5;        // 0 = clear, 1 = overcast.
uniform float sun_disc = 1.0;
uniform float stars = 0.0;

void sky() {
	vec3 dir = EYEDIR;
	float h = max(dir.y, 0.0);
	vec3 col = mix(horizon_color, middle_color, smoothstep(0.0, 0.26, h));
	col = mix(col, top_color, smoothstep(0.16, 0.75, h));
	float s = max(dot(dir, LIGHT0_DIRECTION), 0.0);
	col += sun_color * (pow(s, 5.0) * 0.22 + pow(s, 48.0) * 0.55);

	vec2 uv = dir.xz / (h + 0.16) * 0.10;
	float c = textureLod(cloud_tex, uv, 0.0).r * 0.7 + textureLod(cloud_tex, uv * 2.7 + 0.3, 0.0).r * 0.3;
	float cover = smoothstep(0.75 - cloud_cover * 0.5, 0.97 - cloud_cover * 0.5, c) * smoothstep(0.02, 0.16, dir.y);
	// Lit on the side of the sun: compare with the cloud a little further that way.
	vec2 to_sun = normalize(LIGHT0_DIRECTION.xz + vec2(0.0001)) * 0.016;
	float beyond = textureLod(cloud_tex, uv + to_sun, 0.0).r * 0.7 + textureLod(cloud_tex, (uv + to_sun) * 2.7 + 0.3, 0.0).r * 0.3;
	float bright = clamp(0.5 + (c - beyond) * 5.5, 0.0, 1.0) * 0.65 + smoothstep(0.80, 0.5, c) * 0.35;
	vec3 lit = mix(cloud_dark, cloud_light, bright + pow(s, 4.0) * 0.4);
	col = mix(col, lit, cover * 0.88);
	// Leave the sun disc out of reflections, where it would show as a hard blob.
	if (!AT_CUBEMAP_PASS) {
		col += vec3(1.0, 0.80, 0.55) * smoothstep(0.9988, 0.9993, s) * 5.0 * sun_disc * (1.0 - cover);
	}
	if (stars > 0.0) {
		vec3 cell = floor(dir * 420.0);
		float star = fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		col += vec3(0.8, 0.88, 1.0) * step(0.9982, star) * stars * smoothstep(0.05, 0.35, dir.y) * (1.0 - cover);
	}
	COLOR = col;
}
