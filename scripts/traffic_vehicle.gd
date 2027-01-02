class_name TrafficVehicle
extends Node3D

static var road: Route           # The one everybody is on.

var model: CarModel
var spray: Dust                  # Water off a wet road. Made when it is first needed.
var oncoming := false            # On the other side, coming towards the player. Its speed is below 0.
var daring := 1.0                # How much faster than others it takes a bend.
var road_position := 0.0         # Metres along the highway.
var speed := 0.0
var cruise_speed := 0.0          # What this driver would like to do.
var racing := false              # One of those who race through the city.
var squeezed := false            # Its lane ends soon.
var patience := 1.0              # Seconds between looking for a better lane.
var lane := 0
var from_lane := 0               # Differs from `lane` while changing lanes.
var next_lane := -1              # Lane being signalled, or -1.
var lane_timer := 0.0
var offset := 0.0                # Metres from the lane centre; motorbikes ride between lanes.
var sideways := 0.0              # Sideways speed now, so motorbikes can lean.
var kind := ""
var paint := Color.WHITE         # So the other player in split screen sees the same car.
var look := 0
var rng := RandomNumberGenerator.new()
var wrecked := false
var shove := 0.0                 # Sideways push from the crash, m/s.
var limp := 0.0                  # Seconds since the crash. After a moment it limps to the roadside, so the road is free again.
var was_ahead := true            # Of the player, one step ago.
var swerve := 2.0                # How fast it changes lanes, m/s sideways.
var pulse := 0.15                # How quickly its speed wanders up and down.
var sway := 0.0                  # Everybody wanders a little in their own rhythm.
var line := 0.0                  # Oncoming: where it drives when nobody is in the way.
var height := 0.0                # Above the road: the other player, jumping.
var shy := 0.0                   # Metres it moved over inside its lane to let you past.
var turn := 0                    # When it thinks, if it is far away.
var hurry := 0.0                 # Seconds it still drives faster, because somebody is stuck behind it.
var asked := 0.0                 # Seconds it still wants to make room for the player.
var noticed := false             # Has already decided whether to move over for the player.
var dawdle := 0.0                # Above 0: not paying attention, going slower.
var stopping := 0.0              # Seconds until it pulls over. 0 = never.
var waited := 0.0                # Seconds at the roadside with passengers getting in.
var parked := false              # On the shoulder, or on its way there.
var knocked := false             # A motorbike that was hit: it falls over and slides away.
var fall := 0.0
var slide := 0.0


func occupies(index: int) -> bool:
	return not parked and (lane == index or from_lane == index)


func half_length() -> float:
	return model.size.z / 2.0


func half_width() -> float:
	return model.size.x / 2.0


## Where it is heading, sideways.
func target_x() -> float:
	return road.lane_x(mini(lane, road.lanes_at(road_position) - 1), road_position) + offset
