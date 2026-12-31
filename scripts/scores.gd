class_name Scores
extends RefCounted
## Best results, saved on this computer.

static var path := "user://scores.cfg"

var journey_time := 0.0          # Seconds from Royal Plaza to Krian. 0 = not finished yet.
var endless_distance := 0.0      # Metres.
var near_misses := 0             # Most in one endless run.


func _init() -> void:
	var file := ConfigFile.new()
	file.load(path)              # A missing file just means no scores yet.
	journey_time = float(file.get_value("best", "royal_plaza_krian_time", 0.0))
	endless_distance = float(file.get_value("best", "endless_distance", 0.0))
	near_misses = int(file.get_value("best", "near_misses", 0))


## Each returns true for a new record.
func add_journey(time: float) -> bool:
	if journey_time > 0.0 and time >= journey_time:
		return false
	journey_time = time
	_save()
	return true


func add_endless(distance: float, misses: int) -> bool:
	var record := distance > endless_distance
	endless_distance = maxf(endless_distance, distance)
	if record or misses > near_misses:
		near_misses = maxi(near_misses, misses)
		_save()
	return record


func _save() -> void:
	var file := ConfigFile.new()
	file.set_value("best", "royal_plaza_krian_time", journey_time)
	file.set_value("best", "endless_distance", endless_distance)
	file.set_value("best", "near_misses", near_misses)
	var error := file.save(path)
	if error != OK:
		push_warning("Could not save scores: %s" % error_string(error))


static func clock(seconds: float) -> String:
	return "%d:%04.1f" % [int(seconds) / 60, fmod(floorf(seconds * 10.0) / 10.0, 60.0)]
