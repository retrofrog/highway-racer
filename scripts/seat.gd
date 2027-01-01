class_name Seat
extends RefCounted
## The controls of one of two players: the keyboard with the mouse, or one particular gamepad.
## Uses the same bindings as Controls, which listens to everything at once.

const KEYBOARD := -1

var device := KEYBOARD
var _held := 0.0                 # Seconds a steering key is held, below 0 for left.
var _hum := Vector2.ZERO
var _hum_wait := 0.0


func _init(the_device: int) -> void:
	device = the_device


func has_pad() -> bool:
	return device != KEYBOARD


## Does this event come from this player?
func owns(event: InputEvent) -> bool:
	if event is InputEventKey or event is InputEventMouse:
		return not has_pad()
	return (event is InputEventJoypadButton or event is InputEventJoypadMotion) and event.device == device


## How far something is pressed, 0 to 1.
func strength(action: StringName) -> float:
	var most := 0.0
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			if not has_pad() and Input.is_physical_key_pressed(event.physical_keycode):
				return 1.0
		elif has_pad() and event is InputEventJoypadButton:
			if Input.is_joy_button_pressed(device, event.button_index):
				return 1.0
		elif has_pad() and event is InputEventJoypadMotion:
			most = maxf(most, inverse_lerp(0.15, 1.0, Input.get_joy_axis(device, event.axis) * event.axis_value))
	return clampf(most, 0.0, 1.0)


## Left is -1, right is 1. Call once per frame.
func steering(delta: float) -> float:
	var value := strength("steer_right") - strength("steer_left")
	if has_pad() and absf(Input.get_joy_axis(device, JOY_AXIS_LEFT_X)) > 0.15:
		return signf(value) * pow(absf(value), 1.3)
	_held = Controls.held_on(_held, value, delta)
	return Controls.wheel_of(value, _held)


## The right stick, for looking around.
func look() -> Vector2:
	return Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), -Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y)) if has_pad() else Vector2.ZERO


func key_name(key: String) -> String:
	return Controls.name_for(key, has_pad(), device)


func label() -> String:
	return "GAMEPAD %d" % (device + 1) if has_pad() else "KEYBOARD"


func bump(light: float, heavy: float, seconds: float) -> void:
	if has_pad() and Controls.vibration > 0.0:
		Input.start_joy_vibration(device, clampf(light * Controls.vibration, 0.0, 1.0), clampf(heavy * Controls.vibration, 0.0, 1.0), seconds)
		_hum_wait = seconds


func feel(delta: float, car: PlayerCar, driving: bool) -> void:
	_hum_wait -= delta
	if _hum_wait > 0.0 or not has_pad() or Controls.vibration <= 0.0:
		return
	var want := Controls.hum_of(car, driving)
	if want.length() < 0.03:
		if _hum != Vector2.ZERO:
			quiet()
		return
	_hum = want
	_hum_wait = 0.08
	Input.start_joy_vibration(device, minf(want.x, 1.0) * Controls.vibration, minf(want.y, 1.0) * Controls.vibration, 0.16)


func quiet() -> void:
	_hum = Vector2.ZERO
	if has_pad():
		Input.stop_joy_vibration(device)
