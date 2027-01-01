class_name Ghost
extends RefCounted
## A recording of a drive over one map: where the car was ten times a second. Your fastest one drives along with you.

const EVERY := 0.1               # Seconds between two samples.
const PARTS := 5                 # Numbers per sample: distance, x, direction, speed, and 1 for nitro plus 2 for brakes.
const VERSION := 1

var map := ""
var car := "sedan"
var time := 0.0                  # Seconds to the finish.
var length := 0.0                # Of the route when it was driven. A route that has changed makes it useless.
var samples := PackedFloat32Array()


## Called every step; keeps a sample whenever it is time for one.
func record(now: float, distance: float, player: PlayerCar) -> void:
	if now + 0.0001 >= count() * EVERY:
		samples.append_array([distance, player.position.x, player.rotation.y, player.speed, (1.0 if player.nitro_on else 0.0) + (2.0 if player.braking > 0.0 else 0.0)])


func count() -> int:
	return samples.size() / PARTS


## Distance, x, direction, speed and flags at a moment of the drive.
func at(now: float) -> PackedFloat32Array:
	var spot := clampf(now / EVERY, 0.0, count() - 1.0)
	var i := mini(floori(spot), count() - 2)
	var here := samples.slice(i * PARTS, (i + 1) * PARTS)
	for part in 4:
		here[part] = lerpf(here[part], samples[(i + 1) * PARTS + part], spot - i)
	return here


## When it came past a spot on the road.
func time_at(distance: float) -> float:
	var low := 0
	var high := count() - 1
	while high - low > 1:
		var middle := (low + high) / 2
		if samples[middle * PARTS] < distance:
			low = middle
		else:
			high = middle
	var from := samples[low * PARTS]
	var to := samples[high * PARTS]
	return minf(time, (low + clampf((distance - from) / maxf(to - from, 0.01), 0.0, 1.0)) * EVERY)


## Next to the career, so whoever uses another career file has other ghosts.
static func folder() -> String:
	return Career.path.get_basename() + "_ghosts"


static func _path(id: String) -> String:
	return folder().path_join(id + ".ghost")


static func forget_all() -> void:
	for file in DirAccess.get_files_at(folder()) if DirAccess.dir_exists_absolute(folder()) else PackedStringArray():
		DirAccess.remove_absolute(folder().path_join(file))
	DirAccess.remove_absolute(folder())


func save() -> void:
	DirAccess.make_dir_recursive_absolute(folder())
	var file := FileAccess.open_compressed(_path(map), FileAccess.WRITE)
	if file == null:
		push_warning("Could not save the ghost: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_var({"version": VERSION, "map": map, "car": car, "time": time, "length": length, "samples": samples})


## The ghost of a map, or null if there is none that fits the road.
static func load_for(id: String, route_length: float) -> Ghost:
	if not FileAccess.file_exists(_path(id)):
		return null
	var file := FileAccess.open_compressed(_path(id), FileAccess.READ)
	var saved: Variant = file.get_var() if file else null
	if not saved is Dictionary or saved.get("version") != VERSION or not is_equal_approx(saved.length, route_length) or saved.samples.size() < 2 * PARTS or not Cars.LIST.has(saved.car):
		return null
	var ghost := Ghost.new()
	ghost.map = id
	ghost.car = saved.car
	ghost.time = saved.time
	ghost.length = saved.length
	ghost.samples = saved.samples
	return ghost
