class_name CarModel
extends Node3D
## A vehicle built in Blender (see blender/cars.py). Gameplay relies on `size`,
## set_braking(), set_blinker() and roll_wheels().

## Collision size: width, height, length.
const SPECS := {
	"gt": Vector3(1.95, 1.2, 4.5),
	"hyper": Vector3(1.98, 1.2, 4.5),
	"sport": Vector3(1.9, 1.2, 4.4),
	"hachi": Vector3(1.72, 1.33, 4.3),
	"sedan": Vector3(1.8, 1.45, 4.5),
	"suv": Vector3(1.9, 1.7, 4.6),
	"van": Vector3(2.0, 2.2, 5.2),
	"pickup": Vector3(1.75, 1.95, 4.5),
	"truck": Vector3(2.4, 3.5, 10.0),
	"bus": Vector3(2.5, 3.3, 11.0),
	"angkot": Vector3(1.65, 1.9, 4.0),
	"motorbike": Vector3(0.75, 1.7, 1.9),
	"hatch": Vector3(1.72, 1.5, 3.8),
	"mpv": Vector3(1.76, 1.68, 4.4),
	"dcab": Vector3(1.86, 1.78, 5.2),
	"taxi": Vector3(1.8, 1.57, 4.5),
	"boxvan": Vector3(1.86, 2.55, 4.5),
	"dumptruck": Vector3(2.4, 3.45, 10.0),
	"tanker": Vector3(2.4, 3.45, 10.0),
}

static var _paints := {}
static var _cloths := {}
static var _far_meshes := {}            # Every kind as one simple piece (blender/far_cars.py).
static var _window: StandardMaterial3D
static var _halos := {}                 # Glare round the lamps, by kind.
static var _halo_look: ShaderMaterial
static var night := false               # Lamps are on. Scenery sets it.

const FAR := 90.0                # Metres from which the simple one is shown.

var size: Vector3
var _wheels: Array[Node3D] = []
var _front_wheels: Array[Node3D] = []
var _brake_light: Node3D
var _meshes: Array[Node] = []
var _fade := 0.0
var _painted := {}               # Mesh to the surface that has the colour of the car.
var _detail: Node3D              # The full model.
var _simple: MeshInstance3D      # The simple one. Close by it only casts the shadow.
var _is_far := false
var _shadow_only := false
var _halo: MeshInstance3D
var _blinkers := {}
var _flashing := false


## Jackets of motorbike riders. The green ones are motorcycle taxis.
const JACKETS := [Color(0.02, 0.36, 0.10), Color(0.02, 0.36, 0.10), Color(0.02, 0.36, 0.10), Color(0.03, 0.03, 0.04), Color(0.10, 0.13, 0.20), Color(0.42, 0.05, 0.05), Color(0.55, 0.55, 0.52), Color(0.60, 0.30, 0.04)]


## `look`: any number; riders with different numbers wear different jackets.
static func create(kind: String, color: Color, look := 0) -> CarModel:
	var car := CarModel.new()
	car._build(kind, color, look)
	return car


## Full beam for a moment: seen by day, and a blink at night.
func flash(on: bool) -> void:
	if on != _flashing:
		_flashing = on
		_halo.visible = (night != on) and not _shadow_only


func set_braking(on: bool) -> void:
	_brake_light.visible = on


## Another colour, for a model that is used again.
func repaint(color: Color) -> void:
	for mesh: MeshInstance3D in _painted:
		mesh.set_surface_override_material(_painted[mesh], paint(color))
	_simple.set_instance_shader_parameter("paint", color)


## 0 is solid, 1 cannot be seen.
func set_fade(amount: float) -> void:
	if is_equal_approx(amount, _fade):
		return
	_fade = amount
	for mesh: MeshInstance3D in _meshes:
		mesh.transparency = amount
	_simple.transparency = amount if _is_far else 0.0


## Puts a driver who moves in the place of the one that is part of the model.
func seat_driver(kind: String) -> DriverFigure:
	var still: Node3D = _detail.find_child("Driver", true, false)
	if still == null:
		return null
	still.visible = false
	var figure := DriverFigure.create(kind, _detail.find_child("Seat", true, false).position, _detail.find_child("Hub", true, false).position)
	_detail.add_child(figure)
	for mesh: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
		_meshes.append(mesh)
	return figure


## side: -1 left, 1 right, 0 both off.
func set_blinker(side: int, lit: bool) -> void:
	for key: int in _blinkers:
		_blinkers[key].visible = lit and key == side


## Both sides at once, as on a vehicle that stands at the roadside.
func set_hazards(lit: bool) -> void:
	for key: int in _blinkers:
		_blinkers[key].visible = lit


func roll_wheels(metres: float) -> void:
	if _is_far:
		return
	for wheel in _wheels:
		wheel.rotation.x = wrapf(wheel.rotation.x - metres / wheel.position.y, -PI, PI)


func set_shadow_only(on: bool) -> void:
	_shadow_only = on
	_detail.visible = not on


## Without a shadow, for a ghost.
func set_shadow(on: bool) -> void:
	_simple.visible = on or _is_far


## Nobody can tell the simple model from the real one at this distance, and it costs a twentieth.
func show_at(distance: float) -> void:
	_halo.visible = (night != _flashing) and not _shadow_only
	var far := distance > (FAR - 6.0 if _is_far else FAR)
	if far == _is_far:
		return
	_is_far = far
	for mesh: MeshInstance3D in _meshes:
		mesh.visible = not far
	_simple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if far else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_simple.transparency = _fade if far else 0.0


## Lights and wheels as on the same vehicle in the view of the other player.
func copy_from(other: CarModel) -> void:
	_brake_light.visible = other._brake_light.visible
	for key: int in _blinkers:
		_blinkers[key].visible = other._blinkers[key].visible
	for i in _wheels.size():
		_wheels[i].rotation = other._wheels[i].rotation


## Turns the front wheels; right is positive.
func steer_wheels(angle: float) -> void:
	for wheel in _front_wheels:
		wheel.rotation.y = -angle


func _build(kind: String, color: Color, look: int) -> void:
	size = SPECS[kind]
	var scene: PackedScene = load("res://models/%s.glb" % kind)
	var root := scene.instantiate()
	add_child(root)
	_detail = root
	_brake_light = root.find_child("BrakeLight", true, false)
	_blinkers = {
		-1: root.find_child("Blinker_L", true, false),
		1: root.find_child("Blinker_R", true, false),
	}
	for wheel in root.find_children("Wheel_*", "", true, false):
		_wheels.append(wheel)
		if wheel.position.z < 0.0:
			_front_wheels.append(wheel)
	var body: MeshInstance3D = root.find_child("Body", true, false)
	for i in body.mesh.get_surface_count():
		if body.mesh.surface_get_material(i).resource_name == "Paint":
			body.set_surface_override_material(i, paint(color))
			_painted[body] = i
		elif body.mesh.surface_get_material(i).resource_name == "Window":
			body.set_surface_override_material(i, _window_look())
		elif body.mesh.surface_get_material(i).resource_name == "Jacket":
			body.set_surface_override_material(i, _cloth(JACKETS[look % JACKETS.size()]))
	# Lamps stay as they are at any distance: seeing them is what they are for.
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if mesh != _brake_light and mesh != _blinkers[-1] and mesh != _blinkers[1]:
			_meshes.append(mesh)
	_simple = MeshInstance3D.new()
	_simple.mesh = _far_mesh(kind)
	_simple.material_override = Merge.look()
	_simple.set_instance_shader_parameter("paint", color)
	_simple.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(_simple)
	_halo = MeshInstance3D.new()
	_halo.mesh = _halo_mesh(kind)
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_halo.visible = false
	_halo.extra_cull_margin = 3.0
	add_child(_halo)
	set_braking(false)
	set_blinker(0, false)


static func _halo_mesh(kind: String) -> Mesh:
	if _halos.has(kind):
		return _halos[kind]
	if _halo_look == null:
		_halo_look = ShaderMaterial.new()
		_halo_look.shader = load("res://shaders/halo.gdshader")
	var room: Vector3 = SPECS[kind]
	var high: float = {"truck": 0.95, "dumptruck": 0.95, "tanker": 0.95, "boxvan": 0.72, "dcab": 0.86, "mpv": 0.74, "bus": 0.95, "van": 0.80, "suv": 0.84, "pickup": 0.72, "angkot": 0.72}.get(kind, 0.62)
	var points := PackedVector3Array()
	var ways := PackedVector3Array()
	var colors := PackedColorArray()
	var corners := PackedVector2Array()
	for lamp: Array in [[-1.0, Color(1.0, 0.94, 0.80)], [1.0, Color(0.55, 0.035, 0.02)]]:
		for side: float in [-1.0, 1.0]:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
				points.append(Vector3(side * (room.x / 2.0 - 0.28), high, lamp[0] * room.z / 2.0))
				ways.append(Vector3(0, 0, lamp[0]))
				colors.append(lamp[1])
				corners.append(corner)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = ways
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _halo_look)
	_halos[kind] = mesh
	return mesh


static func _far_mesh(kind: String) -> Mesh:
	if _far_meshes.is_empty():
		var scene: Node = (load("res://models/far_cars.glb") as PackedScene).instantiate()
		for node: MeshInstance3D in scene.find_children("Far_*", "MeshInstance3D", true, false):
			_far_meshes[String(node.name).trim_prefix("Far_")] = node.mesh
		scene.free()
	return _far_meshes[kind]


## Tinted glass you can look through, with the sky in it.
static func _window_look() -> StandardMaterial3D:
	if _window == null:
		_window = StandardMaterial3D.new()
		_window.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_window.albedo_color = Color(0.035, 0.05, 0.06, 0.44)
		_window.roughness = 0.04
		_window.metallic_specular = 0.75
		_window.rim_enabled = true
		_window.rim = 0.35
		_window.rim_tint = 0.0
	return _window


static func _cloth(color: Color) -> StandardMaterial3D:
	if not _cloths.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.85
		_cloths[color] = material
	return _cloths[color]


static func paint(color: Color) -> StandardMaterial3D:
	if not _paints.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		material.metallic = 0.45
		material.roughness = 0.32
		material.clearcoat_enabled = true
		material.clearcoat = 1.0
		material.clearcoat_roughness = 0.04
		_paints[color] = material
	return _paints[color]
