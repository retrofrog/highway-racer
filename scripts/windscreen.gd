class_name Windscreen
extends MeshInstance3D
## The glass round the driver. Rain and snow land on the windscreen, the wind pushes the drops up the glass, and one
## large wiper, whose arm slides out towards the corners, clears all of it. The door windows get wet too: less water
## reaches them, nothing wipes them, and the wind pushes their drops to the back. Seen from the driver's seat only.

## The opening between the two front pillars and from the dashboard to the roof, as built in blender/cockpit.py.
const LOW := Vector3(0.775, 0.885, -0.93)
const HIGH := Vector3(0.60, 1.335, -0.10)
const SWEEPS := {"rain": 1.5, "snow": 2.0}       # Seconds for one sweep of the wiper, across and back.
const RESTS := {"rain": 1.8, "snow": 1.4}        # Seconds it waits between two sweeps when little falls. None in a downpour.

const PIVOT := Vector2(0.0, -0.05)               # The wiper turns here, under the middle of the glass. As in the shader.
const BLADE := 0.95                              # Metres of rubber.

var lands := 0.0                  # How much lands on the glass now, 0 to 1.
var wiping := false
var wipe := 0.0                   # Where the wipers are in their sweep. 0 is parked.

var _look: ShaderMaterial
var _side := 0
var _kind := ""
var _amount := 0.0
var _clock := 0.0
var _wet_for := 0.0
var _dry_for := 1000.0
var _wetness := 0.0
var _run := 0.0
var _idle := 1000.0
var _period := 1.5
var _rest := 0.0                  # How long the wiper waits between sweeps under this sky.
var _wait := 0.0


## `side`: 0 is the windscreen, 1 the window of the right door, -1 that of the left door.
func _init(side := 0) -> void:
	_side = side
	_look = ShaderMaterial.new()
	_look.shader = preload("res://shaders/windscreen.gdshader")
	var pane := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var slope := Vector2(HIGH.y - LOW.y, HIGH.z - LOW.z).length()
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-LOW.x, LOW.y, LOW.z), LOW, HIGH, Vector3(-HIGH.x, HIGH.y, HIGH.z)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(-LOW.x, 0.0), Vector2(LOW.x, 0.0), Vector2(HIGH.x, slope), Vector2(-HIGH.x, slope)])      # In metres.
	if side != 0:
		# From the front pillar to the pillar behind the seat, and from the top of the door to the roof rail.
		# The shader's "up the glass" is towards the back here, because that is where the wind pushes the water.
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(0.80 * side, 0.90, -0.93), Vector3(0.80 * side, 0.90, 0.45), Vector3(0.585 * side, 1.36, 0.42), Vector3(0.60 * side, 1.335, -0.10)])
		arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 1.38), Vector2(0.51, 1.35), Vector2(0.49, 0.83)])
	_look.set_shader_parameter("wiper_on", 1.0 if side == 0 else 0.0)
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	pane.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = pane
	material_override = _look
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## How far the tip of the blade is from the pivot when the wiper points this way: just inside the rim of the glass.
## The arm slides out towards the corners. The shader does the same sums.
static func reach(way: float) -> float:
	var s := maxf(sin(way), 0.001)
	return minf(minf(0.994 / s, 0.7843 / (absf(cos(way)) + 0.1854 * s)) - 0.012, 1.16)


## True if the rubber passes over this place on the windscreen: metres from its middle, and up the glass.
static func wipes(spot: Vector2) -> bool:
	var from := spot - PIVOT
	var tip := reach(from.angle())
	return from.length() <= tip and from.length() >= tip - BLADE


## What the sky sends down now. Only rain and snow stay on glass.
func set_weather(kind: String, amount: float, daylight: float) -> void:
	_kind = kind if SWEEPS.has(kind) else ""
	_amount = amount if _kind != "" else 0.0
	_period = SWEEPS.get(_kind, 1.5)
	_rest = RESTS.get(_kind, 0.0) * (1.0 - _amount)
	_wait = 0.4
	_wet_for = 0.0
	_dry_for = 1000.0
	_wetness = 0.0
	_idle = 1000.0
	wipe = 0.0
	wiping = false
	lands = 0.0
	_look.set_shader_parameter("snow", 1.0 if _kind == "snow" else 0.0)
	_look.set_shader_parameter("light", clampf(daylight, 0.25, 1.0))
	_show()


## Every drawn frame. Under a roof nothing lands; what is on the glass dries and the wipers park.
func pass_time(delta: float, speed: float, covered: bool) -> void:
	lands = 0.0 if covered else _amount
	if _kind == "" and _wetness <= 0.0 and not wiping:
		return
	_clock += delta
	if lands > 0.0:
		_wet_for += delta
		_dry_for = 0.0
		_wetness = minf(_wetness + delta * 0.5, 1.0)
	else:
		_wet_for = 0.0
		_dry_for += delta
		_wetness = maxf(_wetness - delta * (0.12 + speed * 0.004), 0.0)
	# Above about 50 km/h the wind is stronger than the weight of a drop and pushes it up the glass.
	var climb := clampf((speed - 14.0) * 0.012, -0.12 if _side == 0 else 0.0, 0.9)
	_run += absf(climb) * delta
	if _side != 0:
		pass
	elif wiping:
		_idle = 0.0
		wipe += delta / _period
		if wipe >= 1.0:                    # It finishes its sweep and parks. In a downpour it goes again at once.
			wipe = 0.0
			wiping = lands > 0.0 and _rest <= 0.0
			_wait = _rest
	else:
		_idle += delta
		if lands > 0.0:
			_wait -= delta
			wiping = _wait <= 0.0
	_look.set_shader_parameter("run_way", 1.0 if climb >= 0.0 else -1.0)
	_show()


func _show() -> void:
	_look.set_shader_parameter("clock", _clock)
	_look.set_shader_parameter("rate", lands * (0.45 if _kind == "snow" else 0.85) * (1.0 if _side == 0 else 0.35))
	_look.set_shader_parameter("wet_for", _wet_for)
	_look.set_shader_parameter("dry_for", _dry_for)
	_look.set_shader_parameter("wetness", _wetness * (1.0 if _side == 0 else 0.45))
	_look.set_shader_parameter("run", _run)
	_look.set_shader_parameter("wipe", wipe)
	_look.set_shader_parameter("period", _period)
	_look.set_shader_parameter("idle", _idle)
