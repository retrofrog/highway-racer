class_name MotionBlur
extends MeshInstance3D
## Full-screen motion blur, attached to the game camera. See shaders/motion_blur.gdshader.

const EXPOSURE := 1.0 / 105.0    # Seconds. Longer smears more.

var _look: ShaderMaterial
var _last_yaw := 0.0


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mesh = quad
	_look = ShaderMaterial.new()
	_look.shader = load("res://shaders/motion_blur.gdshader")
	_look.render_priority = -100     # Before flames, dust and other see-through things.
	material_override = _look
	extra_cull_margin = 16384.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layers = 4                       # Not for the mirror.


func update(delta: float, player: PlayerCar, camera: Camera3D) -> void:
	visible = player.speed > 8.0 and not player.crashed
	# From the seat the world rushes by more, the faster you go.
	var exposure := EXPOSURE * (1.0 + (0.55 * clampf(player.speed / 80.0, 0.0, 1.0) if player.cockpit.visible else 0.0))
	_look.set_shader_parameter("most", 0.062 if player.cockpit.visible else 0.045)
	var yaw := camera.global_rotation.y
	var turned := angle_difference(_last_yaw, yaw) / maxf(delta, 0.001)
	_last_yaw = yaw
	# The world comes towards us along the road; the camera may look a little aside.
	var moved := camera.basis.inverse() * Vector3(-sin(player.heading), -player.climb, cos(player.heading)) * player.speed * exposure
	_look.set_shader_parameter("step_back", moved)
	_look.set_shader_parameter("turn", clampf(turned, -1.5, 1.5) * EXPOSURE)
	_look.set_shader_parameter("tall", player.model.size.y + 0.5)
	_look.set_shader_parameter("to_car", Projection(player.transform.affine_inverse() * camera.transform))
