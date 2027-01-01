class_name OncomingTraffic
extends Node3D
## Vehicles across the median. Only for show: the median keeps them away from the player.

const COUNT := 40
const KINDS := ["sedan", "truck", "suv", "angkot", "sedan", "van", "suv", "pickup", "sedan", "truck", "suv", "van"]

var _cars: Array[CarModel] = []
var _at: Array[float] = []
var _x: Array[float] = []
var _speed: Array[float] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 3
	for i in COUNT:
		var car := CarModel.create(KINDS[i % KINDS.size()], Traffic.COLORS[i % Traffic.COLORS.size()])
		add_child(car)
		_cars.append(car)
		var lane: int = 2 if KINDS[i % KINDS.size()] in ["truck", "pickup"] else i % 2
		_x.append(Highway.OTHER_SIDE + Highway.lane_x(lane))
		_speed.append(_rng.randf_range(11.0, 14.0) if lane == 2 else 17.0 + (1 - lane) * 3.0)
		_at.append(i * 15.0 + _rng.randf_range(-6.0, 6.0))


## After a jump along the road: spread out again, or they would all come back in one place.
func spread(distance: float) -> void:
	for i in COUNT:
		_at[i] = distance - 90.0 + 780.0 * (i + _rng.randf_range(0.0, 0.5)) / COUNT


func update(delta: float, distance: float, highway: Highway) -> void:
	for i in COUNT:
		_at[i] -= _speed[i] * delta
		if _at[i] < distance - 100.0 or _at[i] > distance + 700.0:
			_at[i] = distance + _rng.randf_range(480.0, 600.0)
		var frame := highway.frame_at(_at[i])
		_cars[i].transform = Transform3D(frame.basis * Basis(Vector3.UP, PI), frame * Vector3(_x[i], 0, 0))
		_cars[i].roll_wheels(_speed[i] * delta)
