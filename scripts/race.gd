class_name Race
extends RefCounted
## Who you race against: the ghost of your fastest drive, or in split screen the other player.

const ORDINALS := ["1ST", "2ND"]
const GHOST_PAINT := Color(0.20, 0.82, 1.0)
const FRIEND_PAINT := Color(1.0, 0.45, 0.85)

var racers: Array[Racer] = []
var ghost: Ghost                 # The one you are measured against.
var _traffic: Traffic


## Time attack. A ghost is not part of the traffic: nobody gets out of its way.
func add_ghost(recording: Ghost, traffic: Traffic, measured := true) -> void:
	if measured:
		ghost = recording
	_traffic = traffic
	var racer := Racer.create("GHOST" if recording.who == "" else recording.who, recording.car, UI.NITRO if recording.who == "" else FRIEND_PAINT, GHOST_PAINT if recording.who == "" else FRIEND_PAINT)
	racer.ghost = recording
	racers.append(racer)
	traffic.add_child(racer)
	racer.follow(0.0)


## Split screen. Traffic sees the other player like anybody else.
func add_player(other: Game, who: String, color: Color, traffic: Traffic) -> void:
	_traffic = traffic
	var racer := Racer.create(who, other.car_id, color, other.paint)
	racer.driver = other
	racers.append(racer)
	traffic.add_child(racer)
	racer.follow(0.0)
	traffic.racers = racers
	traffic.vehicles.append(racer)


func clear() -> void:
	ghost = null
	if racers.is_empty():
		return
	for racer in racers:
		_traffic.vehicles.erase(racer)
		racer.queue_free()
	racers = []
	_traffic.racers = racers


func follow(time: float, player: PlayerCar, player_at: float) -> void:
	for racer in racers:
		racer.follow(time)
		racer.position.z = player_at - racer.road_position
		racer.fade_for(player, player_at)


## 1 is first. Whoever has finished stays in front.
func place_of_player(player_at: float) -> int:
	var place := 1
	for racer in racers:
		place += int(racer.finished_at > 0.0 or racer.road_position > player_at)
	return place


## Everybody in order, as {who, at, time, player}. `time` is 0 for those still driving.
func standings(player_at: float, player_time := 0.0) -> Array[Dictionary]:
	var list: Array[Dictionary] = [{"who": "YOU", "at": player_at, "time": player_time, "player": true, "color": UI.SIGN, "racer": null}]
	for racer in racers:
		list.append({"who": racer.who, "at": racer.road_position, "time": racer.finished_at, "player": false, "color": racer.tint, "racer": racer})
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.time > 0.0 and b.time > 0.0:
			return a.time < b.time
		if a.time > 0.0 or b.time > 0.0:
			return a.time > 0.0
		return a.at > b.at)
	return list
