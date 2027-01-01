class_name Wind
extends Node3D
## The air you drive through, seen from the driver's seat: long streaks past the windows, and specks from the road.

const FROM := 34.0               # m/s: nothing below 120 km/h.

var _streaks: CPUParticles3D
var _specks: CPUParticles3D
var _air: StandardMaterial3D
var _bits: StandardMaterial3D
var _ground := Color.WHITE


func _ready() -> void:
	_air = _look()
	_bits = _look()
	_streaks = _emitter(130, 0.42, Vector2(0.016, 3.4), _air)
	_streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING       # Round the car, never through it.
	_streaks.emission_ring_axis = Vector3.BACK
	_streaks.emission_ring_height = 26.0
	_streaks.emission_ring_inner_radius = 1.9
	_streaks.emission_ring_radius = 7.0
	_streaks.position = Vector3(0, 1.5, -24)
	_specks = _emitter(46, 0.40, Vector2(0.035, 0.22), _bits)
	_specks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_specks.emission_box_extents = Vector3(7.0, 0.9, 12.0)
	_specks.position = Vector3(0, 1.3, -26)
	_specks.direction = Vector3(0, 0.03, 1)
	visible = false


func tint(ground: Color) -> void:
	_ground = ground


func blow(speed: float, boost: float, rough: float, on: bool, dark: bool) -> void:
	var strength := clampf((speed - FROM) / 52.0, 0.0, 1.0)
	visible = on and strength > 0.0
	if not visible:
		return
	_air.albedo_color = Color(0.93, 0.97, 1.0, (0.07 + 0.30 * strength + 0.18 * boost) * (0.4 if dark else 1.0))
	_bits.albedo_color = Color(_ground.lightened(0.25), 0.25 + 0.35 * strength + 0.3 * rough)
	for air: CPUParticles3D in [_streaks, _specks]:
		air.initial_velocity_min = speed * 1.0
		air.initial_velocity_max = speed * 1.25
	_streaks.scale_amount_min = 0.5 + 0.5 * strength
	_streaks.scale_amount_max = 0.9 + 0.8 * strength + 0.5 * boost


static func _look() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	return material


func _emitter(amount: int, lifetime: float, size: Vector2, material: Material) -> CPUParticles3D:
	var air := CPUParticles3D.new()
	air.amount = amount
	air.lifetime = lifetime
	air.local_coords = true
	air.direction = Vector3.BACK
	air.spread = 1.2
	air.gravity = Vector3.ZERO
	air.particle_flag_align_y = true
	air.layers = 4                   # Not in the mirrors.
	air.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = material
	air.mesh = quad
	add_child(air)
	return air
