class_name Middle
extends RefCounted
## Light bushes and tufts of grass in the rough land between both roads, where it is wide. Something to look at; whoever
## drives there only loses a little speed on them. Always the same on the same road. Highway draws them.

const WIDE := 13.0               # Metres between both roads from which something grows.

var _plants := {}                # Chunk to a list of {along, x, turn, size, tall}.
var _route: Route


func _init(route: Route, seed_: int) -> void:
	_route = route
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i in route.chunks:
		var wide := wide_at(i)
		if wide < WIDE:
			continue
		var list := []
		for k in clampi(roundi(wide * rng.randf_range(0.16, 0.42)), 2, 16):
			var tall := k % 2 == 1
			var along := rng.randf_range(0.5, 39.5)
			var at := i * Route.CHUNK + along
			var from := route.line_at(Route.Line.RIGHT, at) + 4.5
			var to := route.line_at(Route.Line.OTHER_LEFT, at) - 4.5
			if to > from:
				list.append({"along": along, "x": rng.randf_range(from, to), "turn": rng.randf() * TAU, "size": rng.randf_range(0.7, 1.7), "tall": tall})
		_plants[i] = list


## Metres between both roads at the start of a chunk, or 0 where you cannot cross.
func wide_at(chunk: int) -> float:
	var i := posmod(chunk, _route.chunks)
	return _route.lines[i][Route.Line.OTHER_LEFT] - _route.lines[i][Route.Line.RIGHT] if _route.crossing[i] >= 1.0 else 0.0


func plants(chunk: int) -> Array:
	return _plants.get(posmod(chunk, _route.chunks), [])


func count() -> int:
	var sum := 0
	for chunk: int in _plants:
		sum += _plants[chunk].size()
	return sum


## How many plants you drove through between two spots on the road.
func touched(from: float, to: float, x: float) -> int:
	var hit := 0
	for chunk in range(floori(from / Route.CHUNK), floori(to / Route.CHUNK) + 1):
		for plant: Dictionary in plants(chunk):
			var at: float = chunk * Route.CHUNK + plant.along
			if at > from and at <= to and absf(x - plant.x) < 0.9 + 0.5 * plant.size:
				hit += 1
	return hit
