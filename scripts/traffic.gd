class_name Traffic
extends Node3D
## Indonesian city traffic. Every driver has an own speed and temper, keeps a distance, brakes in time and overtakes
## when that gains something. Slow vehicles keep left. Minibuses pull over
## without much warning, some vehicles stand at the roadside. Traffic comes in waves, with open road in between.
## Nothing is arranged for the player: sometimes all lanes are taken, and you brake, wait for a gap or use the horn.
##
## Speeding up and braking follow the Intelligent Driver Model, choosing a lane follows the idea of MOBIL; both
## come from traffic research.

const AHEAD := 520.0
const BEHIND := 130.0
const MOST := 80                 # Vehicles at once.
const FLOW := 26.0               # m/s, 94 km/h. New traffic comes in at about this speed.
const SIGNAL_TIME := 1.0
const MIRRORED := [&"road_position", &"speed", &"lane", &"from_lane", &"next_lane", &"offset", &"sideways", &"wrecked", &"shove", &"limp", &"parked", &"knocked", &"fall", &"slide"]
const TOUCHED := [&"speed", &"wrecked", &"shove", &"limp", &"next_lane", &"knocked", &"slide"]
const LANE_CHANGE_SPEED := 2.4

static var density := 1.0          # 1 = normal. Tests use it to compare.
var partner: Game                # Split screen: the second player, who needs traffic as well.
var source: Traffic               # Split screen, second view: shows the vehicles of this one.
var _next_for_partner := 0.0
var _twins := {}                  # Id of a vehicle of `source` to the one shown here.
var route: Route                 # The road, because hills slow heavy vehicles down.
var level := 1.0                  # Set per map (data/maps.json, "traffic"). Higher is busier.
const KINDS := {"sedan": 26, "suv": 27, "angkot": 12, "van": 11, "pickup": 11, "truck": 13}
## How fast each lane likes to go, from the slow left lane to the fast right one, in m/s.
const LANE_SPEED := [Vector2(18.0, 24.0), Vector2(25.0, 32.0), Vector2(33.0, 41.0)]
const HEAVY := ["truck", "angkot", "pickup"]
## Pulling away and comfortable braking in m/s2, distance kept in seconds.
const TEMPER := {"motorbike": Vector3(2.8, 4.0, 0.65), "truck": Vector3(0.8, 2.6, 1.4)}
const CAR_TEMPER := Vector3(1.9, 3.4, 0.95)
const PARK_X := -6.15             # Right side of a parked vehicle: just off the asphalt.
const COLORS := [
	# As on a real street: mostly white, black, silver and grey.
	Color(0.88, 0.88, 0.87), Color(0.88, 0.88, 0.87), Color(0.05, 0.05, 0.06), Color(0.05, 0.05, 0.06), Color(0.60, 0.62, 0.65),
	Color(0.30, 0.32, 0.35), Color(0.55, 0.06, 0.06), Color(0.10, 0.20, 0.42), Color(0.42, 0.33, 0.24), Color(0.30, 0.62, 0.78),
]

var vehicles: Array[TrafficVehicle] = []
var racers: Array[Racer] = []     # The opponents. They are in `vehicles` too, so everybody sees them.
var rng := RandomNumberGenerator.new()
var road_seed := 1
var _next_at := 0.0               # Next place to fill. Moves along with the traffic.
var _behind_timer := 0.0
var _clock := 0.0


func clear() -> void:
	for vehicle in vehicles:
		if not vehicle is Racer:
			vehicle.free()
	_twins.clear()
	vehicles.clear()
	vehicles.append_array(racers)


## Average metres between vehicles. Starts busy and gets busier towards the end.
func spacing(distance: float) -> float:
	return lerpf(25.0, 22.0, clampf(distance / 16000.0, 0.0, 1.0)) / (density * level)


## Traffic lights send traffic off in waves: under 1 is a pack, over 1 is open road.
func _wave(spot: float) -> float:
	var swell := 0.5 + 0.5 * sin(spot / 95.0 + 1.7 * sin(spot / 330.0 + road_seed))
	return lerpf(0.55, 1.6, swell * swell)


func reset(distance := 0.0) -> void:
	clear()
	if source:
		_mirror(distance)
		return
	rng.seed = hash([road_seed, int(distance)])
	_next_at = distance + (75.0 if partner == null or distance > 0.0 else 120.0)
	_behind_timer = 0.0
	_next_for_partner = _next_at
	_fill_road(distance)


func stop_spawning() -> void:
	clear()
	_next_at = INF
	_next_for_partner = INF
	_behind_timer = INF


func update(delta: float, distance: float, player: PlayerCar) -> void:
	if source:
		_mirror(distance)
		return
	_clock += delta
	_next_at += FLOW * delta
	_next_for_partner += FLOW * delta
	_sort_vehicles()
	for index in vehicles.size():
		var vehicle := vehicles[index]
		if vehicle is Racer:
			continue                                              # They drive themselves: see Race.
		if vehicle.knocked:
			_tumble(vehicle, delta)
			continue
		if vehicle.parked:
			_pull_over(vehicle, delta)
			continue
		if vehicle.wrecked:
			vehicle.limp += delta
			# Knocked aside and round, then it finds its way to the roadside.
			vehicle.shove = move_toward(vehicle.shove, 0.0, 4.0 * delta)
			vehicle.position.x = clampf(vehicle.position.x + vehicle.shove * delta, -Highway.EDGE, Highway.EDGE)
			if vehicle.limp > 1.2:
				vehicle.parked = true
				vehicle.speed = 5.0
				continue
		else:
			_choose_line(index, delta, distance, player)
		_follow(index, delta, distance, player)
	for i in range(vehicles.size() - 1, -1, -1):
		if not vehicles[i] is Racer and not _in_reach(vehicles[i], distance) and not (partner and _in_reach(vehicles[i], partner.distance)):
			vehicles[i].free()
			vehicles.remove_at(i)
	_fill_road(distance)
	# A slow player gets overtaken.
	_behind_timer -= delta
	if _behind_timer <= 0.0:
		_behind_timer = 1.5
		if player.speed < 21.0 and vehicles.size() < MOST:
			_try_spawn(distance - BEHIND + 15.0, distance)
		if partner and partner.player.speed < 21.0 and vehicles.size() < MOST:
			_try_spawn(partner.distance - BEHIND + 15.0, distance)
	place(distance)


func _in_reach(vehicle: TrafficVehicle, distance: float) -> bool:
	var gap := vehicle.road_position - distance
	return gap >= -BEHIND and gap <= AHEAD + 60.0


## Split screen, second view: the same vehicles as in the first, seen from here.
func _mirror(distance: float) -> void:
	var seen := {}
	for origin in source.vehicles:
		if origin is Racer or not _in_reach(origin, distance):
			continue
		var id := origin.get_instance_id()
		seen[id] = true
		var twin: TrafficVehicle = _twins.get(id)
		if twin == null:
			twin = TrafficVehicle.new()
			twin.kind = origin.kind
			twin.model = CarModel.create(origin.kind, origin.paint, origin.look)
			twin.add_child(twin.model)
			twin.was_ahead = origin.road_position > distance
			add_child(twin)
			vehicles.append(twin)
			_twins[id] = twin
		for field: StringName in MIRRORED:
			twin.set(field, origin.get(field))
		twin.position.x = origin.position.x
		twin.model.copy_from(origin.model)
	for id: int in _twins.keys():
		if not seen.has(id):
			vehicles.erase(_twins[id])
			_twins[id].free()
			_twins.erase(id)
	place(distance)


## What the second player did to a vehicle happens to the real one.
func give_back() -> void:
	for id: int in _twins:
		var origin: TrafficVehicle = instance_from_id(id)
		var twin: TrafficVehicle = _twins[id]
		if twin.speed != origin.speed or twin.wrecked != origin.wrecked or twin.shove != origin.shove:
			for field: StringName in TOUCHED:
				origin.set(field, twin.get(field))


## Keeps the list in road order, so each vehicle only looks at the few in front of it.
## Nearly sorted already, so this simple method is the quickest.
func _sort_vehicles() -> void:
	for i in range(1, vehicles.size()):
		var moving := vehicles[i]
		var j := i - 1
		while j >= 0 and vehicles[j].road_position > moving.road_position:
			vehicles[j + 1] = vehicles[j]
			j -= 1
		vehicles[j + 1] = moving


func place(distance: float) -> void:
	for vehicle in vehicles:
		vehicle.position.z = distance - vehicle.road_position


## Draws every vehicle on the curved road. `position` stays in straight road coordinates,
## x across and z along, which is what all the traffic logic uses.
func show_on(highway: Highway) -> void:
	for vehicle in vehicles:
		show_one(vehicle, highway)


func show_one(vehicle: TrafficVehicle, highway: Highway) -> void:
	if vehicle is Racer:
		var ahead := -vehicle.position.z
		vehicle.visible = ahead > -115.0 and ahead < 650.0 and not (vehicle.ghost and vehicle.out_of_race())
		if not vehicle.visible:
			return
	var frame := highway.frame_at(vehicle.road_position)
	frame.origin = frame * Vector3(vehicle.position.x, 0, 0)
	if vehicle.fall > 0.0:
		# Lying on its side, a little above the ground so nothing sinks in.
		frame = frame * Transform3D(Basis(Vector3.UP, vehicle.fall * 0.9) * Basis(Vector3.BACK, -signf(vehicle.slide + 0.001) * vehicle.fall * 1.45), Vector3(0, vehicle.fall * 0.25, 0))
	elif vehicle.wrecked and not vehicle.parked:
		frame.basis = frame.basis * Basis(Vector3.UP, -signf(vehicle.shove + 0.001) * 0.55 * sin(clampf(vehicle.limp / 1.2, 0.0, 1.0) * PI))
	elif vehicle is Racer:
		frame.basis = frame.basis * (vehicle as Racer).stance()
	elif vehicle.kind == "motorbike":
		frame = frame * Transform3D(Basis(Vector3.BACK, -vehicle.sideways * 0.16) * Basis(Vector3.UP, -vehicle.sideways * 0.05), Vector3.ZERO)
	else:
		frame.basis = frame.basis * Basis(Vector3.UP, -vehicle.sideways / maxf(vehicle.speed, 8.0))
	vehicle.model.transform = vehicle.transform.affine_inverse() * frame


## Vehicles the player went past in this step, as {vehicle, gap, closing}.
## `gap` is the space between the two bodies in metres. Call once per step.
func take_overtakes(player: PlayerCar) -> Array[Dictionary]:
	var passed: Array[Dictionary] = []
	for vehicle in vehicles:
		var ahead := vehicle.position.z < 0.0
		if vehicle.was_ahead and not ahead and not vehicle is Racer:
			var reach := (vehicle.model.size.x + player.model.size.x) / 2.0
			passed.append({
				"vehicle": vehicle,
				"gap": absf(vehicle.position.x - player.position.x) - reach,
				"closing": player.speed - vehicle.speed,
			})
		vehicle.was_ahead = ahead
	return passed


## Returns the vehicle touching the player, or null.
func find_hit(player: PlayerCar) -> TrafficVehicle:
	for vehicle in vehicles:
		if vehicle.knocked or vehicle is Racer:
			continue                                              # Racers drive through each other.
		var reach := (vehicle.model.size + player.model.size) / 2.0
		# Slightly forgiving, so only a visible touch counts.
		if absf(vehicle.position.x - player.position.x) < reach.x - 0.12 \
				and absf(vehicle.position.z - player.position.z) < reach.z - 0.15:
			return vehicle
	return null


## Somebody ran into it, hard. `side`: where it is pushed to, -1 left or 1 right.
func wreck(vehicle: TrafficVehicle, side: float, new_speed: float) -> void:
	vehicle.wrecked = true
	vehicle.limp = 0.0
	vehicle.shove = side * 3.4
	vehicle.speed = maxf(vehicle.speed, new_speed)
	vehicle.next_lane = -1


## Knocks a motorbike over, away from the car.
func knock_over(vehicle: TrafficVehicle, side: float, speed: float) -> void:
	vehicle.knocked = true
	vehicle.slide = side * 3.5
	vehicle.speed = maxf(vehicle.speed, speed * 0.7)
	vehicle.model.set_blinker(0, false)


func _tumble(vehicle: TrafficVehicle, delta: float) -> void:
	vehicle.speed = move_toward(vehicle.speed, 0.0, 9.0 * delta)
	vehicle.slide = move_toward(vehicle.slide, 0.0, 2.5 * delta)
	vehicle.road_position += vehicle.speed * delta
	var limit := Highway.WALL_RIGHT - 0.5
	vehicle.position.x = clampf(vehicle.position.x + vehicle.slide * delta, -limit, limit)
	vehicle.fall = move_toward(vehicle.fall, 1.0, delta * 3.0)


func _fill_road(distance: float) -> void:
	_next_at = _fill(_next_at, distance, partner.distance if partner else -INF, distance)
	if partner:
		_next_for_partner = _fill(_next_for_partner, partner.distance, distance + 0.001, distance)


## New vehicles from `next` to the far end of the traffic round `at`. Returns where the next one goes.
## Whoever is behind the other player drives into traffic that is already there.
func _fill(next: float, at: float, other_at: float, distance: float) -> float:
	while next < at + AHEAD:
		if other_at > at and next > other_at - BEHIND:
			return at + AHEAD
		if vehicles.size() < MOST:
			_try_spawn(next, distance)
		next += spacing(at) * _wave(next) * rng.randf_range(0.5, 1.5)
	return next


func _pick_kind() -> String:
	var ticket := rng.randi_range(1, 100)
	for kind: String in KINDS:
		ticket -= KINDS[kind]
		if ticket <= 0:
			return kind
	return "sedan"


func _try_spawn(at: float, distance: float, kind := "", lane := -1) -> void:
	# Always draw the same number of random values, so one skipped car does not change the rest.
	var picked := _pick_kind()
	var lane_ticket := rng.randf()
	var where := rng.randf()
	var mood := rng.randf()
	var color: Color = COLORS[rng.randi_range(0, COLORS.size() - 1)]
	var own_seed := rng.randi()
	var asked := kind != ""
	if not asked:
		kind = picked
	var vehicle := TrafficVehicle.new()
	vehicle.rng.seed = own_seed
	var standing := not asked and mood < 0.16
	if standing:
		lane = 0
	elif lane < 0:
		# Traffic keeps left; the right lane is for those in a hurry.
		lane = 0 if lane_ticket < 0.54 else 1 if lane_ticket < 0.90 else 2
		# Left is the slow side: heavy vehicles do not use the right lane.
		if lane == Highway.LANES - 1 and kind in HEAVY:
			kind = "suv"
	vehicle.kind = kind
	if kind == "motorbike" and not standing:
		if where < 0.30 and lane == 0:
			vehicle.offset = -lerpf(1.1, 1.6, where / 0.30)       # Along the edge of the road.
		elif where < 0.80 and lane < Highway.LANES - 1:
			vehicle.offset = Highway.LANE_WIDTH / 2.0             # On the line between two lanes.
	if kind == "angkot":
		color = Color(0.90, 0.72, 0.06) if where < 0.6 else Color(0.10, 0.36, 0.20)
	vehicle.look = vehicle.rng.randi() if kind == "motorbike" else 0
	vehicle.paint = color
	vehicle.model = CarModel.create(kind, color, vehicle.look)
	vehicle.lane = lane
	vehicle.from_lane = lane
	vehicle.road_position = at
	var likes: Vector2 = LANE_SPEED[lane]
	vehicle.cruise_speed = lerpf(likes.x, likes.y, clampf((mood - 0.16) / 0.84, 0.0, 1.0))
	vehicle.speed = 0.0 if standing else vehicle.cruise_speed * 0.92
	var x := vehicle.target_x()
	if standing:
		x = PARK_X - vehicle.half_width() - vehicle.rng.randf() * 0.5
	if not _side_is_clear(x, x, at, 5.0 + vehicle.half_length(), 5.0 + vehicle.half_length(), vehicle):
		vehicle.model.free()
		vehicle.free()
		return
	vehicle.add_child(vehicle.model)
	if kind == "motorbike":
		vehicle.cruise_speed += 2.0                               # They slip past everybody else.
	elif not kind in HEAVY and mood > 0.86:
		vehicle.cruise_speed += 6.0                               # Somebody is always in a hurry.
		vehicle.patience = 0.35
	vehicle.sway = where * TAU
	vehicle.lane_timer = vehicle.rng.randf_range(0.5, 4.0)
	if standing:
		vehicle.parked = true
	elif kind == "angkot" and lane == 0 and where < 0.45:
		vehicle.stopping = vehicle.rng.randf_range(2.0, 9.0)
	vehicle.position = Vector3(x, 0, distance - at)
	vehicle.was_ahead = at > distance
	add_child(vehicle)
	vehicles.append(vehicle)


## Minibuses pull over for passengers: first off the road, then on the brakes. Others already stand there.
func _pull_over(vehicle: TrafficVehicle, delta: float) -> void:
	var x := minf(vehicle.position.x, PARK_X - vehicle.half_width())
	var before := vehicle.position.x
	vehicle.position.x = move_toward(before, x, 2.6 * delta)
	vehicle.sideways = (vehicle.position.x - before) / delta
	if vehicle.wrecked and vehicle.position.x > PARK_X - vehicle.half_width() + 0.25:
		vehicle.speed = 5.0
	elif vehicle.position.x < PARK_X - vehicle.half_width() + 0.25:
		vehicle.speed = move_toward(vehicle.speed, 0.0, 6.5 * delta)
	vehicle.road_position += vehicle.speed * delta
	vehicle.model.roll_wheels(vehicle.speed * delta)
	vehicle.model.set_braking(vehicle.speed > 0.0 and vehicle.kind == "angkot")
	vehicle.model.set_hazards(vehicle.kind != "motorbike" and fmod(_clock + vehicle.sway, 0.8) < 0.4)


## Moves sideways, and now and then thinks about a better lane.
func _choose_line(index: int, delta: float, distance: float, player: PlayerCar) -> void:
	var vehicle := vehicles[index]
	var bike := vehicle.kind == "motorbike"
	var before := vehicle.position.x
	var goal := vehicle.target_x()
	if vehicle.from_lane == vehicle.lane:
		goal += (0.16 if bike else 0.09) * sin(_clock * (0.9 if bike else 0.45) + vehicle.sway)
	vehicle.position.x = move_toward(before, goal, (2.0 if bike else LANE_CHANGE_SPEED) * delta)
	vehicle.sideways = lerpf(vehicle.sideways, (vehicle.position.x - before) / delta, 1.0 - exp(-7.0 * delta))
	vehicle.asked = maxf(0.0, vehicle.asked - delta)
	_look_in_mirror(vehicle, distance, player)
	if vehicle.from_lane != vehicle.lane:
		if not bike:
			_blink(vehicle, signi(vehicle.lane - vehicle.from_lane))
		if absf(vehicle.position.x - goal) < 0.02:
			vehicle.from_lane = vehicle.lane
			vehicle.model.set_blinker(0, false)
			vehicle.lane_timer = vehicle.rng.randf_range(1.5, 4.0) * vehicle.patience
		return
	vehicle.lane_timer -= delta
	if vehicle.stopping > 0.0:
		vehicle.stopping -= delta
		if vehicle.stopping < 0.9:
			_blink(vehicle, -1)
		if vehicle.stopping <= 0.0:
			if vehicle.lane == 0 and _may_cross(vehicle, PARK_X - vehicle.half_width(), 6.0, 45.0, distance, player):
				vehicle.parked = true
				vehicle.next_lane = -1
				return
			vehicle.stopping = 1.5
	if vehicle.next_lane >= 0:
		_blink(vehicle, signi(vehicle.next_lane - vehicle.lane))
	if vehicle.lane_timer > 0.0:
		return
	if vehicle.next_lane >= 0:
		var chosen := vehicle.next_lane
		vehicle.next_lane = -1
		vehicle.model.set_blinker(0, false)
		if _can_move_to(vehicle, chosen, distance, player):
			vehicle.lane = chosen
		else:
			vehicle.lane_timer = vehicle.rng.randf_range(0.8, 2.0)
		return
	vehicle.lane_timer = vehicle.rng.randf_range(0.5, 1.1) * vehicle.patience
	var side := _better_side(index, distance, player)
	if side == 0:
		if bike and vehicle.rng.randf() < 0.22:
			# Drift to another line within the lane.
			var line: float = [0.0, 0.8, Highway.LANE_WIDTH / 2.0][vehicle.rng.randi_range(0, 2 if vehicle.lane < Highway.LANES - 1 else 1)]
			if _may_cross(vehicle, Highway.lane_x(vehicle.lane) + line, 5.0, 6.0, distance, player):
				vehicle.offset = line
	elif bike:
		vehicle.offset = _bike_offset(vehicle, vehicle.lane + side)
		vehicle.lane += side                                      # Nobody signals on a scooter.
	else:
		vehicle.next_lane = vehicle.lane + side
		vehicle.lane_timer = SIGNAL_TIME * lerpf(0.5, 1.0, vehicle.patience)


## Which way to go: -1 left, 1 right, 0 stay. Worth it if it lets this driver go clearly faster.
func _better_side(index: int, distance: float, player: PlayerCar) -> int:
	var vehicle := vehicles[index]
	var here := _wish(vehicle, _leader(index, vehicle.position.x, vehicle.position.x, distance, player))
	var best := 0
	var gain := lerpf(0.15, 0.55, vehicle.patience)
	for side: int in [-1, 1]:
		var lane := vehicle.lane + side
		if lane < 0 or lane >= Highway.LANES or (lane == Highway.LANES - 1 and vehicle.kind in HEAVY):
			continue
		var x := Highway.lane_x(lane) + (_bike_offset(vehicle, lane) if vehicle.kind == "motorbike" else 0.0)
		var there := _wish(vehicle, _leader(index, x, x, distance, player)) - here
		# Traffic keeps left, so going left needs less reason than going right.
		there += 0.45 if side < 0 and vehicle.cruise_speed < LANE_SPEED[vehicle.lane].x + 4.0 else 0.0
		if vehicle.asked > 0.0:
			there += 4.0 if side < 0 else 2.0                     # Somebody behind wants to pass.
		if there > gain and _can_move_to(vehicle, lane, distance, player):
			gain = there
			best = side
	return best


func _bike_offset(vehicle: TrafficVehicle, lane: int) -> float:
	return clampf(vehicle.offset, -0.8, 0.8 if lane == Highway.LANES - 1 else Highway.LANE_WIDTH / 2.0)


func _can_move_to(vehicle: TrafficVehicle, lane: int, distance: float, player: PlayerCar) -> bool:
	var x := Highway.lane_x(lane) + (_bike_offset(vehicle, lane) if vehicle.kind == "motorbike" else 0.0)
	return _may_cross(vehicle, x, 4.0, 5.0, distance, player)


## Is there room to move sideways to x? They do look in the mirror: nobody cuts right across the player's nose.
func _may_cross(vehicle: TrafficVehicle, x: float, back: float, front: float, distance: float, player: PlayerCar) -> bool:
	var ahead := vehicle.road_position - distance
	if ahead > -12.0 and ahead < 12.0 + maxf(0.0, player.speed - vehicle.speed) * 1.5:
		var side := signf(x - vehicle.position.x)
		var beside := (player.position.x - vehicle.position.x) * side
		if beside > 0.9 and beside < absf(x - vehicle.position.x) + vehicle.half_width() + 1.6:
			return false
	return _side_is_clear(vehicle.position.x, x, vehicle.road_position, back + vehicle.half_length(), front + vehicle.half_length(), vehicle)


## Many drivers move over by themselves when a fast car fills the mirror. Each decides once.
func _look_in_mirror(vehicle: TrafficVehicle, distance: float, player: PlayerCar) -> void:
	if vehicle.noticed:
		return
	var ahead := vehicle.road_position - distance
	var closing := player.speed - vehicle.speed
	if absf(vehicle.position.x - player.position.x) > 2.0 or ahead < 0.0:
		ahead = -1.0
		for racer in racers:                                      # The other player gets room as well.
			var gap := vehicle.road_position - racer.road_position
			if gap > 0.0 and gap < 200.0 and absf(vehicle.position.x - racer.position.x) < 2.0 and not racer.out_of_race():
				ahead = gap
				closing = racer.speed - vehicle.speed
	if ahead > 6.0 and ahead < maxf(26.0, closing * 3.4):
		vehicle.noticed = true
		if vehicle.rng.randf() < (0.60 if vehicle.kind in HEAVY else 0.88):
			vehicle.asked = 3.0
			if vehicle.from_lane == vehicle.lane and vehicle.next_lane < 0:
				vehicle.lane_timer = vehicle.rng.randf_range(0.1, 0.5)


## The player uses the horn: those in front make room if they can. Not everybody listens.
func honk(distance: float, player: PlayerCar, reach := 110.0) -> void:
	for vehicle in vehicles:
		var ahead := vehicle.road_position - distance
		if ahead > 0.0 and ahead < reach and absf(vehicle.position.x - player.position.x) < 2.2 and vehicle.asked <= 0.0 and vehicle.rng.randf() < 0.85:
			vehicle.asked = 3.0
			if vehicle.from_lane == vehicle.lane and vehicle.next_lane < 0:
				vehicle.lane_timer = vehicle.rng.randf_range(0.1, 0.35)


## Nobody between two lines across the road, over a stretch of road. Looks at where others are heading, too.
func _side_is_clear(x1: float, x2: float, at: float, back: float, front: float, vehicle: TrafficVehicle) -> bool:
	# Whoever is straight ahead in the own lane is not in the way: only the space beside counts.
	var side := signf(x2 - x1)
	var beside := x1 + side * (vehicle.half_width() if vehicle.kind == "motorbike" else 1.28)
	var left := minf(x1, x2) - vehicle.half_width() - 0.25 if side <= 0.0 else beside
	var right := maxf(x1, x2) + vehicle.half_width() + 0.25 if side >= 0.0 else beside
	for other in vehicles:
		if other == vehicle:
			continue
		var apart := other.road_position - at
		var reach := other.half_length()
		# A faster one coming up from behind needs more room.
		if apart > -back - reach - maxf(0.0, other.speed - vehicle.speed) * 2.0 and apart < front + reach + maxf(0.0, vehicle.speed - other.speed) * 2.0:
			var heading := other.position.x if other.parked else other.target_x()
			if minf(other.position.x, heading) - other.half_width() < right and maxf(other.position.x, heading) + other.half_width() > left:
				return false
	return true


## The nearest one in front between two lines across the road, as (free metres, its speed).
func _leader(index: int, x1: float, x2: float, distance: float, player: PlayerCar) -> Vector2:
	var vehicle := vehicles[index]
	var left := minf(x1, x2) - vehicle.half_width() - 0.15
	var right := maxf(x1, x2) + vehicle.half_width() + 0.15
	var found := Vector2(INF, 0.0)
	for ahead in range(index + 1, vehicles.size()):
		var other := vehicles[ahead]
		if other.road_position - vehicle.road_position > 100.0:
			break
		if other.knocked or other.road_position <= vehicle.road_position:
			continue
		var heading := other.position.x if other.parked else other.target_x()
		if minf(other.position.x, heading) - other.half_width() < right and maxf(other.position.x, heading) + other.half_width() > left:
			var space := other.road_position - vehicle.road_position - other.half_length() - vehicle.half_length()
			if space < found.x:
				found = Vector2(space, other.speed)
	var half := player.model.size.x / 2.0
	if distance > vehicle.road_position and player.position.x + half > left and player.position.x - half < right:
		var space := distance - vehicle.road_position - player.model.size.z / 2.0 - vehicle.half_length()
		if space < found.x:
			found = Vector2(space, player.speed)
	return found


## How hard this driver would speed up (or brake, below 0) behind that leader. The Intelligent Driver Model.
func _wish(vehicle: TrafficVehicle, leader: Vector2) -> float:
	var temper: Vector3 = TEMPER.get(vehicle.kind, CAR_TEMPER)
	var wanted := vehicle.cruise_speed * (1.0 + 0.05 * sin(_clock * 0.5 + vehicle.sway)) * (0.62 if vehicle.dawdle > 0.0 else 1.0)
	if route:
		# A loaded truck crawls up a hill; a car hardly notices it.
		wanted *= clampf(1.0 - route.grade_at(vehicle.road_position) * (4.5 if vehicle.kind in HEAVY else 1.4), 0.5, 1.12)
	var push := temper.x * (1.0 - pow(vehicle.speed / wanted, 4.0))
	if leader.x < INF:
		var safe := 2.0 + maxf(0.0, vehicle.speed * temper.z * vehicle.patience + vehicle.speed * (vehicle.speed - leader.y) / (2.0 * sqrt(temper.x * temper.y)))
		push -= temper.x * pow(safe / maxf(leader.x, 0.5), 2.0)
	return clampf(push, -12.0, temper.x)


func _follow(index: int, delta: float, distance: float, player: PlayerCar) -> void:
	var vehicle := vehicles[index]
	var leader := _leader(index, vehicle.position.x, vehicle.target_x(), distance, player)
	# Somebody looks at a phone, for a house number, or at a pothole.
	vehicle.dawdle -= delta
	if vehicle.dawdle < -vehicle.sway * 5.0 - 6.0:
		vehicle.dawdle = vehicle.rng.randf_range(1.0, 2.8) if vehicle.kind != "motorbike" else -0.01
	var push := -14.0 if vehicle.wrecked else _wish(vehicle, leader)
	vehicle.speed = maxf(0.0, vehicle.speed + push * delta)
	vehicle.model.set_braking(push < -0.9 or vehicle.wrecked)
	# Never drive into whatever is in front, however suddenly it stops.
	var step := minf(vehicle.speed * delta, maxf(0.0, leader.x - 0.8))
	vehicle.speed = minf(vehicle.speed, step / delta + 1.0)
	vehicle.road_position += step
	vehicle.model.roll_wheels(step)


## What a sensible driver would do in the player's place. Used by tests and for pictures, never while you drive.
## Looks at everybody ahead, and returns (best line across the road, speed that is still safe).
## `bold`: above 1 cuts in later and brakes later.
func best_line(distance: float, player: PlayerCar, bold := 1.0) -> Vector2:
	var at := distance
	var my_x := player.position.x
	var my_speed := player.speed
	var half := player.model.size.x / 2.0
	var long := player.model.size.z
	var brakes: float = player.car.brakes
	# Each as: middle along the road, half length, left, right, speed, x now, x soon.
	var seen: Array[PackedFloat32Array] = []
	for vehicle in vehicles:
		var gap := vehicle.road_position - at
		if vehicle is Racer or vehicle.knocked or gap > 345.0 or gap < -30.0:
			continue
		var heading := vehicle.position.x if vehicle.parked else vehicle.target_x()
		seen.append(PackedFloat32Array([gap, vehicle.half_length(), vehicle.half_width(), vehicle.speed, vehicle.position.x, heading]))
	var best := my_x
	var most := -INF
	for i in 11:
		var x := -5.5 + 1.1 * i
		var moved := absf(x - my_x)
		var score := 330.0
		for other in seen:
			var gap := other[0] - other[1] - long / 2.0
			if gap > 330.0 or gap < -other[1] * 2.0 - long - (1.0 if my_speed > other[3] else 6.0):
				continue
			var closing := my_speed - other[3]
			var widths := other[2] + half
			var from := minf(other[4], other[5]) - widths - 0.25
			var to := maxf(other[4], other[5]) + widths + 0.25
			if x > from and x < to:
				score = minf(score, maxf(gap, 0.0) + other[3] * 2.5)
			elif x > from - 0.35 and x < to + 0.35:
				score = minf(score, 250.0 + maxf(gap, 0.0) * 0.2)     # A tight squeeze.
			# Something in the way while crossing over?
			if moved > 0.6 and maxf(x, my_x) > from and minf(x, my_x) < to:
				var leading := my_x > from + 0.2 and my_x < to - 0.2
				if gap - maxf(closing, 0.0) / bold * (0.25 + 0.14 * moved) * (0.75 if leading else 1.0) < 1.5:
					score = -1000.0
		score -= moved * 5.0
		if score > most:
			most = score
			best = x
	var safe := INF
	for other in seen:
		var gap := other[0] - other[1] - long / 2.0
		var widths := other[2] + half + 0.2
		var aside := my_x - other[4]
		if gap < -1.0 or absf(aside) > widths:
			continue
		# No need to brake for somebody you are already steering round.
		if absf(best - other[4]) > widths and absf(best - other[5]) > widths:
			var needed := widths - absf(aside) if signf(best - other[4]) == signf(aside) else widths + absf(aside)
			if gap > (my_speed - other[3]) / bold * (0.30 + 0.17 * needed) + 1.0:
				continue
		safe = minf(safe, other[3] + sqrt(2.0 * 14.0 * minf(bold, 1.35) * brakes * maxf(0.0, gap - 5.0)))
	return Vector2(best, maxf(safe, 5.0))              # Always enough to steer out from behind something that stands still.


func _blink(vehicle: TrafficVehicle, side: int) -> void:
	vehicle.model.set_blinker(side, fmod(_clock, 0.4) < 0.22)
