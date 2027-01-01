class_name Career
extends RefCounted
## Money, cars, upgrades and results, saved on this computer after every change.

const START_MONEY := 3000000
const NEAR_MISS_PAY := 60000
const CLEAN_BONUS := 0.25        # Extra share of the reward for a run without crashes.
const TRY_SHARE := 0.35          # Share of the reward paid for the part driven when you give up.
const ENDLESS_PAY := 220000      # Per kilometre.

static var path := "user://career.cfg"

var money := START_MONEY
var car := "sedan"
var map := "surabaya"
var garage := {"sedan": {}}      # Owned cars and their upgrade levels.
var finished := {}               # Maps that were driven to the end, on any version of their road.
var roads := {}                  # Which version of the road each best time belongs to.
var old_times := {}              # Best times on roads that have changed since. Kept, but no longer the ones to beat.
var seen_highways := false       # The map screen shows them first, once.
var sky := {}                    # Time of day and weather you chose for a map.
var player_name := ""            # On ghosts you send to friends.
var times := {}                  # Best time per map in seconds. Present once finished.


func _init() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	money = int(file.get_value("career", "money", START_MONEY))
	car = file.get_value("career", "car", "sedan")
	map = file.get_value("career", "map", "surabaya")
	garage = file.get_value("career", "garage", {"sedan": {}})
	times = file.get_value("career", "times", {})
	finished = file.get_value("career", "finished", {})
	seen_highways = file.get_value("career", "seen_highways", false)
	roads = file.get_value("career", "roads", {})
	sky = file.get_value("career", "sky", {})
	old_times = file.get_value("career", "old_times", {})
	# Two maps made way for toll roads in other cities.
	for pair: Array in [["suramadu", "makassar"], ["puncak", "bandung"]]:
		for list: Dictionary in [times, finished, sky]:
			if list.has(pair[0]):
				list[pair[1]] = list[pair[0]]
				list.erase(pair[0])
		if map == pair[0]:
			map = pair[1]
	for id: String in times.keys():
		finished[id] = true
		if roads.get(id) != Maps.road_of(id):
			old_times[id] = times[id]
			times.erase(id)
	player_name = str(file.get_value("career", "player_name", ""))
	if not garage.has(car) or not Cars.LIST.has(car):
		car = "sedan"
	if not is_open(map):
		map = Maps.all()[0].id


func save() -> void:
	var file := ConfigFile.new()
	for key: String in ["money", "car", "map", "garage", "times", "finished", "roads", "old_times", "seen_highways", "sky", "player_name"]:
		file.set_value("career", key, get(key))
	var error := file.save(path)
	if error != OK:
		push_warning("Could not save the career: %s" % error_string(error))


func owns(id: String) -> bool:
	return garage.has(id)


func level(id: String, part: String) -> int:
	return garage.get(id, {}).get(part, 0)


func stats(id: String = car) -> Dictionary:
	return Cars.stats(id, garage.get(id, {}))


func buy_car(id: String) -> bool:
	if owns(id) or money < Cars.LIST[id].price:
		return false
	money -= Cars.LIST[id].price
	garage[id] = {}
	car = id
	save()
	return true


func choose_car(id: String) -> void:
	if owns(id):
		car = id
		save()


func buy_upgrade(id: String, part: String) -> bool:
	var now := level(id, part)
	if not owns(id) or now >= Cars.MOST_LEVELS or money < Cars.upgrade_price(id, now):
		return false
	money -= Cars.upgrade_price(id, now)
	garage[id][part] = now + 1
	save()
	return true


## The designed highways are all open. Of the toll roads the first one is. Finishing a map opens the next one. A finished map stays open, also when a new one is put before it.
func is_open(id: String) -> bool:
	var before := ""
	if Maps.find(id).set == "highway":
		return true
	for info: Dictionary in Maps.of_set("toll"):
		if info.id == id:
			return before == "" or finished.has(before) or finished.has(id) or times.has(before) or times.has(id)
		before = info.id
	return false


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


## Books a finished drive. `beaten`: faster than the ghost. Returns the lines for the result screen.
func finish(id: String, time: float, crashes: int, near_misses: int, beaten := false) -> Dictionary:
	var info := Maps.find(id)
	var won := Maps.medal_for(id, time)
	var after := _next(id)
	var opens: bool = after != "" and not is_open(after)
	var pay := {
		"reward": roundi(info.reward * Maps.MEDAL_PAY[won]),
		"ghost": roundi(info.reward * Maps.GHOST_PAY) if beaten else 0,
		"clean": roundi(info.reward * CLEAN_BONUS) if crashes == 0 else 0,
		"near": near_misses * NEAR_MISS_PAY,
		"medal": won,
		"record": not times.has(id) or time < times[id],
		"opened": Maps.find(after).name if opens else "",
	}
	pay.total = pay.reward + pay.clean + pay.near + pay.ghost
	if pay.record:
		times[id] = time
		roads[id] = Maps.road_of(id)
	finished[id] = true
	money += pay.total
	save()
	return pay


## Pays for the part driven when a run is given up. `share` is 0 to 1.
func give_up(id: String, share: float) -> int:
	var pay := roundi(Maps.find(id).reward * TRY_SHARE * clampf(share, 0.0, 1.0) / 1000.0) * 1000
	money += pay
	save()
	return pay


func endless(metres: float, near_misses: int) -> int:
	var pay := roundi(metres / 1000.0 * ENDLESS_PAY + near_misses * NEAR_MISS_PAY)
	money += pay
	save()
	return pay


func _next(id: String) -> String:
	var list := Maps.of_set(Maps.find(id).set)
	for i in list.size() - 1:
		if list[i].id == id:
			return list[i + 1].id
	return ""
