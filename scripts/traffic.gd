class_name Traffic
extends Node3D
## Indonesian city traffic. Every driver has an own speed and temper, keeps a distance, brakes in time and overtakes
## when that gains something. Slow vehicles keep left. Minibuses pull over
## without much warning, some vehicles stand at the roadside. Traffic comes in waves, with open road in between.
## Nothing is arranged for the player: sometimes all lanes are taken, and you brake, wait for a gap or use the horn.
##
## Speeding up and braking follow the Intelligent Driver Model, choosing a lane follows the idea of MOBIL; both
## come from traffic research.

const AHEAD := 1000.0
const BEHIND := 130.0
const MOST := 240                 # Vehicles at once.
const LEAST_CLEAR := 22.0        # And never less than this, whatever happens.
const CLEAR := 36.0              # Metres that are always free between the first and the last of those who fill all lanes together.
const FLOW := 24.0               # m/s, 86 km/h. New traffic comes in at about this speed.
const SIGNAL_TIME := 1.3
## Only a real touch counts: cars may overlap this much sideways before they collide. Mirrors fold.
const FORGIVING := 0.34
const SHY := 0.42                # How far people move over inside their lane when you come past.
const MIRRORED := [&"road_position", &"speed", &"lane", &"from_lane", &"next_lane", &"offset", &"sideways", &"wrecked", &"shove", &"limp", &"parked", &"knocked", &"fall", &"slide"]
const TOUCHED := [&"speed", &"wrecked", &"shove", &"limp", &"next_lane", &"knocked", &"slide"]
const LANE_CHANGE_ACCELERATION := 3.2

static var density := 1.0          # 1 = normal. Tests use it to compare.
var partner: Game                # Split screen: the second player, who needs traffic as well.
var source: Traffic               # Split screen, second view: shows the vehicles of this one.
var _next_for_partner := 0.0
var _twins := {}                  # Id of a vehicle of `source` to the one shown here.
var oncoming: OncomingTraffic     # The other direction.
var lorries := 0.0                # Share of extra lorries on this map.
var _convoy := 0
var _recent: Array[String] = []   # The kinds of the last few that came in.
var _racer_timer := 12.0          # Until somebody comes racing up from behind.
var route: Route                 # The road, because hills slow heavy vehicles down.
var wet := false                  # The road is wet: everybody throws up water.
var spray_tone := Color.WHITE
var level := 1.0                  # Set per map (data/maps.json, "traffic"). Higher is busier.
## Who is on the road, in parts of a thousand.
const KINDS := {"mpv": 200, "sedan": 130, "hatch": 120, "suv": 170, "van": 70, "boxvan": 50, "pickup": 40, "dcab": 60, "truck": 75, "dumptruck": 35, "tanker": 30, "taxi": 20}
const CONVOY := ["truck", "tanker", "dumptruck", "boxvan"]
const FAST_KINDS := ["sport", "gt", "hachi", "hyper", "sedan", "hatch"]      # Those in a great hurry drive these.
const HEAVY := ["truck", "dumptruck", "tanker", "boxvan", "angkot", "pickup"]
## Pulling away and comfortable braking in m/s2, distance kept in seconds.
const TEMPER := {"motorbike": Vector3(2.8, 4.0, 0.65), "truck": Vector3(0.8, 2.6, 1.4), "dumptruck": Vector3(0.7, 2.5, 1.5), "tanker": Vector3(0.7, 2.4, 1.6), "racer": Vector3(6.0, 8.0, 0.45)}
const CAR_TEMPER := Vector3(1.9, 3.4, 0.95)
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
var _tick := 0
var _jam := 0.0                   # How long somebody has been stuck behind others.
var _jam_partner := 0.0


func clear() -> void:
	for vehicle in vehicles:
		if not vehicle is Racer:
			vehicle.free()
	_twins.clear()
	vehicles.clear()
	vehicles.append_array(racers)


## Average metres between vehicles on three lanes. Room to race in, a little less of it towards the end.
func spacing(distance: float) -> float:
	return lerpf(46.0, 39.0, clampf(distance / 11000.0, 0.0, 1.0)) / (density * level)


## Traffic lights send traffic off in waves: under 1 is a pack, over 1 is open road.
func _wave(spot: float) -> float:
	var swell := 0.5 + 0.5 * sin(spot / 95.0 + 1.7 * sin(spot / 330.0 + road_seed))
	# And busy stretches take turns with quiet ones, about every two kilometres.
	var stretch := 1.0 + 0.45 * sin(spot / 340.0 + road_seed * 1.7)
	return lerpf(0.6, 2.1, swell * swell) * stretch


func reset(distance := 0.0) -> void:
	clear()
	if source:
		_mirror(distance)
		return
	rng.seed = hash([road_seed, int(distance)])
	_recent.clear()
	_convoy = 0
	_racer_timer = 12.0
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
	_tick += 1
	_next_at += FLOW * delta
	_next_for_partner += FLOW * delta
	_sort_vehicles()
	for index in vehicles.size():
		var vehicle := vehicles[index]
		if vehicle is Racer:
			continue                                              # They drive themselves: see Race.
		# Everybody moves all the time, but those further away think less often, and then for a longer moment.
		var gap := vehicle.road_position - distance
		if partner:
			gap = gap if absf(gap) < absf(vehicle.road_position - partner.distance) else vehicle.road_position - partner.distance
		var pace := 1 if gap > -25.0 and gap < 140.0 else 3 if gap < 420.0 else 6
		if pace > 1 and not vehicle.wrecked and not vehicle.knocked and not vehicle.parked and (vehicle.turn + _tick) % pace != 0:
			vehicle.road_position += vehicle.speed * delta
			vehicle.position.x += vehicle.sideways * delta
			continue
		var step := delta * (pace if not vehicle.wrecked and not vehicle.knocked and not vehicle.parked else 1)
		if vehicle.knocked:
			_tumble(vehicle, step)
			continue
		if vehicle.parked:
			_pull_over(vehicle, step, distance)
			continue
		if vehicle.wrecked:
			vehicle.limp += delta
			# Knocked aside and round, then it finds its way to the roadside.
			vehicle.shove = move_toward(vehicle.shove, 0.0, 4.0 * delta)
			vehicle.position.x = clampf(vehicle.position.x + vehicle.shove * delta, route.line_at(Route.Line.LEFT, vehicle.road_position) - 0.5, route.paved_right(vehicle.road_position))
			if vehicle.limp > 1.2:
				vehicle.parked = true
				vehicle.speed = 5.0
				continue
		else:
			_choose_line(index, step, distance, player, delta)
		_follow(index, step, distance, player, delta)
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
	_jam = _ease_jam(_jam, delta, distance, player)
	if partner:
		_jam_partner = _ease_jam(_jam_partner, delta, partner.distance, partner.player)
	_racer_timer -= delta
	if _racer_timer <= 0.0 and distance > 300.0:
		_send_racer(distance, player)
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
	vehicle.model.show_at(absf(vehicle.position.z))
	if vehicle is Racer:
		var ahead := -vehicle.position.z
		vehicle.visible = ahead > -115.0 and ahead < 1100.0 and not (vehicle.ghost and vehicle.out_of_race())
		if not vehicle.visible:
			return
	var frame := highway.frame_at(vehicle.road_position)
	frame.origin = frame * Vector3(vehicle.position.x, vehicle.height, 0)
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
	# On a wet road those near you pull a cloud of water behind them.
	var sprays := wet and vehicle.speed > 16.0 and not vehicle.wrecked and not vehicle.parked and vehicle.position.z < 40.0 and vehicle.position.z > -260.0 and not vehicle is Racer
	if vehicle.spray == null and sprays:
		vehicle.spray = Dust.new()
		vehicle.model.add_child(vehicle.spray)
		vehicle.spray.position.z = vehicle.half_length()
		vehicle.spray.amount = 60
		vehicle.spray.be_spray(spray_tone)
	if vehicle.spray:
		vehicle.spray.show_dirt(1.0 if sprays else 0.0, vehicle.speed, 16.0)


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
		if vehicle.knocked or vehicle is Racer or player.height > vehicle.model.size.y * 0.8:
			continue                                              # Racers drive through each other, and you can fly over the rest.
		var reach := (vehicle.model.size + player.model.size) / 2.0
		# Slightly forgiving, so only a visible touch counts.
		if absf(vehicle.position.x - player.position.x) < reach.x - FORGIVING \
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
	var limit := route.drivable_right(vehicle.road_position) - 0.5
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
		next += spacing(at) * (2.7 / route.lanes_at(next) if route.lanes_at(next) > 1 else 3.5) * _wave(next) * rng.randf_range(0.5, 1.5)
	return next


func _pick_kind() -> String:
	# Not the same kind again and again: whatever came by last has to wait a little.
	var luck := rng.randf()
	if _convoy > 0:
		_convoy -= 1
		return CONVOY[int(luck * CONVOY.size())]
	if luck < 0.018 + lorries * 0.12:
		_convoy = 2                                               # Three lorries after each other.
		return CONVOY[0]
	if rng.randf() < lorries:
		return CONVOY[int(luck * CONVOY.size())]
	var kind := kind_for(luck)
	for again in 3:
		if not kind in _recent:
			break
		luck = fmod(luck + 0.381966, 1.0)
		kind = kind_for(luck)
	_recent.append(kind)
	if _recent.size() > 4:
		_recent.pop_front()
	return kind


## `luck`: 0 to 1. Lorries and minibuses keep out of the fast lanes.
static func kind_for(luck: float, fast_lane := false) -> String:
	var ticket := luck * 1000.0
	for kind: String in KINDS:
		ticket -= KINDS[kind]
		if ticket <= 0.0:
			return "suv" if fast_lane and kind in HEAVY else kind
	return "sedan"


static func color_for(kind: String, luck: int) -> Color:
	match kind:
		"taxi": return [Color(0.05, 0.30, 0.72), Color(0.05, 0.30, 0.72), Color(0.90, 0.90, 0.88)][luck % 3]
		"angkot": return [Color(0.90, 0.72, 0.06), Color(0.10, 0.36, 0.20), Color(0.10, 0.28, 0.62), Color(0.78, 0.20, 0.12)][luck % 4]
		"truck", "dumptruck", "tanker", "boxvan", "pickup": return [Color(0.88, 0.88, 0.86), Color(0.80, 0.62, 0.08), Color(0.08, 0.30, 0.16), Color(0.66, 0.10, 0.08), Color(0.10, 0.24, 0.52)][luck % 5]
	return COLORS[luck % COLORS.size()]


## What drivers in a lane would like to do on this road, slowest and fastest, in m/s.
func _likes(lane: int, at: float) -> Vector2:
	var count := route.lanes_at(at)
	if count == 1:
		return Vector2(10.0, 18.0) if route.kind_at(at) == Route.Kind.TWO_WAY else Vector2(12.0, 20.0)
	return Vector2(21.0, 27.0).lerp(Vector2(32.0, 45.0), float(lane) / (count - 1))


func _park_x(vehicle: TrafficVehicle) -> float:
	return route.line_at(Route.Line.LEFT, vehicle.road_position) - 0.35 - vehicle.half_width()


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
	var count := route.lanes_at(at)
	var standing := not asked and mood < 0.03 and route.lift_at(at) < 1.0 and not route.has(Route.BRIDGE, at)          # Broken down on the emergency lane.
	if standing:
		lane = 0
	elif lane < 0:
		# Traffic keeps left; the right lane is for those in a hurry.
		lane = mini(int(pow(lane_ticket, 1.35) * count), count - 1)
		# Left is the slow side: heavy vehicles do not use the right lane.
		if count > 1 and lane == count - 1 and kind in HEAVY:
			kind = "suv"
		if kind == "angkot":
			lane = 0                                                  # Always looking for passengers.
	else:
		lane = mini(lane, count - 1)
	# One in twenty races through the city as if it were his.
	var racing := not asked and not standing and count > 1 and mood > 0.95
	if racing:
		kind = FAST_KINDS[own_seed % FAST_KINDS.size()]
		lane = count - 1
	vehicle.kind = kind
	color = color_for(kind, own_seed / 7)
	vehicle.look = vehicle.rng.randi() if kind == "motorbike" else 0
	vehicle.paint = color
	vehicle.model = CarModel.create(kind, color, vehicle.look)
	vehicle.lane = lane
	vehicle.from_lane = lane
	vehicle.road_position = at
	var likes := _likes(lane, at)
	vehicle.cruise_speed = lerpf(likes.x, likes.y, clampf((mood - 0.03) / 0.92, 0.0, 1.0))
	vehicle.speed = 0.0 if standing else minf(vehicle.cruise_speed * 0.92, route.corner_speed(at))
	var x := vehicle.target_x()
	if standing:
		x = _park_x(vehicle) - vehicle.rng.randf() * 0.4
	if _makes_wall(vehicle, lane, at) or not _side_is_clear(x, x, at, 5.0 + vehicle.half_length(), 5.0 + vehicle.half_length(), vehicle):
		vehicle.model.free()
		vehicle.free()
		return
	vehicle.add_child(vehicle.model)
	# Nobody drives like somebody else: some crawl, some are in a hurry, most are in between.
	var temper := vehicle.rng.randf()
	vehicle.patience = vehicle.rng.randf_range(0.7, 1.25)
	vehicle.swerve = vehicle.rng.randf_range(1.4, 2.3)
	vehicle.offset = vehicle.rng.randf_range(-0.22, 0.22)
	vehicle.daring = vehicle.rng.randf_range(0.85, 1.15)
	if racing:
		_make_racer(vehicle)
	elif temper < 0.22 and (lane < count - 1 or count == 1):
		vehicle.cruise_speed = maxf(15.0 if route.lanes_at(at) > 1 else 9.0, vehicle.cruise_speed * vehicle.rng.randf_range(0.68, 0.84))
		vehicle.patience = 1.6
		vehicle.daring = 0.75
	elif temper > 0.78 and not kind in HEAVY:
		vehicle.cruise_speed *= vehicle.rng.randf_range(1.25, 1.6)
		vehicle.patience = 0.35
		vehicle.swerve = vehicle.rng.randf_range(2.5, 3.4)
		vehicle.daring = 1.3
	vehicle.pulse = vehicle.rng.randf_range(0.10, 0.28)
	vehicle.sway = where * TAU
	vehicle.lane_timer = vehicle.rng.randf_range(0.5, 4.0)
	if standing:
		vehicle.parked = true
	elif kind == "angkot" and where < 0.75:
		vehicle.stopping = vehicle.rng.randf_range(3.0, 22.0)
	vehicle.position = Vector3(x, 0, distance - at)
	vehicle.was_ahead = at > distance
	add_child(vehicle)
	vehicle.turn = own_seed % 6
	vehicles.append(vehicle)


func _make_racer(vehicle: TrafficVehicle) -> void:
	vehicle.cruise_speed = vehicle.rng.randf_range(46.0, 68.0)           # Up to 245 km/h.
	vehicle.racing = true
	vehicle.patience = 0.16
	vehicle.swerve = 5.0
	vehicle.daring = 1.9


## Now and then somebody comes flying past from behind, if there is a second lane to do it in.
func _send_racer(distance: float, player: PlayerCar) -> void:
	_racer_timer = rng.randf_range(16.0, 34.0)
	var at := distance - BEHIND + 12.0
	if at < 60.0 or route.lanes_at(at) < 2 or vehicles.size() >= MOST or player.speed > 52.0:
		return
	var before := vehicles.size()
	_try_spawn(at, distance, FAST_KINDS[rng.randi() % FAST_KINDS.size()], route.lanes_at(at) - 1)
	if vehicles.size() > before:
		_make_racer(vehicles[-1])
		vehicles[-1].speed = maxf(player.speed + 14.0, 40.0)


## Minibuses pull over for passengers: first off the road, then on the brakes. Others already stand there.
func _pull_over(vehicle: TrafficVehicle, delta: float, distance: float) -> void:
	var x := minf(vehicle.position.x, _park_x(vehicle))
	var before := vehicle.position.x
	vehicle.position.x = move_toward(before, x, 2.6 * delta)
	vehicle.sideways = (vehicle.position.x - before) / delta
	if vehicle.wrecked and vehicle.position.x > _park_x(vehicle) + 0.25:
		vehicle.speed = 5.0
	elif vehicle.position.x < _park_x(vehicle) + 0.25:
		vehicle.speed = move_toward(vehicle.speed, 0.0, 6.5 * delta)
	vehicle.road_position += vehicle.speed * delta
	vehicle.model.roll_wheels(vehicle.speed * delta)
	vehicle.model.set_braking(vehicle.speed > 0.0 and vehicle.kind == "angkot")
	# The passengers are in: back onto the road when somebody leaves a gap.
	if vehicle.stopping != 0.0 and not vehicle.wrecked and vehicle.speed <= 0.0:
		vehicle.waited += delta
		if vehicle.waited > 4.0 + 3.0 * vehicle.pulse:
			_blink(vehicle, 1)
			if vehicle.waited > 6.0 + 3.0 * vehicle.pulse and not _makes_wall(vehicle, 0, vehicle.road_position) and _side_is_clear(vehicle.position.x, route.lane_x(0, vehicle.road_position), vehicle.road_position, 42.0, 14.0, vehicle) \
					and (absf(distance - vehicle.road_position) > 90.0 or distance > vehicle.road_position):
				vehicle.parked = false
				vehicle.stopping = 0.0
				vehicle.speed = 1.0
			return
	vehicle.model.set_hazards(vehicle.kind != "motorbike" and fmod(_clock + vehicle.sway, 0.8) < 0.4)


## Moves sideways, and now and then thinks about a better lane.
func _choose_line(index: int, delta: float, distance: float, player: PlayerCar, now: float) -> void:
	var vehicle := vehicles[index]
	var bike := vehicle.kind == "motorbike"
	# Where a lane ends, somebody has to let somebody else in.
	var count := route.lanes_at(vehicle.road_position)
	if vehicle.lane >= count:
		vehicle.lane = count - 1
		vehicle.from_lane = vehicle.lane
		vehicle.next_lane = -1
	vehicle.squeezed = vehicle.lane >= route.lanes_at(vehicle.road_position + 14.0 + vehicle.speed * 3.0)
	if vehicle.squeezed and vehicle.from_lane == vehicle.lane and vehicle.lane > 0 and _can_move_to(vehicle, vehicle.lane - 1, distance, player):
		vehicle.lane -= 1
		vehicle.next_lane = -1
	var before := vehicle.position.x
	var goal := vehicle.target_x()
	if vehicle.from_lane == vehicle.lane:
		goal += (0.16 if bike else 0.09) * sin(_clock * (0.9 if bike else 0.45) + vehicle.sway)
	# Somebody fast is about to squeeze past: everybody hugs the far side of the lane. So a gap opens where you aim.
	var wants := 0.0
	if vehicle.from_lane == vehicle.lane:
		wants = _shies_from(vehicle, distance, player)
		if partner and wants == 0.0:
			wants = _shies_from(vehicle, partner.distance, partner.player)
	vehicle.shy = move_toward(vehicle.shy, wants, 1.1 * delta)
	goal += vehicle.shy
	# Turns in, drifts across and straightens up again, as somebody at a wheel does.
	var most := 2.0 if bike else vehicle.swerve
	var wanted := clampf((goal - before) * 1.5, -most, most)
	vehicle.sideways = move_toward(vehicle.sideways, wanted, LANE_CHANGE_ACCELERATION * delta)
	vehicle.position.x = before + vehicle.sideways * now
	vehicle.asked = maxf(0.0, vehicle.asked - delta)
	vehicle.hurry = maxf(0.0, vehicle.hurry - delta)
	_look_in_mirror(vehicle, distance, player)
	if vehicle.from_lane != vehicle.lane:
		if not bike:
			_blink(vehicle, signi(vehicle.lane - vehicle.from_lane))
		if absf(vehicle.position.x - goal) < 0.12:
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
			if vehicle.lane == 0 and _may_cross(vehicle, _park_x(vehicle), 6.0, 45.0, distance, player):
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
	if side == 0 and not bike and vehicle.rng.randf() < 0.13 / maxf(vehicle.patience, 0.4):
		side = _whim(vehicle, distance, player)
	if side == 0:
		if bike and vehicle.rng.randf() < 0.22:
			vehicle.offset = vehicle.rng.randf_range(-0.8, 0.8)
	elif bike:
		vehicle.offset = _bike_offset(vehicle, vehicle.lane + side)
		vehicle.lane += side                                      # Nobody signals on a scooter.
	else:
		vehicle.next_lane = vehicle.lane + side
		vehicle.lane_timer = SIGNAL_TIME * lerpf(0.5, 1.0, vehicle.patience)


## People also change lanes for reasons nobody else sees: a turn coming up, or just because there is room.
func _whim(vehicle: TrafficVehicle, distance: float, player: PlayerCar) -> int:
	var side := -1 if vehicle.rng.randf() < 0.55 else 1
	var lane := vehicle.lane + side
	var count := mini(route.lanes_at(vehicle.road_position), route.lanes_at(vehicle.road_position + 60.0))
	if lane < 0 or lane >= count or (count > 1 and lane == count - 1 and vehicle.kind in HEAVY):
		return 0
	return side if _can_move_to(vehicle, lane, distance, player) else 0


## Which way to go: -1 left, 1 right, 0 stay. Worth it if it lets this driver go clearly faster.
func _better_side(index: int, distance: float, player: PlayerCar) -> int:
	var vehicle := vehicles[index]
	var here := _wish(vehicle, _leader(index, vehicle.position.x, vehicle.position.x, distance, player))
	var best := 0
	var count := mini(route.lanes_at(vehicle.road_position), route.lanes_at(vehicle.road_position + 60.0))
	var gain := lerpf(0.15, 0.55, vehicle.patience)
	for side: int in [-1, 1]:
		var lane := vehicle.lane + side
		if lane < 0 or lane >= count or (count > 1 and lane == count - 1 and vehicle.kind in HEAVY):
			continue
		var x := route.lane_x(lane, vehicle.road_position) + (_bike_offset(vehicle, lane) if vehicle.kind == "motorbike" else 0.0)
		var there := _wish(vehicle, _leader(index, x, x, distance, player)) - here
		# Traffic keeps left, so going left needs less reason than going right.
		there += 0.45 if side < 0 and vehicle.cruise_speed < _likes(vehicle.lane, vehicle.road_position).x + 4.0 else 0.0
		if vehicle.asked > 0.0:
			there += 4.0 if side < 0 else 2.0                     # Somebody behind wants to pass.
		if there > gain and _can_move_to(vehicle, lane, distance, player):
			gain = there
			best = side
	return best


func _bike_offset(vehicle: TrafficVehicle, lane: int) -> float:
	return clampf(vehicle.offset, -0.8, 0.8)


## Would this one close the last lane? There is always a way through somewhere: you look for it, brake or wait for it.
func _makes_wall(vehicle: TrafficVehicle, lane: int, at: float) -> bool:
	var count := route.lanes_at(at)
	if count < 2:
		return false
	# Who is near, and in which lanes. While changing lanes somebody takes two.
	var near: Array[Vector3] = []
	for other in vehicles:
		var away := absf(other.road_position - at) - other.half_length() - vehicle.half_length()
		if other != vehicle and not other is Racer and not other.parked and away < CLEAR:
			near.append(Vector3(other.road_position, other.lane, other.from_lane))
	var reach := CLEAR + 2.0 * vehicle.half_length()
	near.append(Vector3(at, lane, vehicle.lane if vehicle.is_inside_tree() else lane))
	for first in near:
		if first.x > at + 0.05 or first.x < at - reach - 0.05:            # Vector3 rounds, so never compare exactly.
			continue
		var taken := {}
		for one in near:
			if one.x >= first.x - 0.05 and one.x <= first.x + reach + 0.05:
				taken[int(one.y)] = true
				taken[int(one.z)] = true
		if taken.size() >= count:
			return true
	return false


## Nobody closes the last lane by catching up, either: whoever would do that stays behind the others, and they are
## asked to make room. Returns the free metres and the speed to follow, like _leader.
func _stay_behind(index: int) -> Vector2:
	var vehicle := vehicles[index]
	var count := route.lanes_at(vehicle.road_position)
	if count < 2:
		return Vector2(INF, 0.0)
	var near := {}
	for ahead in range(index + 1, vehicles.size()):
		var other := vehicles[ahead]
		if other.road_position - vehicle.road_position > CLEAR + 60.0 + vehicle.speed * 3.5:
			break
		if other is Racer or other.parked or other.knocked:
			continue
		for lane: int in [other.lane, other.from_lane]:
			if lane != vehicle.lane and lane != vehicle.from_lane and not near.has(lane):
				near[lane] = other
	if near.size() + (1 if vehicle.lane == vehicle.from_lane else 2) < count:
		return Vector2(INF, 0.0)
	var first: TrafficVehicle = null
	var last: TrafficVehicle = null
	for other: TrafficVehicle in near.values():
		first = other if first == null or other.road_position > first.road_position else first
		last = other if last == null or other.road_position < last.road_position else last
	var space := first.road_position - vehicle.road_position - CLEAR - first.half_length() - vehicle.half_length()
	if space < 12.0 and last.asked <= 0.0 and last.cruise_speed < vehicle.cruise_speed:
		last.asked = 2.0
		first.hurry = maxf(first.hurry, 2.5)                      # So the gap opens in front, and the road keeps flowing.
		last.lane_timer = minf(last.lane_timer, 0.4)
	return Vector2(space, first.speed)


func _can_move_to(vehicle: TrafficVehicle, lane: int, distance: float, player: PlayerCar) -> bool:
	if _makes_wall(vehicle, lane, vehicle.road_position):
		return false
	var x := route.lane_x(lane, vehicle.road_position) + (_bike_offset(vehicle, lane) if vehicle.kind == "motorbike" else 0.0)
	return _may_cross(vehicle, x, 4.0, 5.0, distance, player)


## How far it makes room for somebody who is about to squeeze past: -1 to the left, 1 to the right, times SHY.
func _shies_from(vehicle: TrafficVehicle, distance: float, player: PlayerCar) -> float:
	var gap := vehicle.road_position - distance
	var beside := vehicle.position.x - player.position.x
	if gap < -6.0 or gap > 75.0 or player.speed < vehicle.speed + 4.0 or absf(beside) < 0.7 or absf(beside) > 4.4:
		return 0.0
	return signf(beside) * minf(SHY, maxf(0.0, route.lane_width(vehicle.road_position) / 2.0 - vehicle.half_width() - 0.1))


## Is there room to move sideways to x? They do look in the mirror: nobody cuts right across the player's nose.
func _may_cross(vehicle: TrafficVehicle, x: float, back: float, front: float, distance: float, player: PlayerCar) -> bool:
	if _cuts_off(vehicle, x, distance, player) or (partner and _cuts_off(vehicle, x, partner.distance, partner.player)):
		return false
	return _side_is_clear(vehicle.position.x, x, vehicle.road_position, back + vehicle.half_length(), front + vehicle.half_length(), vehicle)


func _cuts_off(vehicle: TrafficVehicle, x: float, distance: float, player: PlayerCar) -> bool:
	var ahead := vehicle.road_position - distance
	if ahead < -12.0 or ahead > 20.0 + maxf(0.0, player.speed - vehicle.speed) * 2.6:
		return false
	var beside := (player.position.x - vehicle.position.x) * signf(x - vehicle.position.x)
	return beside > 0.9 and beside < absf(x - vehicle.position.x) + vehicle.half_width() + 1.6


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
			_let_by(vehicle, 0.45)
			if vehicle.from_lane == vehicle.lane and vehicle.next_lane < 0:
				vehicle.lane_timer = vehicle.rng.randf_range(0.1, 0.5)


## Nobody has to sit behind a pack for long. After two seconds the one in front, and who is next ahead of it, speed up
## and move over as soon as they can. All the rules about the last free lane still hold.
func _ease_jam(stuck: float, delta: float, distance: float, player: PlayerCar) -> float:
	var ahead: Array[TrafficVehicle] = []
	if player.speed < 42.0 and player.speed > 4.0:
		for vehicle in vehicles:                                   # Sorted from back to front.
			var gap := vehicle.road_position - distance
			if gap > 110.0:
				break
			if gap > 0.0 and not vehicle is Racer and not vehicle.parked and not vehicle.wrecked and absf(vehicle.position.x - player.position.x) < 1.9 and (gap < 50.0 or not ahead.is_empty()):
				ahead.append(vehicle)
	if ahead.is_empty():
		return maxf(0.0, stuck - 2.0 * delta)
	stuck += delta
	if stuck < 2.0:
		return stuck
	for vehicle: TrafficVehicle in ahead.slice(0, 2):
		vehicle.hurry = 4.5
		vehicle.asked = 3.0
		vehicle.lane_timer = minf(vehicle.lane_timer, 0.4)
	return 1.0


## The player uses the horn: those in front make room if they can. Not everybody listens.
func honk(distance: float, player: PlayerCar, reach := 110.0) -> void:
	for vehicle in vehicles:
		var ahead := vehicle.road_position - distance
		if ahead > 0.0 and ahead < reach and absf(vehicle.position.x - player.position.x) < 2.2 and vehicle.asked <= 0.0 and vehicle.rng.randf() < 0.85:
			vehicle.asked = 3.0
			_let_by(vehicle, 0.75)
			if vehicle.from_lane == vehicle.lane and vehicle.next_lane < 0:
				vehicle.lane_timer = vehicle.rng.randf_range(0.1, 0.35)


## With one lane there is no other lane to move to: slow ones let you by at the roadside.
func _let_by(vehicle: TrafficVehicle, chance: float) -> void:
	if route.lanes_at(vehicle.road_position) == 1 and vehicle.stopping == 0.0 and not vehicle.parked and not vehicle.racing \
			and not route.has(Route.BRIDGE, vehicle.road_position) and vehicle.rng.randf() < chance:
		vehicle.stopping = vehicle.rng.randf_range(0.7, 1.6)
		vehicle.waited = 0.0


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
	var temper: Vector3 = TEMPER.racer if vehicle.racing else TEMPER.get(vehicle.kind, CAR_TEMPER)
	var wanted := vehicle.cruise_speed * (1.0 + 0.05 * sin(_clock * 0.5 + vehicle.sway) + 0.09 * sin(_clock * vehicle.pulse + vehicle.sway * 3.0)) * (0.62 if vehicle.dawdle > 0.0 else 1.0)
	if route:
		# A loaded truck crawls up a hill; a car hardly notices it.
		wanted *= clampf(1.0 - route.grade_at(vehicle.road_position) * (2.0 if vehicle.kind in HEAVY else 0.7), 0.74, 1.12)
	wanted = minf(wanted, route.corner_speed(vehicle.road_position) * vehicle.daring)
	if vehicle.squeezed:
		wanted *= 0.72
	if vehicle.hurry > 0.0:
		wanted = maxf(wanted * 1.35, 26.0)
	var push := maxf(temper.x * (1.0 - pow(vehicle.speed / maxf(wanted, 1.0), 4.0)), -7.0)
	if leader.x < INF:
		var safe := 2.0 + maxf(0.0, vehicle.speed * temper.z * vehicle.patience + vehicle.speed * (vehicle.speed - leader.y) / (2.0 * sqrt(temper.x * temper.y)))
		push -= temper.x * pow(safe / maxf(leader.x, 0.5), 2.0)
	return clampf(push, -12.0, temper.x)


## `delta`: since it last thought. `now`: how far it moves in this step, in seconds.
func _follow(index: int, delta: float, distance: float, player: PlayerCar, now: float) -> void:
	var vehicle := vehicles[index]
	var leader := _leader(index, vehicle.position.x, vehicle.target_x(), distance, player)
	# Somebody looks at a phone, for a house number, or at a pothole.
	vehicle.dawdle -= delta
	if vehicle.dawdle < -vehicle.sway * 5.0 - 6.0:
		vehicle.dawdle = vehicle.rng.randf_range(1.0, 2.8) if vehicle.kind != "motorbike" else -0.01
	var push := -14.0 if vehicle.wrecked else _wish(vehicle, leader)
	var behind := Vector2(INF, 0.0) if vehicle.wrecked else _stay_behind(index)
	if behind.x < 1.0:
		push = minf(push, -9.0 if vehicle.speed > behind.y - 4.0 else 0.0)
	elif behind.x < INF:
		# Eases off in time, and brakes as hard as it takes to fall in behind them.
		var closing := maxf(0.0, vehicle.speed - behind.y)
		var needed := closing * closing / (2.0 * behind.x)
		push = minf(push, maxf(_wish(vehicle, behind), -3.0))
		if needed > 2.0:
			push = minf(push, -minf(needed * 1.25, 10.0))
	vehicle.speed = maxf(0.0, vehicle.speed + push * delta)
	vehicle.model.set_braking(push < -0.9 or vehicle.wrecked)
	# Never drive into whatever is in front, however suddenly it stops.
	var step := minf(vehicle.speed * now, maxf(0.0, leader.x - 0.8))
	if behind.x < INF:
		# The hard limit: the last gap may not become shorter than this.
		var room := behind.x + CLEAR - LEAST_CLEAR
		step = minf(step, maxf(room, 0.0) if room > 0.0 else behind.y * 0.6 * now)
	vehicle.speed = minf(vehicle.speed, step / now + 1.0)
	vehicle.road_position += step
	vehicle.model.roll_wheels(step)


## What a sensible driver would do in the player's place. Used by tests and for pictures, never while you drive.
## Looks at everybody ahead, oncoming traffic and bends, and returns (best line across the road, speed that is still safe).
## `bold`: above 1 cuts in later and brakes later.
func best_line(distance: float, player: PlayerCar, bold := 1.0) -> Vector2:
	var my_x := player.position.x
	var my_speed := player.speed
	var half := player.model.size.x / 2.0
	var long := player.model.size.z
	var brakes: float = player.car.brakes
	# Each as: gap, half length, half width, speed, x now, x soon.
	var seen: Array[PackedFloat32Array] = []
	for vehicle in vehicles:
		var gap := vehicle.road_position - distance
		if vehicle is Racer or vehicle.knocked or gap > 345.0 or gap < -30.0:
			continue
		var heading := vehicle.position.x if vehicle.parked else vehicle.target_x()
		seen.append(PackedFloat32Array([gap, vehicle.half_length(), vehicle.half_width(), vehicle.speed, vehicle.position.x, heading]))
	var shared := route.kind_at(distance) == Route.Kind.TWO_WAY
	if oncoming and shared:
		for car in oncoming.vehicles:
			var gap := car.road_position - distance
			if gap > -12.0 and gap < 420.0:
				seen.append(PackedFloat32Array([gap, car.half_length(), car.half_width(), car.speed, car.position.x, car.position.x]))
	var left := route.line_at(Route.Line.LEFT, distance) + half + 0.15
	var right := route.paved_right(distance) - half - 0.15
	var centre := route.line_at(Route.Line.RIGHT, distance) if shared else INF
	var home := route.lane_x(route.lanes_at(distance) - 1, distance) if shared else my_x
	var best := clampf(my_x, left, right)
	var most := -INF
	var spots := maxi(3, ceili((right - left) / 0.9))
	for i in spots + 1:
		var x := lerpf(left, right, float(i) / spots)
		var moved := absf(x - my_x)
		var wrong_side := x + half > centre
		var score := 330.0
		for other in seen:
			var gap := other[0] - other[1] - long / 2.0
			if gap > 410.0 or gap < -other[1] * 2.0 - long - (1.0 if my_speed > other[3] else 6.0):
				continue
			var closing := my_speed - other[3]
			var widths := other[2] + half
			var from := minf(other[4], other[5]) - widths - 0.22
			var to := maxf(other[4], other[5]) + widths + 0.22
			if x > from and x < to:
				if other[3] < -0.5:
					# Coming towards you: what counts is the time until you meet.
					score = minf(score, maxf(gap, 0.0) / maxf(closing, 1.0) * 30.0 - 95.0)
				else:
					score = minf(score, maxf(gap, 0.0) + other[3] * 2.5)
			elif x > from - 0.3 and x < to + 0.3:
				score = minf(score, 250.0 + maxf(gap, 0.0) * 0.2)     # A tight squeeze.
			# Something in the way while crossing over?
			if moved > 0.6 and maxf(x, my_x) > from and minf(x, my_x) < to:
				var leading := my_x > from + 0.2 and my_x < to - 0.2
				if gap - maxf(closing, 0.0) / bold * (0.25 + 0.14 * moved) * (0.75 if leading else 1.0) < (1.5 if closing > 1.0 else 0.1):
					score = -1000.0
		score -= moved * 5.0
		if wrong_side:
			# Only to overtake, and only where the road ahead can be seen.
			score -= 62.0 + 9000.0 * absf(route.bend_at(distance + 60.0)) + (0.0 if my_x + half > centre else 25.0)
		elif shared:
			score -= absf(x - home) * 3.0
		if score > most:
			most = score
			best = x
	var safe := INF
	for other in seen:
		var gap := other[0] - other[1] - long / 2.0
		var widths := other[2] + half + 0.2
		var aside := my_x - other[4]
		if gap < -1.0 or absf(aside) > widths or other[3] < -0.5:
			continue
		# No need to brake for somebody you are already steering round.
		if absf(best - other[4]) > widths and absf(best - other[5]) > widths:
			var needed := widths - absf(aside) if signf(best - other[4]) == signf(aside) else widths + absf(aside)
			if gap > (my_speed - other[3]) / bold * (0.30 + 0.17 * needed) + 1.0:
				continue
		safe = minf(safe, other[3] + sqrt(2.0 * 14.0 * minf(bold, 1.35) * brakes * maxf(0.0, gap - 5.0)))
	safe = minf(safe, route.safe_speed(distance, player.car.grip * 0.72, player.car.grip_fast * 0.72, 10.0 * brakes))
	return Vector2(best, maxf(safe, 5.0))              # Always enough to steer out from behind something that stands still.


func _blink(vehicle: TrafficVehicle, side: int) -> void:
	vehicle.model.set_blinker(side, fmod(_clock, 0.4) < 0.22)
