class_name Replay
extends RefCounted
## Everything you saw during one drive, ten times a second: your car and the traffic round it. Kept in memory only.
## Plays it back with cameras beside the road.

const EVERY := 0.1
const AROUND := Vector2(-90.0, 380.0)    # Which traffic is kept, in metres from you.
const PARTS := 5                         # Numbers per vehicle: place on the road, x, sideways speed, speed, and 1 for brakes plus 2 for hazards.
const SHOT_TIME := 6.0
enum Shot { LEFT, RIGHT, LOW, FRONT, SKY }

var _me: Array[PackedFloat32Array] = []  # Distance, x, direction, speed, revs, gas, nitro, brakes, steering, gear, height.
var _at := PackedFloat32Array()          # When each of them was. Frames are never exactly a tenth apart.
var _ids: Array[PackedInt64Array] = []
var _cars: Array[PackedFloat32Array] = []
var _looks := {}                         # Id to [kind, paint, look].
var _twins := {}
var clock := 0.0                         # Of the oncoming traffic when the drive began.
var _now := 0.0
var _spot := 0
var _shot := Shot.SKY
var _shot_left := 0.0
var _stand := 0.0                        # Where on the road the camera stands.
var _height := 1.0
var _rng := RandomNumberGenerator.new()


func length() -> float:
	return _at[-1] if _at.size() > 1 else 0.0


func record(now: float, distance: float, car: PlayerCar, traffic: Traffic) -> void:
	if _me.is_empty() and traffic.oncoming:
		clock = traffic.oncoming.clock - now
	if now + 0.0001 < _me.size() * EVERY:
		return
	_at.append(now)
	_me.append(PackedFloat32Array([distance, car.position.x, car.rotation.y, car.speed, car.rpm, car.throttle, car.boost, car.braking, car.steering, car.gear, car.height]))
	var ids := PackedInt64Array()
	var cars := PackedFloat32Array()
	for vehicle in traffic.vehicles:
		var gap := vehicle.road_position - distance
		if vehicle is Racer or gap < AROUND.x or gap > AROUND.y:
			continue
		var id := vehicle.get_instance_id()
		if not _looks.has(id):
			_looks[id] = [vehicle.kind, vehicle.paint, vehicle.look]
		ids.append(id)
		cars.append_array([vehicle.road_position, vehicle.position.x, vehicle.sideways, vehicle.speed, (1.0 if vehicle.model._brake_light.visible else 0.0) + (2.0 if vehicle.parked else 0.0)])
	_ids.append(ids)
	_cars.append(cars)


func start(traffic: Traffic) -> void:
	traffic.clear()
	_twins.clear()
	_now = 0.0
	_spot = 0
	_shot_left = 0.0
	_rng.randomize()


## One step. Returns where the car is on the road, or -1 at the end.
func play(delta: float, car: PlayerCar, traffic: Traffic) -> float:
	_now += delta
	if _now >= length():
		return -1.0
	while _spot < _me.size() - 2 and _at[_spot + 1] <= _now:
		_spot += 1
	var i := _spot
	var part := clampf((_now - _at[i]) / maxf(_at[i + 1] - _at[i], 0.001), 0.0, 1.0)
	var here := _me[i]
	var next := _me[i + 1]
	var step := _at[i + 1] - _at[i]
	var distance := Ghost._curve(here[0], next[0], here[3] * step, next[3] * step, part)
	car.position.x = lerpf(here[1], next[1], part)
	car.height = lerpf(here[10], next[10], part)
	car.position.y = car.height
	car.speed = lerpf(here[3], next[3], part)
	car.rpm = lerpf(here[4], next[4], part)
	car.throttle = here[5]
	car.boost = lerpf(here[6], next[6], part)
	car.gear = int(here[9])
	car.basis = Basis(Vector3.RIGHT, atan(car.grade)) * Basis(Vector3.UP, lerp_angle(here[2], next[2], part))
	car.model.set_braking(here[7] > 0.0)
	car.model.steer_wheels(here[8] * 0.15)
	car.model.roll_wheels(car.speed * delta)
	car._flames.show_boost(car.boost)
	if car.figure:
		car.steering = here[8]
		car.bend = traffic.route.bend_at(distance)
		car.pull = (next[3] - here[3]) / maxf(step, 0.001)
		car.side_acceleration = car.speed * car.speed * car.bend
		car.figure.drive(delta, car)
	_show_traffic(i, part, delta, distance, traffic)
	return distance


func _show_traffic(i: int, part: float, delta: float, distance: float, traffic: Traffic) -> void:
	var later := {}
	for k in _ids[i + 1].size():
		later[_ids[i + 1][k]] = k
	var seen := {}
	for k in _ids[i].size():
		var id := _ids[i][k]
		if not later.has(id):
			continue
		seen[id] = true
		var twin: TrafficVehicle = _twins.get(id)
		if twin == null:
			var look: Array = _looks[id]
			twin = TrafficVehicle.new()
			twin.kind = look[0]
			twin.model = CarModel.create(look[0], look[1], look[2])
			twin.add_child(twin.model)
			traffic.add_child(twin)
			traffic.vehicles.append(twin)
			_twins[id] = twin
		var a := k * PARTS
		var b: int = later[id] * PARTS
		var from := _cars[i]
		var to := _cars[i + 1]
		twin.road_position = Ghost._curve(from[a], to[b], from[a + 3] * (_at[i + 1] - _at[i]), to[b + 3] * (_at[i + 1] - _at[i]), part)
		twin.position.x = lerpf(from[a + 1], to[b + 1], part)
		twin.sideways = lerpf(from[a + 2], to[b + 2], part)
		twin.speed = lerpf(from[a + 3], to[b + 3], part)
		twin.model.roll_wheels(twin.speed * delta)
		twin.model.set_braking(int(from[a + 4]) & 1 > 0)
		twin.model.set_hazards(int(from[a + 4]) & 2 > 0 and fmod(_now, 0.8) < 0.4)
	for id: int in _twins.keys():
		if not seen.has(id):
			traffic.vehicles.erase(_twins[id])
			_twins[id].free()
			_twins.erase(id)
	traffic.place(distance)


func next_shot() -> void:
	_shot_left = 0.0


## Films the car: from beside the road, low behind it, from in front and from the air.
func film(delta: float, camera: ChaseCamera, car: PlayerCar, highway: Highway, distance: float) -> void:
	_shot_left -= delta
	if _shot_left <= 0.0 or (_shot <= Shot.RIGHT and distance > _stand + 55.0):
		_shot = ((_shot + _rng.randi_range(1, Shot.size() - 1)) % Shot.size()) as Shot
		_shot_left = SHOT_TIME
		_stand = distance + 25.0 + car.speed * 1.7
		_height = _rng.randf_range(0.9, 3.2)
	var eyes := car.position + Vector3(0, 0.75, 0)
	var spot := Vector3.ZERO
	var wide := 50.0
	match _shot:
		Shot.LEFT, Shot.RIGHT:
			spot = highway.frame_at(_stand) * Vector3(highway.route.line_at(Route.Line.EDGE_LEFT, _stand) - 0.9 if _shot == Shot.LEFT else highway.route.line_at(Route.Line.EDGE_RIGHT, _stand) + 0.9, _height, 0)
			# Zooms in on a car that is far away.
			wide = clampf(rad_to_deg(2.0 * atan(5.0 / maxf(spot.distance_to(eyes), 1.0))), 9.0, 62.0)
		Shot.LOW:
			spot = car.position + Vector3(1.9, 0.42, 4.6)
			wide = 70.0
		Shot.FRONT:
			spot = highway.frame_at(distance + 9.0) * Vector3(car.position.x - 2.6, 1.0, 0)
			wide = 55.0
		Shot.SKY:
			spot = car.position + Vector3(-13.0 + 1.5 * sin(_now * 0.4), 15.0, 22.0)
			wide = 46.0
	camera._blur.visible = false
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	camera.position = spot
	camera.basis = Basis.looking_at(eyes - spot)
	camera.fov = wide
