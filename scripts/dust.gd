class_name Dust
extends CPUParticles3D
## Dirt thrown up by the rear wheels off the road.

func _ready() -> void:
	position = Vector3(0, 0.15, 2.3)
	amount = 110
	lifetime = 0.9
	local_coords = true          # The road moves past, not the car, so dust is given the road's speed.
	emitting = false
	emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	emission_box_extents = Vector3(0.95, 0.1, 0.2)
	direction = Vector3(0, 0.25, 1)
	spread = 14.0
	gravity = Vector3(0, 0.6, 0)
	scale_amount_min = 1.0
	scale_amount_max = 2.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.34))
	fade.set_color(1, Color(1.12, 1.12, 1.12, 0.0))
	color_ramp = fade
	var spot := GradientTexture2D.new()
	spot.fill = GradientTexture2D.FILL_RADIAL
	spot.fill_from = Vector2(0.5, 0.5)
	spot.fill_to = Vector2(0.5, 0.0)
	spot.gradient = Gradient.new()
	spot.gradient.set_color(0, Color.WHITE)
	spot.gradient.set_color(1, Color(1, 1, 1, 0))
	var material := StandardMaterial3D.new()
	material.albedo_texture = spot
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true      # Without this, unused particles show as a black disc.
	var quad := QuadMesh.new()
	quad.size = Vector2(1.1, 1.1)
	quad.material = material
	mesh = quad


## The colour of the ground on this map.
func tint(ground: Color) -> void:
	color = ground.darkened(0.04)


## Water thrown up from a wet road instead of dirt: finer, paler and further.
func be_spray(tone: Color) -> void:
	color = tone
	lifetime = 0.7
	emission_box_extents = Vector3(0.85, 0.08, 0.2)
	scale_amount_min = 0.8
	scale_amount_max = 1.7


func show_dirt(rough: float, speed: float, from := 5.0) -> void:
	emitting = rough > 0.3 and speed > from
	initial_velocity_min = speed * 0.08
	initial_velocity_max = speed * 0.30
