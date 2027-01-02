class_name PlayerCar
extends Node3D
## The player's car. Speeds are in metres per second (1 m/s = 3.6 km/h).
## Speed follows engine power against air drag, so the last 50 km/h take a long, clear road.
## These are the numbers to change when tuning how the car feels.

const START_SPEED := 16.0
const TOP_SPEED := 78.0          # 280 km/h. What cameras, blur and sounds treat as fast, for every car.
const ROLLING := 0.12
const TRACTION := 12.0           # Most acceleration the tyres can give.
const BRAKING := 17.0            # Braking when slow...
const BRAKING_FAST := 0.12       # ...plus this much per m/s, because air presses the car down.
# The brakes take hold at once, but build up to full force and let go over a tenth of a second, so nothing jerks.
const BRAKE_BITE := 15.0         # Up to BRAKE_FIRST of the force, per second...
const BRAKE_FIRST := 0.6
const BRAKE_BUILD := 5.5         # ...and the rest of it.
const BRAKE_RELEASE := 8.0
const GAS_RETURN := 7.0          # How fast the engine comes back after lifting off.
const ENGINE_BRAKING := 1.8
const GEARS := [0.20, 0.33, 0.49, 0.66, 0.84, 1.08]     # Top of each gear as a share of the top speed.
const MAX_RPM := 7000.0
const IDLE_RPM := 950.0
const SHIFT_TIME := 0.12         # Pulling power is gone while changing gear.

## Steering. The car has its own direction: if you do not turn the wheel, it leaves the road in a bend.
## Steering turns the car itself, like a real one. Nothing follows the road for you: wheel straight means
## the car goes straight on, whatever the road does.
const AIR_GRAVITY := 14.0
const LANDING_COST := 0.5       # m/s lost for every m/s you come down harder than 3.
const WILD_SPEED := 22.0         # 80 km/h: faster than this the rough middle costs a lot of speed.
const WILD_DRAG := 0.55
const DRAFT_PULL := 3.4          # m/s2 in a full slipstream.
const DIRT_GRIP := 0.70
const DIRT_DRAG := 0.20          # Off-road slows you down, more the faster you go.
const TOP_END := 2.0             # The last fifth to the top speed comes this much quicker, so an open stretch is enough to reach it.
const BOG_SPEED := 8.0           # Deep in the rough land the car comes down to about 45 km/h.
const BOG_DRAG := 2.5
const BOG_MOST := 24.0           # m/s2: it pulls hard, but it is no wall.
const DIRT_SPEED := 34.0         # Below this (122 km/h) dirt does not slow you.
const TURN_CIRCLE := 9.0         # Metres, at walking pace.
## The wheel moves like something with weight: it starts and ends softly, without overshooting. Higher is quicker.
const STEER_IN := Vector2(23.0, 16.5)    # Turning in, slow and at top speed.
const STEER_OUT := Vector2(27.0, 21.0)   # Coming back or reversing.
## The car has weight. Sideways force builds up and settles like a mass on a spring: slower at speed and in a heavy
## car, and with a little swing left over at speed. The tyres share what they have between turning and braking or
## pulling. Full lock is all the tyres have and never more: holding a key down is how this game is steered.
const TYRE_LAG := Vector2(15.0, 10.5)    # How quickly the tyres build up sideways force, slow and at top speed.
const SETTLE := Vector2(0.95, 0.72)      # How well that settles: 1 without any swing, less swings more.
const MASS_FEEL := 1250.0                # A car of this weight answers as written here; a heavier one takes longer.
const BRAKE_TURN := 0.26                 # Share of the cornering grip that full braking takes.
const POWER_TURN := 0.10                 # The same for full power in the lower gears.
const SLIP := Vector3(0.0007, 0.0020, 0.0010)    # Radians the tail steps out per m/s2: always, sliding, braking.
const LEAD := 0.8                        # How much further a good driver turns the wheel while the car has not answered yet.
const ROLL := 0.062                      # Radians the body leans in a hard bend, for a car of MASS_FEEL.
const FINE_CONTROL := 0.45       # 0..1. Lower makes small steering movements gentler.
const STEADY := 0.7              # Damps the last few degrees with the wheel free. Too weak to take a bend. 0 = off.
const SCRUB := 0.18              # Share of the cornering force that also slows the car.
const MOST_ANGLE := 1.3          # Radians the car can point away from the road.
const KERB_DRAG := 15.0          # Speed lost per second while scraping.

const GRAVITY := 9.81
const LIGHTEST := 0.35           # The tyres always keep this much grip, however sharp the crest.
const HEAVIEST := 1.45

## A hard crash does not stop the race. The cars share their momentum, by weight, and the engine needs a moment.
const STUN_TIME := 1.0           # Seconds without engine power, while the car snakes.
const GHOST_TIME := 1.8          # Seconds in which nothing else can be hit, so one crash does not become three.
const MASSES := {"sedan": 1250.0, "suv": 1800.0, "angkot": 1200.0, "van": 1900.0, "pickup": 1900.0, "truck": 9000.0, "dumptruck": 12000.0, "tanker": 14000.0, "boxvan": 2600.0, "dcab": 2000.0, "mpv": 1350.0, "hatch": 1000.0, "taxi": 1250.0, "bus": 11000.0, "motorbike": 220.0}

const NITRO_OVER := 1.20         # Nitro goes this far past the top speed.
const NITRO_REFILL := 0.008      # Tank refilled per second without near misses.
const NITRO_START := 0.25        # Tank at the start of a round.
const NITRO_MINIMUM := 0.08      # Needed to fire it up.

## The chosen car: see Cars.stats().
var car := Cars.stats("sedan")
var _shown := -1                 # What show_from() did last.
var top_speed := 60.0             # m/s
var air_drag := 0.5               # Newtons per (m/s) squared, set so that drag equals power at top speed.
var speed := START_SPEED
var gear := 0
var rpm := IDLE_RPM
var heading := 0.0               # Angle to the road in radians, right is positive.
var sliding := 0.0               # How far past the grip limit the tyres are, 0 to 1.
var rough := 0.0                 # 0 on asphalt, 1 with all wheels off the road.
var travelled := 0.0             # Metres gained along the road in the last step.
var side_velocity := 0.0
var side_acceleration := 0.0
var steering := 0.0              # Smoothed steering wheel, -1 to 1.
var bend := 0.0                  # Road curvature here, set by the game.
var grade := 0.0                 # Slope of the road here, up is positive. Set by the game.
var hollow := 0.0                # How fast the slope changes: above 0 in a dip, below 0 over a crest. Set by the game.
var load := 1.0                  # Weight on the wheels: 1 on a level road, more in a dip, less over a crest.
var climb := 0.0                 # Slope the car itself stands at. Follows the road through the suspension.
var crashed := false
var scraping := false
var wall_left := -8.0             # How far across the road you can go here, and how far it is paved. Set by the game.
var wall_right := 8.0
var height := 0.0                 # Above the road, on a ramp or in the air.
var rise := 0.0                   # Metres per second upwards.
var under := 0.0                  # Height of the land under the wheels. Set by the game.
var wild := 0.0                   # How rough it is, 0 to 1: the middle between both roads. Set by the game.
var _air_time := 0.0
var bog := 0.0                   # How deep in the rough land beyond the dirt, 0 to 1. Set by the game.
var lost := false                # Drove out of the land. The game puts the car back on the road.
var landed := 0.0                 # How hard you came down in this step, m/s.
var draft := 0.0                  # Pull of the slipstream, 0 to 1. Set by the game.
var open_land := false            # What ends the room on the left is the end of the land, and not a wall.
var open_right := false           # The same on the right.
var paved_left := -5.0
var paved_right := 5.0
var other_left := INF             # Asphalt of the other direction.
var other_right := INF
var wall_impact := 0.0           # Speed into the kerb this step, for the game to judge.
var model: CarModel
var cockpit: Cockpit
var figure: DriverFigure         # You, as seen from outside.
var nitro := NITRO_START          # Tank, 0 to 1.
var nitro_on := false
var boost := 0.0                 # Smoothed nitro strength for camera, flames and sound.
var throttle := 0.0
var braking := 0.0
var pull := 0.0                  # Forward acceleration, for the driver's head.
var brake_force := 0.0           # What the brakes are doing now, 0 to 1.
var stun := 0.0                  # Seconds left of the shock after a crash.
var ghost := 0.0                 # Seconds left in which nothing can be hit.
const STANDING := 3.0            # Slower than this (m/s) something stands still. There is no reverse gear, so after
const GHOST_STANDING := 2.8      # touching it from behind a car may drive through it for this long.
var _snake := 0.0                # Strength and side of the snaking after a crash.
var _shifting := 0.0
var _wheel_speed := 0.0          # How fast the steering wheel is moving.
var _gas := 0.0                  # Gas after smoothing.
var _side_rate := 0.0            # How fast the sideways force is changing.
var _slip := 0.0                 # How far the tail has stepped out, in radians, on a spring of its own.
var _slip_speed := 0.0
var _tilt := Vector2.ZERO        # Body pitch and roll, on soft springs.
var _tilt_speed := Vector2.ZERO
var _heave := 0.0                # Body up and down on its springs.
var _heave_speed := 0.0
var _spin := 0.0
var _flames: NitroFlames
var _dust: Dust
var _spray: Dust                  # Water off a wet road.
var spray_tone := Color.WHITE
var wet_road := false             # Scenery says so: wet enough for the wheels to throw water up.
var _wind: Wind


func _ready() -> void:
	_flames = NitroFlames.new()
	add_child(_flames)
	_dust = Dust.new()
	add_child(_dust)
	_spray = Dust.new()
	add_child(_spray)
	_wind = Wind.new()
	add_child(_wind)
	cockpit = Cockpit.new()
	set_car("sedan")


## The colour of the water the wheels throw up under this sky.
func set_spray(tone: Color) -> void:
	_spray.be_spray(tone)
	spray_tone = tone


func set_ground(color: Color) -> void:
	_dust.tint(color)
	_wind.tint(color)


## Swaps the car: looks, engine, tyres and seat height.
func set_car(id: String, paint := Color.TRANSPARENT) -> void:
	if model:
		if cockpit.get_parent():
			model.remove_child(cockpit)
		model.free()
	car = Cars.stats(id)
	if paint.a > 0.0:
		car.color = paint
	top_speed = car.top / 3.6
	air_drag = (car.power / top_speed - car.mass * ROLLING) / (top_speed * top_speed)
	model = CarModel.create(id, car.color)
	add_child(model)
	model.add_child(cockpit)
	figure = model.seat_driver(id)
	cockpit.position.y = car.seat
	cockpit.set_car(id, car.color)
	_flames.position = Vector3(0, 0.0 if car.seat == 0.0 else 0.1, model.size.z / 2.0 - 2.25)
	_dust.position.z = model.size.z / 2.0
	_spray.position.z = model.size.z / 2.0
	_shown = -1
	show_from(false, true)


## From inside the car the outside only casts a shadow.
func show_from(seat: bool, body: bool) -> void:
	var wanted := int(seat) * 2 + int(body)
	if wanted == _shown:
		return
	_shown = wanted
	cockpit.show_view(seat)
	model.set_shadow_only(not body)


func reset() -> void:
	speed = START_SPEED
	gear = 0
	_shifting = 0.0
	side_velocity = 0.0
	side_acceleration = 0.0
	_side_rate = 0.0
	_slip = 0.0
	_slip_speed = 0.0
	steering = 0.0
	stun = 0.0
	ghost = 0.0
	_snake = 0.0
	model.set_fade(0.0)
	_wheel_speed = 0.0
	_gas = 0.0
	_heave = 0.0
	_heave_speed = 0.0
	load = 1.0
	climb = grade
	_tilt = Vector2.ZERO
	_tilt_speed = Vector2.ZERO
	heading = 0.0
	sliding = 0.0
	rough = 0.0
	brake_force = 0.0
	pull = 0.0
	crashed = false
	if _dust:
		_dust.emitting = false
		_spray.emitting = false
	scraping = false
	nitro = NITRO_START
	nitro_on = false
	boost = 0.0
	throttle = 0.0
	braking = 0.0
	_flames.show_boost(0.0)
	_spin = 0.0
	position = Vector3.ZERO
	height = 0.0
	rise = 0.0
	draft = 0.0
	under = 0.0
	wild = 0.0
	_air_time = 0.0
	rotation = Vector3.ZERO
	model.rotation = Vector3.ZERO
	model.position = Vector3.ZERO
	model.steer_wheels(0.0)
	model.set_braking(false)


func drive(delta: float, gas: float, brake: float, steer: float, use_nitro := false) -> void:
	stun = maxf(0.0, stun - delta)
	ghost = maxf(0.0, ghost - delta)
	if stun > 0.0:
		gas = 0.0
		use_nitro = false
	# See-through for as long as nothing can be hit.
	model.set_fade(0.45 if ghost > 0.0 and fmod(ghost, 0.24) > 0.12 else 0.0)
	throttle = 0.0 if crashed else gas
	braking = 1.0 if crashed else brake
	_update_nitro(delta, use_nitro and brake <= 0.0 and not crashed)
	if crashed:
		_slide(delta)
		return
	var before := speed
	# In a dip the road pushes back, over a crest the car floats: v squared times the change of slope.
	load = lerpf(load, clampf(1.0 + speed * speed * hollow / GRAVITY, 0.05, 2.2), 1.0 - exp(-12.0 * delta))
	_fly(delta)
	_change_gear(delta)
	_change_speed(delta, gas, brake)
	pull = lerpf(pull, (speed - before) / delta, 1.0 - exp(-13.0 * delta))
	_steer(delta, steer)
	_hit_kerb(delta)
	model.set_braking(brake > 0.0)
	model.roll_wheels(speed * delta)
	_dust.show_dirt(0.0 if flying() else rough, speed)
	_spray.show_dirt(1.0 if wet_road and not flying() and rough < 0.3 and not crashed else 0.0, speed, 16.0)
	_wind.blow(speed, boost, rough, cockpit.visible and not crashed, cockpit._night)
	_move_body(delta)
	cockpit.drive(delta, self)
	if figure and figure.is_visible_in_tree():
		figure.drive(delta, self)


func flying() -> bool:
	return height > under + 0.25


## Follows the ground up and down. Where it falls away faster than you do, the wheels leave it.
func _fly(delta: float) -> void:
	landed = 0.0
	# Height is measured from the road. Over a crest the road falls away under the car, in a dip it comes up:
	# so over a sharp crest at speed the car is left in the air.
	var fall := AIR_GRAVITY * clampf(1.0 + speed * speed * hollow / GRAVITY, -1.0, 2.2)
	if absf(under) < 0.001 and absf(height) < 0.001 and absf(rise) < 0.01 and fall > 0.0:
		height = 0.0
		rise = 0.0
	else:
		var loose := height + (rise - fall * delta) * delta
		if loose > under:
			height = loose
			rise -= fall * delta
			_air_time += delta
		else:
			if _air_time > 0.15:
				landed = maxf(0.0, (under - height) / maxf(delta, 0.001) - rise)
				# Coming down hard costs speed and throws the body into its springs.
				_heave_speed -= minf(landed * 0.16, 1.7)
				speed = maxf(0.0, speed - maxf(0.0, landed - 3.0) * LANDING_COST * (1.0 + 3.0 * wild))      # Rough ground takes far more.
			rise = clampf((under - height) / maxf(delta, 0.001), -9.0, 9.0)
			height = under
			_air_time = 0.0
	if flying():
		load = 0.05
	position.y = height


func _change_speed(delta: float, gas: float, brake: float) -> void:
	if flying():
		speed = maxf(0.0, speed - air_drag * speed * speed / car.mass * 0.4 * delta)      # Wheels that touch nothing do nothing.
		return
	var push := 0.0
	if brake > brake_force:
		brake_force = move_toward(brake_force, brake, (BRAKE_BITE if brake_force < BRAKE_FIRST else BRAKE_BUILD) * delta)
	else:
		brake_force = move_toward(brake_force, brake, BRAKE_RELEASE * delta)
	_gas = 0.0 if brake > 0.0 else move_toward(_gas, gas, GAS_RETURN * delta)
	if brake <= 0.0:
		var watts := 0.0
		if _shifting <= 0.0:
			# Weak at low revs, full power near the top of each gear.
			watts = car.power * _gas * lerpf(0.60, 1.0, smoothstep(2500.0, 6000.0, rpm))
		if nitro_on:
			watts = maxf(watts, car.power * 0.6) + car.nitro_power
		push = minf(TRACTION * clampf(load, LIGHTEST, HEAVIEST), watts / (car.mass * maxf(speed, 6.0)))
		# What is left after air and tyres counts for more near the top: the car gets there, and a hill does not hold it back for long.
		var spare: float = push - air_drag * speed * speed / car.mass - ROLLING
		# The same pull brings a car down from its nitro speed. Not off the asphalt: dirt must cost speed.
		if spare > 0.0 or (speed > top_speed and _gas > 0.0):
			push += spare * TOP_END * smoothstep(0.70, 0.90, speed / top_speed) * (1.0 - rough)
		if gas <= 0.0 and not nitro_on:
			push -= ENGINE_BRAKING
	# The last metres are gentle, so the car settles instead of stopping dead.
	push -= (BRAKING + BRAKING_FAST * speed) * car.brakes * brake_force * clampf(load, LIGHTEST, 1.15) * lerpf(0.45, 1.0, clampf(speed / 5.0, 0.0, 1.0))
	push -= GRAVITY * grade / sqrt(1.0 + grade * grade)          # Uphill costs speed, downhill gives it.
	push -= wild * maxf(0.0, speed - WILD_SPEED) * WILD_DRAG
	push -= minf(BOG_MOST, bog * maxf(0.0, speed - BOG_SPEED) * BOG_DRAG)
	push += draft * DRAFT_PULL * clampf(inverse_lerp(18.0, 40.0, speed), 0.0, 1.0)
	push -= air_drag * speed * speed / car.mass + ROLLING + maxf(0.0, absf(side_acceleration) - 8.0) * SCRUB
	push -= rough * maxf(0.0, speed - DIRT_SPEED * (0.6 + 0.8 * DIRT_GRIP)) * DIRT_DRAG * (1.35 - DIRT_GRIP)
	speed = clampf(speed + push * delta, 0.0, top_speed * (NITRO_OVER + 0.03 * draft))


func _change_gear(delta: float) -> void:
	_shifting = maxf(0.0, _shifting - delta)
	var before := gear
	while gear < GEARS.size() - 1 and speed > GEARS[gear] * top_speed * 0.96:
		gear += 1
	while gear > 0 and speed < GEARS[gear - 1] * top_speed * 0.80:
		gear -= 1
	if gear > before:
		_shifting = SHIFT_TIME
	var wanted := maxf(IDLE_RPM, speed / (GEARS[gear] * top_speed) * MAX_RPM)
	rpm = lerpf(rpm, wanted, 1.0 - exp(-delta * 13.0))


## The wheel sets how tightly the car turns, up to what the tyres can hold.
func _steer(delta: float, steer: float) -> void:
	var fast := clampf(speed / TOP_SPEED, 0.0, 1.0)
	var easing := absf(steer) < absf(steering) or steer * steering < 0.0
	var rate := lerpf(STEER_OUT.x, STEER_OUT.y, fast) if easing else lerpf(STEER_IN.x, STEER_IN.y, fast)
	rate *= sqrt(car.steer)
	_wheel_speed += ((steer - steering) * rate - 2.0 * _wheel_speed) * rate * delta
	steering = clampf(steering + _wheel_speed * delta, -1.0, 1.0)
	rough = move_toward(rough, clampf((minf(maxf(paved_left - position.x, position.x - paved_right), maxf(other_left - position.x, position.x - other_right)) + 0.5) / 0.9, 0.0, 1.0), delta * 8.0)
	# Tyres that brake or pull hard have less left for turning.
	var busy := 1.0 - BRAKE_TURN * brake_force - POWER_TURN * _gas * (1.0 - smoothstep(0.25, 0.6, speed / top_speed))
	var grip := grip_at(speed) * clampf(load, LIGHTEST, HEAVIEST) * lerpf(1.0, DIRT_GRIP, rough) * busy * (0.03 if flying() else 1.0 - 0.25 * wild)
	var turning := wheel_force(steering) * minf(grip, speed * speed / TURN_CIRCLE)
	var quick := lerpf(TYRE_LAG.x, TYRE_LAG.y, fast) * clampf(sqrt(MASS_FEEL / car.mass), 0.8, 1.1)
	var settle := lerpf(SETTLE.x, SETTLE.y, fast) * lerpf(1.0, 0.7, rough)
	var step := minf(delta, 0.034)
	_side_rate += ((turning - side_acceleration) * quick * quick - 2.0 * settle * quick * _side_rate) * step
	side_acceleration += _side_rate * step
	sliding = move_toward(sliding, clampf((absf(side_acceleration) / maxf(grip, 0.01) - 0.6) / 0.4, 0.0, 1.0), delta * 6.0)
	# Metres gained along the middle of the road: less when pointing sideways, more on the inside of a bend.
	travelled = speed * cos(heading) * delta / maxf(0.3, 1.0 - bend * position.x)
	heading += side_acceleration / maxf(speed, 3.0) * delta - bend * travelled
	heading -= clampf(heading, -0.03, 0.03) * STEADY * (1.0 - absf(steering)) * delta
	heading = clampf(heading, -MOST_ANGLE, MOST_ANGLE)
	side_velocity = speed * sin(heading)
	position.x += side_velocity * delta


func grip_at(at_speed: float) -> float:
	return car.grip + car.grip_fast * at_speed


## Share of the grip used for a wheel position: gentle around the middle, all of it at full lock.
static func wheel_force(wheel: float) -> float:
	return wheel * (FINE_CONTROL + (1.0 - FINE_CONTROL) * absf(wheel))


## The wheel position a good driver would use to reach a line across the road, taking the bend into account.
## Used after the finish and by the tests, never while you drive.
func steer_for(x: float) -> float:
	var aim := clampf((x - position.x) / maxf(speed * 0.75, 6.0), -0.35, 0.35)
	# A good driver feels that the car is slow to answer, and turns the wheel a little further until it does.
	var wanted := ((aim - heading) * 4.5 + bend * speed) * speed
	wanted += (wanted - side_acceleration) * LEAD
	var force := wanted / (grip_at(speed) * clampf(load, LIGHTEST, HEAVIEST))
	return signf(force) * clampf((sqrt(FINE_CONTROL * FINE_CONTROL + 4.0 * (1.0 - FINE_CONTROL) * absf(force)) - FINE_CONTROL)
		/ (2.0 * (1.0 - FINE_CONTROL)), 0.0, 1.0)


## Highest speed at which full steering still holds a bend.
func hold_speed(curve: float) -> float:
	var k := maxf(absf(curve), 0.0001)
	var slow: float = car.grip * 0.9
	var fast: float = car.grip_fast * 0.9
	return (fast + sqrt(fast * fast + 4.0 * k * slow)) / (2.0 * k)


func add_nitro(amount: float) -> void:
	nitro = minf(1.0, nitro + amount)


func _update_nitro(delta: float, wanted: bool) -> void:
	nitro_on = wanted and nitro > (0.0 if nitro_on else NITRO_MINIMUM)
	if nitro_on:
		nitro = maxf(0.0, nitro - delta / car.nitro)
	elif not crashed:
		add_nitro(NITRO_REFILL * delta)
	boost = move_toward(boost, 1.0 if nitro_on else 0.0, delta * (6.0 if nitro_on else 2.5))
	_flames.show_boost(boost if nitro_on else 0.0)


## The car points where it is going, leans with the forces and dives under braking.
func _move_body(delta: float) -> void:
	var step := minf(delta, 0.034)
	# The tail steps out under the cornering force: a little always, more when the tyres slide or the brakes take
	# weight off the rear. It swings there and back, so the car is seen to turn before it goes.
	var out := clampf(side_acceleration * (SLIP.x + SLIP.y * sliding + SLIP.z * brake_force), -0.17, 0.17)
	_slip_speed += ((out - _slip) * 80.0 - _slip_speed * 10.5) * step
	_slip += _slip_speed * step
	var slope := grade + clampf(rise / maxf(speed, 8.0), -0.22, 0.22)
	climb = lerpf(climb, slope, 1.0 - exp(-(14.0 if wild < 0.1 else 7.0) * delta))
	basis = Basis(Vector3.RIGHT, atan(climb)) * Basis(Vector3.UP, -heading - _slip - snaking(stun) * _snake)
	# Pressed into its springs in a dip, stretched over a crest. A heavy body moves further and takes longer.
	var heavy := clampf(sqrt(car.mass / MASS_FEEL), 0.9, 1.3)
	var rest := clampf(1.0 - load, -1.0, 1.0) * 0.095 * heavy
	_heave_speed += ((rest - _heave) * 78.0 / heavy - _heave_speed * 8.5) * step
	_heave += _heave_speed * step
	model.position.y = maxf(_heave, -0.10)
	var goal := Vector2(clampf(pull, -26.0, 12.0) * 0.0034 * heavy, ROLL * heavy * tanh(side_acceleration / 24.0))
	_tilt_speed += ((goal - _tilt) * 68.0 / heavy - _tilt_speed * 9.5) * step
	_tilt += _tilt_speed * step
	model.rotation.x = _tilt.x
	model.rotation.z = _tilt.y
	model.steer_wheels(steering * lerpf(0.45, 0.10, clampf(speed / TOP_SPEED, 0.0, 1.0)))


## Speed of a car after running into something: what two weights share, minus what the crumpling takes.
static func speed_after(my_speed: float, my_mass: float, its_speed: float, its_mass: float) -> float:
	return maxf((my_speed * my_mass + its_speed * its_mass) / (my_mass + its_mass) * 0.88, 9.0)


## The tail swings left and right a few times after a crash, less and less.
static func snaking(left: float) -> float:
	var passed := 1.0 - left / STUN_TIME
	return sin(passed * 13.0) * pow(1.0 - passed, 1.4) if left > 0.0 else 0.0


## A hard crash that you drive away from.
func smash(new_speed: float, push: float) -> void:
	var lost := clampf((speed - new_speed) / 40.0, 0.2, 1.0)
	bump(new_speed, push)
	stun = STUN_TIME * lerpf(0.6, 1.0, lost) / car.tough
	ghost = GHOST_TIME
	_snake = 0.42 * lost * (1.0 if push >= 0.0 else -1.0)
	boost = 0.0
	nitro_on = false


## A knock that does not end the run: lose some speed and get pushed sideways.
func bump(new_speed: float, push: float) -> void:
	speed = clampf(new_speed, 0.0, speed)
	heading = asin(clampf(push / maxf(speed, 4.0), -0.12, 0.12))
	side_velocity = push
	side_acceleration = 0.0
	_side_rate = 0.0


func crash(impact: float) -> void:
	crashed = true
	rough = 0.0
	speed *= 0.55
	_spin = clampf(impact * 0.12, 1.0, 6.0) * (1.0 if side_velocity >= 0.0 else -1.0)
	model.set_braking(true)


func _slide(delta: float) -> void:
	travelled = speed * delta
	speed = move_toward(speed, 0.0, 24.0 * delta)
	_spin = move_toward(_spin, 0.0, 3.0 * delta)
	position.x += side_velocity * delta
	side_velocity = move_toward(side_velocity, 0.0, 8.0 * delta)
	basis = basis * Basis(Vector3.UP, _spin * delta)
	_hit_kerb(0.0)


## Back on the asphalt at `x`, slowly, after the car left the land.
func back_on_road(x: float) -> void:
	position.x = x
	heading = 0.0
	side_velocity = 0.0
	side_acceleration = 0.0
	_side_rate = 0.0
	speed = minf(speed, 14.0)
	height = 0.0
	rise = 0.0
	lost = false
	boost = 0.0
	nitro_on = false
	ghost = maxf(ghost, 1.5)


func _hit_kerb(delta: float) -> void:
	var low := wall_left + model.size.x / 2.0
	var high := wall_right - model.size.x / 2.0
	var touching := position.x <= low or position.x >= high
	if touching and (open_land if position.x <= low else open_right):
		# No wall: the land ends here, and the game brings the car back to the road.
		lost = true
		scraping = false
		wall_impact = 0.0
		position.x = clampf(position.x, low, high)
		return
	wall_impact = absf(side_velocity) if touching and not scraping else 0.0
	scraping = touching
	if scraping:
		position.x = clampf(position.x, low, high)
		if (position.x <= low and heading < 0.0) or (position.x >= high and heading > 0.0):
			heading = 0.0
		side_velocity = 0.0
		if speed > 12.0:
			speed = maxf(12.0, speed - KERB_DRAG * delta)
