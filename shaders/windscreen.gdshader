shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Water and snow on the windscreen. The water is a height field: drops that land with a small splash, drops that
// run along the glass and leave a trail, and a fine mist that blurs the view. The slope of that field bends the
// view, as real drops do. One large wiper reaches the whole glass: water is only there if it came after the
// blade last passed that place.
// UV is in metres: x from the middle of the glass, y up the glass from its lower edge.

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float clock = 0.0;
uniform float rate = 0.0;            // Share of places where something lands.
uniform float wet_for = 0.0;         // Seconds since it began to land.
uniform float dry_for = 1000.0;      // Seconds since it stopped. 0 while it lands.
uniform float wetness = 0.0;         // Water that is there to run and to mist: rises in rain, dries afterwards.
uniform float run = 0.0;             // Metres the running drops have moved.
uniform float run_way = 1.0;         // 1: the wind pushes them up. -1: they run down.
uniform float snow = 0.0;            // 1: what lands is a flake that melts.
uniform vec3 speck : source_color = vec3(0.95, 0.97, 1.0);
uniform float light = 1.0;
uniform float wipe = 0.0;            // Where the wiper is in its sweep, 0 to 1. 0 is parked.
uniform float period = 1.5;          // Seconds for one sweep across and back.
uniform float idle = 1000.0;         // Seconds since it last parked.
uniform float wiper_on = 1.0;        // 0: a side window. Nothing wipes it.

const vec2 PIVOT = vec2(0.0, -0.05); // Under the middle of the glass.
const float BLADE = 0.95;            // Metres of rubber. The arm slides out towards the corners, so the blade reaches them.

vec3 hash3(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.xxy + q.yzz) * q.zyx);
}

// How far the tip of the blade is from the pivot when the wiper points this way: just inside the rim of the glass.
float reach(float way) {
	float s = max(sin(way), 0.001);
	return min(min(0.994 / s, 0.7843 / (abs(cos(way)) + 0.1854 * s)) - 0.012, 1.16);      // The same sums as Windscreen.reach().
}

// Seconds since the blade last passed here. 1000 where it never comes.
float wiped(vec2 p) {
	vec2 d = p - PIVOT;
	float way = atan(d.y, d.x);
	float far = length(d);
	float tip = reach(way);
	if (far > tip || far < tip - BLADE) {
		return 1000.0;
	}
	float out_at = acos(clamp(2.0 * way / PI - 1.0, -1.0, 1.0)) / TAU;
	return min(fract(wipe - out_at), fract(wipe - (1.0 - out_at))) * period + idle;
}

// x: the wiper itself. y: the water it pushes along in front of its rubber.
vec2 wiper(vec2 p) {
	vec2 d = p - PIVOT;
	float now = PI * (0.5 + 0.5 * cos(wipe * TAU));
	vec2 along = vec2(cos(now), sin(now));
	float tip = reach(now);
	float on_blade = clamp(dot(d, along), tip - BLADE, tip);
	float rubber = length(d - along * on_blade);
	float arm = length(d - along * clamp(dot(d, along), 0.0, tip - BLADE * 0.45));
	float body = max(max(smoothstep(0.0115, 0.0085, rubber), smoothstep(0.0065, 0.0045, arm)), smoothstep(0.024, 0.020, length(d)));
	float ahead = dot(d - along * on_blade, vec2(-along.y, along.x)) * (wipe < 0.5 ? -1.0 : 1.0);
	float bead = smoothstep(0.010, 0.016, ahead) * smoothstep(0.034, 0.020, ahead) * step(0.001, idle < 0.001 ? 1.0 : 0.0) * step(abs(dot(d, along) - on_blade), 0.001);
	return vec2(body, bead);
}

// Water that has landed and stays where it is. x: height. y: how much of it is still snow.
vec2 landed(vec2 p, float cell, float life, float since) {
	vec2 id = floor(p / cell);
	vec2 f = fract(p / cell) - 0.5;
	vec3 h = hash3(id);
	float age = fract(clock / life + h.z) * life;
	float there = step(fract(h.z * 7.3 + h.x), rate) * step(age, min(since, wet_for)) * step(dry_for, age);
	float old = age / life;
	vec2 d = f - (h.xy - 0.5) * 0.3;
	float far = length(d);
	float turn = atan(d.y, d.x);
	// No drop is round: the edge wanders. It dries in the wind, and a flake is larger before it melts.
	float r = (0.13 + 0.15 * fract(h.x * 13.7)) * (1.0 - 0.45 * old) * (1.0 + 0.10 * sin(turn * 3.0 + h.y * 20.0) + 0.06 * sin(turn * 5.0 + h.x * 31.0));
	r *= 1.0 + 0.45 * snow * (1.0 - smoothstep(0.0, 0.4, old));
	float body = smoothstep(r, r * 0.25, far);
	// It lands with a splash: a ring that runs outwards for a moment.
	float burst = 1.0 - smoothstep(0.0, 0.14, age);
	float ring = burst * (1.0 - snow) * smoothstep(0.045, 0.0, abs(far - r * (1.0 + 0.9 * (1.0 - burst)))) * smoothstep(0.5, 0.42, max(abs(f.x), abs(f.y)));
	return vec2(max(body, 0.55 * ring) * there, body * there * snow * (1.0 - smoothstep(0.1, 0.6, old)));
}

// Drops that run along the glass. x: height. y: the wet trail behind them, which clears the mist.
vec2 runners(vec2 p, float scale) {
	vec2 cell = vec2(0.058, 0.34) / scale;
	float column = floor(p.x / cell.x);
	vec3 c = hash3(vec2(column, 3.0 + scale));
	float y = (p.y - run * (0.55 + 0.9 * c.x)) * run_way + c.y * cell.y;
	float row = floor(y / cell.y);
	vec3 h = hash3(vec2(column, row + 17.0 * scale));
	vec2 f = vec2(fract(p.x / cell.x) - 0.5, fract(y / cell.y) - 0.5) * cell;
	float head = 0.0125 / scale * (0.6 + 0.6 * h.y);
	float wander = (h.x - 0.5) * 0.024 / scale + 0.0035 / scale * sin(y * 50.0 * scale + h.z * 6.0);
	vec2 d = f - vec2(wander, 0.09 / scale);
	float there = step(h.z, 0.22 + 0.5 * rate);
	float drop = smoothstep(head, head * 0.2, length(d * vec2(1.0, 0.8)));
	float behind = -d.y;
	float fade = step(0.0, behind) * smoothstep(cell.y * 0.6, 0.0, behind);
	float path = smoothstep(head * 0.75, head * 0.3, abs(d.x)) * fade;
	// What a running drop leaves behind: small beads along its path.
	float beads = smoothstep(head * 0.45, head * 0.1, length(vec2(d.x, fract(behind / (head * 2.6) + h.x) * head * 2.6 - head * 1.3))) * fade * step(head, behind);
	return vec2(max(drop, 0.7 * beads), path) * there;
}

// x: height of the water. y: snow. z: wet trail.
vec3 water(vec2 p, float since) {
	vec2 large = landed(p, 0.054, 1.5, since);
	vec2 small = landed(p + 7.31, 0.027, 1.0, since);
	small *= 1.0 - 0.8 * snow;                       // Snow lands as flakes, not as a fine spray.
	float flowing = wetness * smoothstep(0.05, 0.7, since);
	vec2 one = runners(p, 1.0) * flowing;
	vec2 two = runners(p + 3.17, 1.8) * flowing;
	return vec3(max(max(large.x, small.x), max(one.x, two.x)), max(large.y, small.y), max(one.y, two.y));
}

void fragment() {
	vec2 p = UV;
	float since = wiper_on > 0.5 ? wiped(p) : 1000.0;
	vec2 arm = wiper_on > 0.5 ? wiper(p) : vec2(0.0);
	vec3 here = water(p, since);
	float step_ = 0.0012;
	float height = max(here.x, 0.8 * arm.y);
	vec2 slope = vec2(max(water(p + vec2(step_, 0.0), since).x, 0.8 * arm.y), max(water(p + vec2(0.0, step_), since).x, 0.8 * arm.y)) - height;
	float drop = smoothstep(0.06, 0.32, height);
	// Between the drops a fine spray gathers and blurs the view, until the blade or a running drop clears it.
	float mist = wetness * smoothstep(0.0, 1.8, since) * (1.0 - here.z) * (1.0 - 0.5 * snow);
	vec2 bent = SCREEN_UV + vec2(slope.x, -slope.y) * vec2(0.05, 0.075);
	vec3 seen = textureLod(screen, bent, mix(3.0 * mist, 0.5, drop)).rgb;
	// A drop is a lens: its upper edge shows the sky and its lower edge is in its own shade.
	float lit = dot(slope, vec2(-2.5, 3.5));
	seen = seen * (1.0 + 0.10 * drop - 0.30 * drop * clamp(-lit, 0.0, 1.0)) + light * 0.34 * drop * clamp(lit, 0.0, 1.0);
	seen = mix(seen, speck * light, here.y * 0.92);
	ALBEDO = mix(seen, vec3(0.012), arm.x);
	ALPHA = max(max(drop, here.y), max(0.74 * mist, arm.x));
}
