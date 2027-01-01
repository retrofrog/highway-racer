class_name Highway
extends Node3D
## The road, following Route, with the real surroundings from OpenStreetMap (blender/city.py).
## The player stays at the origin facing -Z and the road moves past, so positions stay precise.
## How many lanes there are, how wide they are and what lies between the directions is the business of Route: it changes
## along the way, as on the real road.

const FIELD := 112.0             # Width of the land that follows the slope of the road, on each side.
const CHUNK_LENGTH := Route.CHUNK
const CHUNK_COUNT := 21
const CHUNKS_BEHIND := 3
const GANTRY_EVERY := 7          # One sign in each set of chunks this long.
enum Strip { ROAD, SHOULDER, FIELD, BESIDE, GRASS, MEADOW }
## Parts of a strip that are only there on some stretches: see shaders/road.gdshaderinc.
enum Part { ALWAYS, MEDIAN, HEDGE, PAVEMENT_LEFT, PAVEMENT_RIGHT, POSTS_LEFT, POSTS_RIGHT, RAIL, LAMPS, GUARD, MEDIAN_GUARD, POLES_LEFT, POLES_RIGHT }
const SHARP := 9.0               # Degrees per chunk that get warning signs.
const STREET_SIZE := {"Penjor": 1.1, "Lanterns": 1.35, "JogjaLamp": 1.3, "Flags": 1.25, "OndelOndel": 1.25, "TeaRow": 0.9}
const STRIPS := ["Side", "Median", "Posts", "Lamp"]
const TREES := ["TreeRound", "TreeRound", "TreePalm", "TreeRound"]
const BOARDS := ["HATI-HATI\nDI JALAN", "ISTIRAHAT\nBILA LELAH", "PASANG\nIKLAN DI SINI", "UTAMAKAN\nKESELAMATAN", "KOPI PANAS\n24 JAM"]
const DARK_TEXT := Color(0.06, 0.08, 0.20)
const LIGHT_TEXT := Color(0.95, 0.96, 0.92)


class Chunk:
	var root := Node3D.new()
	var index := -999999
	var strips: Array[MeshInstance3D] = []       # See Strip.
	var city: MeshInstance3D
	var sea: MeshInstance3D
	var props: Array[Dictionary] = []            # {node, at, basis, use}
	var gantry: Node3D
	var gantry_signs: Array[Label3D] = []
	var chevrons: Array[MeshInstance3D] = []
	var shops: Array[Node3D] = []
	var streets: Array[Node3D] = []
	var board: Node3D
	var woods: Array[MultiMeshInstance3D] = []   # Trees, rocks and towers of a designed highway.


var route := Route.new()
var map := {}
var endless := true
var _chunks: Array[Chunk] = []
var _view := Transform3D.IDENTITY          # The start of the route, seen from the player.
var _height := 0.0                         # Of the road under the player.
var _first := 0
var _rng := RandomNumberGenerator.new()
var _props := {}
var _grass: ShaderMaterial
var _strips: Array[ArrayMesh] = []       # Road, median, oncoming road, two pavements.
var _city := {}                           # Chunk number to mesh.
var _city_look := {}
var _overhead := []                       # Metres where a bridge or a toll gate is over the road already.
var _density := []                        # Buildings in each chunk.
var _places := {}                         # Chunk number to signs.
var _ground: ShaderMaterial
var _ground_origin := Vector2.ZERO
var _last_distance := 0.0
var _nodes := PackedVector4Array()        # Start of each chunk, for the ground far from the road.
var _finish: Node3D
var _landmark: Node3D                     # The landmark of this map, if it is not part of the route itself.
var _biome := {}                          # Colours, land and woods of a designed highway; empty on a toll road.
var _land: ShaderMaterial
var _shoulder: ShaderMaterial
var _bank_left := Vector4.ZERO
var _bank_right := Vector4.ZERO
var _peaks: Array[MeshInstance3D] = []
var peak_look: ShaderMaterial             # Scenery gives the mountains the colour of the air.
var _finish_name: Label3D
var _finish_gantry: Node3D
var _finish_tiles: Node3D
var _sea: PlaneMesh
var road_look: ShaderMaterial              # Scenery changes these for weather and night.


func _ready() -> void:
	_rng.seed = 7
	_props = _meshes_of("res://models/props.glb")
	_props.merge(_meshes_of("res://models/local.glb"))
	_props.merge(_meshes_of("res://models/biomes.glb"))
	# One draw each, however many colours they have. Signs are written on, so those stay as they are.
	for thing: String in _props:
		if not thing in STRIPS:
			_props[thing] = Merge.meshes([[_props[thing], Transform3D.IDENTITY]], Merge.look())
	_city_look = _city_materials()
	for key: String in _city_look:
		_city_look[key].resource_name = key       # The city models are shared: whoever loads them next finds these in them.
	peak_look = ShaderMaterial.new()
	peak_look.shader = load("res://shaders/mountain.gdshader")
	_open_city(Maps.all()[0])
	_build_ground()
	_make_strips()
	_set_biome()
	_nodes.resize(CHUNK_COUNT + 1)
	for i in CHUNK_COUNT:
		_chunks.append(_build_chunk(i))
	_build_finish()
	scroll_to(0.0)


func scroll_to(distance: float) -> void:
	_first = floori(distance / CHUNK_LENGTH) - CHUNKS_BEHIND
	_view = route.pose_at(distance).affine_inverse()
	_height = route.height_at(distance)
	for i in CHUNK_COUNT + 1:
		var start := _chunk_frame(_first + i)
		_nodes[i] = Vector4(start.origin.x, start.origin.y - route.lift_at((_first + i) * CHUNK_LENGTH), start.origin.z, 0)
		if i == CHUNK_COUNT:
			break
		var chunk := _chunks[posmod(_first + i, CHUNK_COUNT)]
		if chunk.index != _first + i:
			_fill_chunk(chunk, _first + i)
		chunk.root.transform = start
		# In Surabaya the next lap begins right beside the finish: its houses would stand on the road there.
		chunk.city.visible = not map.get("clear_end", false) or floori(float(_first + i) / route.chunks) * route.length < distance + 40.0
	_ground.set_shader_parameter("nodes", _nodes)

	var bearing := deg_to_rad(route.bearing_at(distance))
	_ground_origin += Vector2(sin(bearing), -cos(bearing)) * (distance - _last_distance)
	_ground_origin = _ground_origin.posmod(8.0)
	_last_distance = distance
	_ground.set_shader_parameter("origin", _ground_origin)
	_ground.set_shader_parameter("heading", -bearing)

	_show_landmark(distance)
	_show_peaks()
	var to_finish := route.finish() - distance
	_finish.visible = not endless and to_finish > -100.0 and to_finish < 660.0
	if _finish.visible:
		_finish.transform = frame_at(route.finish())


func _chunk_frame(index: int) -> Transform3D:
	var frame := _view * route._pose_of(index * 4)
	frame.origin.y = route.height_at(index * CHUNK_LENGTH) - _height
	return frame


## Landmarks are tall, so they are seen long before their part of the road is there.
func _show_landmark(distance: float) -> void:
	if _landmark == null:
		return
	var at: float = map.landmark.at
	_landmark.visible = at > distance - 900.0 and at < distance + 2600.0
	if not _landmark.visible:
		return
	var frame := _view * route.pose_at(at)
	var ahead: float = map.landmark.get("ahead", 0.0)
	frame.origin = frame * Vector3(map.landmark.x, 0, -ahead)
	frame.origin.y = route.height_at(at) - route.height_at(distance) + map.landmark.get("up", 0.0)
	if absf(map.landmark.x) > 40.0 and not _biome.is_empty():
		frame.origin.y += bank_height(absf(map.landmark.x) - 20.0, at, map.landmark.x < 0.0) - route.lift_at(at)
	# Turned towards those who are coming.
	_landmark.transform = Transform3D(frame.basis * Basis(Vector3.UP, -atan2(map.landmark.x, ahead + 180.0)), frame.origin)


## Mountains on the horizon: exactly as large and in the direction they have from here, only drawn closer than they are.
func _show_peaks() -> void:
	var from_north := Basis(Vector3.UP, deg_to_rad(route._bearings[0]))
	for i in _peaks.size():
		var peak: Array = route.peaks[i]
		var spot := _view * (from_north * Vector3(peak[1], 0, peak[2]))
		var away := Vector2(spot.x, spot.z).length()
		var near := 3600.0 / away
		_peaks[i].position = Vector3(spot.x * near, (-_height - 60.0) * near, spot.z * near)
		_peaks[i].scale = Vector3.ONE * near
		_peaks[i].rotation.y = atan2(spot.x, spot.z)


func _build_peaks() -> void:
	for node in _peaks:
		node.queue_free()
	_peaks.clear()
	for peak: Array in route.peaks:
		var node := _add_mesh(self, _mountain(peak[3] + 60.0, peak[4], hash(peak[0]), peak[5] if peak.size() > 5 else "volcano"))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.material_override = peak_look
		node.custom_aabb = AABB(Vector3(-20000, -200, -20000), Vector3(40000, 5000, 40000))
		_peaks.append(node)


## A volcano: steep near the top, gentle at the foot, with ridges that the rain cut into it.
func _mountain(tall: float, wide: float, luck: int, kind: String) -> ArrayMesh:
	const ROUND := 72
	const RINGS := 22
	var noise := FastNoiseLite.new()
	noise.seed = luck
	noise.frequency = 1.0
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind != "volcano" and kind != "hill":
		tool.set_smooth_group(-1)                        # Clear facets, like everything else on designed highways.
	for ring in RINGS + 1:
		var out := float(ring) / RINGS
		for i in ROUND:
			var angle := TAU * i / ROUND
			var around := Vector2(cos(angle), sin(angle))
			var ridge := noise.get_noise_3d(around.x * 5.0, around.y * 5.0, out * 1.2) * 0.16 + absf(sin(angle * 9.0 + 3.0 * noise.get_noise_2d(around.x * 2.0, around.y * 2.0))) * 0.05
			var high := pow(1.0 - out, 1.9) * (1.0 + ridge * 2.2 * sin(PI * minf(out * 1.6, 1.0)))
			if out < 0.035:
				high = 0.925 + noise.get_noise_2d(around.x, around.y) * 0.03       # The crater.
			match kind:
				"alps":
					# Sharp ridges and gullies, and no two sides alike.
					var far := around * out
					var spine := 1.0 - absf(noise.get_noise_2d(far.x * 3.1, far.y * 3.1)) * 2.4
					var crag := 1.0 - absf(noise.get_noise_2d(far.x * 8.3 + 40.0, far.y * 8.3)) * 2.2
					high = maxf(0.0, pow(1.0 - out, 1.1) * (0.34 + 0.46 * spine + 0.20 * crag) + 0.20 * (1.0 - out) * noise.get_noise_2d(far.x * 1.7 + 80.0, far.y * 1.7))
				"hill":
					high = (0.5 + 0.5 * cos(PI * out)) * (1.0 + noise.get_noise_3d(around.x * 1.6, around.y * 1.6, out) * 0.35 * out)
				"mesa":
					var edge := 0.42 * (1.0 + noise.get_noise_2d(around.x * 2.5, around.y * 2.5) * 0.5)
					high = lerpf(1.0, 0.94, out / edge) if out < edge else 0.94 - 0.56 * clampf((out - edge) / 0.05, 0.0, 1.0) - 0.38 * smoothstep(0.0, 1.0, (out - edge - 0.05) / (0.95 - edge))
			tool.set_color(Color(high, 0, 0))
			tool.add_vertex(Vector3(around.x * out * wide, high * tall, around.y * out * wide))
	for ring in RINGS:
		for i in ROUND:
			var a := ring * ROUND + i
			var b := ring * ROUND + (i + 1) % ROUND
			for corner: int in [a, b, a + ROUND, b, b + ROUND, a + ROUND]:
				tool.add_index(corner)
	tool.generate_normals()
	return tool.commit()


func _build_landmark() -> void:
	if _landmark:
		_landmark.queue_free()
	_landmark = null
	var model: String = map.get("landmark", {}).get("model", "")
	if model == "":
		return
	var parts := _meshes_of("res://models/landmarks.glb" if map.get("set", "toll") == "toll" else "res://models/biomes.glb")
	_landmark = Node3D.new()
	add_child(_landmark)
	_add_mesh(_landmark, parts[model])
	# What stands higher than the road stands on a hill.
	var up: float = map.landmark.get("up", 0.0)
	if up > 3.0:
		var hill := CylinderMesh.new()
		hill.top_radius = map.landmark.room
		hill.bottom_radius = map.landmark.room + up * 3.2
		hill.height = up + 14.0
		hill.radial_segments = 40
		var grass := StandardMaterial3D.new()
		grass.resource_name = "Lawn"
		grass.albedo_color = Color(0.20, 0.27, 0.12)
		grass.roughness = 1.0
		hill.material = grass
		_add_mesh(_landmark, hill).position.y = -hill.height / 2.0 - 0.15


## Floodlights at night: the landmark glows in its own colours. `clear`: haze does not wash it out.
func light_landmark(strength: float, clear: bool) -> void:
	if _landmark == null:
		return
	for node: MeshInstance3D in _landmark.get_children():
		for i in node.mesh.get_surface_count():
			var look: StandardMaterial3D = node.mesh.surface_get_material(i).duplicate()
			if look.emission_enabled or look.resource_name in ["Lawn", "Leaves", "Tea", "Trunk"]:
				continue
			look.disable_fog = clear
			look.emission_enabled = strength > 0.0
			look.emission = look.albedo_color
			look.emission_energy_multiplier = strength * (1.5 if look.resource_name == "Gold" else 0.30)
			node.set_surface_override_material(i, look)


## The line of the map at a distance along the route, as seen by the player. Tilted with the slope.
func frame_at(distance: float) -> Transform3D:
	var frame := _view * route.pose_at(distance)
	frame.origin.y = route.height_at(distance) - _height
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
		_fit_finish()
	_last_distance = 0.0
	scroll_to(0.0)


func _open_city(info: Dictionary) -> void:
	map = info
	route = Route.new(info.id)
	_city = {}
	_places = {}
	_build_landmark()
	_build_peaks()
	# A bridge over the sea: water as far as you can see.
	_biome = info.get("biome", {})
	if _ground:
		_set_biome()
		_ground.set_shader_parameter("water", 1.0 if _biome.get("water", 0) > 0 else 1.0 if route.sea.y - route.sea.x > route.length * 0.6 else 0.0)
	var meshes := _meshes_of("res://models/city_%s.glb" % info.id)
	for key: String in meshes:
		var mesh: ArrayMesh = meshes[key]
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, _city_look[mesh.surface_get_material(i).resource_name.get_slice(".", 0)])
		_city[int(key.substr(1))] = mesh
	_overhead = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s/overhead.json" % info.id))
	_density = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s/density.json" % info.id))
	for place: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/%s/places.json" % info.id)):
		_places.get_or_add(int(place.at / CHUNK_LENGTH), []).append(place)


## Gives the land, the road and the mountains the look of this map.
func _set_biome() -> void:
	var designed := not _biome.is_empty()
	var land: Array = _biome.get("land", ["#4c6633", "#668033"])
	var rock: Array = _biome.get("rock", ["#3f5943", "#7c756d"])
	_bank_left = _vector(_biome.get("bank_left", [0, 0, 8, 60]))
	_bank_right = _vector(_biome.get("bank_right", [0, 0, 8, 60]))
	for look: ShaderMaterial in [_land, _grass, _ground]:
		look.set_shader_parameter("bank_left", _bank_left)
		look.set_shader_parameter("bank_right", _bank_right)
		look.set_shader_parameter("painted", 1.0 if designed else 0.0)
		look.set_shader_parameter("low_tint", Color(land[0]))
		look.set_shader_parameter("high_tint", Color(land[1]))
	_grass.set_shader_parameter("tint", Color(land[1]) if designed else Color.BLACK)
	for look: ShaderMaterial in [road_look, _shoulder]:
		look.set_shader_parameter("clean", 1.0 if designed else 0.0)
	peak_look.set_shader_parameter("foot", Color(rock[0]))
	peak_look.set_shader_parameter("rocks", Color(rock[1]))
	peak_look.set_shader_parameter("snow_line", _biome.get("snow", 2.0))
	var woods: Array = _biome.get("scatter", [])
	for chunk in _chunks:
		for i in chunk.woods.size():
			chunk.woods[i].multimesh.mesh = _props[woods[i][0]] if i < woods.size() else null
			chunk.woods[i].visible = i < woods.size()


static func _vector(list: Array) -> Vector4:
	return Vector4(list[0], list[1], list[2], list[3])


## Height of the land beside a designed highway. The same as bank_at() in shaders/road.gdshaderinc.
func bank_height(out_by: float, distance: float, left: bool) -> float:
	var b := _bank_left if left else _bank_right
	var turn := distance * TAU / 4000.0
	var side := 0.0 if left else 2.4
	var roll := 0.55 * sin(turn * 7.0 + side) + 0.30 * sin(turn * 13.0 + out_by * 0.03 + side * 2.0) + 0.15 * sin(turn * 29.0 - out_by * 0.06)
	return smoothstep(b.z, maxf(b.w, b.z + 1.0), out_by) * (b.x + b.y * roll)


## Trees and rocks of one piece: always the same ones at the same spot.
func _plant(chunk: Chunk, index: int) -> void:
	var list: Array = _biome.get("scatter", [])
	var luck := RandomNumberGenerator.new()
	var start := route._pose_of(index * 4).affine_inverse()
	for i in list.size():
		var kind: Array = list[i]
		var woods := chunk.woods[i].multimesh
		luck.seed = hash([posmod(index, route.chunks), i, map.id])
		var many := mini(woods.instance_count, int(kind[1] + luck.randf()))
		var placed := 0
		for k in many:
			var along := luck.randf() * CHUNK_LENGTH
			var left := luck.randf() < 0.5
			var out_by := lerpf(kind[2], kind[3], pow(luck.randf(), 1.25))
			var size := luck.randf_range(kind[4], kind[5])
			var turn := luck.randf() * TAU
			var distance := index * CHUNK_LENGTH + along
			var high := bank_height(out_by, distance, left)
			if high < -4.0 and _biome.get("water", 0) > 0:
				continue
			var x := route.line_at(Route.Line.EDGE_LEFT, distance) - out_by if left else route.line_at(Route.Line.EDGE_RIGHT, distance) + out_by
			var frame := start * route.pose_at(distance)
			var spot := frame * Vector3(x, 0, 0)
			spot.y = high - 0.12 + Route._climb(route.slope_of(index), along) - route.lift_at(distance)
			if kind[0].begins_with("Tower") or kind[0] == "Cabin" or kind[0] == "NeonSign":
				turn = PI / 2.0 if left else -PI / 2.0                    # Their front faces the road.
			woods.set_instance_transform(placed, Transform3D((frame.basis * Basis(Vector3.UP, turn)).scaled(Vector3.ONE * size), spot))
			placed += 1
		woods.visible_instance_count = placed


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
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			# Relief and roughness: window panes mirror the sky, plaster does not.
			if ResourceLoader.exists("res://textures/%s_n.png" % look[0]):
				material.normal_enabled = true
				material.normal_texture = load("res://textures/%s_n.png" % look[0])
			if ResourceLoader.exists("res://textures/%s_r.png" % look[0]):
				material.roughness = 1.0
				material.roughness_texture = load("res://textures/%s_r.png" % look[0])
				material.metallic_specular = 0.6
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
	_ground.set_shader_parameter("waves", load("res://textures/puddles.png"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(3000, 3000)
	plane.subdivide_width = 110
	plane.subdivide_depth = 110
	plane.material = _ground
	_add_mesh(self, plane).custom_aabb = AABB(Vector3(-1500, -200, -1500), Vector3(3000, 400, 3000))


## The long strips that follow the road. They are straight here; shaders/road.gdshaderinc lays them along it.
func _make_strips() -> void:
	road_look = ShaderMaterial.new()
	road_look.shader = load("res://shaders/wet_road.gdshader")
	road_look.set_shader_parameter("albedo_tex", load("res://textures/asphalt_albedo.png"))
	road_look.set_shader_parameter("normal_tex", load("res://textures/asphalt_normal.png"))
	road_look.set_shader_parameter("puddle_tex", load("res://textures/puddles.png"))
	var dirt := ShaderMaterial.new()
	dirt.shader = load("res://shaders/verge.gdshader")
	dirt.set_shader_parameter("albedo_tex", load("res://textures/asphalt_albedo.png"))
	dirt.set_shader_parameter("noise_tex", load("res://textures/puddles.png"))
	# The land beside the road, at the height of the road. Further away the large plane takes over.
	var land := ShaderMaterial.new()
	_land = land
	_shoulder = dirt
	land.set_shader_parameter("noise_tex", load("res://textures/puddles.png"))
	land.shader = load("res://shaders/field.gdshader")
	land.set_shader_parameter("grass_tex", load("res://textures/grass.png"))
	var beside := ShaderMaterial.new()
	beside.shader = load("res://shaders/merged_strip.gdshader")
	_grass = ShaderMaterial.new()
	_grass.shader = load("res://shaders/grass.gdshader")
	var L := Route.Line
	_strips.append(_bands([[L.LEFT, 0.0, L.RIGHT, 0.0, 2, 0.0], [L.OTHER_LEFT, 0.0, L.OTHER_RIGHT, 0.0, 2, 0.0]], road_look))
	_strips.append(_bands([[L.EDGE_LEFT, -0.3, L.LEFT, 0.1, 2, -0.02], [L.OTHER_RIGHT, -0.1, L.EDGE_RIGHT, 0.3, 2, -0.02]], dirt))
	var wide := []
	for band: Array in [[0.0, 10.0, 5], [10.0, 34.0, 6], [34.0, FIELD, 5]]:
		wide.append([L.EDGE_LEFT, -band[1], L.EDGE_LEFT, -band[0], band[2], -0.11])
		wide.append([L.EDGE_RIGHT, band[0], L.EDGE_RIGHT, band[1], band[2], -0.11])
	wide.append([L.RIGHT, -0.1, L.OTHER_LEFT, 0.1, 2, -0.05])
	_strips.append(_bands(wide, land))
	_strips.append(_beside_mesh(beside))
	_strips.append(_grass_mesh([[L.EDGE_LEFT, -1.9, -0.05, Part.POSTS_LEFT], [L.EDGE_RIGHT, 0.05, 1.9, Part.POSTS_RIGHT]], 420, 0.24))
	_strips.append(_grass_mesh([[L.EDGE_LEFT, -15.0, -2.4, Part.ALWAYS], [L.EDGE_RIGHT, 2.4, 14.0, Part.ALWAYS]], 1500, 0.42))


func _mesh_of(points: PackedVector3Array, normals: PackedVector3Array, looks: PackedVector2Array, belongs: PackedFloat32Array, order: PackedInt32Array, colors: PackedColorArray, material: Material) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = looks
	arrays[Mesh.ARRAY_CUSTOM0] = belongs
	if not colors.is_empty():
		arrays[Mesh.ARRAY_COLOR] = colors
	if not order.is_empty():
		arrays[Mesh.ARRAY_INDEX] = order
	var tangents := PackedFloat32Array()
	for i in points.size():
		tangents.append_array([1.0, 0.0, 0.0, 1.0])
	arrays[Mesh.ARRAY_TANGENT] = tangents
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	mesh.surface_set_material(0, material)
	return mesh


## Flat surfaces, each from one line (and metres beside it) to another: [line, metres, line, metres, columns, height].
func _bands(list: Array, material: Material) -> ArrayMesh:
	const ROWS := 40
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var looks := PackedVector2Array()
	var belongs := PackedFloat32Array()
	var order := PackedInt32Array()
	for band: Array in list:
		var columns: int = band[4]
		var first := points.size()
		for row in ROWS + 1:
			for column in columns + 1:
				var part := float(column) / columns
				points.append(Vector3(lerpf(band[1], band[3], part), band[5], CHUNK_LENGTH / 2.0 - CHUNK_LENGTH * row / ROWS))
				normals.append(Vector3.UP)
				looks.append(Vector2(part, 0))
				belongs.append_array([band[0], band[2], part, Part.ALWAYS])
		for row in ROWS:
			for column in columns:
				var a := first + row * (columns + 1) + column
				var b := a + columns + 1
				order.append_array([a, b, a + 1, a + 1, b, b + 1])
	return _mesh_of(points, normals, looks, belongs, order, PackedColorArray(), material)


## Kerbs, pavements, poles, the median with its lamps, marker posts and bridge rails, in one piece.
func _beside_mesh(material: Material) -> ArrayMesh:
	var L := Route.Line
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var looks := PackedVector2Array()
	var belongs := PackedFloat32Array()
	var order := PackedInt32Array()
	var turned := Basis(Vector3.UP, PI)
	var rail := BoxMesh.new()
	rail.size = Vector3(0.28, 0.95, CHUNK_LENGTH)
	rail.subdivide_depth = 19
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.40, 0.395, 0.375)
	rail.material = concrete
	# Steel guard rails on posts, and a concrete wall on both sides of the median with a strip of ground in between.
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.42, 0.44, 0.46)
	steel.roughness = 0.45
	var beam := BoxMesh.new()
	beam.size = Vector3(0.07, 0.32, CHUNK_LENGTH)
	beam.subdivide_depth = 19
	beam.material = steel
	var post := BoxMesh.new()
	post.size = Vector3(0.13, 0.78, 0.13)
	post.material = steel
	var wall := BoxMesh.new()
	wall.size = Vector3(0.24, 0.62, CHUNK_LENGTH)
	wall.subdivide_depth = 19
	wall.material = concrete
	var foot := BoxMesh.new()
	foot.size = Vector3(0.56, 0.26, CHUNK_LENGTH)
	foot.subdivide_depth = 19
	foot.material = concrete
	# What, turned, and which line it stands at. The parts are told apart by their material.
	for part: Array in [[_props.Median, Basis.IDENTITY, -1], [_props.Side, turned, L.EDGE_LEFT], [_props.Side, Basis.IDENTITY, L.EDGE_RIGHT],
			[_props.Posts, turned, L.EDGE_LEFT], [_props.Posts, Basis.IDENTITY, L.EDGE_RIGHT], [rail, turned, L.EDGE_LEFT], [rail, Basis.IDENTITY, L.EDGE_RIGHT], [_props.Lamp, turned, L.EDGE_LEFT],
			[wall, Basis.IDENTITY, L.RIGHT], [foot, Basis.IDENTITY, L.RIGHT], [wall, Basis.IDENTITY, L.OTHER_LEFT], [foot, Basis.IDENTITY, L.OTHER_LEFT]] + _posts(post, beam):
		var mesh: Mesh = part[0]
		var left: bool = part[2] == L.EDGE_LEFT
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var source := mesh.surface_get_material(surface) as BaseMaterial3D
			var color := source.albedo_color.srgb_to_linear()
			var look := Vector2(clampf(source.emission_energy_multiplier / 10.0, 0.0, 0.99) if source.emission_enabled else 0.0, source.roughness)
			var kind := source.resource_name
			if mesh == _props.Median and not kind in ["Steel", "DarkSteel", "LampGlow"]:
				continue                                  # Only its lamps.
			var first := points.size()
			var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var up: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in at.size():
				var point: Vector3 = part[1] * at[i]
				var from := float(part[2])
				var to := from
				var between := 0.0
				var piece := Part.ALWAYS
				if mesh == _props.Median:
					# 2 m wide as it was made. Its left half follows our side, its right half the other one.
					piece = Part.HEDGE if kind in ["Hedge", "Steel", "DarkSteel", "LampGlow"] else Part.MEDIAN
					from = L.RIGHT
					to = L.OTHER_LEFT
					if kind in ["Steel", "DarkSteel", "LampGlow"]:
						between = 0.5
					elif point.x < 0.0:
						point.x += 1.0
					else:
						between = 1.0
						point.x -= 1.0
				elif mesh == _props.Side:
					piece = (Part.PAVEMENT_LEFT if left else Part.PAVEMENT_RIGHT) if kind in ["KerbBlack", "KerbWhite", "Pavement"] else Part.POLES_LEFT if left else Part.POLES_RIGHT
				elif mesh == _props.Posts:
					piece = Part.POSTS_LEFT if left else Part.POSTS_RIGHT
				elif mesh == wall or mesh == foot:
					piece = Part.MEDIAN
					point += Vector3(0.62 if from == L.RIGHT else -0.62, 0.57 if mesh == wall else 0.13, 0)
				elif mesh == beam or mesh == post:
					var outside := from == L.EDGE_LEFT or from == L.EDGE_RIGHT
					piece = Part.GUARD if outside else Part.MEDIAN_GUARD
					point += Vector3((-0.2 if left else 0.2) if outside else 0.45 if from == L.RIGHT else -0.45, 0.62 if mesh == beam else 0.38, 0) + (part[3] as Vector3)
				elif mesh == rail:
					piece = Part.RAIL
					point += Vector3(-0.14 if left else 0.14, 0.47, 0)
				else:
					piece = Part.LAMPS
					point.x -= 1.1
				points.append(point)
				normals.append(part[1] * up[i])
				colors.append(color)
				looks.append(look)
				belongs.append_array([from, to, between, piece])
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in index.size():
				order.append(first + index[i])
	return _mesh_of(points, normals, looks, belongs, order, colors, material)


func _posts(post: Mesh, beam: Mesh) -> Array:
	var list := []
	for line: int in [Route.Line.EDGE_LEFT, Route.Line.EDGE_RIGHT, Route.Line.RIGHT, Route.Line.OTHER_LEFT]:
		var turn := Basis(Vector3.UP, PI) if line == Route.Line.EDGE_LEFT or line == Route.Line.OTHER_LEFT else Basis.IDENTITY
		list.append([beam, turn, line, Vector3.ZERO])
		for i in 10:
			list.append([post, turn, line, Vector3(-0.09 if line == Route.Line.EDGE_LEFT or line == Route.Line.OTHER_LEFT else 0.09, 0, i * 4.0 - 18.0)])
	return list


## Tufts of three blades, scattered over bands beside the road. `bands`: line, from and to in metres beside it, and part.
func _grass_mesh(bands: Array, tufts: int, tall: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = tufts
	var points := PackedVector3Array()
	var ups := PackedVector3Array()
	var looks := PackedVector2Array()
	var belongs := PackedFloat32Array()
	for i in tufts:
		var band: Array = bands[i % bands.size()]
		var at := Vector3(rng.randf_range(band[1], band[2]), -0.06, rng.randf_range(-20.0, 20.0))
		var kind := rng.randf()
		for blade in 3:
			var turn := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
			var high := tall * rng.randf_range(0.55, 1.35)
			var foot := at + turn * rng.randf_range(-0.10, 0.10)
			points.append_array([foot - turn * 0.035, foot + turn * 0.035, foot + Vector3(rng.randf_range(-0.12, 0.12), high, rng.randf_range(-0.12, 0.12))])
			ups.append_array([Vector3.UP, Vector3.UP, Vector3.UP])
			looks.append_array([Vector2(kind, 0), Vector2(kind, 0), Vector2(kind, 1)])
			for corner in 3:
				belongs.append_array([band[0], band[0], 0.0, band[3]])
	return _mesh_of(points, ups, looks, belongs, PackedInt32Array(), PackedColorArray(), _grass)


func _build_chunk(slot: int) -> Chunk:
	var chunk := Chunk.new()
	add_child(chunk.root)
	for i in _strips.size():
		var strip := _add_mesh(chunk.root, _strips[i])
		# The bent shape reaches outside the straight one, so tell the renderer how far.
		strip.custom_aabb = AABB(Vector3(-160, -8, -160), Vector3(320, 24, 320)) if i == Strip.FIELD else AABB(Vector3(-80, -6, -75), Vector3(160, 22, 150))
		strip.set_instance_shader_parameter("road_offset", slot * CHUNK_LENGTH)
		if i >= Strip.GRASS:
			strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chunk.strips.append(strip)
	chunk.city = _add_mesh(chunk.root, null)
	for i in 4:
		var woods := MultiMeshInstance3D.new()
		woods.multimesh = MultiMesh.new()
		woods.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		woods.multimesh.instance_count = 24
		woods.visible = false
		chunk.root.add_child(woods)
		chunk.woods.append(woods)
	chunk.sea = _add_mesh(chunk.root, _sea)
	chunk.sea.position = Vector3(0, -0.055, -CHUNK_LENGTH / 2.0)
	# x counts from the outer edge of the road: below 0 on the left, above 0 on the right.
	# A few street trees everywhere, and more in the open fields.
	for x: float in [-1.5, 1.5]:
		_prop(chunk, "TreeRound", Vector3(x, 0.1, _rng.randf_range(-8, 14)), _rng.randf() * TAU, _rng.randf_range(0.45, 0.62), "street")
	# What only this city has, on both pavements.
	for z: float in [12.0, -8.0]:
		_prop(chunk, "Bush", Vector3(-1.35, 0.15, z), 0.0, 1.0, "local")
		_prop(chunk, "Bush", Vector3(1.35, 0.15, z - 9.0), 0.0, 1.0, "local")
	for i in 7:
		var side := -1.0 if i % 2 else 1.0
		_prop(chunk, TREES[_rng.randi() % TREES.size()], Vector3(side * _rng.randf_range(5, 62), -0.1, _rng.randf_range(-18, 18)),
			_rng.randf() * TAU, _rng.randf_range(0.8, 1.4), "field")
	for i in 4:
		_prop(chunk, "Bush", Vector3((1.0 if i % 2 else -1.0) * _rng.randf_range(3.0, 9.0), -0.1, _rng.randf_range(-19, 19)), _rng.randf() * TAU, _rng.randf_range(0.7, 1.3), "field")
	for z: float in [-10.0, 10.0]:
		chunk.chevrons.append(_prop(chunk, "ChevronRight", Vector3(0, 0, z), 0.0, 1.15, "chevron"))
	if slot % GANTRY_EVERY == 3:
		chunk.gantry = _prop(chunk, "Gantry", Vector3.ZERO, 0.0, 1.0, "gantry")
		for x: float in [-3.5, 3.5]:
			chunk.gantry_signs.append(_text(chunk.gantry, Vector3(x, 7.5, 0.66), LIGHT_TEXT))
	if slot % GANTRY_EVERY == 6:
		chunk.board = _prop(chunk, "Billboard", Vector3(-8.5, 0, 0), 0.25, 0.8, "board")
		_text(chunk.board, Vector3(0, 7.6, 0.18), Color(0.70, 0.08, 0.07), 0.013)
	for i in 2:
		chunk.shops.append(_sign(chunk, "ShopSign", 0.07, DARK_TEXT))
		chunk.streets.append(_sign(chunk, "StreetSign", 2.5, LIGHT_TEXT))
	return chunk


func _fill_chunk(chunk: Chunk, index: int) -> void:
	chunk.index = index
	var number := posmod(index, route.chunks)
	var turn := route.turn_of(index)
	var a := route.lines[number]
	var b := route.lines[posmod(index + 1, route.chunks)]
	var lanes := route.lanes[number]
	var side := route.openings[number]
	var divided := lanes[0] == Route.Kind.DIVIDED
	var town := lanes[3] & Route.TOWN > 0
	var bridge := lanes[3] & Route.BRIDGE > 0
	var at_sea := number * CHUNK_LENGTH >= route.sea.x and (number + 1) * CHUNK_LENGTH <= route.sea.y
	var parts := 1
	if divided:
		parts |= 1 << (Part.MEDIAN if _biome.is_empty() else Part.MEDIAN_GUARD)
		if town or map.get("theme", "") == "neon":
			parts |= 1 << Part.HEDGE                                # The lamps.
	var drop := Vector2(route.lift[number], route.lift[posmod(index + 1, route.chunks)])
	var high := maxf(drop.x, drop.y)
	parts |= 1 << (Part.RAIL if (bridge or high > 2.0) and not at_sea else Part.GUARD)
	var bends: Array[float] = []
	var room := route.room.slice(number * 4, number * 4 + 5)
	for i in 5:
		bends.append(route.curve_of(index * 4 + i).x)
	for strip in chunk.strips:
		strip.set_instance_shader_parameter("bends", Vector4(bends[0], bends[1], bends[2], bends[3]))
		strip.set_instance_shader_parameter("bend_end", bends[4])
		strip.set_instance_shader_parameter("grade", route.slope_of(index))
		strip.set_instance_shader_parameter("along_from", fposmod(index * CHUNK_LENGTH, 4000.0))
		strip.set_instance_shader_parameter("room_left", Vector4(room[0].x, room[1].x, room[2].x, room[3].x))
		strip.set_instance_shader_parameter("room_right", Vector4(room[0].y, room[1].y, room[2].y, room[3].y))
		strip.set_instance_shader_parameter("room_end", room[4])
		strip.set_instance_shader_parameter("left_from", Vector3(a[0], a[1], a[2]))
		strip.set_instance_shader_parameter("right_from", Vector3(a[3], a[4], a[5]))
		strip.set_instance_shader_parameter("left_to", Vector3(b[0], b[1], b[2]))
		strip.set_instance_shader_parameter("right_to", Vector3(b[3], b[4], b[5]))
		strip.set_instance_shader_parameter("road_info", Vector4(lanes[1], lanes[2], lanes[0], parts))
		strip.set_instance_shader_parameter("gaps", Vector4(side[0], side[1], side[2], side[3]))
	chunk.city.mesh = _city.get(number)
	chunk.sea.visible = at_sea
	chunk.strips[Strip.FIELD].visible = not at_sea
	chunk.strips[Strip.FIELD].set_instance_shader_parameter("drop", drop)
	if at_sea:
		# The water stays level under the bridge, as high as at its lower end.
		var low := minf(route.height_at(route.sea.x), route.height_at(route.sea.y))
		chunk.sea.position.y = low - 5.0 - route.height_at(number * CHUNK_LENGTH)
	var open: bool = _density[number] < 3 and not at_sea and _biome.is_empty()
	if not _biome.is_empty():
		_plant(chunk, index)
	chunk.strips[Strip.GRASS].visible = not at_sea and high < 0.1 and (_biome.is_empty() or _biome.get("blades", false))
	chunk.strips[Strip.MEADOW].visible = (open or _biome.get("blades", false)) and high < 0.1
	for prop in chunk.props:
		var at: Vector3 = prop.at
		var turn_it: Basis = prop.basis
		var along := CHUNK_LENGTH / 2.0 - at.z
		match prop.use:
			"field":
				prop.node.visible = open
				if prop.tree >= 0:
					prop.node.mesh = _props[map.trees[posmod(number + prop.tree, map.trees.size())]]
			"local":
				var thing: String = map.street[posmod(number * 4 + [12.0, 3.0, -8.0, -17.0].find(at.z), map.street.size())]
				var gap := 0 if at.x < 0.0 else 2
				prop.node.visible = thing != "" and not at_sea and not bridge and number > 0 and absf(along - side[gap]) > side[gap + 1] + 1.0
				if not town:
					at.x *= 1.6
				if thing != "":
					prop.node.mesh = _props[thing]
					turn_it = Basis(Vector3.UP, -signf(at.x) * (PI / 2.0 if thing in ["Penjor", "TeaRow"] else PI / 3.0)).scaled(Vector3.ONE * STREET_SIZE.get(thing, 1.1))
			"street": prop.node.visible = false and (number + int(at.z)) % 3 == 0
			"board": prop.node.visible = open and high < 0.1
			"chevron":
				# On the outside of sharp bends, starting a little before them.
				var worst := turn
				for ahead in 2:
					if absf(route.turn_of(index + ahead)) > absf(worst):
						worst = route.turn_of(index + ahead)
				prop.node.visible = absf(worst) >= SHARP
				prop.node.mesh = _props.ChevronRight if worst > 0.0 else _props.ChevronLeft
				at.x = -0.5 if worst > 0.0 else 0.5
		if prop.use != "gantry":
			var x := at.x + route.line_at(Route.Line.EDGE_LEFT if at.x < 0.0 else Route.Line.EDGE_RIGHT, index * CHUNK_LENGTH + along)
			# Not where the inside of a tight bend would put it back on the road.
			if x * route.bend_at(index * CHUNK_LENGTH + along) > 0.7 or not route.has_land(x + signf(x) * (2.0 if prop.use == "field" else 0.2), number * CHUNK_LENGTH + along):
				prop.node.visible = false
			_put(prop.node, index, Vector3(x, at.y - route.lift_at(index * CHUNK_LENGTH + along), at.z), turn_it)
	if chunk.board:
		(chunk.board.get_child(0) as Label3D).text = BOARDS[posmod(index / GANTRY_EVERY, BOARDS.size())]
	if chunk.gantry:
		# Only large roads have signs overhead. Its legs stand beside our side of the road.
		var from := route.line_at(Route.Line.EDGE_LEFT, index * CHUNK_LENGTH + 20.0) - 0.9
		var to := route.drivable_right(index * CHUNK_LENGTH + 20.0) + 0.6
		chunk.gantry.visible = to - from > 9.0 and not _overhead.any(func(at: float) -> bool: return absf(at - number * CHUNK_LENGTH - 20.0) < 45.0)
		_fit_gantry(chunk.gantry, from, to)
		_put(chunk.gantry, index, Vector3(chunk.gantry.position.x, 0, 0), chunk.gantry.basis)
		_write_gantry(chunk, number * CHUNK_LENGTH)
	_write_places(chunk, number)


## The gantry was made to reach from x = -13.5 to 11.6.
func _fit_gantry(gantry: Node3D, from: float, to: float) -> void:
	var wide := (to - from) / 25.1
	gantry.transform = Transform3D(Basis.from_scale(Vector3(wide, 1, 1)), Vector3(from + 13.5 * wide, 0, 0))


## Places something in a chunk. `at.z` runs from +20 (start) to -20 (end).
func _put(node: Node3D, index: int, at: Vector3, basis_: Basis) -> void:
	var along := CHUNK_LENGTH / 2.0 - at.z
	var frame := route._pose_of(index * 4).affine_inverse() * route.pose_at(index * CHUNK_LENGTH + along)
	var spot := frame * Vector3(at.x, at.y, 0)
	spot.y += Route._climb(route.slope_of(index), along)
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
		var beside := 1.2 if street else 2.0
		var x := route.line_at(Route.Line.EDGE_LEFT, place.at) - beside if place.side < 0 else route.line_at(Route.Line.EDGE_RIGHT, place.at) + beside
		node.visible = route.has_land(x, place.at)
		_put(node, chunk.index, Vector3(x, 0.0 if street else 3.9, CHUNK_LENGTH / 2.0 - fmod(place.at, CHUNK_LENGTH)), Basis.IDENTITY)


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
	chunk.gantry.visible = chunk.gantry.visible and route.finish() - distance > 120.0


func _name_finish() -> void:
	_finish_name.text = map.finish
	_finish_name.pixel_size = minf(0.0085, 5.6 / (Array(map.finish.split("\n")).map(func(s: String) -> int: return s.length()).max() * 62.0))


func _build_finish() -> void:
	_finish = Node3D.new()
	add_child(_finish)
	_finish_gantry = _add_mesh(_finish, _props.Gantry)
	_finish_name = _text(_finish_gantry, Vector3(-3.5, 7.5, 0.66), LIGHT_TEXT)
	_text(_finish_gantry, Vector3(3.5, 7.5, 0.66), LIGHT_TEXT).text = "FINISH"
	_finish_tiles = Node3D.new()
	_finish.add_child(_finish_tiles)
	var columns := 16
	for row in 3:
		for column in columns:
			var tile := PlaneMesh.new()
			tile.size = Vector2(1.0 / columns, 0.62)
			var material := StandardMaterial3D.new()
			material.albedo_color = Color.WHITE if (row + column) % 2 else Color(0.02, 0.02, 0.02)
			tile.material = material
			_add_mesh(_finish_tiles, tile).position = Vector3((column + 0.5) / columns - 0.5, 0.03, row * 0.62)
	_fit_finish()


func _fit_finish() -> void:
	_name_finish()
	var at := route.finish()
	_fit_gantry(_finish_gantry, route.line_at(Route.Line.EDGE_LEFT, at) - 1.2, maxf(route.drivable_right(at) + 0.9, route.line_at(Route.Line.EDGE_LEFT, at) + 11.0))
	var from := route.line_at(Route.Line.LEFT, at)
	var to := route.paved_right(at)
	_finish_tiles.transform = Transform3D(Basis.from_scale(Vector3(to - from, 1, 1)), Vector3((from + to) / 2.0, 0, 0))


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
