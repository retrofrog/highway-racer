class_name Ghost
extends RefCounted
## A recording of a drive over one map: where the car was ten times a second. Your fastest one drives along with you,
## and you can send it to a friend as a file.

const EVERY := 0.1               # Seconds between two samples.
const PARTS := 5                 # Numbers per sample: distance, x, direction, speed, and 1 for nitro plus 2 for brakes.
const VERSION := 1
const MOST_BYTES := 3000000

static var own_folder := ""      # Empty: "ghosts" next to the game. Tests use another one.

var who := ""                    # Name of a friend. Empty for your own.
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
	_write(_path(map))


func _write(path: String) -> bool:
	var file := FileAccess.open_compressed(path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save the ghost: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_var({"version": VERSION, "map": map, "car": car, "time": time, "length": length, "samples": samples, "who": who})
	return true


## The ghost of a map, or null if there is none that fits the road.
static func load_for(id: String, route_length: float) -> Ghost:
	var ghost := _read(_path(id))
	return ghost if ghost and ghost.map == id and is_equal_approx(ghost.length, route_length) else null


## Ghosts that friends sent you: every file in the folder "ghosts" that fits this map, the fastest first.
static func friends(id: String, route_length: float) -> Array[Ghost]:
	var found: Array[Ghost] = []
	if not DirAccess.dir_exists_absolute(shared_folder()):
		return found
	for file in DirAccess.get_files_at(shared_folder()):
		if file.get_extension().to_lower() != "ghost":
			continue
		var ghost := _read(shared_folder().path_join(file))
		if ghost and ghost.map == id and is_equal_approx(ghost.length, route_length):
			if ghost.who == "":
				ghost.who = _clean(file.get_basename())
			found.append(ghost)
	found.sort_custom(func(a: Ghost, b: Ghost) -> bool: return a.time < b.time)
	return found


## "ghosts" next to the game, like "my_music".
static func shared_folder() -> String:
	return own_folder if own_folder != "" else Music.folder().get_base_dir().path_join("ghosts")


static func _clean(text: String) -> String:
	var out := ""
	for letter in text.to_upper():
		out += letter if letter.to_utf8_buffer().size() == 1 and (letter.is_valid_identifier() or letter.is_valid_int() or letter == " ") else " "
	return " ".join(out.replace("_", " ").split(" ", false)).left(12).strip_edges()


## Writes a copy with your name on it, ready to send. Returns where it is.
func share(name_: String) -> String:
	var folder_ := shared_folder().path_join("send_these")
	DirAccess.make_dir_recursive_absolute(folder_)
	who = _clean(name_)
	var path := folder_.path_join("%s_%s_%d-%04.1f.ghost" % [who.replace(" ", "_") if who != "" else "GHOST", map, int(time) / 60, fmod(time, 60.0)])
	return path if _write(path) else ""


## These files come from other people, so nothing in them is trusted: a wrong one is left out.
static func _read(path: String) -> Ghost:
	if not FileAccess.file_exists(path):
		return null
	var raw := FileAccess.open(path, FileAccess.READ)
	if raw == null or raw.get_length() < 32 or raw.get_length() > MOST_BYTES or raw.get_buffer(4) != "GCPF".to_ascii_buffer():
		return null
	raw.close()
	var file := FileAccess.open_compressed(path, FileAccess.READ)
	if file == null or file.get_length() > MOST_BYTES * 4:
		return null
	var saved: Variant = file.get_var()
	if not saved is Dictionary or saved.get("version") != VERSION:
		return null
	for field: Array in [["map", TYPE_STRING], ["car", TYPE_STRING], ["time", TYPE_FLOAT], ["length", TYPE_FLOAT], ["samples", TYPE_PACKED_FLOAT32_ARRAY]]:
		if typeof(saved.get(field[0])) != field[1]:
			return null
	var ghost := Ghost.new()
	ghost.map = saved.map
	ghost.car = saved.car
	ghost.time = saved.time
	ghost.length = saved.length
	ghost.samples = saved.samples
	ghost.who = _clean(saved.who) if saved.get("who") is String else ""
	return ghost if ghost._makes_sense() else null


func _makes_sense() -> bool:
	if not Cars.LIST.has(car) or not is_finite(time) or time <= 0.0 or time > 3600.0 or not is_finite(length):
		return false
	if samples.size() % PARTS != 0 or count() < 2 or absf(count() * EVERY - time) > 1.0:
		return false
	var before := -1.0
	for i in count():
		for part in PARTS:
			if not is_finite(samples[i * PARTS + part]):
				return false
		var spot := samples[i * PARTS]
		if spot < before - 15.0 or spot < -100.0 or spot > length + 100.0 or absf(samples[i * PARTS + 1]) > 20.0:
			return false
		before = spot
	return true
