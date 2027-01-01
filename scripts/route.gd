class_name Route
extends RefCounted
## One of the roads in data/maps.json, designed by blender/make_track.py: its exact line, its lanes and its heights.
## Past the end it starts over, for endless mode.
##
## Bends are stored as the sharpness at every 10 m and change evenly in between. Everything else is stored per chunk of
## 40 m. x runs across the road, right is positive, measured from the line of the map: the middle of our side on a road
## with a median or a one-way street, the middle of the whole road where both directions share it.

const CHUNK := 40.0
const NODE := 10.0
const _AT := [0.0694318442, 0.3300094782, 0.6699905218, 0.9305681558]
const _SHARE := [0.1739274226, 0.3260725774, 0.3260725774, 0.1739274226]
enum Kind { ONE_WAY, TWO_WAY, DIVIDED }
enum Line { EDGE_LEFT, LEFT, RIGHT, OTHER_LEFT, OTHER_RIGHT, EDGE_RIGHT }
const TOWN := 1                       # Flags of a chunk.
const DIRT := 14.0                    # Metres of open dirt beside the road.
const BRIDGE := 2
const TUNNEL := 4

var bends: Array[float] = []          # Sharpness at every node, radians per metre. Right is positive.
var chunks := 0                       # How many of 40 m.
var checkpoints: Array[Dictionary] = []   # {at, name}; the last one is the finish.
var grades: Array[float] = []         # Slope at the start of each chunk, metres up per metre. Up is positive.
var climb := 0.0                      # Metres climbed in all.
var level := 0.0                      # Height of the start above the sea, in metres.
var length := 0.0
var shape := PackedVector2Array()     # The route seen from above, north up, for the map.
var lines: Array[PackedFloat32Array] = []    # The six lines across the road (see Line) at the start of each chunk.
var lanes: Array[PackedInt32Array] = []      # Kind, our lanes, oncoming lanes and flags of each chunk.

var room := PackedVector2Array()      # How far the land reaches on the left and right of every node, before it meets the road again.
var lift := PackedFloat32Array()     # How high the road is above the land beside it, at the start of each chunk.
var crossing := PackedFloat32Array()  # 1 where you can cross to the other side, 0 where you cannot.
var dirt := PackedFloat32Array()      # Width of the dirt at the start of each chunk.
var peaks: Array = []                # Mountains: name, metres east, south and up from the start, and radius.
var _poses: Array[Transform3D] = []   # Every node, seen from the start. Forward is -Z.
var _bearings: Array[float] = []      # Compass bearing at every node.
var _full_turn := 0.0
var _heights: Array[float] = [0.0]    # Height at the start of each chunk; the last one is the end of a lap.
var _corner := PackedFloat32Array()   # How fast ordinary drivers are at each node, because of the bends ahead.
var _tables := {}                     # Travel times of oncoming traffic, by speed.


func _init(map := "sakura") -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s/route.json" % map))
	var bearing: float = data.start_bearing
	for degrees: float in data.bends:
		bends.append(deg_to_rad(degrees) / NODE)
	chunks = bends.size() / 4
	length = chunks * CHUNK
	var pose := Transform3D.IDENTITY
	for i in bends.size():
		_bearings.append(bearing)
		_poses.append(pose)
		var curve := curve_of(i)
		var turn := rad_to_deg((curve.x + curve.y) / 2.0 * NODE)
		bearing += turn
		_full_turn += turn
		pose = pose * arc(curve, NODE)
	_poses.append(pose)
	for point: Array in data.map:
		shape.append(Vector2(point[0], point[1]))
	for slope: float in data.grades:
		grades.append(slope)
	for i in chunks:
		_heights.append(_heights[i] + _climb(slope_of(i), CHUNK))
		lines.append(PackedFloat32Array(data.lines[i]))
		lanes.append(PackedInt32Array(data.lanes[i]))
	lift = PackedFloat32Array(data.lift)
	peaks = data.peaks
	for pair: Array in data.room:
		room.append(Vector2(pair[0], pair[1]))
	climb = data.get("climb", 0.0)
	level = data.get("level", 0.0)
	for point: Dictionary in data.checkpoints:
		checkpoints.append(point)
	_find_corner_speeds()
	_find_dirt(map)


func finish() -> float:
	return checkpoints[-1].at


# ---------------------------------------------------------------- across the road

## The six lines at a distance, see Line.
func lines_at(distance: float) -> PackedFloat32Array:
	var chunk := floori(distance / CHUNK)
	var part := distance / CHUNK - chunk
	var a := lines[posmod(chunk, chunks)]
	var b := lines[posmod(chunk + 1, chunks)]
	return PackedFloat32Array([lerpf(a[0], b[0], part), lerpf(a[1], b[1], part), lerpf(a[2], b[2], part), lerpf(a[3], b[3], part), lerpf(a[4], b[4], part), lerpf(a[5], b[5], part)])


func line_at(line: Line, distance: float) -> float:
	var chunk := floori(distance / CHUNK)
	return lerpf(lines[posmod(chunk, chunks)][line], lines[posmod(chunk + 1, chunks)][line], distance / CHUNK - chunk)


func _lanes_of(distance: float) -> PackedInt32Array:
	return lanes[posmod(floori(distance / CHUNK), chunks)]


func kind_at(distance: float) -> Kind:
	return _lanes_of(distance)[0] as Kind


func lanes_at(distance: float) -> int:
	return _lanes_of(distance)[1]


func other_lanes_at(distance: float) -> int:
	return _lanes_of(distance)[2]


func has(flag: int, distance: float) -> bool:
	return _lanes_of(distance)[3] & flag > 0


## Middle of one of our lanes, counted from the left.
func lane_x(lane: float, distance: float) -> float:
	var left := line_at(Line.LEFT, distance)
	return left + (lane + 0.5) * (line_at(Line.RIGHT, distance) - left) / lanes_at(distance)


## How fast the other direction moves away from ours here, metres sideways per metre.
func other_drift(distance: float) -> float:
	var chunk := floori(distance / CHUNK)
	return (lines[posmod(chunk + 1, chunks)][Line.OTHER_LEFT] - lines[posmod(chunk, chunks)][Line.OTHER_LEFT]) / CHUNK


func lane_width(distance: float) -> float:
	return (line_at(Line.RIGHT, distance) - line_at(Line.LEFT, distance)) / lanes_at(distance)


## Middle of an oncoming lane. 0 is the slow one, at the far side.
func other_lane_x(lane: float, distance: float) -> float:
	var right := line_at(Line.OTHER_RIGHT, distance)
	return right - (lane + 0.5) * (right - line_at(Line.OTHER_LEFT, distance)) / maxi(1, other_lanes_at(distance))


## How far you can drive to the left and right from x. Between the directions lies open dirt: you can cross it and race
## against the traffic. Bridges, tunnels and gates have something in the middle there, so you stay on the side you are on.
func limits_at(distance: float, x: float) -> Vector2:
	var open := dirt_at(distance)
	var left := line_at(Line.EDGE_LEFT, distance) - open
	if kind_at(distance) != Kind.DIVIDED:
		return Vector2(left, line_at(Line.EDGE_RIGHT, distance))
	var right := line_at(Line.EDGE_RIGHT, distance) + open
	var chunk := floori(distance / CHUNK)
	var free := lerpf(crossing[posmod(chunk, chunks)], crossing[posmod(chunk + 1, chunks)], distance / CHUNK - chunk)
	if free > 0.999:
		return Vector2(left, right)
	var half := (line_at(Line.OTHER_LEFT, distance) - line_at(Line.RIGHT, distance)) / 2.0
	var middle := line_at(Line.RIGHT, distance) + half
	# It closes gently, so nobody is pushed aside at once.
	var closed := lerpf(half - 0.25, -1.1, free)
	return Vector2(left, middle - closed) if x < middle else Vector2(middle + closed, right)


func drivable_right(distance: float) -> float:
	return limits_at(distance, 0.0).y


func drivable_left(distance: float) -> float:
	return line_at(Line.EDGE_LEFT, distance) - dirt_at(distance)


## Metres of open dirt beside the road. Nothing fences it off: it ends where the land rises.
func dirt_at(distance: float) -> float:
	var chunk := floori(distance / CHUNK)
	return lerpf(dirt[posmod(chunk, chunks)], dirt[posmod(chunk + 1, chunks)], distance / CHUNK - chunk)


## Bridges, tunnels and the gates over the road have none. It narrows over 120 m before them.
func _find_dirt(map: String) -> void:
	var mark: Dictionary = Maps.find(map).get("landmark", {})
	var gate := -INF
	if absf(mark.get("x", 1000.0)) < 30.0:
		gate = mark.at
	var full := PackedByteArray()
	for i in chunks:
		var built := lanes[i][3] & (TUNNEL | BRIDGE) > 0 or lift[i] > 0.05 or lift[posmod(i + 1, lift.size())] > 0.05
		full.append(1 if built or absf((i + 0.5) * CHUNK - gate) < 45.0 else 0)
	for i in chunks:
		var free := 0
		while free < 3 and full[posmod(i + free, chunks)] == 0 and full[posmod(i - 1 - free, chunks)] == 0:
			free += 1
		crossing.append(free / 3.0)
		# In a tight bend there is only so much land before the next stretch of road.
		var land := minf(room[i * 4].x + lines[i][Line.EDGE_LEFT], room[i * 4].y - lines[i][Line.EDGE_RIGHT]) - 3.0
		dirt.append(minf(DIRT * free / 3.0, maxf(land, 0.0)))
	for again in 2:
		for i in chunks:
			dirt[i] = minf(dirt[i], minf(dirt[posmod(i - 1, chunks)], dirt[posmod(i + 1, chunks)]) + DIRT / 3.0)


func lift_at(distance: float) -> float:
	var chunk := floori(distance / CHUNK)
	return lerpf(lift[posmod(chunk, chunks)], lift[posmod(chunk + 1, chunks)], distance / CHUNK - chunk)


## Is there land of this stretch of road at `x`, or does another stretch begin before that?
func has_land(x: float, distance: float) -> bool:
	var spot := room[posmod(roundi(distance / NODE), room.size())]
	return x > -spot.x and x < spot.y


func paved_right(distance: float) -> float:
	return line_at(Line.EDGE_RIGHT, distance) if kind_at(distance) != Kind.DIVIDED else line_at(Line.RIGHT, distance)


# ---------------------------------------------------------------- bends

## Sharpness at both ends of a node.
func curve_of(node: int) -> Vector2:
	return Vector2(bends[posmod(node, bends.size())], bends[posmod(node + 1, bends.size())])


## Degrees turned within a chunk.
func turn_of(chunk: int) -> float:
	var sum := 0.0
	for i in 4:
		var curve := curve_of(chunk * 4 + i)
		sum += (curve.x + curve.y) / 2.0
	return rad_to_deg(sum * NODE)


## Sharpness at a distance, in radians per metre. Right is positive.
func bend_at(distance: float) -> float:
	var node := floori(distance / NODE)
	var curve := curve_of(node)
	return lerpf(curve.x, curve.y, distance / NODE - node)


func bearing_at(distance: float) -> float:
	var node := floori(distance / NODE)
	var laps := floori(float(node) / bends.size())
	return _bearings[posmod(node, bends.size())] + laps * _full_turn + rad_to_deg(_angle(curve_of(node), distance - node * NODE))


## Where a spot on the road is, seen from the start of the route. Level; heights are apart.
func pose_at(distance: float) -> Transform3D:
	var node := floori(distance / NODE)
	var pose := _pose_of(node)
	var along := distance - node * NODE
	return pose if along < 0.0001 else pose * arc(curve_of(node), along)


func _pose_of(node: int) -> Transform3D:
	var size := bends.size()
	if node >= 0 and node <= size:
		return _poses[node]
	var laps := floori(float(node) / size)
	var lap := _poses[size] if laps > 0 else _poses[size].affine_inverse()
	var pose := Transform3D.IDENTITY
	for i in absi(laps):
		pose = pose * lap
	return pose * _poses[node - laps * size]


## Where you are after driving `along` metres from a node. Forward is -Z. shaders/road.gdshaderinc does the same.
static func arc(curve: Vector2, along: float) -> Transform3D:
	var middle := Vector2.ZERO
	for i in 4:
		var angle := _angle(curve, along * _AT[i])
		middle += Vector2(sin(angle), -cos(angle)) * _SHARE[i]
	middle *= along
	return Transform3D(Basis(Vector3.UP, -_angle(curve, along)), Vector3(middle.x, 0, middle.y))


static func _angle(curve: Vector2, along: float) -> float:
	return curve.x * along + (curve.y - curve.x) * along * along / (2.0 * NODE)


# ---------------------------------------------------------------- how fast others drive here

## Ordinary drivers take a bend with 0.85 g and brake for it in time.
func _find_corner_speeds() -> void:
	var size := bends.size()
	_corner.resize(size)
	for i in size:
		_corner[i] = minf(70.0, sqrt(8.5 / maxf(absf(bends[i]), 0.00001)))
	for pass_ in 2:
		for i in range(size - 1, -1, -1):
			_corner[i] = minf(_corner[i], sqrt(_corner[(i + 1) % size] ** 2 + 2.0 * 2.6 * NODE))


func corner_speed(distance: float) -> float:
	var node := floori(distance / NODE)
	return lerpf(_corner[posmod(node, _corner.size())], _corner[posmod(node + 1, _corner.size())], distance / NODE - node)


## The fastest that a given grip allows here, with enough room to brake for every bend within sight.
func safe_speed(distance: float, grip: float, grip_fast: float, braking: float) -> float:
	var safe := INF
	for i in 26:
		var away := i * NODE
		var k := absf(bend_at(distance + away))
		if k < 0.0004:
			continue
		var bend_speed := (grip_fast + sqrt(grip_fast * grip_fast + 4.0 * k * grip)) / (2.0 * k)
		safe = minf(safe, sqrt(bend_speed * bend_speed + 2.0 * braking * maxf(0.0, away - 4.0)))
	return safe


## Seconds that oncoming traffic with this cruising speed needs from every node back to the start, bends included.
func travel_times(cruise: float) -> PackedFloat32Array:
	if _tables.has(cruise):
		return _tables[cruise]
	var size := bends.size()
	var speed := PackedFloat32Array()
	speed.resize(size + 1)
	for i in size + 1:
		speed[i] = minf(cruise, sqrt(8.5 / maxf(absf(bends[i % size]), 0.00001)))
	for i in range(1, size + 1):
		speed[i] = minf(speed[i], sqrt(speed[i - 1] ** 2 + 2.0 * 2.4 * NODE))         # Braking before the bend...
	for i in range(size - 1, -1, -1):
		speed[i] = minf(speed[i], sqrt(speed[i + 1] ** 2 + 2.0 * 1.3 * NODE))         # ...and picking up again after it.
	var times := PackedFloat32Array([0.0])
	for i in size:
		times.append(times[i] + NODE * 2.0 / (speed[i] + speed[i + 1]))
	_tables[cruise] = times
	return times


# ---------------------------------------------------------------- hills

## Slope at both ends of a chunk.
func slope_of(chunk: int) -> Vector2:
	return Vector2(grades[posmod(chunk, grades.size())], grades[posmod(chunk + 1, grades.size())])


## Slope at a distance, metres up per metre.
func grade_at(distance: float) -> float:
	var chunk := floori(distance / CHUNK)
	var slope := slope_of(chunk)
	return lerpf(slope.x, slope.y, distance / CHUNK - chunk)


## How fast the slope changes, per metre. Above 0 in a dip, below 0 over a crest.
func hollow_at(distance: float) -> float:
	var slope := slope_of(floori(distance / CHUNK))
	return (slope.y - slope.x) / CHUNK


## Height above the start of the route. Laps carry on where the last one ended.
func height_at(distance: float) -> float:
	var chunk := floori(distance / CHUNK)
	var laps := floori(float(chunk) / chunks)
	return laps * _heights[-1] + _heights[posmod(chunk, chunks)] + _climb(slope_of(chunk), distance - chunk * CHUNK)


static func _climb(slope: Vector2, along: float) -> float:
	return slope.x * along + (slope.y - slope.x) * along * along / (2.0 * CHUNK)


# ---------------------------------------------------------------- along the route

## Index of the last checkpoint reached.
func checkpoint_before(distance: float) -> int:
	var found := 0
	for i in checkpoints.size():
		if distance >= checkpoints[i].at:
			found = i
	return found


func map_point(distance: float) -> Vector2:
	var place := fposmod(distance, length) / CHUNK
	var i := mini(int(place), chunks - 1)
	return shape[i].lerp(shape[i + 1], place - i)
