// Lays a straight piece of 40 m (z from +20 at its start to -20 at its end) along the real road.
// Six lines run along every piece: outer edge, our lanes from and to, oncoming lanes from and to, outer edge. Each
// vertex belongs to one of them, or to a spot between two: CUSTOM0 = (line, other line, how far between, part).
// Its own x is added to that, in metres. So one mesh fits a mountain road as well as a boulevard.
// Must match Route.arc() in scripts/route.gd.
instance uniform vec4 bends = vec4(0.0);          // Sharpness in radians per metre at 0, 10, 20 and 30 m.
instance uniform float bend_end = 0.0;            // And at 40 m.
instance uniform vec2 grade = vec2(0.0);          // Slope at both ends, up is positive.
instance uniform vec3 left_from = vec3(-8.0, -5.0, 5.0);
instance uniform vec3 right_from = vec3(7.0, 17.0, 19.0);
instance uniform vec3 left_to = vec3(-8.0, -5.0, 5.0);
instance uniform vec3 right_to = vec3(7.0, 17.0, 19.0);
instance uniform vec4 road_info = vec4(3.0, 3.0, 2.0, 1.0);   // Our lanes, oncoming lanes, kind, parts that are there.

instance uniform vec4 room_left = vec4(112.0);     // How far the land may reach at 0, 10, 20 and 30 m.
instance uniform vec4 room_right = vec4(112.0);
instance uniform vec2 room_end = vec2(112.0);      // And at 40 m, left and right.

// Designed highways run through rolling land: height beside the road, as base, rolling, and where it starts and is full.
// Must match Highway.bank_height() in scripts/highway.gd.
uniform vec4 bank_left = vec4(0.0);
uniform vec4 bank_right = vec4(0.0);
instance uniform float along_from = 0.0;           // Metres along the road where this piece starts; repeats every 4000.

instance uniform vec4 dirt_wide = vec4(0.0);       // Metres of open dirt at both ends, left and then right. Behind it the land rises.

float dirt_at(float s, bool left) {
	float f = clamp((s - along_from) / 40.0, 0.0, 1.0);
	return left ? mix(dirt_wide.x, dirt_wide.y, f) : mix(dirt_wide.z, dirt_wide.w, f);
}

float bank_at(float out_by, float s, bool left) {
	vec4 b = left ? bank_left : bank_right;
	float dirt = dirt_at(s, left);
	b.z = max(b.z, dirt + 0.5);
	b.w = max(b.w, b.z + 8.0);
	float turn = s * 6.2831853 / 4000.0;
	float side = left ? 0.0 : 2.4;
	float roll = 0.55 * sin(turn * 7.0 + side) + 0.30 * sin(turn * 13.0 + out_by * 0.03 + side * 2.0) + 0.15 * sin(turn * 29.0 - out_by * 0.06);
	return 0.75 * smoothstep(dirt + 0.3, dirt + 3.2, out_by) + smoothstep(b.z, b.w, out_by) * (b.x + b.y * roll);
}

float between(vec4 a, float last, float u) {
	float k = clamp(u / 10.0, 0.0, 4.0);
	return k < 1.0 ? mix(a.x, a.y, k) : k < 2.0 ? mix(a.y, a.z, k - 1.0) : k < 3.0 ? mix(a.z, a.w, k - 2.0) : mix(a.w, last, k - 3.0);
}

float bend_node(int i) {
	return i < 2 ? (i < 1 ? bends.x : bends.y) : i < 3 ? bends.z : i < 4 ? bends.w : bend_end;
}

float bend_near(float u) {
	int i = clamp(int(u / 10.0), 0, 3);
	return mix(bend_node(i), bend_node(i + 1), clamp(u / 10.0 - float(i), 0.0, 1.0));
}

float road_line(float i, float f) {
	int k = int(i + 0.5);
	vec3 from = k < 3 ? left_from : right_from;
	vec3 to = k < 3 ? left_to : right_to;
	int n = k < 3 ? k : k - 3;
	return n < 1 ? mix(from.x, to.x, f) : n < 2 ? mix(from.y, to.y, f) : mix(from.z, to.z, f);
}

// Where the vertex is across the road, before bending. Parts that are not here fold into one point.
float across(vec4 belongs, inout vec3 vertex) {
	float u = 20.0 - vertex.z;
	float f = u / 40.0;
	int piece = int(belongs.w + 0.5);
	float x = mix(road_line(belongs.x, f), road_line(belongs.y, f), belongs.z) + vertex.x;
	if (((int(road_info.w + 0.5) >> piece) & 1) == 0) {
		vertex = vec3(0.0, -4.0, 0.0);
		return 0.0;
	}
	// Land stops halfway to the next stretch of road and goes straight down there.
	float most = between(room_right, room_end.y, u);
	float least = -between(room_left, room_end.x, u);
	float beyond = max(x - most, least - x);
	if (beyond > 0.0) {
		vertex.y -= beyond;
		x = clamp(x, least, most);
	}
	return x;
}

void lay(float x, inout vec3 vertex, inout vec3 normal, inout vec3 tangent) {
	float u = 20.0 - vertex.z;
	// On the inside of a street corner there is only so much room.
	float sharp = bend_near(u);
	if (x * sharp > 0.92) {
		x = 0.92 / sharp;
	}
	const float at[4] = float[](0.0694318442, 0.3300094782, 0.6699905218, 0.9305681558);
	const float share[4] = float[](0.1739274226, 0.3260725774, 0.3260725774, 0.1739274226);
	vec2 middle = vec2(0.0);
	float a = 0.0;
	for (int k = 0; k < 4; k++) {
		float from = float(k) * 10.0;
		if (k > 0 && u <= from) {
			break;
		}
		float along = k < 3 ? min(u - from, 10.0) : u - from;
		float c0 = bend_node(k);
		float c1 = bend_node(k + 1);
		vec2 step_ = vec2(0.0);
		for (int i = 0; i < 4; i++) {
			float t = along * at[i];
			float b = a + c0 * t + (c1 - c0) * t * t / 20.0;
			step_ += share[i] * vec2(sin(b), -cos(b));
		}
		middle += step_ * along;
		a += c0 * along + (c1 - c0) * along * along / 20.0;
	}
	vec3 right = vec3(cos(a), 0.0, sin(a));
	vec3 back = vec3(-sin(a), 0.0, cos(a));
	float slope = grade.x + (grade.y - grade.x) * u / 40.0;
	vertex = vec3(middle.x, vertex.y + grade.x * u + (grade.y - grade.x) * u * u / 80.0, middle.y) + right * x;
	normal = normal.x * right + vec3(0.0, normal.y, 0.0) + (normal.z + slope * normal.y) * back;
	normal = normalize(normal);
	tangent = tangent.x * right + vec3(0.0, tangent.y, 0.0) + tangent.z * back;
}
