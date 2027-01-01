shader_type spatial;
// Many materials in one: colour in the vertices, glow and roughness in the texture coordinates. Alpha 0 takes the
// colour of the car. Saves the computer from drawing every screw on its own.
instance uniform vec3 paint : source_color = vec3(1.0);


void fragment() {
	float own = COLOR.a;
	ALBEDO = mix(paint, COLOR.rgb, step(0.5, own));
	ROUGHNESS = mix(0.32, clamp(UV.y, 0.05, 1.0), step(0.5, own));
	METALLIC = mix(0.35, 0.0, step(0.5, own));
	EMISSION = COLOR.rgb * UV.x * 10.0 * step(0.5, own);
}
