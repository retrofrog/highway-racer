class_name DriverFigure
extends Node3D
## The driver of your car as you see him from outside (blender/driver.py). He holds the wheel and turns it, takes his
## left hand to the gear lever for a change, leans into the bends, looks where he is going, and is thrown forward when
## you brake.

const UPPER_ARM := 0.285
const FOREARM := 0.262
const NECK := 0.46               # Above the hips.
const WHEEL_TILT := -0.40
const LEVER := Vector3(-0.36, 0.27, -0.42)      # The gear knob, from the hips.
## Suits, by car.
const SUITS := {"sedan": Color(0.09, 0.30, 0.38), "angkot": Color(0.06, 0.34, 0.20), "hachi": Color(0.10, 0.20, 0.46), "suv": Color(0.50, 0.24, 0.07), "sport": Color(0.72, 0.10, 0.06), "gt": Color(0.80, 0.34, 0.05), "hyper": Color(0.16, 0.16, 0.20)}

var _parts := {}
var _hub := Vector3.ZERO
var _hips := Vector3.ZERO
var _turn := 0.0                 # Steering wheel, right is positive.
var _lean := Vector2.ZERO        # Body: forward and to the right.
var _lean_speed := Vector2.ZERO
var _look := Vector2.ZERO        # Head: turned right, tilted right.
var _to_lever := 0.0             # Left hand: 0 on the wheel, 1 on the gear lever.


static func create(car: String, seat: Vector3, hub: Vector3) -> DriverFigure:
	var figure := DriverFigure.new()
	var root: Node3D = (load("res://models/driver.glb") as PackedScene).instantiate()
	figure.add_child(root)
	for mesh: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		figure._parts[String(mesh.name)] = mesh
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mesh.mesh.get_surface_count():
			var source: StandardMaterial3D = mesh.mesh.surface_get_material(i)
			if source.resource_name == "Suit2":
				var suit := source.duplicate() as StandardMaterial3D
				suit.albedo_color = SUITS.get(car, SUITS.sedan)
				mesh.set_surface_override_material(i, suit)
	figure._hips = seat + Vector3(0, -0.135 - NECK, 0.05)
	# In a low car the wheel goes down with the driver, or it would stick out of the windscreen.
	figure._hub = Vector3(hub.x, minf(hub.y, figure._hips.y + NECK - 0.045), hub.z + 0.06)
	figure.pose(0.0)
	return figure


func drive(delta: float, car: PlayerCar) -> void:
	_turn = lerpf(_turn, Cockpit.wheel_angle(car), 1.0 - exp(-18.0 * delta))
	_to_lever = car.cockpit.lever_reach() if car.cockpit else 0.0
	# A body on a spring: pushed aside by the bend, forward by the brakes, back by the engine.
	var goal := Vector2(clampf(-car.pull * 0.011, -0.07, 0.24), clampf(-car.side_acceleration * 0.0062, -0.17, 0.17))
	_lean_speed += ((goal - _lean) * 130.0 - _lean_speed * 15.0) * minf(delta, 0.03)
	_lean += _lean_speed * minf(delta, 0.03)
	# The head stays upright and turns into the bend before the car does.
	var ahead := clampf(car.bend * 42.0 + car.steering * 0.35, -0.60, 0.60)
	_look = _look.lerp(Vector2(ahead, -_lean.y * 0.75 + ahead * 0.16), 1.0 - exp(-7.0 * delta))
	pose(delta)


func pose(_delta: float) -> void:
	var torso := Transform3D(Basis(Vector3.BACK, -_lean.y) * Basis(Vector3.RIGHT, 0.13 - _lean.x), _hips)
	_parts.Torso.transform = torso
	var neck := torso * Vector3(0, NECK, 0.0)
	_parts.Head.transform = Transform3D(Basis(Vector3.UP, -_look.x) * Basis(Vector3.BACK, -_look.y) * Basis(Vector3.RIGHT, _lean.x * 0.5 - 0.04), neck)
	var wheel := Transform3D(Basis(Vector3.RIGHT, WHEEL_TILT) * Basis(Vector3.BACK, -_turn), _hub)
	_parts.Steering.transform = wheel
	for side: float in [1.0, -1.0]:
		var key := "R" if side > 0.0 else "L"
		# The hands hold the rim and go round with it. The wheel turns less than a quarter, so they never cross.
		var at := 0.25 * side
		var along := Vector3(cos(at) * side, sin(at) * side, 0.0) if side > 0.0 else Vector3(-cos(-at), sin(-at), 0.0)
		var spoke := wheel.basis * along
		var hand := Transform3D(Basis(spoke * side, (wheel.basis * Vector3.BACK.cross(along) * side).normalized() * 1.0, wheel.basis * Vector3.BACK), wheel.origin + spoke * 0.172)
		if side < 0.0 and _to_lever > 0.0:
			hand.origin = hand.origin.lerp(_hips + LEVER, _to_lever) + Vector3(0.0, 0.03, 0.05) * sin(_to_lever * PI)
		_parts["Hand" + key].transform = hand
		_reach(key, side, torso * Vector3(0.172 * side, 0.372, 0.0), hand * Vector3(0.024 * side, -0.004, 0.105))


func _reach(key: String, side: float, shoulder: Vector3, wrist: Vector3) -> void:
	var line := wrist - shoulder
	var far := clampf(line.length(), 0.10, UPPER_ARM + FOREARM - 0.004)
	var ahead := line.normalized()
	var along := (UPPER_ARM * UPPER_ARM - FOREARM * FOREARM + far * far) / (2.0 * far)
	var out := sqrt(maxf(0.0, UPPER_ARM * UPPER_ARM - along * along))
	var down := Vector3(0.75 * side, -1.0, 0.1)
	down = (down - ahead * down.dot(ahead)).normalized()
	var elbow := shoulder + ahead * along + down * out
	_parts["UpperArm" + key].transform = Transform3D(Basis.looking_at(elbow - shoulder, Vector3.UP), shoulder)
	_parts["Forearm" + key].transform = Transform3D(Basis.looking_at(wrist - elbow, Vector3.UP), elbow)
