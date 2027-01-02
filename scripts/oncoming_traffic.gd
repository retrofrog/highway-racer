class_name OncomingTraffic
extends Node3D
## Traffic in the other direction, in the lanes that are really there. Where no median lies between, you can meet it.
##
## It runs like a timetable: every car passes every spot at a fixed moment, slowing down for the bends like anybody. So
## nobody ever catches up with the one in front, both players in split screen see the same cars, and a replay shows them
## again, without anything being sent or stored.

const AHEAD := 1050.0
const BEHIND := 110.0
const SPEEDS := [20.0, 25.0, 31.0, 35.0, 37.0, 39.0]      # m/s in each lane, from the slow one at the far side.
const SPEED_SHARED := 14.0       # Where both directions share one lane each.
const EVERY := 3.6               # Seconds between two places in a lane. Many of them stay empty.

var route: Route
var level := 1.0
var clock := 0.0
var source: OncomingTraffic      # Split screen: the one of the first player, whose clock and wrecks count.
var vehicles: Array[TrafficVehicle] = []
var scared := {}                 # Those that saw you coming: id to {dodge, late, since, horn}. Shared like the wrecks.
var horns: Array[Dictionary] = []     # Blown in this step: {car, threat}. Game makes the sound.
var gone := {}                   # Those that were hit: id to {at, x, aim, since}.
var _delta := 0.0
var _cars := {}
var _spare := {}


func reset() -> void:
	clock = 0.0
	gone.clear()
	scared.clear()
	horns.clear()
	for id: Vector2i in _cars.keys():
		_park(id)


## `threats`: who drives on the wrong side, as [distance, x, speed, size]. An empty list means nobody.
func update(delta: float, distance: float, highway: Highway, threats: Array = []) -> void:
	clock += delta
	_delta = delta
	if source:
		clock = source.clock
		gone = source.gone
		scared = source.scared
		horns = source.horns
	else:
		horns.clear()
	route = highway.route
	var here := {}
	for lane in SPEEDS.size():
		_run_lane(lane, distance, here)
	for id: Vector2i in gone:
		var wreck: Dictionary = gone[id]
		if absf(wreck.at - distance) < AHEAD:
			var car: TrafficVehicle = _car(id)
			here[id] = true
			var since: float = clock - wreck.since
			car.road_position = wreck.at
			car.position.x = move_toward(wreck.x, wreck.aim, since * 3.0)
			car.speed = 0.0
			car.wrecked = true
			car.model.set_fade(0.0)
			car.fall = clampf(since * 2.0, 0.0, 1.0)
	for id: Vector2i in _cars.keys():
		if not here.has(id):
			_park(id)
			if not source:
				scared.erase(id)
	if not source:
		for car in vehicles:
			_watch_out(car, threats, delta)
	for car in vehicles:
		var fear: Dictionary = scared.get(car.get_meta("id"), {})
		if not fear.is_empty() and not car.wrecked:
			car.road_position += fear.late                       # Braked, so it is not as far as it should be.
			car.position.x += fear.dodge
			car.speed += fear.braking
		car.model.flash(not fear.is_empty() and fear.since < 1.5 and fmod(fear.since, 0.30) < 0.16 and not car.wrecked)
		car.position.z = distance - car.road_position
		_show(car, highway)
		car.model.roll_wheels(-car.speed * delta)


func _run_lane(lane: int, distance: float, here: Dictionary) -> void:
	# A lane that is not there anywhere near needs no cars.
	var wanted := false
	for spot: float in [-80.0, 120.0, 320.0, 560.0]:
		wanted = wanted or route.other_lanes_at(distance + spot) > lane
	if not wanted:
		return
	var shared := lane == 0 and route.kind_at(distance + 150.0) == Route.Kind.TWO_WAY and route.other_lanes_at(distance + 150.0) == 1
	var times := route.travel_times(SPEEDS[lane])
	var every := EVERY / level * (1.0 if lane == 0 else 1.25)
	var from := _time_at(times, distance - BEHIND) + clock
	var to := _time_at(times, distance + AHEAD) + clock
	for k in range(ceili(from / every - 0.5), floori(to / every + 0.5) + 1):
		var luck := rand_from_seed(hash([lane, k]))[0] / 4294967296.0
		# They come in groups, with room to overtake in between.
		if luck < (0.52 + 0.46 * sin(k * 0.40 + sin(k * 0.13) * 2.0) if shared else 0.30 + 0.34 * sin(k * 0.55 + lane)):
			continue
		var moment := (k + (fmod(luck * 7.0, 1.0) - 0.5) * 0.5) * every - clock
		var id := Vector2i(lane, k)
		if gone.has(id):
			continue
		var at := _spot_at(times, moment)
		if at < distance - BEHIND or at > distance + AHEAD or route.other_lanes_at(at) <= lane:
			continue
		var fresh := not _cars.has(id)
		var car: TrafficVehicle = _car(id)
		here[id] = true
		car.road_position = at
		car.speed = -_speed_at(times, at)
		var x := route.other_lane_x(lane, at) + 0.18 * sin(clock * 0.5 + k * 1.7)
		car.line = x if fresh else move_toward(car.line, x, _delta * (3.0 - car.speed * 0.3))
		car.position.x = car.line
		# Where its lane begins or ends it fades in and out instead of popping up.
		var along := fposmod(at, Route.CHUNK)
		var room := 40.0
		if route.other_lanes_at(at - Route.CHUNK) <= lane:
			room = along
		if route.other_lanes_at(at + Route.CHUNK) <= lane:
			room = minf(room, Route.CHUNK - along)
		car.model.set_fade(1.0 - clampf(room / 25.0, 0.0, 1.0))
		car.wrecked = false
		car.fall = 0.0


func _time_at(times: PackedFloat32Array, distance: float) -> float:
	var node := distance / Route.NODE
	var size := times.size() - 1
	var laps := floori(node / size)
	var place := node - laps * size
	var i := mini(int(place), size - 1)
	return laps * times[size] + lerpf(times[i], times[i + 1], place - i)


func _spot_at(times: PackedFloat32Array, moment: float) -> float:
	var size := times.size() - 1
	var laps := floori(moment / times[size])
	var rest := moment - laps * times[size]
	var i := clampi(times.bsearch(rest, false) - 1, 0, size - 1)
	return (laps * size + i + clampf((rest - times[i]) / maxf(times[i + 1] - times[i], 0.0001), 0.0, 1.0)) * Route.NODE


func _speed_at(times: PackedFloat32Array, distance: float) -> float:
	var size := times.size() - 1
	var i := posmod(floori(distance / Route.NODE), size)
	return Route.NODE / (times[i + 1] - times[i])


func _car(id: Vector2i) -> TrafficVehicle:
	if _cars.has(id):
		return _cars[id]
	var luck := absi(hash([id, 5]))
	var kind := Traffic.kind_for(luck % 1000 / 1000.0, id.x > 0)
	var car: TrafficVehicle
	if _spare.get(kind, []).is_empty():
		car = TrafficVehicle.new()
		car.kind = kind
		car.oncoming = true
		car.model = CarModel.create(kind, Traffic.color_for(kind, luck / 1000))
		car.add_child(car.model)
		add_child(car)
	else:
		car = _spare[kind].pop_back()
		car.model.repaint(Traffic.color_for(kind, luck / 1000))
		car.visible = true
	car.was_ahead = true
	car.set_meta("id", id)
	_cars[id] = car
	vehicles.append(car)
	return car


func _park(id: Vector2i) -> void:
	var car: TrafficVehicle = _cars[id]
	_cars.erase(id)
	vehicles.erase(car)
	car.visible = false
	_spare.get_or_add(car.kind, []).append(car)


func _show(car: TrafficVehicle, highway: Highway) -> void:
	car.model.show_at(absf(car.position.z))
	var frame := highway.frame_at(car.road_position)
	frame.origin = frame * Vector3(car.position.x, 0, 0)
	frame.basis = frame.basis * Basis(Vector3.UP, PI - atan(route.other_drift(car.road_position)) + (0.5 * car.fall if car.wrecked else 0.0))
	car.model.transform = car.transform.affine_inverse() * frame
	car.model.set_hazards(car.wrecked and fmod(clock, 0.8) < 0.4)


## Somebody comes towards this one in its own lane: lights, horn, brakes, and aside as far as its lane allows. Some see
## it early, others late.
func _watch_out(car: TrafficVehicle, threats: Array, delta: float) -> void:
	var id: Vector2i = car.get_meta("id")
	var fear: Dictionary = scared.get(id, {})
	if car.wrecked:
		return
	var nearest := {}
	for i in threats.size():
		var threat: Array = threats[i]
		var gap: float = car.road_position - threat[0]
		var beside: float = car.position.x - threat[1]
		if gap < -4.0 or absf(beside) > 2.9:
			continue
		var moment := gap / maxf(threat[2] - car.speed, 10.0)
		var nerve := absi(hash([id, 9])) % 100 / 100.0
		if moment < lerpf(1.5, 3.0, nerve) and (nearest.is_empty() or moment < nearest.moment):
			nearest = {"moment": moment, "beside": beside, "threat": i}
	if fear.is_empty():
		if nearest.is_empty():
			return
		fear = {"dodge": 0.0, "late": 0.0, "braking": 0.0, "since": 0.0, "side": 0.0}
		fear.side = signf(nearest.beside) if absf(nearest.beside) > 0.25 else (1.0 if id.x == 0 or absi(hash([id, 4])) % 2 == 0 else -1.0)
		scared[id] = fear
		if absi(hash([id, 2])) % 100 < 70:
			horns.append({"car": car, "threat": nearest.threat})
	fear.since += delta
	# The one at the far side can use the emergency lane, the others only what is left of their own lane.
	var lane := (route.line_at(Route.Line.OTHER_RIGHT, car.road_position) - route.line_at(Route.Line.OTHER_LEFT, car.road_position)) / maxi(1, route.other_lanes_at(car.road_position))
	var most := maxf(0.1, (lane - car.model.size.x) / 2.0 - 0.08)
	if id.x == 0 and fear.side > 0.0:
		most += 1.9
	fear.dodge = move_toward(fear.dodge, fear.side * most if not nearest.is_empty() else 0.0, (2.6 if not nearest.is_empty() else 0.8) * delta)
	fear.braking = move_toward(fear.braking, -car.speed * 0.38 if not nearest.is_empty() else 0.0, 11.0 * delta)
	fear.late = minf(fear.late + fear.braking * delta, 26.0)


## The one that touches the player, or null.
func find_hit(player: PlayerCar) -> TrafficVehicle:
	for car in vehicles:
		if absf(car.position.z) > 14.0 or car.model._fade > 0.4 or player.height > car.model.size.y * 0.8:
			continue
		var reach := (car.model.size + player.model.size) / 2.0
		if absf(car.position.x - player.position.x) < reach.x - Traffic.FORGIVING and absf(car.position.z) < reach.z - 0.15:
			return car
	return null


## Somebody ran into it: it ends up at its own side of the road.
func wreck(car: TrafficVehicle) -> void:
	gone[car.get_meta("id")] = {"at": car.road_position, "x": car.position.x, "since": clock,
		"aim": route.line_at(Route.Line.OTHER_RIGHT, car.road_position) - car.half_width() + 0.5}


## Those that you passed in this step, like Traffic.take_overtakes().
func take_overtakes(player: PlayerCar) -> Array[Dictionary]:
	var passed: Array[Dictionary] = []
	for car in vehicles:
		var ahead := car.position.z < 0.0
		if car.was_ahead and not ahead and not car.wrecked and car.model._fade < 0.4:
			passed.append({"vehicle": car, "gap": absf(car.position.x - player.position.x) - (car.model.size.x + player.model.size.x) / 2.0, "closing": player.speed - car.speed})
		car.was_ahead = ahead
	return passed
