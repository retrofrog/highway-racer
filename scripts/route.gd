class_name Route
extends RefCounted
## One of the roads in data/maps.json, made from OpenStreetMap by blender/route.py.
## Stored as the sharpness at every 40 m. It changes evenly in between, so there are no sudden steps. Bends are sharper than in reality, to be worth driving; `shape` is the true map. Past the end it starts over, for endless mode.

const CHUNK := 40.0
const _AT := [0.0694318442, 0.3300094782, 0.6699905218, 0.9305681558]
const _SHARE := [0.1739274226, 0.3260725774, 0.3260725774, 0.1739274226]

var bends: Array[float] = []          # Sharpness at the start of each chunk, radians per metre. Right is positive.
var checkpoints: Array[Dictionary] = []   # {at, name}; the last one is the finish.
var length := 0.0
var sea := Vector2.ZERO            # Part of the route on a bridge over the sea, from and to in metres.
var shape := PackedVector2Array()     # The route seen from above, north up, for the map.
var _bearings: Array[float] = []      # Compass bearing at the start of each chunk.
var _full_turn := 0.0


func _init(map := "surabaya") -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s/route.json" % map))
	var bearing: float = data.start_bearing
	for degrees: float in data.bends:
		bends.append(deg_to_rad(degrees) / CHUNK)
	for i in bends.size():
		_bearings.append(bearing)
		bearing += turn_of(i)
		_full_turn += turn_of(i)
	for point: Array in data.map:
		shape.append(Vector2(point[0], point[1]))
	sea = Vector2(data.sea[0], data.sea[1])
	length = bends.size() * CHUNK
	for point: Dictionary in data.checkpoints:
		checkpoints.append(point)


func finish() -> float:
	return checkpoints[-1].at


## Sharpness at both ends of a chunk.
func curve_of(chunk: int) -> Vector2:
	return Vector2(bends[posmod(chunk, bends.size())], bends[posmod(chunk + 1, bends.size())])


## Degrees turned within a chunk.
func turn_of(chunk: int) -> float:
	var curve := curve_of(chunk)
	return rad_to_deg((curve.x + curve.y) / 2.0 * CHUNK)


## Sharpness at a distance, in radians per metre. Right is positive.
func bend_at(distance: float) -> float:
	var chunk := floori(distance / CHUNK)
	var curve := curve_of(chunk)
	return lerpf(curve.x, curve.y, distance / CHUNK - chunk)


func bearing_at(distance: float) -> float:
	var chunk := floori(distance / CHUNK)
	var laps := floori(float(chunk) / bends.size())
	return _bearings[posmod(chunk, bends.size())] + laps * _full_turn + rad_to_deg(_angle(curve_of(chunk), distance - chunk * CHUNK))


## Index of the last checkpoint reached.
func checkpoint_before(distance: float) -> int:
	var found := 0
	for i in checkpoints.size():
		if distance >= checkpoints[i].at:
			found = i
	return found


func map_point(distance: float) -> Vector2:
	var place := fposmod(distance, length) / CHUNK
	var i := mini(int(place), bends.size() - 1)
	return shape[i].lerp(shape[i + 1], place - i)


## Where you are after driving `along` metres into a chunk. Forward is -Z. shaders/bend.gdshaderinc does the same.
static func arc(curve: Vector2, along: float) -> Transform3D:
	var middle := Vector2.ZERO
	for i in 4:
		var angle := _angle(curve, along * _AT[i])
		middle += Vector2(sin(angle), -cos(angle)) * _SHARE[i]
	middle *= along
	return Transform3D(Basis(Vector3.UP, -_angle(curve, along)), Vector3(middle.x, 0, middle.y))


static func _angle(curve: Vector2, along: float) -> float:
	return curve.x * along + (curve.y - curve.x) * along * along / (2.0 * CHUNK)
