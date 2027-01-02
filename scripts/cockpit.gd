class_name Cockpit
extends Node3D
## The interior and the driver seen from the driver's seat (blender/cockpit.py). Right-hand drive.
## The hands hold the wheel and turn with it; the left one leaves it for the gear lever and the horn. The arms reach
## for the hands and the legs for the feet. The right foot goes from the gas to the brake, the left one to the clutch,
## and the pedals go down under them. The torso leans with braking, power and bends.

const EYE := Vector3(0.36, 1.14, 0.20)
const LAYER := 2                 # Render layer, so the mirror does not show the interior.
const UPPER_ARM := 0.300
const FOREARM := 0.275
const THIGH := 0.466
const SHIN := 0.418
const ANKLE := Vector3(0.0, 0.075, -0.050)        # From the heel to the ankle, in the shoe.
const SHOULDER_HEIGHT := 0.44                     # Above the hips, which is where the torso leans from.
const WHEEL_LOCK := 1.2          # Most the wheel turns, in radians: well under a quarter turn, so the hands never let go.
const PEDAL_TRAVEL := 0.25       # How far a pedal swings, in radians.
const FOOT_TRAVEL := 0.24        # How far the foot tips to push it there.
const REACH_TIME := 0.24         # For the hand to let go of the rim, cross to the gear lever and close round the knob.
const STICK_SPEED := 13.0        # Of the lever through the gate, in steps a second.
const NITRO_REACH := 0.14        # Seconds for the right thumb to stretch from the rim to the nitro button and push it in,
const NITRO_HOLD := 0.13         # to hold it down,
const NITRO_BACK := 0.20         # and to be back on the rim.
const PRESS_OVER := 0.7          # A thumb is over its button after this share of the way; the rest is the push.
const LEAVE := Vector2(0.07, 0.12)       # The open hand first moves off the rim this way: outwards, and towards the driver.
const DROP := 0.12               # It comes down on the gear knob from this far straight above it.
const SOON := 0.25               # The hand leaves the wheel this long before the gear change.
const WRIST := Vector3(0.043, -0.010, 0.108)      # From the grip to the wrist, for the right hand.
const SHOULDER := Vector3(0.19, 0.905, 0.300)     # Right one, from the middle of the seat.
const FULL_DIAL := 400.0         # km/h.
## Colour of the trim and the leather in each car.
const TRIMS := {
	"sedan": [Color(0.16, 0.17, 0.19), Color(0.20, 0.17, 0.14)], "angkot": [Color(0.75, 0.55, 0.04), Color(0.05, 0.05, 0.055)],
	"hachi": [Color(0.50, 0.03, 0.03), Color(0.035, 0.035, 0.04)], "suv": [Color(0.24, 0.12, 0.05), Color(0.13, 0.075, 0.04)],
	"sport": [Color(0.58, 0.03, 0.03), Color(0.03, 0.03, 0.034)], "gt": [Color(0.03, 0.14, 0.45), Color(0.035, 0.035, 0.04)],
	"hyper": [Color(0.75, 0.24, 0.01), Color(0.028, 0.028, 0.032)],
}

## Plastic below, plastic on top, roof, and the numbers on the dials.
const ROOMS := {
	"sedan": [Color(0.060, 0.058, 0.056), Color(0.095, 0.090, 0.084), Color(0.30, 0.285, 0.26), Color(0.95, 0.95, 0.90)],
	"angkot": [Color(0.045, 0.070, 0.085), Color(0.070, 0.105, 0.125), Color(0.24, 0.27, 0.27), Color(1.0, 0.86, 0.45)],
	"hachi": [Color(0.026, 0.026, 0.029), Color(0.042, 0.042, 0.046), Color(0.19, 0.185, 0.18), Color(1.0, 0.62, 0.22)],
	"suv": [Color(0.050, 0.038, 0.029), Color(0.078, 0.059, 0.044), Color(0.26, 0.235, 0.20), Color(0.88, 1.0, 0.86)],
	"sport": [Color(0.090, 0.092, 0.098), Color(0.030, 0.030, 0.033), Color(0.085, 0.085, 0.09), Color(1.0, 0.95, 0.85)],
	"gt": [Color(0.026, 0.030, 0.042), Color(0.040, 0.046, 0.062), Color(0.13, 0.135, 0.15), Color(0.80, 0.90, 1.0)],
	"hyper": [Color(0.018, 0.018, 0.021), Color(0.032, 0.032, 0.036), Color(0.05, 0.05, 0.055), Color(1.0, 0.72, 0.42)],
}
## Side mirrors: where they look from, and how far outwards.
const SIDE_MIRRORS := {"MirrorR": [Vector3(0.97, 1.02, -0.50), 0.15], "MirrorL": [Vector3(-0.90, 1.02, -0.50), -0.15]}

var _parts := {}                 # Moving parts by name.
var _rest := {}                  # How they are when nothing moves.
var _grip := {}                  # Hands on the wheel, seen from the wheel.
var _hold := {}                  # How the gloves fit each car's wheel and gear knob: data/cockpit.json, measured by blender/cockpit.py.
var _knob := {}                  # That of this car.
var _keys := {}                  # The shapes a glove can take, by hand and by name.
var _paint: StandardMaterial3D
var _accent: Array[StandardMaterial3D] = []
var _leather: Array[StandardMaterial3D] = []
var _built := false
var _mirror: SubViewport
var _mirror_camera: Camera3D
var glass: Windscreen               # Rain and snow land on it. Scenery tells it the weather.
var _door_glass: Array[Windscreen] = []


## What the sky sends down on the glass round the driver.
func set_weather(kind: String, amount: float, daylight: float) -> void:
	for pane: Windscreen in [glass] + _door_glass:
		pane.set_weather(kind, amount, daylight)


## Every drawn frame. Under a roof nothing lands.
func pass_weather(delta: float, speed: float, covered: bool) -> void:
	for pane: Windscreen in [glass] + _door_glass:
		pane.pass_time(delta, speed, covered)

var _sides: Array[Dictionary] = []    # The side mirrors: glass, picture, camera, place and turn.
var _side_turn := 0              # Which one is drawn next.
var _side_frame := -1
static var side_mirrors := true  # Off with low graphics: each is another view of the world.
var _own := {}                   # What only one car has: id -> meshes.
var _looks := {}                 # Materials by name.
var _numbers: Array[Label3D] = []
var _screen: SubViewport
var _map: RouteMap
var _street: Label
var _left_km: Label
var _gear_label: Label3D
var _screen_timer := 0.0
var _gear := 0
var _horn := 0.0                 # 1 when the left hand starts for the horn, then down to 0.
var _nitro := -1.0               # Seconds since the right hand started for the nitro button; below 0 when it is not going there.
var _burning := false            # The nitro was on in the last step.
var _pressed := 0.0              # How far the nitro button is in, 0 to 1.
var _nitro_look: StandardMaterial3D
var _sway := Vector3.ZERO        # How far the shoulders are pushed away.
var _sway_speed := Vector3.ZERO
var _clock := 0.0
var _shake := Vector3.ZERO
var _jacket: StandardMaterial3D
var _to_lever := 0.0             # Left hand: 0 on the wheel, 1 on the gear lever.
var _stick := Vector2(-1, 1)     # The lever in its gate: across (-1 to 1) and forward (1) or back (-1).
var _dwell := 0.0                # The hand stays on the lever a moment after the gear is in.
var _charm := Vector2.ZERO       # Swing of the charm under the mirror.
var _charm_speed := Vector2.ZERO
var _light: DirectionalLight3D
var _reading: OmniLight3D        # Soft light from the roof, so the interior is never black.
var _glow: OmniLight3D           # From the dashboard, in the colour of the trim.
var _night := false
var _right_foot := 0.0           # 0 on the gas, 1 on the brake.
var _left_foot := 0.0            # 0 on the footrest, 1 on the clutch.
var _gas := 0.0                  # How far each pedal is down.
var _brake := 0.0
var _clutch := 0.0


## Built once, then moved from car to car.
func _ready() -> void:
	if _built:
		return
	_built = true
	var root: Node = (load("res://models/cockpit.glb") as PackedScene).instantiate()
	add_child(root)
	glass = Windscreen.new()
	add_child(glass)
	for side: int in [1, -1]:
		_door_glass.append(Windscreen.new(side))
		add_child(_door_glass[-1])
	for part: String in ["SteeringWheel", "NeedleSpeed", "NeedleRpm", "GearLever", "Charm", "HandR", "HandL", "UpperArmR", "UpperArmL", "ForearmR", "ForearmL", "ShoeR", "ShoeL", "ShiftGrip",
			"Torso", "ThighR", "ThighL", "ShinR", "ShinL", "PedalGas", "PedalBrake", "PedalClutch", "NitroGrip", "NitroButton", "HornGrip", "HornButton"]:
		_parts[part] = root.find_child(part, true, false)
		_rest[part] = _parts[part].transform
	_hold = JSON.parse_string(FileAccess.get_file_as_string("res://data/cockpit.json"))
	_knob = _hold.knobs.gt
	for hand: String in ["HandR", "HandL"]:
		_grip[hand] = _rest.SteeringWheel.affine_inverse() * _rest[hand]
		var glove: MeshInstance3D = _parts[hand]
		_keys[hand] = {}
		for i in glove.get_blend_shape_count():
			_keys[hand][str((glove.mesh as ArrayMesh).get_blend_shape_name(i))] = i
	_grip["Nitro"] = _rest.SteeringWheel.affine_inverse() * _rest.NitroGrip
	_grip["Horn"] = _rest.SteeringWheel.affine_inverse() * _rest.HornGrip
	_dress(root)
	# The nitro button glows, and brighter while it is pressed.
	_nitro_look = (_parts.NitroButton as MeshInstance3D).get_surface_override_material(0).duplicate()
	(_parts.NitroButton as MeshInstance3D).set_surface_override_material(0, _nitro_look)
	_add_numbers()
	_make_mirror(root)
	_make_screen(root)
	# The roof keeps the sun out. What comes in through the windscreen is this softer light.
	_light = DirectionalLight3D.new()
	_light.light_cull_mask = LAYER
	_light.rotation = Vector3(-0.85, PI - 0.5, 0)
	_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(_light)
	_reading = _inner_light(Vector3(0.0, 1.16, 0.10), 1.9)
	_glow = _inner_light(Vector3(0.05, 0.62, -0.28), 1.1)
	_pose(0.0)


func _inner_light(at: Vector3, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.omni_range = reach
	light.light_cull_mask = LAYER
	light.light_specular = 0.25
	add_child(light)
	return light


func set_daylight(sun: DirectionalLight3D) -> void:
	sun.light_cull_mask = 0xFFFFF & ~LAYER
	_light.light_color = sun.light_color
	_light.light_energy = maxf(sun.light_energy * 0.55, 0.40)
	_night = sun.light_energy < 0.7
	_reading.light_color = Color(1.0, 0.90, 0.78) if _night else Color(1.0, 0.97, 0.92)
	_reading.light_energy = 0.62 if _night else 0.50
	_light_trim()


## At night the trim glows softly, and throws its colour on the knees and the doors.
func _light_trim() -> void:
	if _accent.is_empty():
		return
	var color := _accent[0].albedo_color
	var bright := Color.from_hsv(color.h, minf(color.s, 0.85), 1.0) if color.s > 0.2 else Color(1.0, 0.75, 0.5)
	_accent[0].emission_enabled = _night
	_accent[0].emission = bright
	_accent[0].emission_energy_multiplier = 0.07
	_glow.light_color = bright
	_glow.light_energy = 0.28 if _night else 0.0


## Materials: contact shadows from the model, plus grain, weave and stitching too fine to model.
func _dress(root: Node) -> void:
	var grain := _bumps(0.09, 5.0)
	var hide := _bumps(0.045, 7.0)
	var weave := _weave()
	var fabrics := {"Dash": [grain, 22.0], "DashSoft": [grain, 22.0], "Leather": [hide, 13.0], "Accent": [hide, 13.0], "Glove": [hide, 26.0],
		"Jacket": [weave, 75.0], "Jeans": [weave, 85.0], "Carpet": [_bumps(0.35, 9.0), 14.0], "Lining": [weave, 24.0], "Belt": [weave, 60.0], "Carbon": [weave, 30.0], "Shoe": [weave, 40.0]}
	var looks := {}
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = LAYER
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			var source: StandardMaterial3D = mesh.mesh.surface_get_material(i)
			var kind := source.resource_name
			if not looks.has(kind):
				var look: StandardMaterial3D = (CarModel.paint(Color.WHITE) if kind == "Paint" else source).duplicate()
				# Tiny shapes this close to the eye show stripes in the big outdoor shadow map.
				look.disable_receive_shadows = true
				look.cull_mode = BaseMaterial3D.CULL_DISABLED
				look.vertex_color_use_as_albedo = true
				if fabrics.has(kind):
					look.normal_enabled = true
					look.normal_texture = fabrics[kind][0]
					look.normal_scale = 0.4
					look.uv1_triplanar = true
					look.uv1_scale = Vector3.ONE * float(fabrics[kind][1])
				looks[kind] = look
			mesh.set_surface_override_material(i, looks[kind])
	_looks = looks
	for id: String in TRIMS:
		_own[id] = []
		for sort: String in ["Kit", "Hub", "Knob", "Hang"]:
			_own[id].append(root.find_child("%s_%s" % [sort, id], true, false))
	_paint = looks["Paint"]
	_accent.append(looks["Accent"])
	_leather.append(looks["Leather"])
	_jacket = looks["Jacket"]


static func _bumps(frequency: float, strength: float) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = frequency
	noise.fractal_octaves = 2
	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.as_normal_map = true
	texture.bump_strength = strength
	texture.generate_mipmaps = true
	texture.noise = noise
	return texture


static func _weave() -> ImageTexture:
	var image := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in 64:
		for x in 64:
			var over := (x / 8 + y / 8) % 2 == 0
			var across := sin((x % 8 + 0.5) / 8.0 * PI) if over else sin((y % 8 + 0.5) / 8.0 * PI)
			image.set_pixel(x, y, Color(across, across, across))
	image.bump_map_to_normal_map(3.0)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _add_numbers() -> void:
	var tilt := Basis(Vector3.RIGHT, -0.25)
	for dial: Array in [[0.27, 6, 80, "km/h"], [0.45, 9, 1, "x1000"]]:
		var middle := Vector3(dial[0], 0.872, -0.572)
		for i in dial[1]:
			var angle := deg_to_rad(120.0 - 240.0 * i / (dial[1] - 1))
			_number(str(i * dial[2]), middle + tilt * Vector3(-sin(angle) * 0.0415, cos(angle) * 0.0415, 0.003), tilt, 34 if dial[2] == 80 else 40)
		_number(dial[3], middle + tilt * Vector3(0, -0.030, 0.003), tilt, 22)
	_gear_label = _number("1", Vector3(0.36, 0.872, -0.5715), tilt, 84)
	_gear_label.modulate = UI.SIGN


func _number(content: String, at: Vector3, tilt: Basis, font_size: int) -> Label3D:
	var label := Label3D.new()
	label.text = content
	label.font = UI.font(false)
	label.font_size = font_size
	label.outline_size = 0
	label.pixel_size = 0.00034
	label.layers = LAYER
	label.modulate = Color(0.95, 0.95, 0.9)
	label.transform = Transform3D(tilt, at)
	add_child(label)
	_numbers.append(label)
	return label


func _make_mirror(root: Node) -> void:
	_mirror = SubViewport.new()
	_mirror.size = Vector2i(448, 122)
	_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_mirror)
	_mirror_camera = Camera3D.new()
	_mirror_camera.fov = 17.0
	_mirror_camera.far = 260.0
	_mirror_camera.cull_mask = 1
	_mirror.add_child(_mirror_camera)
	_show_picture(root.find_child("Mirror", true, false), _mirror)
	for part: String in SIDE_MIRRORS:
		var picture := SubViewport.new()
		picture.size = Vector2i(288, 161)
		picture.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(picture)
		var eye := Camera3D.new()
		eye.fov = 19.0
		eye.far = 200.0
		eye.cull_mask = 1
		picture.add_child(eye)
		var glass: MeshInstance3D = root.find_child(part, true, false)
		_show_picture(glass, picture)
		_sides.append({"glass": glass, "picture": picture, "eye": eye, "from": SIDE_MIRRORS[part][0], "turn": SIDE_MIRRORS[part][1]})


## The navigation screen: the real route, the street you are on and what is left.
func _make_screen(root: Node) -> void:
	_screen = SubViewport.new()
	_screen.size = Vector2i(488, 276)
	_screen.disable_3d = true
	_screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_screen)
	var back := ColorRect.new()
	back.color = Color(0.025, 0.05, 0.085)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(back)
	_map = RouteMap.new()
	_map.position = Vector2(150, 12)
	_map.size = Vector2(326, 206)
	back.add_child(_map)
	var bar := ColorRect.new()
	bar.color = Color(0.05, 0.10, 0.16)
	bar.position = Vector2(0, 228)
	bar.size = Vector2(488, 48)
	back.add_child(bar)
	_street = UI.text("", 27)
	_street.position = Vector2(16, 6)
	bar.add_child(_street)
	_left_km = UI.text("", 62, UI.PAPER, true)
	_left_km.position = Vector2(16, 40)
	back.add_child(_left_km)
	var unit := UI.text("KM LEFT", 22, UI.DIM)
	unit.position = Vector2(20, 118)
	back.add_child(unit)
	_show_picture(root.find_child("Screen", true, false), _screen)


func _show_picture(where: MeshInstance3D, from: SubViewport) -> void:
	var glass := StandardMaterial3D.new()
	glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass.albedo_texture = from.get_texture()
	where.material_override = glass


func set_car(id: String, color: Color) -> void:
	_paint.albedo_color = color
	var trim: Array = TRIMS.get(id, TRIMS.gt)
	_accent[0].albedo_color = trim[0]
	_leather[0].albedo_color = trim[1].lightened(0.06)
	_jacket.albedo_color = DriverFigure.SUITS.get(id, DriverFigure.SUITS.sedan)
	_knob = _hold.knobs.get(id, _hold.knobs.gt)
	var room: Array = ROOMS.get(id, ROOMS.gt)
	_looks["Dash"].albedo_color = room[0]
	_looks["DashSoft"].albedo_color = room[1]
	_looks["Lining"].albedo_color = room[2]
	for number in _numbers:
		number.modulate = room[3] if number != _gear_label else UI.SIGN
	for other: String in _own:
		for mesh: MeshInstance3D in _own[other]:
			mesh.visible = other == id
	_light_trim()


func show_view(on: bool) -> void:
	visible = on
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


## Everything that moves while driving.
func drive(delta: float, car: PlayerCar) -> void:
	_turn("NeedleSpeed", 120.0 - 240.0 * clampf(car.speed * 3.6 / FULL_DIAL, 0.0, 1.05))
	_turn("NeedleRpm", 120.0 - 240.0 * clampf(car.rpm / 8000.0, 0.0, 1.05))
	_change_gear(delta, car)
	_horn = maxf(0.0, _horn - delta / 0.38)
	# The right thumb stretches from the rim to the button on the spoke, pushes it in and comes back. The button
	# lights when it is pushed, and stays in and bright for as long as the nitro burns.
	if car.nitro_on and not _burning and _nitro < 0.0:
		_nitro = 0.0
	elif _nitro >= 0.0:
		_nitro += delta
		if _nitro > NITRO_REACH + NITRO_HOLD + NITRO_BACK:
			_nitro = -1.0
	_burning = car.nitro_on
	var held := _nitro >= NITRO_REACH and _nitro < NITRO_REACH + NITRO_HOLD
	var lit := 1.0 if held or (car.nitro_on and (_nitro < 0.0 or _nitro >= NITRO_REACH)) else 0.0
	_pressed = move_toward(_pressed, lit, delta / 0.05)
	_clock += delta
	# The torso hangs on springs: forward when braking, back under power, outwards in a bend.
	var push_ := Vector3(clampf(car.side_acceleration * 0.0014, -0.045, 0.045), 0.0, clampf(car.pull * 0.0030, -0.070, 0.024))
	var step := minf(delta, 0.03)
	_sway_speed += ((push_ - _sway) * 120.0 - _sway_speed * 14.0) * step
	_sway += _sway_speed * step
	_parts.Torso.basis = _rest.Torso.basis * Basis(Vector3.BACK, -_sway.x / SHOULDER_HEIGHT) * Basis(Vector3.RIGHT, _sway.z / SHOULDER_HEIGHT)
	var shaking := clampf(car.speed / 90.0, 0.0, 1.0) * 0.0011 * (1.0 + 2.0 * car.rough)
	_shake = Vector3(sin(_clock * 31.0), sin(_clock * 43.0 + 1.0), sin(_clock * 27.0 + 2.0)) * shaking
	_pose(wheel_angle(car))
	_press_pedals(delta, car)
	# The charm hangs from the mirror and swings against every push.
	var push := Vector2(car.pull, car.side_acceleration) * Vector2(0.55, -0.30) + Vector2(sin(_clock * 23.0), sin(_clock * 31.0)) * 9.0 * pow(clampf(car.speed / 90.0, 0.0, 1.0), 2.0)
	_charm_speed += (push - _charm * 95.0 - _charm_speed * 3.2) * minf(delta, 0.03)
	_charm = (_charm + _charm_speed * minf(delta, 0.03)).clamp(Vector2(-0.9, -0.9), Vector2(0.9, 0.9))
	_parts.Charm.basis = _rest.Charm.basis * Basis(Vector3.RIGHT, _charm.x) * Basis(Vector3.BACK, _charm.y)


## How far the steering wheel is turned, in radians. Right is positive. The driver you see from outside uses it too.
static func wheel_angle(car: PlayerCar) -> float:
	return clampf(car.steering * 0.75 + car.bend * 40.0, -WHEEL_LOCK, WHEEL_LOCK)


## How far the left hand is on its way to the gear lever, 0 to 1, eased.
func lever_reach() -> float:
	return smoothstep(0.0, 1.0, _to_lever)


## Where the lever stands for a gear: first and second on the left, fifth and sixth on the right; odd gears forward.
static func gate(gear: int) -> Vector2:
	return Vector2(float(gear >> 1) - 1.0, 1.0 if gear % 2 == 0 else -1.0)


## The hand goes to the lever and the foot to the clutch just before the change. The lever only moves in the hand.
func _change_gear(delta: float, car: PlayerCar) -> void:
	if car.gear != _gear:
		_gear = car.gear
		_gear_label.text = str(_gear + 1)
	var goal := gate(_gear)
	var busy := not _stick.is_equal_approx(goal)
	_dwell = 0.07 if busy else maxf(0.0, _dwell - delta)
	var soon := _shift_is_near(car)
	var wanted := busy or soon or _dwell > 0.0
	_to_lever = move_toward(_to_lever, 1.0 if wanted else 0.0, delta / REACH_TIME)
	_left_foot = move_toward(_left_foot, 1.0 if wanted else 0.0, delta / 0.15)
	_clutch = move_toward(_clutch, 1.0 if (busy or soon or _dwell > 0.03) and _left_foot > 0.8 else 0.0, delta / 0.09)
	if busy and _to_lever >= 1.0:
		_stick = _through_gate(_stick, goal, STICK_SPEED * delta)


## True a moment before the car changes gear by itself, so the hand is there in time.
func _shift_is_near(car: PlayerCar) -> bool:
	if car.pull > 0.5 and car.gear < PlayerCar.GEARS.size() - 1:
		return PlayerCar.GEARS[car.gear] * car.top_speed * 0.96 - car.speed < car.pull * SOON
	if car.pull < -0.5 and car.gear > 0:
		return car.speed - PlayerCar.GEARS[car.gear - 1] * car.top_speed * 0.80 < -car.pull * SOON
	return false


## One step of the lever: out of gear, across the gate, into gear.
func _through_gate(at: Vector2, to: Vector2, step: float) -> Vector2:
	if is_equal_approx(at.x, to.x):
		at.y = move_toward(at.y, to.y, step)
	elif is_zero_approx(at.y):
		at.x = move_toward(at.x, to.x, step)
	else:
		at.y = move_toward(at.y, 0.0, step)
	return at


func _turn(part: String, degrees: float) -> void:
	_parts[part].basis = _rest[part].basis * Basis(Vector3.BACK, deg_to_rad(degrees))


## Wheel, hands and arms. `turn`: angle of the steering wheel in radians, right is positive.
func _pose(turn: float) -> void:
	_parts.SteeringWheel.basis = _rest.SteeringWheel.basis * Basis(Vector3.BACK, -turn)
	_parts.GearLever.basis = _rest.GearLever.basis * Basis(Vector3.BACK, -0.10 * _stick.x) * Basis(Vector3.RIGHT, -0.20 * _stick.y)
	# On the knob the palm lies on top of it: how high that is differs per car.
	var away := lever_reach()
	var on_knob: Transform3D = _rest.ShiftGrip
	on_knob.origin.y = float(_knob.height)
	var lever: Transform3D = _parts.GearLever.transform * _rest.GearLever.affine_inverse() * on_knob
	var pushed := {}
	for side: String in ["R", "L"]:
		# The hands hold the rim and go round with it, as far as a quarter turn. For its button a hand rolls a
		# little way round the rim and the thumb stretches out to it; the fingers stay where they are.
		var reach := nitro_reach() if side == "R" else (horn_reach() if away <= 0.0 else 0.0)
		var lean := smoothstep(0.0, 1.0, minf(reach / PRESS_OVER, 1.0))
		var push := clampf((reach - PRESS_OVER) / (1.0 - PRESS_OVER), 0.0, 1.0)
		var hand: Transform3D = _parts.SteeringWheel.transform * (_grip["Hand" + side] as Transform3D).interpolate_with(_grip["Nitro" if side == "R" else "Horn"], lean)
		var open := float(_knob.rest)
		var out := 0.0
		if side == "L" and away > 0.0:
			# The fingers open and the thumb lifts off before the hand leaves the rim. It moves off the rim outwards
			# and towards the driver, crosses over, comes straight down on the knob and closes as far as this knob
			# lets it.
			var let_go := smoothstep(0.0, 0.25, away)
			var cross := smoothstep(0.15, 0.85, away)
			var take := smoothstep(0.8, 1.0, away)
			open = lerpf(lerpf(open, float(_hold.press.open), let_go), float(_knob.fingers), take)
			out = lerpf(let_go, float(_knob.thumb), take)
			var off_rim := hand.origin - hand.basis.x * LEAVE.x + hand.basis.z * LEAVE.y
			var above := lever.origin + (_parts.GearLever.basis as Basis).y.normalized() * DROP
			var rest := 1.0 - cross
			var at := hand.origin * rest * rest * rest + off_rim * 3.0 * rest * rest * cross + above * 3.0 * rest * cross * cross + lever.origin * cross * cross * cross
			var turned := hand.basis.orthonormalized().get_rotation_quaternion().slerp(lever.basis.orthonormalized().get_rotation_quaternion(), smoothstep(0.2, 0.8, cross))
			hand = Transform3D(Basis(turned), at)
		_shape_hand(side, open, out, lean * (1.0 - push), push)
		# The button goes in under the thumb: how far at each step of the push was measured on the glove itself.
		var table: Array = _hold.press.push[side]
		var step := push * (table.size() - 1)
		pushed[side] = lerpf(table[int(step)], table[mini(int(step) + 1, table.size() - 1)], step - int(step)) if lean >= 1.0 else 0.0
		_parts["Hand" + side].transform = hand
		_reach(side, hand)
	_parts.NitroButton.position = _rest.NitroButton.origin + _rest.NitroButton.basis * Vector3(0, 0, -maxf(pushed.R, float(_hold.press.travel) * _pressed))
	_parts.HornButton.position = _rest.HornButton.origin + _rest.HornButton.basis * Vector3(0, 0, -pushed.L)
	_nitro_look.emission_energy_multiplier = lerpf(0.9, 3.4, _pressed)


## Shapes a glove. `open`: the fingers, 0 closed round the rim to 1 straight. `out`: the thumb lifted off the rim.
## `over` and `down`: the thumb over its button, and pushing it in.
func _shape_hand(side: String, open: float, out: float, over: float, down: float) -> void:
	var glove: MeshInstance3D = _parts["Hand" + side]
	var keys: Dictionary = _keys["Hand" + side]
	var steps := int(_hold.press.steps)
	var at := clampf(open, 0.0, 1.0) * steps
	for i in steps:
		# The fingers uncurl through a row of shapes, from each one to the next.
		glove.set_blend_shape_value(keys["Open%d" % (i + 1)], clampf(1.0 - absf(at - (i + 1)), 0.0, 1.0))
	glove.set_blend_shape_value(keys.ThumbOut, out)
	glove.set_blend_shape_value(keys.ThumbOver, over)
	glove.set_blend_shape_value(keys.ThumbDown, down)


## How far the right thumb is on its way to the nitro button: 0 on the rim, 1 with the button pushed in.
func nitro_reach() -> float:
	if _nitro < 0.0:
		return 0.0
	if _nitro < NITRO_REACH:
		return smoothstep(0.0, 1.0, _nitro / NITRO_REACH)
	return 1.0 - smoothstep(0.0, 1.0, (_nitro - NITRO_REACH - NITRO_HOLD) / NITRO_BACK)


## The same for the left thumb and the horn.
func horn_reach() -> float:
	return clampf(sin(PI * (1.0 - _horn)) * 1.6, 0.0, 1.0) if _horn > 0.0 else 0.0


## Puts the elbow where it has to be for the arm to reach the wrist.
func _reach(side: String, hand: Transform3D) -> void:
	var way := 1.0 if side == "R" else -1.0
	var wrist := hand * Vector3(WRIST.x * way, WRIST.y, WRIST.z)
	# The shoulder sits on the torso and leans with it.
	var shoulder: Vector3 = _parts.Torso.transform * (_rest.Torso.affine_inverse() * Vector3(EYE.x + SHOULDER.x * way, SHOULDER.y, SHOULDER.z)) + _shake
	var line := wrist - shoulder
	var longest := UPPER_ARM + FOREARM - 0.004
	if line.length() > longest:
		shoulder += line.normalized() * (line.length() - longest)       # The shoulder goes along.
		line = wrist - shoulder
	var far := maxf(line.length(), 0.08)
	var along := (UPPER_ARM * UPPER_ARM - FOREARM * FOREARM + far * far) / (2.0 * far)
	var out := sqrt(maxf(0.0, UPPER_ARM * UPPER_ARM - along * along))
	var ahead := line / far
	# A high hand lifts the elbow outwards, a low one lets it hang.
	var lifted := clampf((hand.origin.y - 0.84) / 0.17, -1.0, 1.0)
	var down := Vector3((0.62 + 0.55 * maxf(lifted, 0.0)) * way, -1.0, 0.15)
	down = (down - ahead * down.dot(ahead)).normalized()
	var elbow := shoulder + ahead * along + down * out
	_parts["UpperArm" + side].transform = Transform3D(Basis.looking_at(elbow - shoulder, Vector3.UP), shoulder)
	_parts["Forearm" + side].transform = Transform3D(Basis.looking_at(wrist - elbow, Vector3.UP), elbow)


## Thigh and shin from the hip to the ankle of the shoe. The knee points up and a little outwards.
func _stand(side: String) -> void:
	var way := 1.0 if side == "R" else -1.0
	var hip: Vector3 = _rest["Thigh" + side].origin
	var ankle: Vector3 = _parts["Shoe" + side].transform * ANKLE
	var line := ankle - hip
	var far := clampf(line.length(), 0.25, THIGH + SHIN - 0.004)
	var ahead := line.normalized()
	ankle = hip + ahead * far
	var along := (THIGH * THIGH - SHIN * SHIN + far * far) / (2.0 * far)
	var out := sqrt(maxf(0.0, THIGH * THIGH - along * along))
	var up := Vector3(0.10 * way, 1.0, 0.0)
	up = (up - ahead * up.dot(ahead)).normalized()
	var knee := hip + ahead * along + up * out
	_parts["Thigh" + side].transform = Transform3D(Basis.looking_at(knee - hip, Vector3.UP), hip)
	_parts["Shin" + side].transform = Transform3D(Basis.looking_at(ankle - knee, Vector3.UP), knee)


func honk() -> void:
	_horn = 1.0


## The right foot lifts off the gas, goes across and presses the brake. The left one rests beside the clutch until a
## gear change. Each pedal goes down only as far as the foot on it pushes, and the legs follow the feet.
func _press_pedals(delta: float, car: PlayerCar) -> void:
	_right_foot = move_toward(_right_foot, 1.0 if car.braking > 0.0 else 0.0, delta * 7.5)
	var quick := 1.0 - exp(-20.0 * delta) if delta > 0.0 else 1.0
	_gas = lerpf(_gas, car.throttle * (1.0 - smoothstep(0.0, 0.30, _right_foot)), quick)
	_brake = lerpf(_brake, car.brake_force * smoothstep(0.70, 1.0, _right_foot), quick)
	_place_foot("R", -0.10 * smoothstep(0.0, 1.0, _right_foot), sin(_right_foot * PI), maxf(_gas, _brake))
	_place_foot("L", 0.10 * smoothstep(0.0, 1.0, _left_foot), sin(_left_foot * PI), _clutch)
	_parts.PedalGas.basis = _rest.PedalGas.basis * Basis(Vector3.RIGHT, PEDAL_TRAVEL * _gas)
	_parts.PedalBrake.basis = _rest.PedalBrake.basis * Basis(Vector3.RIGHT, PEDAL_TRAVEL * _brake)
	_parts.PedalClutch.basis = _rest.PedalClutch.basis * Basis(Vector3.RIGHT, PEDAL_TRAVEL * _clutch)


## `across`: how far the foot is from where it rests, in metres. `lifted`: 1 half-way between two pedals.
func _place_foot(side: String, across: float, lifted: float, press: float) -> void:
	var foot: Transform3D = _rest["Shoe" + side]
	foot.origin += Vector3(across, 0.020 * lifted, 0.015 * lifted - 0.008 * press)
	_parts["Shoe" + side].transform = foot * Transform3D(Basis(Vector3.RIGHT, 0.12 * lifted - FOOT_TRAVEL * press), Vector3.ZERO)
	_stand(side)


## Redraws the navigation screen a few times a second.
func update_screen(delta: float, route: Route, distance: float, street: String) -> void:
	_screen_timer -= delta
	if not visible or _screen_timer > 0.0:
		return
	_screen_timer = 0.2
	_map.route = route
	_map.show_progress(maxf(distance, 0.1))
	_street.text = street
	_left_km.text = "%.1f" % (maxf(route.finish() - fposmod(distance, route.length), 0.0) / 1000.0)
	_screen.render_target_update_mode = SubViewport.UPDATE_ONCE


## `view`: the camera you look through. A side mirror that is out of sight costs nothing, and the two take turns.
func aim_mirror(car: Transform3D, view: Camera3D) -> void:
	_mirror_camera.global_transform = car * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.25, 1.2))
	# A slow frame is driven in several steps, but drawn once.
	if Engine.get_process_frames() == _side_frame:
		return
	_side_frame = Engine.get_process_frames()
	if not side_mirrors:
		return
	_side_turn = (_side_turn + 1) % _sides.size()
	for i in _sides.size():
		# The other one gets its turn if this one cannot be seen.
		var side := _sides[(_side_turn + i) % _sides.size()]
		if _in_sight(side.glass, view):
			_side_turn = (_side_turn + i) % _sides.size()
			side.eye.global_transform = car * Transform3D(Basis(Vector3.UP, PI + side.turn) * Basis(Vector3.RIGHT, -0.035), side.from)
			side.picture.render_target_update_mode = SubViewport.UPDATE_ONCE
			return


func _in_sight(glass: MeshInstance3D, view: Camera3D) -> bool:
	var box := glass.get_aabb()
	for corner in 8:
		if view.is_position_in_frustum(glass.global_transform * box.get_endpoint(corner)):
			return true
	return view.is_position_in_frustum(glass.global_transform * box.get_center())


## The triangles of a part as it is shaped now, seen from the part: its blend shapes are worked in.
static func shaped(part: MeshInstance3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for surface in part.mesh.get_surface_count():
		var arrays := part.mesh.surface_get_arrays(surface)
		var plain: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var points := plain.duplicate()
		var shapes: Array = (part.mesh as ArrayMesh).surface_get_blend_shape_arrays(surface) if part.mesh is ArrayMesh else []
		for i in shapes.size():
			var weight := part.get_blend_shape_value(i)
			if weight != 0.0:
				var other: PackedVector3Array = shapes[i][Mesh.ARRAY_VERTEX]
				for k in points.size():
					points[k] += (other[k] - plain[k]) * weight
		var index: Variant = arrays[Mesh.ARRAY_INDEX]
		if index == null or (index as PackedInt32Array).is_empty():
			out.append_array(points)
		else:
			for i: int in index:
				out.append(points[i])
	return out
