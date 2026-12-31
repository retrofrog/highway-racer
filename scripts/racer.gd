class_name Racer
extends TrafficVehicle
## One of the five opponents. Plays by the rules of the player: the same cars with the same power, brakes and grip,
## the same hills, the same traffic, and the same crashes, which cost the way back to the last checkpoint.
## What differs is the driver: how quickly they react, how exactly they steer, how much they dare.
##
## Traffic only exists near the player. Further away an opponent drives at the pace, and with the bad luck, that
## the same driver has on average in real traffic.

const NEAR := Vector2(-115.0, 470.0)     # Where there is traffic, seen from the player.
const DOWN_TIME := 2.6                   # Standing still after a crash, about as long as the player needs.
const GHOST_TIME := 1.6                  # Cannot be hit just after coming back.

var who := ""
var tint := Color.WHITE
var car := {}
var skill := 0.7                         # 0 to 1.
var top := 60.0                          # m/s
var checkpoint := 0
var crashes := 0
var finished_at := 0.0                   # Race time at the finish, 0 = still driving.
var down := 0.0                          # Seconds left after a crash.
var ghost := 0.0
var nitro := 0.25
var boosting := false
var tag: Label3D
var _drag := 0.5
var _aim := 0.0
var _safe := INF
var _next := Vector2(0, INF)
var _think := 0.0
var _clock := 0.0
var _spin := 0.0
var _turned := 0.0
var _was_near := true


static func create(name_: String, car_id: String, color: Color, skill_: float, seed_value: int) -> Racer:
	var racer := Racer.new()
	racer.who = name_
	racer.tint = color
	racer.kind = "racer"
	racer.skill = skill_
	racer.car = Cars.stats(car_id, {})
	racer.top = racer.car.top / 3.6
	racer._drag = (racer.car.power / racer.top - racer.car.mass * PlayerCar.ROLLING) / (racer.top * racer.top)
	racer.model = CarModel.create(car_id, color)
	racer.add_child(racer.model)
	racer.rng.seed = seed_value
	racer._clock = racer.rng.randf() * 20.0
	racer.tag = Label3D.new()
	racer.tag.font = UI.font(true)
	racer.tag.font_size = 60
	racer.tag.outline_size = 14
	racer.tag.pixel_size = 0.00062
	racer.tag.fixed_size = true
	racer.tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	racer.tag.position.y = racer.model.size.y + 0.75
	racer.tag.modulate = color.lightened(0.55)
	racer.tag.visible = false
	racer.model.add_child(racer.tag)
	return racer


func target_x() -> float:
	return _aim


func occupies(_index: int) -> bool:
	return false


func out_of_race() -> bool:
	return finished_at > 0.0 or down > 0.0


func place_at(at: float, x: float, now_speed := PlayerCar.START_SPEED) -> void:
	road_position = at
	position.x = x
	speed = now_speed
	_aim = x
	_next = Vector2(x, INF)
	_safe = INF
	_think = 0.0
	sideways = 0.0
	_turned = 0.0
	down = 0.0
	ghost = GHOST_TIME


func crash() -> void:
	if out_of_race():
		return
	crashes += 1
	down = DOWN_TIME
	_spin = 5.0 * (1.0 if sideways >= 0.0 else -1.0)
	speed *= 0.55
	model.set_braking(true)


## One step. `near`: is it close enough to the player to be in real traffic?
func race(delta: float, traffic: Traffic, player: PlayerCar, player_at: float, route: Route, time: float) -> void:
	_clock += delta
	ghost = maxf(0.0, ghost - delta)
	if down > 0.0:
		_lie_there(delta, route)
		return
	if finished_at > 0.0:
		ghost = 1.0
		speed = move_toward(speed, 22.0, 9.0 * delta)
		road_position += speed * delta
		return
	var gap := road_position - player_at
	var near := gap > NEAR.x and gap < NEAR.y
	if near and not _was_near:
		ghost = GHOST_TIME
	_was_near = near
	if near:
		_drive(delta, traffic, player, player_at, route)
	else:
		_drive_far_away(delta, route)
	var reached := route.checkpoint_before(road_position)
	checkpoint = maxi(checkpoint, reached)
	if road_position >= route.finish():
		finished_at = time


func _drive(delta: float, traffic: Traffic, player: PlayerCar, player_at: float, route: Route) -> void:
	# They look, and act on it one look later. Weaker drivers look less often.
	_think -= delta
	if _think <= 0.0:
		_think = lerpf(0.34, 0.13, skill) * rng.randf_range(0.8, 1.3)
		if rng.randf() < (1.0 - skill) * 0.035:
			_think += 0.55                                        # A moment of not paying attention.
		_aim = _next.x + (1.0 - skill) * 0.55 * sin(_clock * 1.7) * cos(_clock * 0.6)
		_safe = _next.y * lerpf(0.86, 0.96, skill)
		_next = traffic.plan(road_position, position.x, speed, half_width(), half_length() * 2.0, car.brakes, self, player, player_at)
	var grade := route.grade_at(road_position)
	var bend := route.bend_at(road_position)
	var weight := clampf(1.0 + speed * speed * route.hollow_at(road_position) / PlayerCar.GRAVITY, PlayerCar.LIGHTEST, PlayerCar.HEAVIEST)
	var grip: float = (car.grip + car.grip_fast * speed) * weight
	# Most of the grip may already be needed for the bend.
	var spare := maxf(3.0, grip * 0.75 - absf(bend) * speed * speed)
	var quick := minf(lerpf(4.6, 6.6, skill), speed * 0.12)
	var wanted := clampf((_aim - position.x) * 1.9, -quick, quick)
	sideways = move_toward(sideways, wanted, minf(spare, 16.0) * delta)
	position.x = clampf(position.x + sideways * delta, -Highway.EDGE + 1.0, Highway.EDGE - 1.0)
	# Nobody keeps the foot down at any speed: each has a limit in traffic.
	var nerve := lerpf(62.0, 80.0, skill)
	var limit := minf(_safe, nerve)
	_use_nitro(delta, limit, bend)
	var push := 0.0
	if speed > limit:
		push = -(PlayerCar.BRAKING + PlayerCar.BRAKING_FAST * speed) * car.brakes * clampf(weight, PlayerCar.LIGHTEST, 1.15) * (1.0 if speed > limit + 1.5 else 0.3)
	else:
		var watts: float = car.power * 0.92 + (car.nitro_power if boosting else 0.0)
		push = minf(PlayerCar.TRACTION * weight, watts / (car.mass * maxf(speed, 6.0)))
	model.set_braking(speed > limit + 1.5)
	push -= PlayerCar.GRAVITY * grade + _drag * speed * speed / car.mass + PlayerCar.ROLLING
	speed = clampf(speed + push * delta, 0.0, top * PlayerCar.NITRO_OVER)
	road_position += speed * delta
	model.roll_wheels(speed * delta)
	model.steer_wheels(clampf(bend * 6.0 + sideways * 0.02, -0.3, 0.3))


## The tank works like that of the player.
func _use_nitro(delta: float, limit: float, bend: float) -> void:
	boosting = nitro > (0.0 if boosting else 0.3) and limit > speed + 14.0 and absf(bend) < 0.003
	nitro = clampf(nitro + (-delta / car.nitro if boosting else delta * 0.022), 0.0, 1.0)


func _drive_far_away(delta: float, route: Route) -> void:
	var usual := lerpf(38.0, 47.0, skill) * clampf(0.86 + car.power / car.mass * 0.0005, 0.92, 1.12)
	var now := usual * (1.0 + 0.16 * sin(_clock * 0.23) + 0.08 * sin(_clock * 0.71)) - route.grade_at(road_position) * 25.0
	speed = move_toward(speed, now, 6.0 * delta)
	road_position += speed * delta
	position.x = move_toward(position.x, Highway.lane_x(1), delta)
	_aim = position.x
	_next = Vector2(position.x, INF)
	if rng.randf() < speed * delta / 1000.0 * lerpf(0.19, 0.045, skill):
		crash()


func _lie_there(delta: float, route: Route) -> void:
	speed = move_toward(speed, 0.0, 24.0 * delta)
	road_position += speed * delta
	_spin = move_toward(_spin, 0.0, 3.0 * delta)
	_turned += _spin * delta
	down -= delta
	if down <= 0.0:
		place_at(route.checkpoints[checkpoint].at, Highway.lane_x(rng.randi_range(0, 2)))
		model.set_braking(false)


## How it stands on the road, for drawing.
func stance() -> Basis:
	return Basis(Vector3.UP, -clampf(sideways / maxf(speed, 8.0), -0.3, 0.3) + _turned)
