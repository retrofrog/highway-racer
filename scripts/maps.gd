class_name Maps
extends RefCounted
## The routes, from data/maps.json. Each is a real road; they open one after another.

const MEDALS := ["", "BRONZE", "SILVER", "GOLD"]
const MEDAL_TIME := [0.0, 1.45, 1.18, 1.0]       # Bronze, silver and gold, as a share of "gold" in data/maps.json (seconds).
const MEDAL_PAY := [0.65, 1.1, 1.4, 2.0]         # Share of the reward of a map for no medal, bronze, silver and gold.
const GHOST_PAY := 0.5                           # Extra share for beating your ghost.

static var _list: Array = []
static var _lengths := {}
static var _roads := {}


static func all() -> Array:
	if _list.is_empty():
		_list = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps.json"))
		# Where the landmark stands beside the road was measured by blender/route.py from its real place.
		for info: Dictionary in _list:
			var road: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s/route.json" % info.id))
			info.landmark.merge(road.get("landmark", {}), true)
			_roads[info.id] = hash(road.bends)
	return _list


static func find(id: String) -> Dictionary:
	for info: Dictionary in all():
		if info.id == id:
			return info
	return all()[0]


## The maps of one kind: "highway" (designed to race on) or "toll" (real toll roads).
static func of_set(kind: String) -> Array:
	return all().filter(func(info: Dictionary) -> bool: return info.set == kind)


## Changes whenever the road does, so that a ghost of the old one is not used.
static func road_of(id: String) -> int:
	find(id)
	return _roads.get(id, 0)


static func length_of(id: String) -> float:
	if not _lengths.has(id):
		_lengths[id] = Route.new(id).finish()
	return _lengths[id]


## Longest time in seconds for a medal: 1 bronze, 2 silver, 3 gold.
static func medal_time(id: String, medal: int) -> float:
	return find(id).gold * MEDAL_TIME[medal]


static func medal_for(id: String, time: float) -> int:
	for medal in [3, 2, 1]:
		if time > 0.0 and time <= medal_time(id, medal):
			return medal
	return 0
