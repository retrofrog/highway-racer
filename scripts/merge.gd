class_name Merge
## Turns meshes with many materials into one with a single material, so that each costs one draw instead of ten.
## Colour goes into the vertices, glow (tenths) and roughness into the texture coordinates: see shaders/merged.gdshader.

static var _look: ShaderMaterial


static func look() -> ShaderMaterial:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = load("res://shaders/merged.gdshader")
	return _look


## `parts`: [mesh, transform] pairs.
static func meshes(parts: Array, material: Material) -> ArrayMesh:
	var places := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var looks := PackedVector2Array()
	var order := PackedInt32Array()
	for part: Array in parts:
		var mesh: Mesh = part[0]
		var place: Transform3D = part[1]
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			if arrays.is_empty():
				continue
			var source := mesh.surface_get_material(surface) as BaseMaterial3D
			var color := source.albedo_color.srgb_to_linear() if source else Color.WHITE
			color.a = 1.0
			var glow := clampf(source.emission_energy_multiplier / 10.0, 0.0, 0.99) if source and source.emission_enabled else 0.0
			var first := places.size()
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			places.append_array(place * points)
			normals.append_array(Transform3D(place.basis.orthonormalized()) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			var own := PackedColorArray()
			own.resize(points.size())
			own.fill(color)
			colors.append_array(own)
			var rough := PackedVector2Array()
			rough.resize(points.size())
			rough.fill(Vector2(glow, source.roughness if source else 0.8))
			looks.append_array(rough)
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] else PackedInt32Array(range(points.size()))
			for i in index.size():
				order.append(first + index[i])
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = places
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_TEX_UV] = looks
	out[Mesh.ARRAY_INDEX] = order
	var merged := ArrayMesh.new()
	merged.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	merged.surface_set_material(0, material)
	return merged
