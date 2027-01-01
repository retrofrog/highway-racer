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
}

static var _paints := {}
static var _cloths := {}

var size: Vector3
var _wheels: Array[Node3D] = []
var _front_wheels: Array[Node3D] = []
var _brake_light: Node3D
var _meshes: Array[Node] = []
var _fade := 0.0
var _blinkers := {}


## Jackets of motorbike riders. The green ones are motorcycle taxis.
const JACKETS := [Color(0.02, 0.36, 0.10), Color(0.02, 0.36, 0.10), Color(0.02, 0.36, 0.10), Color(0.03, 0.03, 0.04), Color(0.10, 0.13, 0.20), Color(0.42, 0.05, 0.05), Color(0.55, 0.55, 0.52), Color(0.60, 0.30, 0.04)]


## `look`: any number; riders with different numbers wear different jackets.
static func create(kind: String, color: Color, look := 0) -> CarModel:
	var car := CarModel.new()
	car._build(kind, color, look)
	return car


func set_braking(on: bool) -> void:
	_brake_light.visible = on


## 0 is solid, 1 cannot be seen.
func set_fade(amount: float) -> void:
	if is_equal_approx(amount, _fade):
		return
	_fade = amount
	if _meshes.is_empty():
		_meshes = get_child(0).find_children("*", "MeshInstance3D", true, false)
	for mesh: MeshInstance3D in _meshes:
		mesh.transparency = amount


## side: -1 left, 1 right, 0 both off.
func set_blinker(side: int, lit: bool) -> void:
	for key: int in _blinkers:
		_blinkers[key].visible = lit and key == side


## Both sides at once, as on a vehicle that stands at the roadside.
func set_hazards(lit: bool) -> void:
	for key: int in _blinkers:
		_blinkers[key].visible = lit


func roll_wheels(metres: float) -> void:
	for wheel in _wheels:
		wheel.rotation.x = wrapf(wheel.rotation.x - metres / wheel.position.y, -PI, PI)


func set_shadow_only(on: bool) -> void:
	for mesh: MeshInstance3D in get_child(0).find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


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
		elif body.mesh.surface_get_material(i).resource_name == "Jacket":
			body.set_surface_override_material(i, _cloth(JACKETS[look % JACKETS.size()]))
	set_braking(false)
	set_blinker(0, false)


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
