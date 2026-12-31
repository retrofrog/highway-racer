class_name NitroFlames
extends Node3D
## Blue exhaust flames and the glow they throw on the road.

const EXHAUSTS := [Vector3(-0.30, 0.315, 2.36), Vector3(0.30, 0.315, 2.36)]

var _cones: Array[MeshInstance3D] = []
var _light: OmniLight3D


func _ready() -> void:
	for at: Vector3 in EXHAUSTS:
		_cones.append(_cone(at, 0.13, 1.5, Color(0.10, 0.35, 1.0), 2.5))
		_cones.append(_cone(at, 0.075, 0.85, Color(0.75, 0.9, 1.0), 4.0))
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.6, 3.0)
	_light.light_color = Color(0.3, 0.55, 1.0)
	_light.omni_range = 7.0
	_light.light_specular = 0.05     # Keeps a hard blob off the wet road.
	add_child(_light)
	show_boost(0.0)


func show_boost(strength: float) -> void:
	visible = strength > 0.01
	if not visible:
		return
	for cone in _cones:
		cone.scale = Vector3(1, 1, strength * randf_range(0.7, 1.15))
	_light.light_energy = strength * randf_range(2.6, 3.6)


func _cone(at: Vector3, radius: float, length: float, color: Color, glow: float) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(color.r * glow, color.g * glow, color.b * glow, 0.8)
	material.disable_fog = true
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = 0.0
	mesh.height = length
	mesh.radial_segments = 12
	mesh.cap_bottom = false
	mesh.material = material
	# The pivot sits at the exhaust, so scaling stretches the flame backwards.
	var pivot := MeshInstance3D.new()
	pivot.position = at
	add_child(pivot)
	var flame := MeshInstance3D.new()
	flame.mesh = mesh
	flame.rotation.x = PI / 2
	flame.position.z = length / 2
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pivot.add_child(flame)
	return pivot
