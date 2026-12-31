// Bends a straight 40 m piece (z from +20 at its start to -20 at its end) along the road.
// `curve` is the sharpness at both ends in radians per metre; it changes evenly in between.
// Must match Route.arc() in scripts/route.gd.
instance uniform vec2 curve = vec2(0.0);
// Slope at both ends, up is positive. Lifts everything straight up, so poles and walls stay upright.
instance uniform vec2 grade = vec2(0.0);

float bend_angle(float u) {
	return curve.x * u + (curve.y - curve.x) * u * u / 80.0;
}

void bend(inout vec3 vertex, inout vec3 normal, inout vec3 tangent) {
	float u = 20.0 - vertex.z;
	const float at[4] = float[](0.0694318442, 0.3300094782, 0.6699905218, 0.9305681558);
	const float share[4] = float[](0.1739274226, 0.3260725774, 0.3260725774, 0.1739274226);
	vec2 middle = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		float a = bend_angle(u * at[i]);
		middle += share[i] * vec2(sin(a), -cos(a));
	}
	middle *= u;
	float a = bend_angle(u);
	vec3 right = vec3(cos(a), 0.0, sin(a));
	vec3 back = vec3(-sin(a), 0.0, cos(a));
	float slope = grade.x + (grade.y - grade.x) * u / 40.0;
	vertex = vec3(middle.x, vertex.y + grade.x * u + (grade.y - grade.x) * u * u / 80.0, middle.y) + right * vertex.x;
	normal = normal.x * right + vec3(0.0, normal.y, 0.0) + (normal.z + slope * normal.y) * back;
	normal = normalize(normal);
	tangent = tangent.x * right + vec3(0.0, tangent.y, 0.0) + tangent.z * back;
}
