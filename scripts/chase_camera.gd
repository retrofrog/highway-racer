class_name ChaseCamera
extends Camera3D
## Five views, switched with C: driver's seat (default), front bumper, and close, middle and far behind the car.

enum View { SEAT, BUMPER, CLOSE, CHASE, FAR }
const NAMES := ["DRIVER'S SEAT", "BUMPER", "CLOSE", "CHASE", "FAR"]
## Behind the car: distance and height standing still, distance and height at full speed, look down, narrow and wide lens.
const BEHIND := {
	View.CLOSE: [4.7, 1.55, 3.7, 1.28, -0.55, 58.0, 94.0],
	View.CHASE: [5.6, 1.95, 4.5, 1.55, -0.75, 56.0, 92.0],
	View.FAR: [9.4, 3.5, 7.8, 3.0, -2.3, 54.0, 84.0],
}

var view := View.SEAT
var seat: Seat                   # In split screen: the player who looks through it.
var lens := 1.0                 # In split screen the picture is wide and low, so it shows less up and down.
var _wide := 70.0                # The lens before that.
var showing_garage := false     # Moves the car clear of the garage panels.
var _blur: MotionBlur
var _shake := 0.0
var _yaw := 0.0
var _back := 5.9
var _look := Vector2.ZERO       # Looking around: right and up, in radians.
var _trail := Vector2.ZERO      # How far the chase view is left behind: to the side and up.
var _looking := false
var _was := -1                   # View shown last time; a new one jumps into place.
var _head := Vector3.ZERO
var _turn := 0.0
var _gust := 0.0                 # Sideways push of the air, on a spring.
var _gust_speed := 0.0
var _rolled := 0.0
var _float := 0.0                # How far you rise out of the seat over a crest.
var _slope := 0.0
var _lean := 0.0                 # The horizon tips a little in bends.


func _ready() -> void:
	near = 0.04
	_blur = MotionBlur.new()
	add_child(_blur)
	var file := ConfigFile.new()
	file.load(GameAudio.settings_path)
	view = clampi(int(file.get_value("view", "camera", View.SEAT)), 0, View.size() - 1) as View


## Hold the right mouse button (or use the right stick) to look around, also at the driver.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_looking = event.pressed
	elif event is InputEventMouseMotion and _looking:
		_look = (_look + Vector2(event.relative.x, -event.relative.y) * 0.004).clamp(Vector2(-2.6, -1.25), Vector2(2.6, 0.7))


## Goes to the next view and returns its name.
func next_view() -> String:
	view = ((view + 1) % View.size()) as View
	if seat:
		return NAMES[view]
	var file := ConfigFile.new()
	file.load(GameAudio.settings_path)
	file.set_value("view", "camera", int(view))
	file.save(GameAudio.settings_path)
	return NAMES[view]


func snap_to(player: PlayerCar, ahead: Vector3) -> void:
	_shake = 0.0
	_trail = Vector2.ZERO
	_head = Vector3.ZERO
	_turn = 0.0
	follow(1.0, player, ahead, 1.0)


## Air that hits the car: `side` is where it comes from.
func gust(side: float, strength: float) -> void:
	_gust_speed = clampf(_gust_speed - side * strength * 0.55, -0.9, 0.9)


func add_shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## `_ahead` (the road in front) is not used: the view follows the car only.
func follow(delta: float, player: PlayerCar, _ahead: Vector3, weight := -1.0) -> void:
	# After a crash you see your car from outside.
	var now := View.CHASE if player.crashed and view < View.CLOSE else view
	if now != _was:
		_was = now
		weight = 1.0
	player.show_from(now == View.SEAT, now >= View.CLOSE)
	_shake = move_toward(_shake, 0.0, delta * 1.2)
	var fast := clampf(player.speed / PlayerCar.TOP_SPEED, 0.0, 1.22)
	if now >= View.CLOSE:
		_from_behind(delta, player, BEHIND[now], fast, weight)
	else:
		_from_car(delta, player, now == View.BUMPER, fast, weight)
	_apply_lens()
	_look_around(delta, now >= View.CLOSE, player)
	if now == View.SEAT:
		player.cockpit.aim_mirror(player.global_transform, self)
	_blur.update(delta, player, self)


func _apply_lens() -> void:
	fov = _wide if lens == 1.0 else rad_to_deg(2.0 * atan(tan(deg_to_rad(_wide) / 2.0) * lens))


func _look_around(delta: float, outside: bool, player: PlayerCar) -> void:
	var stick := seat.look() if seat else Vector2(Input.get_joy_axis(Controls.pad, JOY_AXIS_RIGHT_X), -Input.get_joy_axis(Controls.pad, JOY_AXIS_RIGHT_Y))
	if stick.length() > 0.25:
		_look = _look.lerp(stick * Vector2(2.4, 0.9), 1.0 - exp(-8.0 * delta))
	elif not _looking:
		_look = _look.lerp(Vector2.ZERO, 1.0 - exp(-7.0 * delta))
	if _look.length() < 0.002:
		return
	var turn := Basis(Vector3.UP, -_look.x)
	if outside:
		position = player.position + turn * (position - player.position)
		basis = turn * basis
	else:
		basis = basis * turn * Basis(Vector3.RIGHT, _look.y)


## The view is fixed to the car, so the road moves the moment you steer. The head sways a little.
func _from_car(delta: float, player: PlayerCar, bumper: bool, fast: float, weight: float) -> void:
	var soft := weight if weight > 0.0 else 1.0 - exp(-7.0 * delta)
	var sway := Vector3(-clampf(player.side_acceleration, -15.0, 15.0) * 0.0018, 0, clampf(player.pull, -26.0, 9.0) * 0.006)
	_head = _head.lerp(sway, weight if weight > 0.0 else 1.0 - exp(-7.5 * delta))
	# Eyes move slightly towards where you steer.
	_turn = lerpf(_turn, -player.steering * 0.03, weight if weight > 0.0 else 1.0 - exp(-3.0 * delta))
	var body := Basis.from_euler(Vector3(player.model.rotation.x * 0.55, 0, player.model.rotation.z * 0.4))
	var seat := player.transform * Transform3D(body, Vector3(0, player.model.position.y * 0.8, 0))
	var rumble := (_shake * 0.05 + fast * fast * 0.0024 + player.boost * 0.0016 + player.brake_force * fast * 0.0015 + player.sliding * 0.002 + player.rough * fast * 0.012 + (0.006 if player.scraping else 0.0))
	var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * rumble
	var eye := Vector3(0, 0.62, -player.model.size.z / 2.0 - 0.08) if bumper else Cockpit.EYE + Vector3(0, player.car.seat, 0) + _head
	# Your head follows the slope a moment after the car: the road drops away over a crest and comes up at you in a dip.
	_slope = lerpf(_slope, atan(player.climb), weight if weight > 0.0 else 1.0 - exp(-3.2 * delta))
	var nod := clampf(_slope - atan(player.climb), -0.05, 0.05) * 0.75
	_float = lerpf(_float, clampf(1.0 - player.load, -0.8, 0.8) * 0.045, weight if weight > 0.0 else 1.0 - exp(-6.0 * delta))
	eye.y += _float
	# The road under you, and the air of whatever you just passed.
	_rolled += player.speed * delta
	eye.y += (sin(_rolled * 0.46) + 0.6 * sin(_rolled * 1.13 + 1.0)) * 0.0021 * fast * fast
	_gust_speed += (-_gust * 90.0 - _gust_speed * 9.0) * minf(delta, 0.03)
	_gust += _gust_speed * minf(delta, 0.03)
	eye.x += _gust
	transform = seat * Transform3D(Basis.from_euler(Vector3((-0.01 if bumper else -0.085) + nod, _turn, _gust * 0.55)), eye + jitter)
	_wide = lerpf(_wide, lerpf(60.0, 92.0, pow(fast, 1.4)) + player.boost * 10.0 if bumper else lerpf(63.0, 77.0, pow(fast, 1.4)) + player.boost * 7.0 - player.brake_force * 5.0, soft)
	h_offset = 0.0
	v_offset = 0.0


## Stays behind the car, wherever it points. It swings round a moment later, so you see the car turn first.
func _from_behind(delta: float, player: PlayerCar, spot: Array, fast: float, weight: float) -> void:
	var soft := weight if weight > 0.0 else 1.0 - exp(-6.0 * delta)
	var swing := weight if weight > 0.0 else 1.0 - exp(-8.0 * delta)
	_yaw = lerp_angle(_yaw, -player.heading, swing)
	_back = lerpf(_back, lerpf(spot[0], spot[2], fast) + player.boost * 0.5 - player.brake_force * 0.9, soft)
	# The camera has weight as well: it is left behind a little when the car moves aside or lands.
	_trail = _trail.lerp(Vector2(clampf(-player.side_velocity * 0.07, -0.9, 0.9), -player.model.position.y * 1.5), weight if weight > 0.0 else 1.0 - exp(-4.0 * delta))
	_lean = lerpf(_lean, 0.030 * tanh(player.side_acceleration / 45.0), weight if weight > 0.0 else 1.0 - exp(-5.0 * delta))
	# On a slope the camera follows a moment later, so you see the car go over the top.
	_slope = lerpf(_slope, atan(player.climb), weight if weight > 0.0 else 1.0 - exp(-5.0 * delta))
	var turned := Basis(Vector3.RIGHT, _slope) * Basis(Vector3.UP, _yaw)
	position = player.position + turned * Vector3(_trail.x, lerpf(spot[1], spot[3], fast) + _trail.y, _back)
	basis = turned * Basis.looking_at(Vector3(0, spot[4], -16.0)) * Basis(Vector3.BACK, -_lean)
	_wide = lerpf(_wide, lerpf(spot[5], spot[6], pow(fast, 1.5)) + player.boost * 10.0 - player.brake_force * 6.0, soft)
	var shake := _shake + maxf(0.0, fast - 0.4) * 0.045 + player.boost * 0.02 + player.rough * fast * 0.10 + (0.05 if player.scraping else 0.0)
	h_offset = randf_range(-1, 1) * shake
	v_offset = randf_range(-1, 1) * shake


## Low three-quarter view behind the main menu.
func show_off(player: PlayerCar, ahead: Vector3) -> void:
	_blur.visible = false
	player.show_from(false, true)
	_was = -1
	_wide = 50.0
	_apply_lens()
	h_offset = 0.0
	v_offset = 0.0
	position = player.position + Vector3(-4.4, 1.55, 6.4)
	basis = Basis.looking_at(player.position + Vector3(-2.3 + ahead.x * 0.1, 1.0, -3.0) - position)
	if seat:
		# Half a screen: the car in the middle, under the panel with its numbers.
		position = player.position + Vector3(-4.6, 1.7, 7.0)
		basis = Basis.looking_at(player.position + Vector3(0, 1.9, 0) - position)
	if showing_garage:
		# From the front corner, slowly swinging, with the car low and right of the list.
		var swing := sin(Time.get_ticks_msec() * 0.00035) * 0.5
		position = player.position + Vector3(sin(-0.75 + swing) * 7.8, 1.7, -cos(-0.75 + swing) * 7.8)
		var side := Basis.looking_at(player.position - position).x
		basis = Basis.looking_at(player.position + Vector3(0, 0.95, 0) - side * 0.12 - position)
