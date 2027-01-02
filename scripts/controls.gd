class_name Controls
## Keyboard and gamepad bindings, which of the two is in use, and vibration.

## What the hints at the bottom of a screen say on a gamepad, by what they say on a keyboard.
const XBOX := {"W S": "RT LT", "A D": "LEFT STICK", "SHIFT": "X", "H": "B", "C": "BACK", "RMB": "RIGHT STICK", "ESC": "START",
	"ENTER": "A", "ARROWS": "D-PAD", "< >": "D-PAD", "BACK": "B", "R  /  ENTER": "A", "M": "", "T": "X", "G": "Y", "K": "RB"}
const PLAYSTATION := {"RT LT": "R2 L2", "X": "SQUARE", "B": "CIRCLE", "BACK": "SHARE", "START": "OPTIONS", "A": "CROSS", "Y": "TRIANGLE", "RB": "R1"}

static var pad_used := false        # The last thing touched was a gamepad.
static var pad := 0                 # Its number.
static var vibration := 0.8         # Setting, 0 to 1.
static var last_input := ""         # What a gamepad sent last, for the options screen.
static var _heard := false
const BUTTON_NAMES := ["A", "B", "X", "Y", "BACK", "GUIDE", "START", "LEFT STICK", "RIGHT STICK", "LB", "RB", "D-PAD UP", "D-PAD DOWN", "D-PAD LEFT", "D-PAD RIGHT"]
const AXIS_NAMES := ["LEFT STICK", "LEFT STICK", "RIGHT STICK", "RIGHT STICK", "LT", "RT"]
static var _hum := Vector2.ZERO
static var _held := 0.0             # Seconds a steering key is held, below 0 for left.
const KEY_START := 0.60
const KEY_TIME := 0.45
static var _hum_wait := 0.0


static func load_settings() -> void:
	var file := ConfigFile.new()
	file.load(GameAudio.settings_path)
	vibration = clampf(float(file.get_value("controller", "vibration", 0.8)), 0.0, 1.0)


static func save_settings() -> void:
	var file := ConfigFile.new()
	file.load(GameAudio.settings_path)
	file.set_value("controller", "vibration", vibration)
	file.save(GameAudio.settings_path)


## Notices whether keys, mouse or gamepad are used. True if that just changed.
static func notice(event: InputEvent) -> bool:
	var now := pad_used
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		now = true
		pad = event.device
		if event is InputEventJoypadMotion:
			last_input = AXIS_NAMES[event.axis] if event.axis < AXIS_NAMES.size() else "axis %d" % event.axis
		elif event.pressed:
			last_input = BUTTON_NAMES[event.button_index] if event.button_index < BUTTON_NAMES.size() else "button %d" % event.button_index
		if not _heard:
			_heard = true
			print("Controller input received: device %d, %s, %s" % [pad, Input.get_joy_name(pad), last_input])
	elif event is InputEventKey or event is InputEventMouseButton or (event is InputEventMouseMotion and event.relative.length() > 3.0):
		now = false
	if now == pad_used:
		return false
	pad_used = now
	return true


## One line for the options screen: the gamepads the game sees, and what it last got from one.
static func status() -> String:
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return "Controller: none found. Plug it in or switch it on."
	var line := "Controller: " + Input.get_joy_name(pad if pad in pads else pads[0])
	if pads.size() > 1:
		line += " (%d connected)" % pads.size()
	return line + (". Last input: " + last_input if last_input != "" else ". Press any button on it to test.")


## Name of a key, or of the gamepad button that does the same.
static func key_name(key: String) -> String:
	return name_for(key, pad_used, pad)


static func name_for(key: String, on_pad: bool, device: int) -> String:
	if not on_pad:
		return "ESC" if key == "BACK" else key
	var button: String = XBOX.get(key, key)
	var brand := Input.get_joy_name(device).to_lower()
	for word: String in ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony"]:
		if word in brand:
			return PLAYSTATION.get(button, button)
	return button


## Left is -1, right is 1. Call once per frame. A stick is gentler around the middle.
static func steering(delta: float) -> float:
	var value := Input.get_axis("steer_left", "steer_right")
	if pad_used and absf(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X)) > 0.15:
		return signf(value) * pow(absf(value), 1.3)
	return shape(value, delta)


## A key is all or nothing, so it starts at a good part of the wheel and turns further the longer you hold it.
## Short taps make small corrections, holding takes a sharp bend.
static func shape(value: float, delta: float) -> float:
	_held = held_on(_held, value, delta)
	return wheel_of(value, _held)


static func held_on(held: float, value: float, delta: float) -> float:
	return (0.0 if value == 0.0 or signf(value) != signf(held) else held) + value * delta


static func wheel_of(value: float, held: float) -> float:
	return value * lerpf(KEY_START, 1.0, smoothstep(0.05, KEY_TIME, absf(held)))


## One bump. `heavy` is the slow motor, `light` the quick one.
static func bump(light: float, heavy: float, seconds: float) -> void:
	if pad_used and vibration > 0.0:
		Input.start_joy_vibration(pad, clampf(light * vibration, 0.0, 1.0), clampf(heavy * vibration, 0.0, 1.0), seconds)
		_hum_wait = seconds


## What the two motors should do now.
static func hum_of(car: PlayerCar, driving: bool) -> Vector2:
	var fast := clampf(car.speed / PlayerCar.TOP_SPEED, 0.0, 1.0)
	var want := Vector2.ZERO
	if driving and not car.crashed:
		want.x = 0.10 * fast * fast + 0.30 * car.sliding * fast + 0.25 * car.boost + (0.6 if car.scraping else 0.0)
		want.y = 0.65 * car.rough * fast + 0.22 * car.brake_force * fast + 0.12 * car.boost + (0.4 if car.scraping else 0.0)
	return want


## Steady vibration while driving: gravel, scraping, sliding, brakes, nitro and speed.
static func feel(delta: float, car: PlayerCar, driving: bool) -> void:
	_hum_wait -= delta
	if _hum_wait > 0.0 or not pad_used or vibration <= 0.0:
		return
	var want := hum_of(car, driving)
	if want.length() < 0.03:
		if _hum != Vector2.ZERO:
			_hum = Vector2.ZERO
			Input.stop_joy_vibration(pad)
		return
	_hum = want
	_hum_wait = 0.08
	Input.start_joy_vibration(pad, minf(want.x, 1.0) * vibration, minf(want.y, 1.0) * vibration, 0.16)


static func quiet() -> void:
	_hum = Vector2.ZERO
	Input.stop_joy_vibration(pad)



static func register() -> void:
	_action("accelerate", [KEY_W, KEY_UP], [], JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_action("brake", [KEY_S, KEY_DOWN, KEY_SPACE], [], JOY_AXIS_TRIGGER_LEFT, 1.0)
	_action("steer_left", [KEY_A, KEY_LEFT], [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_action("steer_right", [KEY_D, KEY_RIGHT], [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)
	_action("nitro", [KEY_SHIFT], [JOY_BUTTON_X, JOY_BUTTON_RIGHT_SHOULDER])
	_action("mute", [KEY_M], [])
	_action("sound_menu", [KEY_O], [JOY_BUTTON_Y])
	_action("restart", [KEY_R, KEY_ENTER, KEY_KP_ENTER], [JOY_BUTTON_A])
	_action("horn", [KEY_H, KEY_F], [JOY_BUTTON_B, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_LEFT_STICK])
	_action("view", [KEY_C], [JOY_BUTTON_BACK])
	_action("full_screen", [KEY_F11], [])
	_action("pick_sky", [KEY_T], [JOY_BUTTON_X])
	_action("pick_rival", [KEY_G], [JOY_BUTTON_Y])
	_action("pick_extra", [KEY_K], [JOY_BUTTON_RIGHT_SHOULDER])
	_action("next_song", [KEY_N], [JOY_BUTTON_RIGHT_STICK])
	_action("pause", [KEY_ESCAPE, KEY_P], [JOY_BUTTON_START])
	# Godot leaves A and B out of its menu actions, and binds the rest to the first gamepad only.
	_add_pad("ui_accept", [JOY_BUTTON_A])
	_add_pad("ui_cancel", [JOY_BUTTON_B])
	_add_pad("ui_up", [JOY_BUTTON_DPAD_UP], JOY_AXIS_LEFT_Y, -1.0)
	_add_pad("ui_down", [JOY_BUTTON_DPAD_DOWN], JOY_AXIS_LEFT_Y, 1.0)
	_add_pad("ui_left", [JOY_BUTTON_DPAD_LEFT], JOY_AXIS_LEFT_X, -1.0)
	_add_pad("ui_right", [JOY_BUTTON_DPAD_RIGHT], JOY_AXIS_LEFT_X, 1.0)


static func _action(action: StringName, keys: Array, buttons: Array, axis := -1, axis_value := 0.0) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.15)
	for key: Key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)
	_add_pad(action, buttons, axis, axis_value)


static func _add_pad(action: StringName, buttons: Array, axis := -1, axis_value := 0.0) -> void:
	for old: InputEvent in InputMap.action_get_events(action):
		if old is InputEventJoypadButton or old is InputEventJoypadMotion:
			InputMap.action_erase_event(action, old)
	for button: JoyButton in buttons:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.device = -1
		InputMap.action_add_event(action, event)
	if axis >= 0:
		var event := InputEventJoypadMotion.new()
		event.axis = axis as JoyAxis
		event.axis_value = axis_value
		event.device = -1
		InputMap.action_add_event(action, event)
