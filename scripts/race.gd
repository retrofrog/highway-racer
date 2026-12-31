class_name Race
extends RefCounted
## The five opponents of a campaign race: who they are, contacts between them and everybody else, and the standings.

const NAMES := ["BAYU", "SEKAR", "GILANG", "PUTRI", "DIMAS", "RARA", "FAJAR", "INTAN", "RANGGA", "MEGA"]
const COLORS := [Color(0.95, 0.10, 0.08), Color(0.05, 0.45, 0.95), Color(0.98, 0.72, 0.02), Color(0.10, 0.70, 0.30), Color(0.80, 0.15, 0.75)]
## Cars of the opponents on each map, best driver first.
const CARS := {
	"surabaya": ["hachi", "sedan", "angkot", "sedan", "angkot"], "malang": ["hachi", "suv", "angkot", "hachi", "sedan"],
	"bali": ["sport", "suv", "hachi", "suv", "angkot"], "suramadu": ["gt", "sport", "suv", "sport", "hachi"],
	"jakarta": ["gt", "hyper", "sport", "gt", "suv"], "puncak": ["hyper", "gt", "sport", "gt", "sport"],
}
const SKILLS := [0.95, 0.80, 0.66, 0.50, 0.34]
## The first maps have milder opponents.
const LEVEL := {"surabaya": -0.26, "malang": -0.17, "bali": -0.09, "suramadu": -0.03, "jakarta": 0.0, "puncak": 0.04}
const ORDINALS := ["1ST", "2ND", "3RD", "4TH", "5TH", "6TH"]
## Starting places: metres ahead of the player, lane.
const GRID := [[30.0, 1], [20.0, 0], [20.0, 2], [10.0, 0], [10.0, 2]]

var racers: Array[Racer] = []
var _traffic: Traffic


func start(map: String, number: int, traffic: Traffic) -> void:
	clear()
	_traffic = traffic
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([map, number])
	var names := NAMES.duplicate()
	for i in SKILLS.size():
		var name_: String = names.pop_at(rng.randi_range(0, names.size() - 1))
		var racer := Racer.create(name_, CARS[map][i], COLORS[i], clampf(SKILLS[i] + LEVEL[map] + rng.randf_range(-0.05, 0.05), 0.0, 1.0), rng.randi())
		traffic.add_child(racer)
		racers.append(racer)
		racer.place_at(GRID[i][0], Highway.lane_x(GRID[i][1]))
	traffic.racers = racers
	traffic.vehicles.append_array(racers)


func clear() -> void:
	if racers.is_empty():
		return
	for racer in racers:
		_traffic.vehicles.erase(racer)
		racer.queue_free()
	racers = []
	_traffic.racers = racers


## Before the start everybody rolls along at the same speed.
func hold(delta: float) -> void:
	for racer in racers:
		racer.speed = PlayerCar.START_SPEED
		racer.road_position += racer.speed * delta
		racer.model.roll_wheels(racer.speed * delta)


func update(delta: float, player: PlayerCar, player_at: float, route: Route, time: float) -> void:
	for racer in racers:
		racer.race(delta, _traffic, player, player_at, route, time)
	for racer in racers:
		if racer.ghost <= 0.0 and not racer.out_of_race() and absf(racer.road_position - player_at) < 520.0:
			_check_contacts(racer)


## The rules of Game._touch(), seen from an opponent: hard hits end in a crash, soft ones cost speed.
func _check_contacts(racer: Racer) -> void:
	for other in _traffic.vehicles:
		if other == racer or other.knocked or (other is Racer and (other as Racer).ghost > 0.0):
			continue
		var reach := (racer.model.size + other.model.size) / 2.0
		var apart := other.road_position - racer.road_position
		var aside := other.position.x - racer.position.x
		if absf(aside) >= reach.x - 0.12 or absf(apart) >= reach.z - 0.15:
			continue
		var over_side := reach.x - absf(aside)
		var over_end := reach.z - absf(apart)
		var side := signf(aside) if aside != 0.0 else 1.0
		var closing := racer.speed - other.speed
		if over_side < 1.0 and over_end > minf(0.9, over_side):
			if absf(racer.sideways) > Game.HARD_SWERVE:
				racer.crash()
				return
			racer.position.x = other.position.x - side * reach.x
			racer.sideways = -side * 1.5
			racer.speed *= 0.95
		elif apart > 0.0:
			if closing > Game.HARD_REAR:
				racer.crash()
				if not other is Racer:
					other.wrecked = true
				return
			racer.road_position = other.road_position - reach.z
			racer.speed = minf(racer.speed, other.speed * 0.85)


## 1 is first. Whoever has finished stays in front.
func place_of_player(player_at: float) -> int:
	var place := 1
	for racer in racers:
		place += int(racer.finished_at > 0.0 or racer.road_position > player_at)
	return place


## Everybody in order, as {who, at, time, player}. `time` is 0 for those still driving.
func standings(player_at: float, player_time := 0.0) -> Array[Dictionary]:
	var list: Array[Dictionary] = [{"who": "YOU", "at": player_at, "time": player_time, "player": true}]
	for racer in racers:
		list.append({"who": racer.who, "at": racer.road_position, "time": racer.finished_at, "player": false})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.time > 0.0 and b.time > 0.0:
			return a.time < b.time
		if a.time > 0.0 or b.time > 0.0:
			return a.time > 0.0
		return a.at > b.at)
	return list


## Names above the next car ahead and the next one behind, with their place.
func show_tags(player_at: float) -> void:
	var order := standings(player_at)
	var ahead: Racer = null
	var behind: Racer = null
	for racer in racers:
		var away := racer.road_position - player_at
		if away > 0.0 and (ahead == null or racer.road_position < ahead.road_position):
			ahead = racer
		elif away <= 0.0 and (behind == null or racer.road_position > behind.road_position):
			behind = racer
	for racer in racers:
		racer.tag.visible = racer in [ahead, behind] and absf(racer.road_position - player_at) < 280.0 and racer.finished_at == 0.0
		if racer.tag.visible:
			for i in order.size():
				if order[i].who == racer.who:
					racer.tag.text = "%d  %s" % [i + 1, racer.who]
