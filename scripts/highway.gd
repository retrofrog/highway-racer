class_name Highway
extends Node3D
## The road, following Route, and everything beside it: land, woods, mountains, signs and what is built on the way.
## The player stays at the origin facing -Z and the road moves past, so positions stay precise.
## How many lanes there are, how wide they are and what lies between the directions is the business of Route: it changes
## along the way, as on the real road.

const FIELD := 112.0             # Width of the land that follows the slope of the road, on each side.
const CHUNK_LENGTH := Route.CHUNK
const CHUNK_COUNT := 56           # 2.1 km ahead, where the haze has long taken over. A multiple of GANTRY_EVERY.
const GRASSY := 7                # Blades of grass stand on this many of them only; further away nobody sees one.
const CHUNKS_BEHIND := 3
const GANTRY_EVERY := 7          # One sign in each set of chunks this long.
enum Strip { ROAD, SHOULDER, FIELD, BESIDE, GRASS, MEADOW, WALL_LEFT, WALL_MID, WALL_BRIDGE }
## Parts of a strip that are only there on some stretches: see shaders/road.gdshaderinc.
enum Part { ALWAYS, MEDIAN, HEDGE, PAVEMENT_LEFT, PAVEMENT_RIGHT, POSTS_LEFT, POSTS_RIGHT, RAIL, LAMPS, GUARD, MEDIAN_GUARD, POLES_LEFT, POLES_RIGHT }
const SHARP := 7.0               # Degrees per chunk that get warning signs.
const STRIPS := ["Side", "Median", "Posts", "Lamp"]
const LIGHT_TEXT := Color(0.95, 0.96, 0.92)


class Chunk:
	var root := Node3D.new()
	var index := -999999
	var strips: Array[MeshInstance3D] = []       # See Strip.
	var city: MeshInstance3D
	var grown := false                           # Does grass grow here?
	var props: Array[Dictionary] = []            # {node, at, basis, use}
	var gantry: Node3D
	var shrubs: Array[MultiMeshInstance3D] = []  # Bushes and tufts in the middle.
	var boards: Node3D                           # Over our side of the road.
	var gantry_signs: Array[Label3D] = []
	var chevrons: Array[MeshInstance3D] = []
	var woods: Array[MultiMeshInstance3D] = []   # Trees, rocks and houses.
	var planted := PackedVector3Array()          # Where they stand, seen from the start of the piece.
	var solids := PackedVector3Array()           # What you cannot drive through: metres across the road, metres along it, radius.


var route := Route.new()
var middle: Middle                        # What grows between both roads.
var _shrub_looks: Array[StandardMaterial3D] = [StandardMaterial3D.new(), StandardMaterial3D.new()]
var _walls := {}                          # The walls and fences of all maps, by name.
var _beside_look: ShaderMaterial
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
var _overhead := []                       # Metres where no sign fits over the road: gates and tunnels.
var _ground: ShaderMaterial
var _ground_origin := Vector2.ZERO
var _last_distance := 0.0
var _nodes := PackedVector4Array()        # Start of each chunk, for the ground far from the road.
var _finish: Node3D
var _landmark: Node3D                     # The landmark of this map, if it is not part of the route itself.
var _feet: Array[Rect2] = []              # Where a gate over the road stands on the ground: across the road, and along it.
var _biome := {}                          # Colours, land and woods of this map.
var _land: ShaderMaterial
var _shoulder: ShaderMaterial
## Radius of the trunk or the stone of what stands in the land. Bushes, flowers and pools are not in here: you drive through them.
const SOLID := {"Fir": 0.45, "SnowFir": 0.45, "Sakura": 0.4, "SakuraPale": 0.4, "Maple": 0.4, "MapleGold": 0.4, "Birch": 0.3, "Cypress": 0.45, "Palm": 0.35, "Acacia": 0.4,
	"JungleTree": 0.5, "DeadTree": 0.3, "Cactus": 0.45, "RedRock": 1.5, "GreyRock": 1.5, "SnowRock": 1.5, "BlackRock": 1.5, "Basalt": 1.4, "HayBale": 0.85, "Cabin": 4.3, "Hut": 3.3,
	"Block": 9.5, "Mesa": 14.0}
var _bank_left := Vector4.ZERO
var _bank_right := Vector4.ZERO
var _peaks: Array[MeshInstance3D] = []
var peak_look: ShaderMaterial             # Scenery gives the mountains the colour of the air.
var _finish_name: Label3D
var _finish_gantry: Node3D
var _finish_boards: Node3D
var reach := CHUNK_COUNT                   # How many pieces are shown. Fewer with two views on one screen.
var _finish_tiles: Node3D
var road_look: ShaderMaterial              # Scenery changes these for weather and night.


func _ready() -> void:
	_rng.seed = 7
	_props = _meshes_of("res://models/props.glb")
	_props.merge(_meshes_of("res://models/biomes.glb"))
	_walls = _meshes_of("res://models/walls.glb")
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
	_set_biome()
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
		chunk.root.visible = i < reach
		chunk.strips[Strip.GRASS].visible = chunk.grown and i < GRASSY
		chunk.strips[Strip.MEADOW].visible = chunk.grown and i < GRASSY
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
	_finish.visible = not endless and to_finish > -100.0 and to_finish < 2000.0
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
	frame.origin.y = route.height_at(at) - route.height_at(distance)
	if absf(map.landmark.x) > 40.0:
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
	var parts := _meshes_of("res://models/biomes.glb")
	_landmark = Node3D.new()
	add_child(_landmark)
	_add_mesh(_landmark, parts[model])
	_find_feet(parts[model])


## The feet of a gate over the road are solid, like a tree: nothing else keeps you from driving round it.
func _find_feet(mesh: Mesh) -> void:
	_feet.clear()
	if absf(map.landmark.x) > 30.0:
		return
	# Where the model cuts through a level half a metre above the road.
	var low: Array[Vector2] = []
	var faces := mesh.get_faces()
	for i in range(0, faces.size() - 2, 3):
		for k in 3:
			var a := faces[i + k]
			var b := faces[i + (k + 1) % 3]
			if (a.y - 0.5) * (b.y - 0.5) < 0.0:
				var cut := a.lerp(b, (0.5 - a.y) / (b.y - a.y))
				low.append(Vector2(cut.x, cut.z))
	low.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var groups: Array[Rect2] = []
	for point in low:
		if groups.is_empty() or point.x > groups[-1].end.x + 2.5:
			groups.append(Rect2(point, Vector2.ZERO))
		else:
			groups[-1] = groups[-1].expand(point)
	var at: float = map.landmark.at + map.landmark.get("ahead", 0.0)
	var L := Route.Line
	for foot in groups:
		if foot.size.x > 60.0:
			continue                                   # A floor or a deck, nothing that stands in the way.
		var from: float = map.landmark.x + foot.position.x
		var to: float = map.landmark.x + foot.end.x
		var lines := route.lines_at(at - foot.get_center().y)
		# Nothing stands on the asphalt: a foot ends where the road begins.
		for road: Vector2 in [Vector2(lines[L.EDGE_LEFT], lines[L.RIGHT]), Vector2(lines[L.OTHER_LEFT], lines[L.EDGE_RIGHT])]:
			if (from + to) / 2.0 < road.x:
				to = minf(to, road.x - 0.2)
			elif (from + to) / 2.0 > road.y:
				from = maxf(from, road.y + 0.2)
			else:
				to = from
		if to - from > 0.3:
			_feet.append(Rect2(from, at - foot.end.y, to - from, maxf(foot.size.y, 0.6)))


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
	middle = Middle.new(route, hash([info.id, "middle"]))
	_city = {}
	_build_landmark()
	_build_peaks()
	_biome = info.get("biome", {})
	if _ground:
		_set_biome()
		_ground.set_shader_parameter("water", 1.0 if _biome.get("water", 0) > 0 else 0.0)
	var meshes := _meshes_of("res://models/city_%s.glb" % info.id)
	for key: String in meshes:
		var mesh: ArrayMesh = meshes[key]
		for i in mesh.get_surface_count():
			mesh.surface_set_material(i, _city_look[mesh.surface_get_material(i).resource_name.get_slice(".", 0)])
		_city[int(key.substr(1))] = mesh
	if not _chunks.is_empty():
		_build_walls()
	_overhead = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s/overhead.json" % info.id))


## Gives the land, the road and the mountains the look of this map.
func _set_biome() -> void:
	var land: Array = _biome.get("land", ["#4c6633", "#668033"])
	var rock: Array = _biome.get("rock", ["#3f5943", "#7c756d"])
	_bank_left = _vector(_biome.get("bank_left", [0, 0, 8, 60]))
	_bank_right = _vector(_biome.get("bank_right", [0, 0, 8, 60]))
	for look: ShaderMaterial in [_land, _grass, _ground]:
		look.set_shader_parameter("bank_left", _bank_left)
		look.set_shader_parameter("bank_right", _bank_right)
		look.set_shader_parameter("painted", 1.0)
		look.set_shader_parameter("low_tint", Color(land[0]))
		look.set_shader_parameter("high_tint", Color(land[1]))
	_grass.set_shader_parameter("tint", Color(land[1]))
	_land.set_shader_parameter("dirt_tint", dirt_color())
	var wild := Color(_biome.get("wild", "#5f8040"))
	_land.set_shader_parameter("wild_tint", wild)
	for i in 2:
		_shrub_looks[i].albedo_color = wild.darkened(0.30) if i == 0 else wild.lightened(0.10)
		_shrub_looks[i].roughness = 1.0
		_shrub_looks[i].cull_mode = BaseMaterial3D.CULL_DISABLED
	for look: ShaderMaterial in [road_look, _shoulder]:
		look.set_shader_parameter("clean", 1.0)
	peak_look.set_shader_parameter("foot", Color(rock[0]))
	peak_look.set_shader_parameter("rocks", Color(rock[1]))
	peak_look.set_shader_parameter("snow_line", _biome.get("snow", 2.0))
	var woods: Array = _biome.get("scatter", [])
	for chunk in _chunks:
		for i in chunk.woods.size():
			chunk.woods[i].visible = i < woods.size()          # What this map has no use for keeps its old shape, unseen.
			if i < woods.size():
				chunk.woods[i].multimesh.mesh = _props[woods[i][0]]


func dirt_color() -> Color:
	return Color(_biome.get("dirt", "#8a6a4a"))


static func _vector(list: Array) -> Vector4:
	return Vector4(list[0], list[1], list[2], list[3])


## Height of the land beside a designed highway. The same as bank_at() in shaders/road.gdshaderinc.
func bank_height(out_by: float, distance: float, left: bool) -> float:
	var b := _bank_left if left else _bank_right
	var turn := distance * TAU / 4000.0
	var side := 0.0 if left else 2.4
	var dirt := route.dirt_at(distance) if left else route.far_dirt_at(distance)
	b.z = maxf(b.z, dirt + 0.5)
	b.w = maxf(b.w, b.z + 8.0)
	var roll := 0.55 * sin(turn * 7.0 + side) + 0.30 * sin(turn * 13.0 + out_by * 0.03 + side * 2.0) + 0.15 * sin(turn * 29.0 - out_by * 0.06)
	return 0.75 * smoothstep(dirt + 0.3, dirt + 3.2, out_by) + smoothstep(b.z, b.w, out_by) * (b.x + b.y * roll)


## Height of the land under a car at `x` metres across: the rough middle, or the land beside the road.
func land_under(distance: float, x: float) -> float:
	var left := route.line_at(Route.Line.EDGE_LEFT, distance)
	if x < left:
		return bank_height(left - x, distance, true)
	if route.kind_at(distance) == Route.Kind.DIVIDED:
		var right := route.line_at(Route.Line.EDGE_RIGHT, distance)
		if x > right:
			return bank_height(x - right, distance, false)
	return route.mid_height(distance, x)


## The sea: land this low is under water.
func under_water(height: float) -> bool:
	return height < -4.5 and _biome.get("water", 0) > 0


## The tree, rock or house a car of this size touches here: metres across, metres along and its radius. The radius is 0 if there is none.
func solid_at(distance: float, x: float, half_wide: float, half_long: float) -> Vector3:
	var index := floori(distance / CHUNK_LENGTH)
	for chunk in _chunks:
		if absi(chunk.index - index) > 1:
			continue
		for solid in chunk.solids:
			if absf(solid.x - x) < solid.z + half_wide and absf(solid.y - distance) < solid.z + half_long:
				return solid
	for foot in _feet:
		if x + half_wide > foot.position.x and x - half_wide < foot.end.x and distance + half_long > foot.position.y and distance - half_long < foot.end.y:
			return Vector3(foot.get_center().x, foot.get_center().y, foot.size.x / 2.0)
	return Vector3.ZERO


## Trees and rocks of one piece: always the same ones at the same spot.
func _plant(chunk: Chunk, index: int) -> void:
	var list: Array = _biome.get("scatter", [])
	var luck := RandomNumberGenerator.new()
	var start := route._pose_of(index * 4).affine_inverse()
	chunk.planted.clear()
	chunk.solids.clear()
	for i in list.size():
		var kind: Array = list[i]
		var woods := chunk.woods[i].multimesh
		luck.seed = hash([posmod(index, route.chunks), i, map.id])
		var many := mini(woods.instance_count, int(kind[1] + luck.randf()))
		var placed := 0
		for k in many:
			var along := luck.randf() * CHUNK_LENGTH
			var left := luck.randf() < 0.5
			var out_by := lerpf(maxf(kind[2], Route.DIRT + 3.0), maxf(kind[3], Route.DIRT + 26.0), pow(luck.randf(), 1.25))     # Never in the dirt: you drive there.
			var size := luck.randf_range(kind[4], kind[5])
			var turn := luck.randf() * TAU
			var distance := index * CHUNK_LENGTH + along
			var high := bank_height(out_by, distance, left)
			if route.has(Route.TUNNEL, distance) or route.has(Route.TUNNEL, distance + 25.0) or route.has(Route.TUNNEL, distance - 25.0):
				continue
			if high < -4.0 and _biome.get("water", 0) > 0:
				continue
			var x := route.line_at(Route.Line.EDGE_LEFT, distance) - out_by if left else route.line_at(Route.Line.EDGE_RIGHT, distance) + out_by
			if not route.has_land(x + signf(x) * 4.0, distance):
				continue
			var frame := start * route.pose_at(distance)
			var spot := frame * Vector3(x, 0, 0)
			spot.y = high - 0.12 + Route._climb(route.slope_of(index), along) - route.lift_at(distance)
			if kind[0].begins_with("Tower") or kind[0] == "Cabin" or kind[0] == "NeonSign":
				turn = PI / 2.0 if left else -PI / 2.0                    # Their front faces the road.
			woods.set_instance_transform(placed, Transform3D((frame.basis * Basis(Vector3.UP, turn)).scaled(Vector3.ONE * size), spot))
			chunk.planted.append(spot)
			if SOLID.has(kind[0]):
				chunk.solids.append(Vector3(x, distance, SOLID[kind[0]] * size))
			placed += 1
		woods.visible_instance_count = placed


## What is built on the way tints these with its own colours, stored in the mesh.
func _city_materials() -> Dictionary:
	var looks := {"Concrete": [Color(0.72, 0.71, 0.68), 0.85, 0.0], "Glow": [Color(1, 0.96, 0.88), 0.5, 0.0]}
	var made := {}
	for key: String in looks:
		var look: Array = looks[key]
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.roughness = look[1]
		material.metallic = look[2]
		material.albedo_color = look[0]
		made[key] = material
	made.Glow.emission_enabled = true
	made.Glow.emission = Color(1, 0.95, 0.85)
	return made


func _build_ground() -> void:
	_ground = ShaderMaterial.new()
	_ground.shader = load("res://shaders/ground.gdshader")
	_ground.set_shader_parameter("grass_tex", load("res://textures/grass.png"))
	_ground.set_shader_parameter("waves", load("res://textures/puddles.png"))
	var plane := PlaneMesh.new()
	plane.size = Vector2(5600, 5600)
	plane.subdivide_width = 190
	plane.subdivide_depth = 190
	plane.material = _ground
	_add_mesh(self, plane).custom_aabb = AABB(Vector3(-2800, -500, -2800), Vector3(5600, 1000, 5600))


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
	for band: Array in [[0.0, 13.0, 4], [13.0, 19.0, 6], [19.0, 38.0, 5], [38.0, FIELD, 5]]:
		wide.append([L.EDGE_LEFT, -band[1], L.EDGE_LEFT, -band[0], band[2], -0.11])
		wide.append([L.EDGE_RIGHT, band[0], L.EDGE_RIGHT, band[1], band[2], -0.11])
	wide.append([L.RIGHT, -0.1, L.OTHER_LEFT, 0.1, 12, -0.05])
	_strips.append(_bands(wide, land))
	_beside_look = beside
	_strips.append(_beside_mesh(beside))
	_strips.append(_grass_mesh([[L.EDGE_LEFT, -1.9, -0.05, Part.POSTS_LEFT], [L.EDGE_RIGHT, 0.05, 1.9, Part.POSTS_RIGHT]], 420, 0.24))
	_strips.append(_grass_mesh([[L.EDGE_LEFT, -29.0, -Route.DIRT - 1.2, Part.ALWAYS], [L.EDGE_RIGHT, Route.DIRT + 1.2, 28.0, Part.ALWAYS]], 1500, 0.42))
	for i in 3:
		_strips.append(ArrayMesh.new())
	_build_walls()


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
	# What, turned, and which line it stands at. The parts are told apart by their material.
	for part: Array in [[_props.Median, Basis.IDENTITY, -1], [_props.Side, turned, L.EDGE_LEFT], [_props.Side, Basis.IDENTITY, L.EDGE_RIGHT],
			[_props.Posts, turned, L.EDGE_LEFT], [_props.Posts, Basis.IDENTITY, L.EDGE_RIGHT], [_props.Lamp, turned, L.EDGE_LEFT],
			[_props.Lamp, Basis.IDENTITY, L.EDGE_RIGHT]]:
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
						between = 0.86
					elif point.x < 0.0:
						point.x += 1.0
					else:
						between = 1.0
						point.x -= 1.0
				elif mesh == _props.Side:
					piece = (Part.PAVEMENT_LEFT if left else Part.PAVEMENT_RIGHT) if kind in ["KerbBlack", "KerbWhite", "Pavement"] else Part.POLES_LEFT if left else Part.POLES_RIGHT
				elif mesh == _props.Posts:
					piece = Part.POSTS_LEFT if left else Part.POSTS_RIGHT
				else:
					piece = Part.LAMPS
					point.x += -Route.DIRT - 1.5 if left else Route.DIRT + 1.5
				points.append(point)
				normals.append(part[1] * up[i])
				colors.append(color)
				looks.append(look)
				belongs.append_array([from, to, between, piece])
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in index.size():
				order.append(first + index[i])
	return _mesh_of(points, normals, looks, belongs, order, colors, material)


## The wall or fence of this map along some lines of the road: [turned, line].
func _wall_mesh(places: Array) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var looks := PackedVector2Array()
	var belongs := PackedFloat32Array()
	var order := PackedInt32Array()
	var mesh: Mesh = _walls["Wall_" + map.id] if _walls.has("Wall_" + map.id) else _walls.Wall_alpine
	for place: Array in places:
		var turn: Basis = place[0]
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var source := mesh.surface_get_material(surface) as BaseMaterial3D
			var color := source.albedo_color.srgb_to_linear()
			var look := Vector2(clampf(source.emission_energy_multiplier / 10.0, 0.0, 0.99) if source.emission_enabled else 0.0, source.roughness)
			var first := points.size()
			var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var up: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for i in at.size():
				points.append(turn * at[i])
				normals.append(turn * up[i])
				colors.append(color)
				looks.append(look)
				belongs.append_array([place[1], place[1], 0.0, Part.ALWAYS])
			for i: int in arrays[Mesh.ARRAY_INDEX]:
				order.append(first + i)
	return _mesh_of(points, normals, looks, belongs, order, colors, _beside_look)


## Another map has another kind of wall.
func _build_walls() -> void:
	var L := Route.Line
	var turned := Basis(Vector3.UP, PI)
	_strips[Strip.WALL_LEFT] = _wall_mesh([[turned, L.EDGE_LEFT]])
	_strips[Strip.WALL_MID] = _wall_mesh([[Basis.IDENTITY, L.RIGHT]])
	_strips[Strip.WALL_BRIDGE] = _wall_mesh([[turned, L.EDGE_LEFT], [Basis.IDENTITY, L.RIGHT], [turned, L.OTHER_LEFT], [Basis.IDENTITY, L.EDGE_RIGHT]])
	for chunk in _chunks:
		for i: int in [Strip.WALL_LEFT, Strip.WALL_MID, Strip.WALL_BRIDGE]:
			chunk.strips[i].mesh = _strips[i]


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
		strip.custom_aabb = AABB(Vector3(-220, -8, -220), Vector3(440, 24, 440)) if i == Strip.FIELD else AABB(Vector3(-130, -6, -125), Vector3(260, 22, 250))
		strip.set_instance_shader_parameter("road_offset", slot * CHUNK_LENGTH)
		if i == Strip.GRASS or i == Strip.MEADOW:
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
	for i in 2:
		var shrubs := MultiMeshInstance3D.new()
		shrubs.multimesh = MultiMesh.new()
		shrubs.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		shrubs.multimesh.mesh = _props.Shrub if i == 0 else _walls.Tuft
		shrubs.multimesh.instance_count = 8
		shrubs.multimesh.visible_instance_count = 0
		shrubs.material_override = _shrub_looks[i]
		chunk.root.add_child(shrubs)
		chunk.shrubs.append(shrubs)
	# x counts from the outer edge of the road: below 0 on the left, above 0 on the right.
	for z: float in [-10.0, 10.0]:
		chunk.chevrons.append(_prop(chunk, "ChevronRight", Vector3(0, 0.25, z), 0.0, 1.7, "chevron"))
	if slot % GANTRY_EVERY == 3:
		chunk.gantry = _prop(chunk, "GantryWide", Vector3.ZERO, 0.0, 1.0, "gantry")
		chunk.boards = _add_mesh(chunk.gantry, _props.GantryBoards)
		for x: float in [-3.5, 3.5]:
			chunk.gantry_signs.append(_text(chunk.boards, Vector3(x, 7.9, 0.82), LIGHT_TEXT))
	return chunk


func _fill_chunk(chunk: Chunk, index: int) -> void:
	chunk.index = index
	var number := posmod(index, route.chunks)
	var turn := route.turn_of(index)
	var a := route.lines[number]
	var b := route.lines[posmod(index + 1, route.chunks)]
	var lanes := route.lanes[number]
	var tunnel := lanes[3] & Route.TUNNEL > 0
	var bridge := lanes[3] & Route.BRIDGE > 0
	var parts := 1
	var drop := Vector2(route.lift[number], route.lift[posmod(index + 1, route.chunks)])
	var high := maxf(drop.x, drop.y)
	if map.get("lamps", false) and not (bridge or high > 0.05 or tunnel):
		parts |= 1 << Part.LAMPS
	chunk.strips[Strip.WALL_BRIDGE].visible = bridge or high > 0.05
	chunk.strips[Strip.WALL_LEFT].visible = route.walls[number] & Route.WALL_LEFT > 0
	chunk.strips[Strip.WALL_MID].visible = route.walls[number] & Route.WALL_MID > 0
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
		strip.set_instance_shader_parameter("dirt_wide", Vector4(route.dirt[number], route.dirt[posmod(index + 1, route.chunks)], route.far_dirt[number], route.far_dirt[posmod(index + 1, route.chunks)]))
		strip.set_instance_shader_parameter("road_info", Vector4(lanes[1], lanes[2], lanes[0], parts))
	chunk.city.mesh = _city.get(number)
	chunk.strips[Strip.FIELD].set_instance_shader_parameter("drop", drop)
	_plant(chunk, index)
	_dress_middle(chunk, index)
	var grown: bool = _biome.get("blades", false) and high < 0.1 and not tunnel
	chunk.grown = grown
	for prop in chunk.props:
		var at: Vector3 = prop.at
		var turn_it: Basis = prop.basis
		var along := CHUNK_LENGTH / 2.0 - at.z
		match prop.use:
			"chevron":
				# On the outside of sharp bends, starting a little before them.
				var worst := turn
				for ahead in 2:
					if absf(route.turn_of(index + ahead)) > absf(worst):
						worst = route.turn_of(index + ahead)
				prop.node.visible = absf(worst) >= SHARP and not tunnel
				prop.node.mesh = _props.ChevronRight if worst > 0.0 else _props.ChevronLeft
				at.x = -route.dirt_at(index * CHUNK_LENGTH + along) - 1.9 if worst > 0.0 else route.far_dirt_at(index * CHUNK_LENGTH + along) + 1.9
		if prop.use != "gantry":
			var x := at.x + route.line_at(Route.Line.EDGE_LEFT if at.x < 0.0 else Route.Line.EDGE_RIGHT, index * CHUNK_LENGTH + along)
			# Not where the inside of a tight bend would put it back on the road.
			if x * route.bend_at(index * CHUNK_LENGTH + along) > 0.7 or not route.has_land(x + signf(x) * 0.2, number * CHUNK_LENGTH + along):
				prop.node.visible = false
			_put(prop.node, index, Vector3(x, at.y, at.z), turn_it)
	if chunk.gantry:
		# It spans everything you can drive on, so its legs are never in the way.
		var across := route.line_at(Route.Line.EDGE_RIGHT, index * CHUNK_LENGTH + 20.0) - route.line_at(Route.Line.EDGE_LEFT, index * CHUNK_LENGTH + 20.0) + 2.0 * route.dirt_at(index * CHUNK_LENGTH + 20.0)
		chunk.gantry.visible = across < 74.0 and not bridge and not tunnel and high < 0.05 and not _overhead.any(func(at: float) -> bool: return absf(at - number * CHUNK_LENGTH - 20.0) < 45.0)
		var centre := _centre(index * CHUNK_LENGTH + 20.0)
		_put(chunk.gantry, index, Vector3(centre, 0, 0), Basis.IDENTITY)
		chunk.boards.position.x = -centre
		_write_gantry(chunk, number * CHUNK_LENGTH)


func _dress_middle(chunk: Chunk, index: int) -> void:
	var start := route._pose_of(index * 4).affine_inverse()
	var placed := [0, 0]
	for plant: Dictionary in middle.plants(index):
		var sort := int(plant.tall)
		if placed[sort] >= 8:
			continue
		var at: float = index * CHUNK_LENGTH + plant.along
		var frame := start * route.pose_at(at)
		var spot := frame * Vector3(plant.x, 0, 0)
		spot.y = Route._climb(route.slope_of(index), plant.along) + route.mid_height(at, plant.x) - 0.10
		chunk.shrubs[sort].multimesh.set_instance_transform(placed[sort], Transform3D((frame.basis * Basis(Vector3.UP, plant.turn)).scaled(Vector3.ONE * plant.size), spot))
		placed[sort] += 1
	for sort in 2:
		chunk.shrubs[sort].multimesh.visible_instance_count = placed[sort]


## Middle of the whole road, both directions.
func _centre(distance: float) -> float:
	return (route.line_at(Route.Line.EDGE_LEFT, distance) + route.line_at(Route.Line.EDGE_RIGHT, distance)) / 2.0


## Places something in a chunk. `at.z` runs from +20 (start) to -20 (end).
func _put(node: Node3D, index: int, at: Vector3, basis_: Basis) -> void:
	var along := CHUNK_LENGTH / 2.0 - at.z
	var frame := route._pose_of(index * 4).affine_inverse() * route.pose_at(index * CHUNK_LENGTH + along)
	var spot := frame * Vector3(at.x, at.y, 0)
	spot.y += Route._climb(route.slope_of(index), along)
	node.transform = Transform3D(frame.basis * basis_, spot)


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
	_finish_gantry = _add_mesh(_finish, _props.GantryWide)
	_finish_boards = _add_mesh(_finish_gantry, _props.GantryBoards)
	_finish_name = _text(_finish_boards, Vector3(-3.5, 7.9, 0.82), LIGHT_TEXT)
	_text(_finish_boards, Vector3(3.5, 7.9, 0.82), LIGHT_TEXT).text = "FINISH"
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
	_finish_gantry.position.x = _centre(at)
	_finish_boards.position.x = -_centre(at)
	var from := route.line_at(Route.Line.LEFT, at)
	var to := route.line_at(Route.Line.EDGE_RIGHT, at)
	_finish_tiles.transform = Transform3D(Basis.from_scale(Vector3(to - from, 1, 1)), Vector3((from + to) / 2.0, 0, 0))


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
	chunk.props.append({"node": node, "at": at, "basis": Basis(Vector3.UP, turn).scaled(Vector3.ONE * grow), "use": use})
	return node


func _add_mesh(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	parent.add_child(node)
	return node
