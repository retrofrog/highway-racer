class_name Highway
extends Node3D
## The road, following Route, with the real surroundings from OpenStreetMap (blender/city.py).
## The player stays at the origin facing -Z and the road moves past, so positions stay precise.
## Layout from left to right: pavement, off-road verge, our three lanes, off-road verge, median, oncoming lanes, pavement.

const LANES := 3
const LANE_WIDTH := 3.6
const SHOULDER := 1.2
const EDGE := LANES * LANE_WIDTH / 2.0 + SHOULDER
const VERGE_LEFT := 6.0          # Width of the off-road strips.
const VERGE_RIGHT := 4.0
const WALL_LEFT := -EDGE - VERGE_LEFT      # Kerbs you cannot drive over.
const WALL_RIGHT := EDGE + VERGE_RIGHT
const MEDIAN := 2.0
const OTHER_SIDE := WALL_RIGHT + MEDIAN + EDGE       # Centre of the oncoming lanes.
const FIELD := 112.0             # Width of the land that follows the slope of the road, on each side.
const ROAD_WIDTH := EDGE * 2.0 + 0.4
const CHUNK_LENGTH := Route.CHUNK
const CHUNK_COUNT := 21
const CHUNKS_BEHIND := 3
const GANTRY_EVERY := 7          # One sign in each set of chunks this long.
const FIELD_STRIP := 9           # Where those two are in the list of strips.
const SHARP := 7.0               # Degrees per chunk that get warning signs.
const STREET_SIZE := {"Penjor": 1.2, "Lanterns": 1.7, "JogjaLamp": 1.6, "Flags": 1.5, "OndelOndel": 1.6, "TeaRow": 1.0}
const TREES := ["TreeRound", "TreeRound", "TreePalm", "TreeRound"]
const BOARDS := ["HATI-HATI\nDI JALAN", "ISTIRAHAT\nBILA LELAH", "PASANG\nIKLAN DI SINI", "UTAMAKAN\nKESELAMATAN", "KOPI PANAS\n24 JAM"]
const DARK_TEXT := Color(0.06, 0.08, 0.20)
const LIGHT_TEXT := Color(0.95, 0.96, 0.92)


class Chunk:
	var root := Node3D.new()
	var index := -999999
	var strips: Array[MeshInstance3D] = []       # Road, median, oncoming road, two pavements, two verges, two rows of posts, two fields.
	var city: MeshInstance3D
	var sea: MeshInstance3D
	var props: Array[Dictionary] = []            # {node, at, basis, use}
	var gantry: Node3D
	var gantry_signs: Array[Label3D] = []
	var chevrons: Array[MeshInstance3D] = []
	var shops: Array[Node3D] = []
	var streets: Array[Node3D] = []
	var board: Node3D


var route := Route.new()
var map := {}
var endless := true
var _chunks: Array[Chunk] = []
var _frames: Array[Transform3D] = []      # Start of each chunk, seen from the player.
var _first := 0
var _rng := RandomNumberGenerator.new()
var _props := {}
var _strips: Array[ArrayMesh] = []       # Road, median, oncoming road, two pavements.
var _roadside := {}                       # Materials that can bend, by name.
var _city := {}                           # Chunk number to mesh.
var _city_look := {}
var _density := []                        # Buildings in each chunk.
var _places := {}                         # Chunk number to signs.
var _ground: ShaderMaterial
var _ground_origin := Vector2.ZERO
var _last_distance := 0.0
var _nodes := PackedVector4Array()        # Start of each chunk, for the ground far from the road.
var _finish: Node3D
var _landmark: Node3D                     # The landmark of this map, if it is not part of the route itself.
var _wheel: Node3D                        # The ferris wheel in Batu turns.
var _gondolas: Array[MeshInstance3D] = []
var _finish_name: Label3D
var _sea: PlaneMesh
var road_look: ShaderMaterial              # Scenery changes these for weather and night.


static func lane_x(lane: int) -> float:
	return (lane - (LANES - 1) / 2.0) * LANE_WIDTH


func _ready() -> void:
	_rng.seed = 7
	_props = _meshes_of("res://models/props.glb")
	_props.merge(_meshes_of("res://models/local.glb"))
	_city_look = _city_materials()
	for key: String in _city_look:
		_city_look[key].resource_name = key       # The city models are shared: whoever loads them next finds these in them.
	_open_city(Maps.all()[0])
	_build_ground()
	_make_strips()
	_frames.resize(CHUNK_COUNT + 1)
	_nodes.resize(CHUNK_COUNT + 1)
	for i in CHUNK_COUNT:
		_chunks.append(_build_chunk(i))
	_build_finish()
	scroll_to(0.0)


func scroll_to(distance: float) -> void:
	var here := floori(distance / CHUNK_LENGTH)
	_first = here - CHUNKS_BEHIND
	_frames[CHUNKS_BEHIND] = Route.arc(route.curve_of(here), distance - here * CHUNK_LENGTH).affine_inverse()
	for i in range(CHUNKS_BEHIND, CHUNK_COUNT):
		_frames[i + 1] = _frames[i] * Route.arc(route.curve_of(_first + i), CHUNK_LENGTH)
	for i in range(CHUNKS_BEHIND - 1, -1, -1):
		_frames[i] = _frames[i + 1] * Route.arc(route.curve_of(_first + i), CHUNK_LENGTH).affine_inverse()
	var here_high := route.height_at(distance)
	for i in CHUNK_COUNT + 1:
		_frames[i].origin.y = route.height_at((_first + i) * CHUNK_LENGTH) - here_high
		_nodes[i] = Vector4(_frames[i].origin.x, _frames[i].origin.y, _frames[i].origin.z, 0)
	_ground.set_shader_parameter("nodes", _nodes)
	for i in CHUNK_COUNT:
		var chunk := _chunks[posmod(_first + i, CHUNK_COUNT)]
		if chunk.index != _first + i:
			_fill_chunk(chunk, _first + i)
		chunk.root.transform = _frames[i]

	var bearing := deg_to_rad(route.bearing_at(distance))
	_ground_origin += Vector2(sin(bearing), -cos(bearing)) * (distance - _last_distance)
	_ground_origin = _ground_origin.posmod(8.0)
	_last_distance = distance
	_ground.set_shader_parameter("origin", _ground_origin)
	_ground.set_shader_parameter("heading", -bearing)

	_show_landmark(distance)
	var to_finish := route.finish() - distance
	_finish.visible = not endless and to_finish > -100.0 and to_finish < 660.0
	if _finish.visible:
		_finish.transform = frame_at(route.finish())


## Landmarks are tall, so they are seen long before their part of the road is there.
func _show_landmark(distance: float) -> void:
	if _landmark == null:
		return
	var at: float = map.landmark.at
	_landmark.visible = at > distance - 260.0 and at < distance + 1900.0
	if not _landmark.visible:
		return
	var chunk := floori(at / CHUNK_LENGTH)
	var frame: Transform3D
	if chunk >= _first and chunk < _first + CHUNK_COUNT:
		frame = _frames[chunk - _first]
	elif chunk < _first:
		frame = _frames[0]
		for i in range(_first - 1, chunk - 1, -1):
			frame = frame * Route.arc(route.curve_of(i), CHUNK_LENGTH).affine_inverse()
	else:
		frame = _frames[CHUNK_COUNT]
		for i in range(_first + CHUNK_COUNT, chunk):
			frame = frame * Route.arc(route.curve_of(i), CHUNK_LENGTH)
	frame = frame * Route.arc(route.curve_of(chunk), at - chunk * CHUNK_LENGTH)
	frame.origin = frame * Vector3(map.landmark.x, 0, 0)
	frame.origin.y = route.height_at(at) - route.height_at(distance)
	# Turned half towards those who are coming.
	_landmark.transform = Transform3D(frame.basis * Basis(Vector3.UP, -PI / 4.0 * signf(map.landmark.x)), frame.origin)
	if _wheel:
		var angle := Time.get_ticks_msec() * 0.00012
		_wheel.rotation.z = angle
		for i in _gondolas.size():
			var around := angle + TAU * i / _gondolas.size()
			_gondolas[i].position = _wheel.position + Vector3(cos(around), sin(around), 0) * 14.0


func _build_landmark() -> void:
	if _landmark:
		_landmark.queue_free()
	_landmark = null
	_wheel = null
	_gondolas.clear()
	var model: String = map.get("landmark", {}).get("model", "")
	if model == "":
		return
	var parts := _meshes_of("res://models/landmarks.glb")
	_landmark = Node3D.new()
	add_child(_landmark)
	_add_mesh(_landmark, parts[model])
	if model == "BatuWheel":
		_wheel = _add_mesh(_landmark, parts.BatuRotor)
		_wheel.position = Vector3(0, 17.5, 0)
		for i in 16:
			_gondolas.append(_add_mesh(_landmark, parts["BatuGondola" + ["Red", "Yellow", "Green"][i % 3]]))


## Floodlights at night: the landmark glows in its own colours. `clear`: haze does not wash it out.
func light_landmark(strength: float, clear: bool) -> void:
	if _landmark == null:
		return
	for node: MeshInstance3D in _landmark.get_children():
		for i in node.mesh.get_surface_count():
			var look: StandardMaterial3D = node.mesh.surface_get_material(i).duplicate()
			if look.resource_name in ["Lawn", "Leaves", "Tea", "Trunk"]:
				continue
			look.disable_fog = clear
			look.emission_enabled = strength > 0.0
			look.emission = look.albedo_color
			look.emission_energy_multiplier = strength * (1.5 if look.resource_name == "Gold" else 0.30)
			node.set_surface_override_material(i, look)


## Centre of our lanes at a distance along the route, as seen by the player. Tilted with the slope.
func frame_at(distance: float) -> Transform3D:
	var i := clampi(floori(distance / CHUNK_LENGTH) - _first, 0, CHUNK_COUNT - 1)
	var along := distance - (_first + i) * CHUNK_LENGTH
	var frame := _frames[i] * Route.arc(route.curve_of(_first + i), along)
	frame.origin.y += Route._climb(route.slope_of(_first + i), along)
	frame.basis = frame.basis * Basis(Vector3.RIGHT, atan(route.grade_at(distance)))
	return frame


func _meshes_of(path: String) -> Dictionary:
	var found := {}
	var scene: Node = (load(path) as PackedScene).instantiate()
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		found[String(node.name)] = node.mesh
	scene.free()
	return found


## Switches to another map.
func load_map(info: Dictionary) -> void:
	if map.get("id", "") != info.id:
		_open_city(info)
		for chunk in _chunks:
			chunk.index = -999999
		_name_finish()
	_last_distance = 0.0
	scroll_to(0.0)


func _open_city(info: Dictionary) -> void:
	map = info
	route = Route.new(info.id)
	_city = {}
	_places = {}
	_build_landmark()
	var meshes := _meshes_of("res://models/city_%s.glb" % info.id)
	for key: String in meshes:
		var mesh: ArrayMesh = meshes[key]
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, _city_look[mesh.surface_get_material(i).resource_name.get_slice(".", 0)])
		_city[int(key.substr(1))] = mesh
	_density = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s/density.json" % info.id))
	for place: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/%s/places.json" % info.id)):
		_places.get_or_add(int(place.at / CHUNK_LENGTH), []).append(place)


## Each building tints these with its own colour, stored in the mesh.
func _city_materials() -> Dictionary:
	var looks := {
		"Shop": ["town_shop", 0.8, 0.0, Vector3(0.25, 1, 1)], "Upper": ["town_upper", 0.8, 0.0, Vector3(0.25, 1, 1)],
		"House": ["town_house", 0.85, 0.0, Vector3(0.25, 1, 1)], "MetalWall": ["town_metal", 0.5, 0.3, Vector3.ONE],
		"GlassWall": ["town_glass", 0.12, 0.4, Vector3(0.5, 0.5, 1)], "RoofTile": ["town_roof", 0.8, 0.0, Vector3.ONE],
		"RoofMetal": ["town_metal", 0.45, 0.4, Vector3.ONE], "RoofFlat": ["town_paving", 0.95, 0.0, Vector3.ONE],
		"Street": ["asphalt_albedo", 0.75, 0.0, Vector3(1, 1, 1)], "Paving": ["town_paving", 0.85, 0.0, Vector3.ONE],
		"Water": [Color(0.13, 0.15, 0.12), 0.06, 0.0], "Steel": [Color(0.45, 0.45, 0.48), 0.35, 0.8],
		"Concrete": [Color(0.72, 0.71, 0.68), 0.85, 0.0], "White": [Color(0.90, 0.90, 0.87), 0.6, 0.0],
		"Red": [Color(0.75, 0.07, 0.06), 0.45, 0.0], "Dark": [Color(0.05, 0.05, 0.06), 0.6, 0.0],
		"Dome": [Color(0.10, 0.42, 0.30), 0.25, 0.4], "Glow": [Color(1, 0.96, 0.88), 0.5, 0.0],
	}
	var made := {}
	for key: String in looks:
		var look: Array = looks[key]
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = look[1]
		material.metallic = look[2]
		if look[0] is String:
			material.albedo_texture = load("res://textures/%s.png" % look[0])
			material.uv1_scale = look[3]
		else:
			material.albedo_color = look[0]
		made[key] = material
	made.Shop.emission_enabled = true
	made.Shop.emission = Color.BLACK
	made.Shop.emission_texture = load("res://textures/town_shop_lit.png")
	made.Shop.emission_energy_multiplier = 1.6
	for kind: String in ["Upper", "House", "GlassWall"]:
		made[kind].emission_enabled = true
		made[kind].emission = Color.BLACK
		made[kind].emission_energy_multiplier = 0.0
		made[kind].emission_texture = load("res://textures/town_%s_lit.png" % {"Upper": "upper", "House": "house", "GlassWall": "glass"}[kind])
	made.Glow.emission_enabled = true
	made.Glow.emission = Color(1, 0.95, 0.85)
	return made


func _build_ground() -> void:
	_sea = PlaneMesh.new()
	_sea.size = Vector2(1700, CHUNK_LENGTH + 6.0)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.05, 0.16, 0.20)
	water.roughness = 0.08
	water.metallic = 0.2
	water.normal_enabled = true
	water.normal_texture = load("res://textures/asphalt_normal.png")
	water.normal_scale = 0.35
	water.uv1_scale = Vector3(70, 2, 1)
	_sea.material = water
	_ground = ShaderMaterial.new()
	_ground.shader = load("res://shaders/ground.gdshader")
	_ground.set_shader_parameter("grass_tex", load("res://textures/grass.png"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000, 3000)
	plane.subdivide_width = 110
	plane.subdivide_depth = 110
	plane.material = _ground
	_add_mesh(self, plane).custom_aabb = AABB(Vector3(-1500, -200, -1500), Vector3(3000, 400, 3000))


## The five long strips that follow the road. They stay straight here; shaders bend them.
func _make_strips() -> void:
	road_look = ShaderMaterial.new()
	var wet := road_look
	wet.shader = load("res://shaders/wet_road.gdshader")
	wet.set_shader_parameter("albedo_tex", load("res://textures/asphalt_albedo.png"))
	wet.set_shader_parameter("normal_tex", load("res://textures/asphalt_normal.png"))
	wet.set_shader_parameter("puddle_tex", load("res://textures/puddles.png"))
	wet.set_shader_parameter("lane_width", LANE_WIDTH)
	wet.set_shader_parameter("lanes", float(LANES))
	wet.set_shader_parameter("road_width", ROAD_WIDTH)
	var road := PlaneMesh.new()
	road.size = Vector2(ROAD_WIDTH, CHUNK_LENGTH)
	road.subdivide_depth = 19
	road.material = wet
	var dirt := ShaderMaterial.new()
	dirt.shader = load("res://shaders/verge.gdshader")
	dirt.set_shader_parameter("grass_tex", load("res://textures/grass.png"))
	dirt.set_shader_parameter("noise_tex", load("res://textures/puddles.png"))
	dirt.set_shader_parameter("road_edge", EDGE)
	# The land beside the road, at the height of the road. Further away the large plane takes over.
	var field := ShaderMaterial.new()
	field.shader = load("res://shaders/field.gdshader")
	field.set_shader_parameter("grass_tex", load("res://textures/grass.png"))
	var parts := [
		[road, Transform3D.IDENTITY],
		[_props.Median, Transform3D(Basis.IDENTITY, Vector3(WALL_RIGHT + MEDIAN / 2.0, 0, 0))],
		[road, Transform3D(Basis.IDENTITY, Vector3(OTHER_SIDE, 0, 0))],
		[_props.Side, Transform3D(Basis(Vector3.UP, PI), Vector3(WALL_LEFT, 0, 0))],
		[_props.Side, Transform3D(Basis.IDENTITY, Vector3(OTHER_SIDE + EDGE, 0, 0))],
		[_verge(VERGE_LEFT, dirt), Transform3D(Basis.IDENTITY, Vector3(-EDGE - VERGE_LEFT / 2.0, -0.03, 0))],
		[_verge(VERGE_RIGHT, dirt), Transform3D(Basis.IDENTITY, Vector3(EDGE + VERGE_RIGHT / 2.0, -0.03, 0))],
		[_props.Posts, Transform3D(Basis.IDENTITY, Vector3(-EDGE - 0.45, 0, 0))],
		[_props.Posts, Transform3D(Basis.IDENTITY, Vector3(EDGE + 0.45, 0, 0))],
		[_field(field), Transform3D(Basis.IDENTITY, Vector3(WALL_LEFT - FIELD / 2.0, -0.11, 0))],
		[_field(field), Transform3D(Basis.IDENTITY, Vector3(OTHER_SIDE + EDGE + FIELD / 2.0, -0.11, 0))],
	]
	for part: Array in parts:
		_strips.append(_place_strip(part[0], part[1]))


func _field(material: Material) -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2(FIELD, CHUNK_LENGTH + 0.4)
	plane.subdivide_depth = 7
	plane.subdivide_width = 5
	plane.material = material
	return plane


func _verge(width: float, material: Material) -> PlaneMesh:
	var plane := PlaneMesh.new()
	plane.size = Vector2(width + 0.6, CHUNK_LENGTH)
	plane.subdivide_depth = 19
	plane.subdivide_width = 3
	plane.material = material
	return plane


func _place_strip(mesh: Mesh, place: Transform3D) -> ArrayMesh:
	var strip := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		if arrays.is_empty():
			continue
		arrays[Mesh.ARRAY_VERTEX] = place * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		arrays[Mesh.ARRAY_NORMAL] = Transform3D(place.basis) * (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)
		strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := mesh.surface_get_material(surface)
		strip.surface_set_material(strip.get_surface_count() - 1, _bendable(material) if material is StandardMaterial3D else material)
	return strip


func _bendable(source: StandardMaterial3D) -> ShaderMaterial:
	if not _roadside.has(source.resource_name):
		var material := ShaderMaterial.new()
		material.shader = load("res://shaders/roadside.gdshader")
		material.set_shader_parameter("color", source.albedo_color)
		material.set_shader_parameter("roughness", source.roughness)
		material.set_shader_parameter("metallic", source.metallic)
		if source.emission_enabled:
			material.set_shader_parameter("glow", source.emission)
			material.set_shader_parameter("glow_strength", source.emission_energy_multiplier)
		_roadside[source.resource_name] = material
	return _roadside[source.resource_name]


func _build_chunk(slot: int) -> Chunk:
	var chunk := Chunk.new()
	add_child(chunk.root)
	for i in _strips.size():
		var strip := _add_mesh(chunk.root, _strips[i])
		# The bent shape reaches outside the straight one, so tell the renderer how far.
		strip.custom_aabb = AABB(Vector3(-60, -5, -50), Vector3(140, 21, 105)) if i < FIELD_STRIP else AABB(Vector3(-150, -5, -80), Vector3(330, 11, 160))
		chunk.strips.append(strip)
	for i: int in [0, 2, 5, 6, FIELD_STRIP, FIELD_STRIP + 1]:
		chunk.strips[i].set_instance_shader_parameter("road_offset", slot * CHUNK_LENGTH)
	chunk.city = _add_mesh(chunk.root, null)
	chunk.sea = _add_mesh(chunk.root, _sea)
	chunk.sea.position = Vector3(0, -0.055, -CHUNK_LENGTH / 2.0)
	# A few street trees everywhere, and more in the open fields.
	for x: float in [WALL_LEFT - 1.9, OTHER_SIDE + EDGE + 1.9]:
		_prop(chunk, "TreeRound", Vector3(x, 0.1, _rng.randf_range(-8, 14)), _rng.randf() * TAU, _rng.randf_range(0.55, 0.8), "street")
	# What only this city has, on both pavements. The front is turned to the road.
	for z: float in [12.0, -8.0]:
		_prop(chunk, "Bush", Vector3(WALL_LEFT - 1.2, 0.15, z), PI / 3.0, 1.0, "local")
		_prop(chunk, "Bush", Vector3(OTHER_SIDE + EDGE + 1.3, 0.15, z - 9.0), -PI / 3.0, 1.0, "local")
	for i in 7:
		var side := -1.0 if i % 2 else 1.0
		var x := _rng.randf_range(18, 72) if side < 0.0 else _rng.randf_range(32, 92)
		_prop(chunk, TREES[_rng.randi() % TREES.size()], Vector3(side * x, -0.1, _rng.randf_range(-18, 18)),
			_rng.randf() * TAU, _rng.randf_range(0.8, 1.4), "field")
	for i in 3:
		_prop(chunk, "Bush", Vector3(-_rng.randf_range(16.5, 23), -0.1, _rng.randf_range(-19, 19)), _rng.randf() * TAU, _rng.randf_range(0.7, 1.3), "field")
	for z: float in [-10.0, 10.0]:
		chunk.chevrons.append(_prop(chunk, "ChevronRight", Vector3(0, 0, z), 0.0, 1.6, "chevron"))
	if slot % GANTRY_EVERY == 3:
		chunk.gantry = _prop(chunk, "Gantry", Vector3.ZERO, 0.0, 1.0, "gantry")
		for x: float in [-3.5, 3.5]:
			chunk.gantry_signs.append(_text(chunk.gantry, Vector3(x, 7.5, 0.66), LIGHT_TEXT))
	if slot % GANTRY_EVERY == 6:
		chunk.board = _prop(chunk, "Billboard", Vector3(-22.0, 0, 0), 0.25, 1.0, "board")
		_text(chunk.board, Vector3(0, 7.6, 0.18), Color(0.70, 0.08, 0.07), 0.013)
	for i in 2:
		chunk.shops.append(_sign(chunk, "ShopSign", 0.07, DARK_TEXT))
		chunk.streets.append(_sign(chunk, "StreetSign", 2.5, LIGHT_TEXT))
	return chunk


func _fill_chunk(chunk: Chunk, index: int) -> void:
	chunk.index = index
	var number := posmod(index, route.bends.size())
	var turn := route.turn_of(index)
	for i in _strips.size():
		chunk.strips[i].set_instance_shader_parameter("curve", route.curve_of(index))
		chunk.strips[i].set_instance_shader_parameter("grade", route.slope_of(index))
	chunk.city.mesh = _city.get(number)
	var at_sea := number * CHUNK_LENGTH >= route.sea.x and (number + 1) * CHUNK_LENGTH <= route.sea.y
	chunk.sea.visible = at_sea
	for i in 2:
		chunk.strips[FIELD_STRIP + i].visible = not at_sea
	if at_sea:
		# The water stays level under the bridge, as high as at its lower end.
		var low := minf(route.height_at(route.sea.x), route.height_at(route.sea.y))
		chunk.sea.position.y = low - 5.0 - route.height_at(number * CHUNK_LENGTH)
	var open: bool = _density[number] < 3 and not at_sea
	for prop in chunk.props:
		var at: Vector3 = prop.at
		var turn_it: Basis = prop.basis
		match prop.use:
			"field":
				prop.node.visible = open
				if prop.tree >= 0:
					prop.node.mesh = _props[map.trees[posmod(number + prop.tree, map.trees.size())]]
			"local":
				var thing: String = map.street[posmod(number * 4 + [12.0, 3.0, -8.0, -17.0].find(at.z), map.street.size())]
				prop.node.visible = thing != "" and not at_sea and number > 0
				if thing != "":
					prop.node.mesh = _props[thing]
					# A little larger than life, because you pass them at 200 km/h.
					turn_it = Basis(Vector3.UP, -signf(at.x) * (PI / 2.0 if thing in ["Penjor", "TeaRow"] else PI / 3.0)).scaled(Vector3.ONE * STREET_SIZE.get(thing, 1.25))
			"street": prop.node.visible = not open and not at_sea and (number + int(at.z)) % 3 == 0
			"board": prop.node.visible = open
			"chevron":
				# On the outside of sharp bends, starting a little before them.
				var worst := turn
				for ahead in 3:
					if absf(route.turn_of(index + ahead)) > absf(worst):
						worst = route.turn_of(index + ahead)
				prop.node.visible = absf(worst) >= SHARP
				prop.node.mesh = _props.ChevronRight if worst > 0.0 else _props.ChevronLeft
				at.x = WALL_LEFT - 0.7 if worst > 0.0 else WALL_RIGHT + 0.9
		_put(prop.node, index, at, turn_it)
	if chunk.board:
		(chunk.board.get_child(0) as Label3D).text = BOARDS[posmod(index / GANTRY_EVERY, BOARDS.size())]
	if chunk.gantry:
		_write_gantry(chunk, number * CHUNK_LENGTH)
	_write_places(chunk, number)


## Places something in a chunk. `at.z` runs from +20 (start) to -20 (end).
func _put(node: Node3D, index: int, at: Vector3, basis_: Basis) -> void:
	var frame := Route.arc(route.curve_of(index), CHUNK_LENGTH / 2.0 - at.z)
	var spot := frame * Vector3(at.x, at.y, 0)
	spot.y += Route._climb(route.slope_of(index), CHUNK_LENGTH / 2.0 - at.z)
	node.transform = Transform3D(frame.basis * basis_, spot)


func _write_places(chunk: Chunk, number: int) -> void:
	for node in chunk.shops + chunk.streets:
		node.visible = false
	var used := [0, 0]
	for place: Dictionary in _places.get(number, []):
		var street := place.has("street")
		var pool := chunk.streets if street else chunk.shops
		if used[int(street)] >= pool.size():
			continue
		var node := pool[used[int(street)]]
		used[int(street)] += 1
		node.visible = true
		var label: Label3D = node.get_child(0)
		label.text = place.text
		label.pixel_size = minf(0.0042 if street else 0.0075, (1.75 if street else 3.1) / (maxi(place.text.length(), 4) * 60.0))
		var x := WALL_LEFT - (1.5 if street else 3.3) if place.side < 0 else OTHER_SIDE + EDGE + 3.6
		_put(node, chunk.index, Vector3(x, 0.0 if street else 4.4, CHUNK_LENGTH / 2.0 - fmod(place.at, CHUNK_LENGTH)), Basis.IDENTITY)


func _write_gantry(chunk: Chunk, distance: float) -> void:
	var next := mini(route.checkpoint_before(distance) + 1, route.checkpoints.size() - 1)
	# Near the end both signs would say the same, so the first one counts down.
	var names := [route.checkpoints[next].name, map.to]
	if next == route.checkpoints.size() - 1:
		names[0] = "FINISH"
	for i in 2:
		var left: float = (route.checkpoints[next].at if i == 0 else route.finish()) - distance
		chunk.gantry_signs[i].text = "%s\n%.1f km" % [names[i], maxf(left, 0.0) / 1000.0]
		chunk.gantry_signs[i].pixel_size = minf(0.0085, 5.6 / (names[i].length() * 62.0))
	chunk.gantry.visible = route.finish() - distance > 120.0


func _name_finish() -> void:
	_finish_name.text = map.finish
	_finish_name.pixel_size = minf(0.0085, 5.6 / (Array(map.finish.split("\n")).map(func(s: String) -> int: return s.length()).max() * 62.0))


func _build_finish() -> void:
	_finish = Node3D.new()
	add_child(_finish)
	var gantry := _add_mesh(_finish, _props.Gantry)
	_finish_name = _text(gantry, Vector3(-3.5, 7.5, 0.66), LIGHT_TEXT)
	_name_finish()
	_text(gantry, Vector3(3.5, 7.5, 0.66), LIGHT_TEXT).text = "FINISH"
	var columns := 20
	var width := EDGE * 2.0 / columns
	for row in 3:
		for column in columns:
			var tile := PlaneMesh.new()
			tile.size = Vector2(width, width)
			var material := StandardMaterial3D.new()
			material.albedo_color = Color.WHITE if (row + column) % 2 else Color(0.02, 0.02, 0.02)
			tile.material = material
			_add_mesh(_finish, tile).position = Vector3(-EDGE + (column + 0.5) * width, 0.03, row * width)


func _sign(chunk: Chunk, prop: String, height: float, color: Color) -> Node3D:
	var node := _add_mesh(chunk.root, _props[prop])
	_text(node, Vector3(0, height - (0.07 if prop == "ShopSign" else 0.0), 0.10), color)
	return node


func _text(parent: Node3D, at: Vector3, color: Color, pixel := 0.0085) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.font_size = 96
	label.outline_size = 0
	label.pixel_size = pixel
	label.line_spacing = -14
	label.modulate = color
	label.double_sided = false
	label.alpha_cut = Label3D.ALPHA_CUT_DISCARD      # Solid, so motion blur can see it.
	parent.add_child(label)
	return label


func _prop(chunk: Chunk, prop: String, at: Vector3, turn: float, grow: float, use: String) -> MeshInstance3D:
	var node := _add_mesh(chunk.root, _props[prop])
	chunk.props.append({"node": node, "at": at, "basis": Basis(Vector3.UP, turn).scaled(Vector3.ONE * grow), "use": use, "tree": chunk.props.size() if prop in TREES else -1})
	return node


func _add_mesh(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	parent.add_child(node)
	return node
