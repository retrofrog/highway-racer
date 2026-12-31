shader_type canvas_item;
// Streaks rushing out from the vanishing point, only near the screen edges.

uniform float strength : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.44)) * vec2(1.78, 1.0);
	float r = length(p);
	float slot = (atan(p.y, p.x) / TAU + 0.5) * 150.0;
	float id = floor(slot);
	float across = smoothstep(0.5, 0.1, abs(fract(slot) - 0.5));
	float on = step(0.72, hash(vec2(id, floor(TIME * 9.0))));
	float along = fract(r * 1.3 - TIME * 3.2 + hash(vec2(id, 3.0)));
	float streak = across * on * smoothstep(0.0, 0.5, along) * smoothstep(1.0, 0.75, along);
	COLOR = vec4(0.80, 0.90, 1.0, streak * smoothstep(0.38, 0.95, r) * strength * 0.5);
}
