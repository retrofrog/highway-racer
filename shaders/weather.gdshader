shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;
// Rain, snow, ash, sand, petals and leaves. Every speck lives in a box that stays with the car: what leaves
// the box at one end comes back in at the other, so the air is equally full at any speed.

uniform vec3 box = vec3(26.0, 14.0, 46.0);
uniform vec3 centre = vec3(0.0, 5.0, -13.0);
uniform vec3 offset = vec3(0.0);                 // How far the air has moved past the car, in boxes.
uniform vec3 streak = vec3(0.0, -0.2, 0.0);      // How far a speck moves while the eye holds one picture.
uniform float width = 0.016;
uniform float size = 0.12;                       // Never shorter than this.
uniform float sway = 0.0;                        // Metres that light things wander sideways.
uniform float flutter = 0.0;                     // 1: flat things that tumble.
uniform float roundness = 0.0;                   // 0: a streak. 1: a flake.
uniform float embers = 0.0;                      // Share of specks that glow.
uniform float clock = 0.0;
uniform vec4 tint : source_color = vec4(0.80, 0.86, 0.94, 0.34);
uniform vec4 tint_other : source_color = vec4(0.80, 0.86, 0.94, 0.34);
uniform vec3 lamp = vec3(0.0);                   // Headlights at night light up what falls in front of the car.
uniform mat4 car;                                // From the world into the car.
uniform vec3 cabin = vec3(1.0, 0.8, 2.4);        // Half the size of the car. Nothing is drawn inside it.
uniform vec2 roof = vec2(1000.0, 1000.0);        // A tunnel from here to there, in metres ahead of the car. Nothing falls inside it.

varying vec3 in_car;
varying vec4 shade;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	vec3 cell = fract(seed.xyz + offset);
	vec3 place = (cell - 0.5) * box + centre;
	float phase = seed.w * 6.2832;
	place.x += sin(clock * (0.7 + seed.w) + phase * 7.0) * sway;
	place.z += cos(clock * (0.5 + 0.8 * seed.w) + phase * 3.0) * sway * 0.6;
	vec3 turn = vec3(sin(clock * (2.0 + 3.0 * seed.w) + phase * 5.0), cos(clock * (1.7 + 2.0 * seed.w) + phase * 9.0), sin(clock * (1.3 + seed.w) + phase * 2.0));
	vec3 move = streak + turn * size * flutter;
	float reach = max(length(move), size);
	vec3 along = normalize(mat3(MODEL_MATRIX) * (move + vec3(0.0, -1e-5, 0.0)));
	vec3 world = (MODEL_MATRIX * vec4(place, 1.0)).xyz;
	vec3 to_eye = CAMERA_POSITION_WORLD - world;
	float away = length(to_eye);
	vec3 side = normalize(cross(along, to_eye) + vec3(1e-6, 0.0, 0.0));
	float wide = width * mix(1.0, 0.3 + 0.7 * abs(turn.y), flutter);
	// Far away a speck is thinner than a dot on the screen. It is drawn one dot wide and fainter instead, so it does not flicker.
	float thin = away * 0.0011;
	float drawn = max(wide, thin);
	vec2 corner = UV - 0.5;
	VERTEX = world + along * (corner.y * reach) + side * (corner.x * drawn);
	in_car = (car * vec4(VERTEX, 1.0)).xyz;
	vec3 here = (car * vec4(world, 1.0)).xyz;
	float ahead = -here.z;
	float beam = smoothstep(2.5, 7.0, ahead) * smoothstep(80.0, 14.0, ahead) * smoothstep(1.0, 0.25, abs(here.x) / (1.3 + 0.27 * ahead)) * smoothstep(7.0, 1.5, here.y);
	vec3 edge = smoothstep(vec3(0.0), vec3(0.09), cell) * smoothstep(vec3(1.0), vec3(0.91), cell);
	shade = mix(tint, tint_other, step(0.5, fract(seed.w * 17.0)));
	shade.rgb *= 0.85 + 0.3 * fract(seed.w * 53.0);
	shade.rgb += lamp * beam;
	if (fract(seed.w * 31.0) < embers) {
		shade = vec4(vec3(1.0, 0.42, 0.10) * (1.2 + sin(clock * 6.0 + phase * 11.0)), 1.0);
	}
	shade.a *= edge.x * edge.z * smoothstep(0.5, 1.8, away) * wide / drawn * (1.0 - step(roof.x, -place.z) * step(-place.z, roof.y));
}

void fragment() {
	if (all(lessThan(abs(in_car - vec3(0.0, cabin.y, 0.0)), cabin))) {
		discard;
	}
	vec2 spot = UV * 2.0 - 1.0;
	float soft = mix((1.0 - spot.x * spot.x) * (1.0 - spot.y * spot.y), smoothstep(1.0, 0.45, length(spot)), roundness);
	ALBEDO = shade.rgb;
	ALPHA = clamp(shade.a * soft, 0.0, 1.0);
}
