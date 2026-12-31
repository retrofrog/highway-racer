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
var times := {}                  # Best time per map in seconds. Present once finished.
var places := {}                 # Best place per map, 1 is first.


func _init() -> void:
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	money = int(file.get_value("career", "money", START_MONEY))
	car = file.get_value("career", "car", "sedan")
	map = file.get_value("career", "map", "surabaya")
	garage = file.get_value("career", "garage", {"sedan": {}})
	times = file.get_value("career", "times", {})
	places = file.get_value("career", "places", {})
	if not garage.has(car) or not Cars.LIST.has(car):
		car = "sedan"
	if not is_open(map):
		map = Maps.all()[0].id


func save() -> void:
	var file := ConfigFile.new()
	for key: String in ["money", "car", "map", "garage", "times", "places"]:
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


## The first map is open. Finishing a map opens the next one.
func is_open(id: String) -> bool:
	var before := ""
	for info: Dictionary in Maps.all():
		if info.id == id:
			return before == "" or times.has(before)
		before = info.id
	return false


func choose_map(id: String) -> void:
	if is_open(id):
		map = id
		save()


func medal(id: String) -> int:
	if places.has(id):
		return maxi(0, 4 - int(places[id]))
	return Maps.medal_for(id, times.get(id, 0.0))        # Won before there were opponents.


## Books a finished race. Returns the lines for the result screen.
func finish(id: String, time: float, crashes: int, near_misses: int, place := 1) -> Dictionary:
	var info := Maps.find(id)
	var won := maxi(0, 4 - place)
	var after := _next(id)
	var opens: bool = after != "" and not is_open(after)
	var pay := {
		"reward": roundi(info.reward * Maps.PLACE_PAY[place - 1]),
		"clean": roundi(info.reward * CLEAN_BONUS) if crashes == 0 else 0,
		"near": near_misses * NEAR_MISS_PAY,
		"medal": won,
		"place": place,
		"record": not times.has(id) or time < times[id],
		"opened": Maps.find(after).name if opens else "",
	}
	pay.total = pay.reward + pay.clean + pay.near
	if pay.record:
		times[id] = time
	places[id] = mini(place, places.get(id, 6))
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
	var list := Maps.all()
	for i in list.size() - 1:
		if list[i].id == id:
			return list[i + 1].id
	return ""
