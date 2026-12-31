class_name Racer
extends TrafficVehicle
## One of the five opponents. Plays by the rules of the player: the same cars with the same power, brakes and grip,
## the same hills, the same traffic, and the same crashes, which cost speed. Racers drive through each other.
## What differs is the driver: how quickly they react, how exactly they steer, how much they dare.
##
## Traffic only exists near the player. Further away an opponent drives at the pace, and with the bad luck, that
## the same driver has on average in real traffic.

const NEAR := Vector2(-115.0, 470.0)     # Where there is traffic, seen from the player.

var who := ""
var tint := Color.WHITE
var car := {}
var skill := 0.7                         # 0 to 1.
var top := 60.0                          # m/s
var crashes := 0
var finished_at := 0.0                   # Race time at the finish, 0 = still driving.
var stun := 0.0                          # As for the player: see PlayerCar.smash().
var ghost := 0.0
var nitro := 0.25
var boosting := false
var _drag := 0.5
var _aim := 0.0
var _safe := INF
var _next := Vector2(0, INF)
var _think := 0.0
var _clock := 0.0
var _snake := 0.0
var _settled := 0.0                      # The start does not count for the average.
var _was_near := true
var _usual := 50.0                       # Average speed in real traffic so far, crashes included. Used where there is none.


static func create(name_: String, body: String, car_id: String, color: Color, skill_: float, seed_value: int, tuned := 0) -> Racer:
	var racer := Racer.new()
	racer.who = name_
	racer.tint = color
	racer.kind = "racer"
	racer.skill = skill_
	racer.car = Cars.stats(car_id, {"engine": tuned, "tyres": tuned, "nitro": tuned, "brakes": tuned})
	racer.top = racer.car.top / 3.6
	racer._drag = (racer.car.power / racer.top - racer.car.mass * PlayerCar.ROLLING) / (racer.top * racer.top)
	racer.model = CarModel.create(body, color)
	racer.add_child(racer.model)
	racer._add_number(body, 1 + seed_value % 98)
	racer.rng.seed = seed_value
	racer._usual = lerpf(47.0, 62.0, skill_)
	racer._clock = racer.rng.randf() * 20.0
	racer._settled = racer._clock + 9.0
	return racer


## A race number on a white disc on the roof, readable from behind.
func _add_number(body: String, number: int) -> void:
	var roof := {"sport": 1.168, "gt": 1.183, "hyper": 1.185, "hachi": 1.330}
	var disc := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = 0.33
	shape.bottom_radius = 0.33
	shape.height = 0.012
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(0.92, 0.92, 0.90)
	paint.roughness = 0.4
	shape.material = paint
	disc.mesh = shape
	disc.position = Vector3(0, roof.get(body, 1.2), 0.38)
	disc.rotation.x = 0.05
	var text := Label3D.new()
	text.text = str(number)
	text.font = UI.font(true)
	text.font_size = 96
	text.outline_size = 0
	text.pixel_size = 0.0045
	text.modulate = Color(0.03, 0.03, 0.04)
	text.position.y = 0.012
	text.rotation.x = -PI / 2.0
	disc.add_child(text)
	model.get_child(0).add_child(disc)


func target_x() -> float:
	return _aim


func occupies(_index: int) -> bool:
	return false


func out_of_race() -> bool:
	return finished_at > 0.0


func place_at(at: float, x: float, now_speed := PlayerCar.START_SPEED) -> void:
	road_position = at
	position.x = x
	speed = now_speed
	_aim = x
	_next = Vector2(x, INF)
	_safe = INF
	_think = 0.0
	sideways = 0.0
	stun = 0.0
	ghost = PlayerCar.GHOST_TIME


## The same as PlayerCar.smash().
func smash(new_speed: float, push: float) -> void:
	var lost := clampf((speed - new_speed) / 40.0, 0.2, 1.0)
	crashes += 1
	speed = clampf(new_speed, 0.0, speed)
	sideways = clampf(push, -3.0, 3.0)
	stun = PlayerCar.STUN_TIME * lerpf(0.6, 1.0, lost)
	ghost = PlayerCar.GHOST_TIME
	boosting = false
	_snake = 0.42 * lost * (1.0 if push >= 0.0 else -1.0)


## One step. `near`: is it close enough to the player to be in real traffic?
func race(delta: float, traffic: Traffic, player: PlayerCar, player_at: float, route: Route, time: float) -> void:
	_clock += delta
	ghost = maxf(0.0, ghost - delta)
	stun = maxf(0.0, stun - delta)
	if finished_at > 0.0:
		ghost = 1.0
		speed = move_toward(speed, 22.0, 9.0 * delta)
		road_position += speed * delta
		return
	var gap := road_position - player_at
	var near := gap > NEAR.x and gap < NEAR.y
	if near and not _was_near:
		ghost = PlayerCar.GHOST_TIME
	_was_near = near
	if near:
		_drive(delta, traffic, player, player_at, route)
		if _clock > _settled:
			_usual = minf(lerpf(_usual, speed, 1.0 - exp(-delta / 45.0)), lerpf(46.0, 65.0, skill))
	else:
		_drive_far_away(delta, route)
	if road_position >= route.finish():
		finished_at = time


func _drive(delta: float, traffic: Traffic, player: PlayerCar, player_at: float, route: Route) -> void:
	# They look, and act on it one look later. Weaker drivers look less often.
	_think -= delta
	if _think <= 0.0:
		_think = lerpf(0.24, 0.06, skill) * rng.randf_range(0.8, 1.3)
		if rng.randf() < (1.0 - skill) * 0.018:
			_think += 0.55                                        # A moment of not paying attention.
		_aim = _next.x + (1.0 - skill) * 0.55 * sin(_clock * 1.7) * cos(_clock * 0.6)
		_safe = _next.y * lerpf(0.88, 0.97, skill)
		_next = traffic.plan(road_position, position.x, speed, half_width(), half_length() * 2.0, car.brakes, self, player, player_at)
	var grade := route.grade_at(road_position)
	var bend := route.bend_at(road_position)
	var weight := clampf(1.0 + speed * speed * route.hollow_at(road_position) / PlayerCar.GRAVITY, PlayerCar.LIGHTEST, PlayerCar.HEAVIEST)
	var grip: float = (car.grip + car.grip_fast * speed) * weight
	# Most of the grip may already be needed for the bend.
	var spare := maxf(3.0, grip * 0.75 - absf(bend) * speed * speed)
	var quick := minf(lerpf(5.4, 8.6, skill), speed * 0.14)
	var wanted := clampf((_aim - position.x) * 2.3, -quick, quick)
	sideways = move_toward(sideways, wanted, minf(spare, 24.0) * delta)
	position.x = clampf(position.x + sideways * delta, -Highway.EDGE + 1.0, Highway.EDGE - 1.0)
	# Nobody keeps the foot down at any speed: each has a limit in traffic.
	var nerve := lerpf(56.0, 96.0, skill)
	var limit := minf(_safe, nerve)
	_use_nitro(delta, limit, bend)
	var push := 0.0
	if speed > limit:
		push = -(PlayerCar.BRAKING + PlayerCar.BRAKING_FAST * speed) * car.brakes * clampf(weight, PlayerCar.LIGHTEST, 1.15) * (1.0 if speed > limit + 1.5 else 0.3)
	else:
		var watts: float = 0.0 if stun > 0.0 else car.power + (car.nitro_power if boosting else 0.0)
		push = minf(PlayerCar.TRACTION * weight, watts / (car.mass * maxf(speed, 6.0)))
	model.set_braking(speed > limit + 1.5)
	push -= PlayerCar.GRAVITY * grade + _drag * speed * speed / car.mass + PlayerCar.ROLLING
	speed = clampf(speed + push * delta, 0.0, top * PlayerCar.NITRO_OVER)
	road_position += speed * delta
	model.roll_wheels(speed * delta)
	# See-through where it would hide the road from you, or while it cannot hit anything.
	var before := road_position - player_at
	var close := before > -6.0 and before < 13.0 and absf(position.x - player.position.x) < 1.9
	model.set_fade(0.65 if close else 0.45 if stun > 0.0 and fmod(ghost, 0.24) > 0.12 else 0.0)
	model.steer_wheels(clampf(bend * 6.0 + sideways * 0.02, -0.3, 0.3))


## The tank works like that of the player.
func _use_nitro(delta: float, limit: float, bend: float) -> void:
	boosting = stun <= 0.0 and nitro > (0.0 if boosting else 0.3) and limit > speed + 14.0 and absf(bend) < 0.003
	nitro = clampf(nitro + (-delta / car.nitro if boosting else delta * lerpf(0.022, 0.040, skill)), 0.0, 1.0)


func _drive_far_away(delta: float, route: Route) -> void:
	var now := _usual * (1.0 + 0.13 * sin(_clock * 0.23) + 0.07 * sin(_clock * 0.71)) - route.grade_at(road_position) * 25.0
	speed = move_toward(speed, now if stun <= 0.0 else speed, 6.0 * delta)
	road_position += speed * delta
	position.x = move_toward(position.x, Highway.lane_x(1), delta)
	_aim = position.x
	_next = Vector2(position.x, INF)
	# Crashes are already in the average, so here one only counts for the record.
	if rng.randf() < speed * delta / 1000.0 * lerpf(0.30, 0.07, skill):
		crashes += 1


## How it stands on the road, for drawing.
func stance() -> Basis:
	return Basis(Vector3.UP, -clampf(sideways / maxf(speed, 8.0), -0.3, 0.3) - PlayerCar.snaking(stun) * _snake)
