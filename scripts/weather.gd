class_name Weather
extends MultiMeshInstance3D
## What falls or blows through the air: rain, snow, ash, sand, petals and leaves.
## One cloud of specks stays round the car, and nothing of it is drawn inside the car.
## Weather changes what you see and hear, never the grip, so a best time means the same under any sky.

const MOST := 4200
const BOX := Vector3(22.0, 12.0, 38.0)          # Small things are only seen close by, so most kinds get a smaller box that is fuller.
## count: specks at full strength. fall and wind: m/s. hold: seconds the eye holds one picture, which makes the streak.
const KINDS := {
	"rain": {"count": 4000, "fall": 9.5, "wind": Vector2(1.4, 0.0), "hold": 0.040, "width": 0.024, "size": 0.18, "tint": Color(0.86, 0.91, 0.97, 0.58), "wet": true},
	"snow": {"count": 4200, "box": Vector3(18.0, 10.0, 30.0), "fall": 1.5, "wind": Vector2(0.9, 0.4), "hold": 0.008, "width": 0.07, "size": 0.07, "sway": 0.35, "round": 1.0, "tint": Color(1.0, 1.0, 1.0, 0.9)},
	"ash": {"count": 1600, "box": Vector3(18.0, 10.0, 30.0), "fall": 0.8, "wind": Vector2(0.5, 0.2), "hold": 0.007, "width": 0.05, "size": 0.05, "sway": 0.5, "round": 1.0, "flutter": 0.6,
		"tint": Color(0.20, 0.18, 0.18, 0.85), "other": Color(0.42, 0.38, 0.36, 0.8), "embers": 0.07},
	"sand": {"count": 2200, "box": Vector3(24.0, 4.5, 40.0), "fall": 0.3, "wind": Vector2(7.0, 1.5), "hold": 0.020, "width": 0.02, "size": 0.05, "sway": 0.2, "tint": Color(0.93, 0.74, 0.50, 0.42)},
	"petals": {"count": 520, "box": Vector3(18.0, 9.0, 30.0), "fall": 1.0, "wind": Vector2(0.8, 0.3), "hold": 0.004, "width": 0.06, "size": 0.07, "sway": 0.7, "round": 1.0, "flutter": 1.0,
		"tint": Color(1.0, 0.78, 0.86, 0.95), "other": Color(1.0, 0.90, 0.93, 0.95)},
	"leaves": {"count": 380, "box": Vector3(18.0, 9.0, 30.0), "fall": 1.3, "wind": Vector2(1.2, 0.4), "hold": 0.004, "width": 0.10, "size": 0.12, "sway": 0.8, "round": 1.0, "flutter": 1.0,
		"tint": Color(0.86, 0.40, 0.10, 1.0), "other": Color(0.93, 0.68, 0.16, 1.0)},
}

var kind := ""                    # "" is dry air.
var amount := 0.0
var air := Vector3.ZERO           # How the air moves past the car, m/s. Tests read it.
var roof := Vector2(1000, 1000)   # A tunnel from here to there, in metres ahead of the car.
var covered := false              # The car itself is under that roof.

var _look: ShaderMaterial
var _box := BOX
var _offset := Vector3.ZERO
var _clock := 0.0
var _last_x := 0.0


func _ready() -> void:
	_look = ShaderMaterial.new()
	_look.shader = preload("res://shaders/weather.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in MOST:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	material_override = _look
	_look.render_priority = 1          # After the wet windscreen, which shows a copy of the view without anything see-through in it.
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-20, -6, -45), Vector3(40, 26, 62))      # The shader places the specks, so the engine is told where they are.
	visible = false


## `daylight` is 1 under a full sun. `lamps` is true when cars drive with their lights on.
func change(to: String, how_much: float, daylight: float, lamps: bool) -> void:
	kind = to if KINDS.has(to) and how_much > 0.0 else ""
	amount = how_much if kind != "" else 0.0
	visible = kind != ""
	air = Vector3.ZERO
	if kind == "":
		return
	var facts: Dictionary = KINDS[kind]
	multimesh.visible_instance_count = clampi(int(facts.count * amount), 1, MOST)
	_box = facts.get("box", BOX)
	var light := clampf(daylight, 0.22, 1.0)
	var tint: Color = facts.tint
	var other: Color = facts.get("other", tint)
	_look.set_shader_parameter("box", _box)
	_look.set_shader_parameter("centre", Vector3(0.0, _box.y / 2.0 - minf(2.0, _box.y * 0.2), -_box.z * 0.28))
	_look.set_shader_parameter("width", facts.width)
	_look.set_shader_parameter("size", facts.size)
	_look.set_shader_parameter("sway", facts.get("sway", 0.0))
	_look.set_shader_parameter("flutter", facts.get("flutter", 0.0))
	_look.set_shader_parameter("roundness", facts.get("round", 0.0))
	_look.set_shader_parameter("embers", facts.get("embers", 0.0))
	_look.set_shader_parameter("tint", Color(tint.r * light, tint.g * light, tint.b * light, tint.a))
	_look.set_shader_parameter("tint_other", Color(other.r * light, other.g * light, other.b * light, other.a))
	_look.set_shader_parameter("lamp", Vector3(0.32, 0.30, 0.26) if lamps else Vector3.ZERO)


## True if water falls: the road is wet and you hear the rain.
func wet() -> bool:
	return kind != "" and KINDS[kind].get("wet", false)


## Every drawn frame. `speed` is how fast the car really moves along the road, so nothing rushes past a paused game.
func pass_by(delta: float, car: PlayerCar, speed: float, route: Route, distance: float) -> void:
	_find_roof(route, distance)
	if kind == "":
		return
	var facts: Dictionary = KINDS[kind]
	_clock += delta
	var sideways := clampf((car.position.x - _last_x) / delta, -30.0, 30.0) if delta > 0.0 else 0.0
	_last_x = car.position.x
	position = Vector3(car.position.x, 0.0, car.position.z)
	var gust := 1.0 + 0.5 * sin(_clock * 0.31) + 0.3 * sin(_clock * 0.83 + 1.0)
	var wind: Vector2 = facts.wind
	air = Vector3(wind.x * gust - sideways, -facts.fall, wind.y * gust + speed)      # Forward is -z, so the road's air comes at +z.
	_offset += air * delta / _box
	_offset = Vector3(fposmod(_offset.x, 1.0), fposmod(_offset.y, 1.0), fposmod(_offset.z, 1.0))
	var size := car.model.size
	_look.set_shader_parameter("offset", _offset)
	_look.set_shader_parameter("streak", air * facts.hold)
	_look.set_shader_parameter("clock", _clock)
	_look.set_shader_parameter("roof", roof)
	_look.set_shader_parameter("car", car.global_transform.affine_inverse())
	_look.set_shader_parameter("cabin", Vector3(size.x / 2.0 + 0.08, size.y / 2.0 + 0.08, size.z / 2.0 + 0.15))


## Nothing falls inside a tunnel. Looks along the road for the one near the car.
func _find_roof(route: Route, distance: float) -> void:
	var from := 1000.0
	var to := 1000.0
	for step in range(-8, 26):
		if route.has(Route.TUNNEL, distance + step * 2.0):
			if from == 1000.0:
				from = step * 2.0 - 2.0
			to = step * 2.0 + 2.0
	roof = Vector2(from, to)
	covered = from < 0.0 and to > 0.0


## Where one speck is now, in this node's space. Tests use it to see that the air moves as it should.
func speck(index: int) -> Vector3:
	var seed := multimesh.get_instance_custom_data(index)
	var cell := Vector3(fposmod(seed.r + _offset.x, 1.0), fposmod(seed.g + _offset.y, 1.0), fposmod(seed.b + _offset.z, 1.0))
	return (cell - Vector3(0.5, 0.5, 0.5)) * _box + (_look.get_shader_parameter("centre") as Vector3)
