class_name Ghost
extends RefCounted
## A recording of a drive over one map: where the car was ten times a second. Your fastest one with the
## same car drives along with you,
## and you can send it to a friend as a file.

const EVERY := 0.1               # Seconds between two samples.
const PARTS := 5                 # Numbers per sample: distance, x, direction, speed, and 1 for nitro plus 2 for brakes.
const VERSION := 2
const MOST_BYTES := 3000000

static var own_folder := ""      # Empty: "ghosts" next to the game. Tests use another one.

var who := ""                    # Name of a friend. Empty for your own.
var map := ""
var car := "sedan"
var time := 0.0                  # Seconds to the finish.
var length := 0.0                # Of the route when it was driven. A route that has changed makes it useless.
var samples := PackedFloat32Array()
var _before := PackedFloat32Array()
var _before_at := 0.0


## Called every step with the time at which the car was there. Samples lie exactly EVERY apart, also when frames do not.
func record(now: float, distance: float, player: PlayerCar) -> void:
	var here := PackedFloat32Array([distance, player.position.x, player.rotation.y, player.speed, (1.0 if player.nitro_on else 0.0) + (2.0 if player.braking > 0.0 else 0.0)])
	if _before.is_empty():
		_before = here
		_before_at = now
	while count() * EVERY <= now + 0.00001:
		var part := clampf((count() * EVERY - _before_at) / maxf(now - _before_at, 0.00001), 0.0, 1.0)
		var sample := here.duplicate()
		for k in 4:
			sample[k] = lerpf(_before[k], here[k], part)
		samples.append_array(sample)
	_before = here
	_before_at = now


## The last moment, which is hardly ever a whole tenth.
func finish(now: float, distance: float, player: PlayerCar) -> void:
	record(now, distance, player)
	time = now
	if count() * EVERY - now > EVERY * 0.01:
		var left := count() * EVERY - now
		samples.append_array([distance + player.speed * left, player.position.x, player.rotation.y, player.speed, 0.0])


func count() -> int:
	return samples.size() / PARTS


## Distance, x, direction, speed and flags at a moment of the drive. A curve through the samples that also has the
## recorded speed in each of them, so nothing jerks.
func at(now: float) -> PackedFloat32Array:
	var spot := clampf(now / EVERY, 0.0, count() - 1.0)
	var i := mini(floori(spot), count() - 2)
	var u := spot - i
	var a := i * PARTS
	var b := a + PARTS
	var before := maxi(a - PARTS, 0)
	var after := mini(b + PARTS, (count() - 1) * PARTS)
	var here := samples.slice(a, b)
	here[0] = cubic_interpolate(samples[a], samples[b], samples[before], samples[after], u) if i == 0 or i >= count() - 3 else _curve(samples[a], samples[b], samples[a + 3] * EVERY, samples[b + 3] * EVERY, u)
	here[1] = cubic_interpolate(samples[a + 1], samples[b + 1], samples[before + 1], samples[after + 1], u)
	here[2] = cubic_interpolate(samples[a + 2], samples[b + 2], samples[before + 2], samples[after + 2], u)
	here[3] = lerpf(samples[a + 3], samples[b + 3], u)
	return here


## From one value to the next, with a given slope at both ends.
static func _curve(from: float, to: float, slope_from: float, slope_to: float, u: float) -> float:
	# A crash or a push can make the speed and the way travelled disagree; then a straight line is the honest one.
	if absf((slope_from + slope_to) / 2.0 - (to - from)) > 0.8:
		return lerpf(from, to, u)
	var u2 := u * u
	var u3 := u2 * u
	return (2.0 * u3 - 3.0 * u2 + 1.0) * from + (u3 - 2.0 * u2 + u) * slope_from + (3.0 * u2 - 2.0 * u3) * to + (u3 - u2) * slope_to


## Recordings of version 1 took each sample up to one frame late, which looked like a shaking car. The speeds in them
## are right, so the way is rebuilt from those and only slowly pulled towards the recorded places.
func _steady() -> void:
	var n := count()
	var drift := PackedFloat32Array()
	var way := 0.0
	var gone := PackedFloat32Array([0.0])
	drift.append(samples[0])
	for i in range(1, n):
		way += (samples[(i - 1) * PARTS + 3] + samples[i * PARTS + 3]) / 2.0 * EVERY
		gone.append(way)
		drift.append(samples[i * PARTS] - way)
	for i in n:
		var sum := 0.0
		var weight := 0.0
		for k in range(maxi(0, i - 8), mini(n, i + 9)):
			var w := exp(-(k - i) * (k - i) / 18.0)
			sum += drift[k] * w
			weight += w
		samples[i * PARTS] = gone[i] + sum / weight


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


## Each car has its own: a Hachiroku is not chased by what a Garuda did.
static func _path(id: String, car_: String) -> String:
	return folder().path_join("%s_%s.ghost" % [id, car_])


static func forget_all() -> void:
	for file in DirAccess.get_files_at(folder()) if DirAccess.dir_exists_absolute(folder()) else PackedStringArray():
		DirAccess.remove_absolute(folder().path_join(file))
	DirAccess.remove_absolute(folder())


func save() -> void:
	DirAccess.make_dir_recursive_absolute(folder())
	_write(_path(map, car))


func _write(path: String) -> bool:
	var file := FileAccess.open_compressed(path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save the ghost: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_var({"version": VERSION, "road": Maps.road_of(map), "map": map, "car": car, "time": time, "length": length, "samples": samples, "who": who})
	return true


## The ghost of a map, or null if there is none that fits the road.
static func load_for(id: String, route_length: float, car_: String) -> Ghost:
	var ghost := _read(_path(id, car_))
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
	var path := folder_.path_join("%s_%s_%s_%d-%04.1f.ghost" % [who.replace(" ", "_") if who != "" else "GHOST", map, car, int(time) / 60, fmod(time, 60.0)])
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
	if not saved is Dictionary or not saved.get("version") in [1, VERSION]:
		return null
	for field: Array in [["map", TYPE_STRING], ["car", TYPE_STRING], ["time", TYPE_FLOAT], ["length", TYPE_FLOAT], ["samples", TYPE_PACKED_FLOAT32_ARRAY]]:
		if typeof(saved.get(field[0])) != field[1]:
			return null
	if saved.get("road") != Maps.road_of(saved.map):
		return null
	var ghost := Ghost.new()
	ghost.map = saved.map
	ghost.car = saved.car
	ghost.time = saved.time
	ghost.length = saved.length
	ghost.samples = saved.samples
	ghost.who = _clean(saved.who) if saved.get("who") is String else ""
	if not ghost._makes_sense():
		return null
	if saved.version == 1:
		ghost._steady()
	return ghost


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
