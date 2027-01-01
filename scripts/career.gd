class_name Career
extends RefCounted
## Your best times, and the car, map and weather you chose, saved on this computer after every change.

static var path := "user://career.cfg"

var car := "sedan"
var map := "sakura"
var finished := {}               # Maps that were driven to the end, on any version of their road.
var roads := {}                  # Which version of the road each best time belongs to.
var old_times := {}              # Best times on roads that have changed since. Kept, but no longer the ones to beat.

var sky := {}                    # Time of day and weather you chose for a map.
var player_name := ""            # On ghosts you send to friends.
var times := {}                  # Best time per map in seconds. Present once finished.


func _init() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	car = file.get_value("career", "car", "sedan")
	map = file.get_value("career", "map", "sakura")
	times = file.get_value("career", "times", {})
	finished = file.get_value("career", "finished", {})
	roads = file.get_value("career", "roads", {})
	sky = file.get_value("career", "sky", {})
	old_times = file.get_value("career", "old_times", {})
	for id: String in times.keys():
		finished[id] = true
		if not Maps.has(id) or roads.get(id) != Maps.road_of(id):
			old_times[id] = times[id]
			times.erase(id)
	player_name = str(file.get_value("career", "player_name", ""))
	if not Cars.LIST.has(car):
		car = "sedan"
	if not is_open(map):
		map = Maps.all()[0].id


func save() -> void:
	var file := ConfigFile.new()
	for key: String in ["car", "map", "times", "finished", "roads", "old_times", "sky", "player_name"]:
		file.set_value("career", key, get(key))
	var error := file.save(path)
	if error != OK:
		push_warning("Could not save the career: %s" % error_string(error))


func choose_car(id: String) -> void:
	car = id
	save()


## All roads are open.
func is_open(id: String) -> bool:
	return Maps.has(id)


func sky_of(id: String) -> String:
	return sky.get(id, "") if Scenery.THEMES.has(sky.get(id, "")) else Maps.find(id).theme


func choose_sky(id: String, theme: String) -> void:
	sky[id] = theme
	save()


func choose_map(id: String) -> void:
	if is_open(id):
		map = id
		save()


func medal(id: String) -> int:
	return Maps.medal_for(id, times.get(id, 0.0))


## Books a finished drive. Returns the medal and whether it is your best time.
func finish(id: String, time: float) -> Dictionary:
	var record: bool = not times.has(id) or time < times[id]
	if record:
		times[id] = time
		roads[id] = Maps.road_of(id)
	finished[id] = true
	save()
	return {"medal": Maps.medal_for(id, time), "record": record}
