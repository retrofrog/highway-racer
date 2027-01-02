class_name Racer
extends TrafficVehicle
## A car you race against: your own ghost, or in split screen the other player. You drive through each other.

var who := ""
var tint := Color.WHITE
var driver: Game                 # Split screen: the other player.
var ghost: Ghost                 # Time attack: a recording.
var finished_at := 0.0           # Race time at the finish, 0 = still driving.
var _yaw := 0.0
var _flames := NitroFlames.new()


static func create(name_: String, car_id: String, color: Color, paint_: Color) -> Racer:
	var racer := Racer.new()
	racer.who = name_
	racer.tint = color
	racer.kind = "racer"
	racer.model = CarModel.create(car_id, paint_)
	racer.add_child(racer.model)
	racer._flames.position.z = racer.model.size.z / 2.0 - 2.25
	racer.model.add_child(racer._flames)
	return racer


func target_x() -> float:
	return position.x


func occupies(_index: int) -> bool:
	return false


func out_of_race() -> bool:
	return finished_at > 0.0


## Goes to where its driver, or the recording, is at this moment of the race.
func follow(time: float) -> void:
	var before := road_position
	if driver:
		var car := driver.player
		road_position = driver.distance
		position.x = car.position.x
		_yaw = car.rotation.y
		height = car.height
		speed = car.speed
		finished_at = maxf(driver.time, 0.01) if driver.state == Game.State.FINISHED else 0.0
		model.set_braking(car.braking > 0.0)
		_flames.show_boost(car.boost)
	elif ghost:
		var now := ghost.at(time)
		road_position = now[0]
		position.x = now[1]
		_yaw = now[2]
		height = TrafficVehicle.road.mid_height(road_position, position.x) if TrafficVehicle.road else 0.0
		speed = now[3]
		finished_at = ghost.time if time >= ghost.time else 0.0
		model.set_braking(int(now[4]) & 2 > 0)
		_flames.show_boost(1.0 if int(now[4]) & 1 > 0 else 0.0)
	model.roll_wheels(clampf(road_position - before, 0.0, 10.0))


## See-through where it would hide the road from you. A ghost always is.
func fade_for(player: PlayerCar, player_at: float) -> void:
	var before := road_position - player_at
	var close := before > -6.0 and before < (35.0 if ghost else 13.0) and absf(position.x - player.position.x) < (2.6 if ghost else 1.9)
	var blinks := driver != null and driver.player.ghost > 0.0 and fmod(driver.player.ghost, 0.24) > 0.12
	model.set_fade(lerpf(0.86, 0.55, clampf((before - 8.0) / 40.0, 0.0, 1.0) if absf(position.x - player.position.x) < 2.6 and before > -6.0 else 1.0) if ghost else 0.65 if close else 0.45 if blinks else 0.0)


## How it stands on the road, for drawing.
func stance() -> Basis:
	return Basis(Vector3.UP, _yaw)
