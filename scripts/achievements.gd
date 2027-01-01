class_name Achievements
extends RefCounted
## Things to be proud of. Saved next to the career, so tests never touch yours. Game tells it what happens.

## Name, what to do, and how much of it.
const LIST := {
	"first": ["FIRST RUN", "Finish any highway", 1],
	"trip": ["ROAD TRIP", "Finish every highway", 14],
	"gold_1": ["GOLDEN", "Win a gold medal", 1],
	"gold_all": ["ALL THAT GLITTERS", "Win gold on every highway", 14],
	"clean": ["NOT A SCRATCH", "Finish a highway without a crash", 1],
	"clean_hard": ["ICE IN THE VEINS", "Finish Alpine Run without a crash", 1],
	"near_100": ["CLOSE SHAVE", "100 near misses", 100],
	"near_1000": ["NERVES OF STEEL", "1000 near misses", 1000],
	"combo_10": ["ON A ROLL", "A combo of 10 near misses", 10],
	"combo_20": ["UNTOUCHABLE", "A combo of 20 near misses", 20],
	"thread_1": ["THREAD THE NEEDLE", "Pass between two vehicles at once", 1],
	"thread_50": ["NEEDLEWORK", "Thread the needle 50 times", 50],
	"wrong_way": ["AGAINST THE FLOW", "Drive 3 km on the wrong side", 3],
	"speed_360": ["FLAT OUT", "Reach 360 km/h", 360],
	"ghost": ["BEAT YOURSELF", "Finish ahead of your own ghost", 1],
	"friend": ["NO HARD FEELINGS", "Finish ahead of a friend's ghost", 1],
	"cars": ["TEST DRIVER", "Finish a highway with every car", 7],
	"angkot": ["LAST STOP", "Win gold with the Angkot Turbo", 1],
	"endless_10": ["LONG HAUL", "Drive 10 km in one endless run", 10],
	"endless_25": ["NEVER ENDING", "Drive 25 km in one endless run", 25],
	"dirt": ["DIRTY TYRES", "Drive 5 km through the dirt", 5],
	"storm": ["STORM CHASER", "Finish a highway in the rain", 1],
	"two": ["GOOD COMPANY", "Finish a race for two players", 1],
	"far": ["FREQUENT DRIVER", "Drive 500 km", 500],
}

var done := {}                   # id -> true
var progress := {}               # id -> how much so far
var seen := {}                   # id -> {what: true}, for those that count different things.
var fresh: Array[String] = []    # Just earned, for the message on screen.
var _path := ""


func _init() -> void:
	_path = Career.path.get_basename() + "_achievements.cfg"
	var file := ConfigFile.new()
	if file.load(_path) != OK:
		return
	for id: String in LIST:
		done[id] = file.get_value("done", id, false) is bool and file.get_value("done", id, false)
		var so_far: Variant = file.get_value("progress", id, 0.0)
		progress[id] = float(so_far) if (so_far is float or so_far is int) and is_finite(so_far) else 0.0
		var things: Variant = file.get_value("seen", id, {})
		seen[id] = things if things is Dictionary else {}


func save() -> void:
	var file := ConfigFile.new()
	for id: String in LIST:
		if done.get(id, false):
			file.set_value("done", id, true)
		if progress.get(id, 0.0) > 0.0:
			file.set_value("progress", id, progress[id])
		if not seen.get(id, {}).is_empty():
			file.set_value("seen", id, seen[id])
	var error := file.save(_path)
	if error != OK:
		push_warning("Could not save the achievements: %s" % error_string(error))


func count() -> int:
	return LIST.keys().filter(func(id: String) -> bool: return done.get(id, false)).size()


## More of something that adds up over all drives.
func add(id: String, amount := 1.0) -> void:
	reach(id, progress.get(id, 0.0) + amount)


## The best so far of something done in one go.
func reach(id: String, value: float) -> void:
	if done.get(id, false):
		return
	progress[id] = maxf(progress.get(id, 0.0), value)
	if progress[id] >= LIST[id][2]:
		progress[id] = float(LIST[id][2])
		done[id] = true
		fresh.append(id)
		save()


## One of several different things, each of which counts once.
func mark(id: String, what: String) -> void:
	var things: Dictionary = seen.get(id, {})
	things[what] = true
	seen[id] = things
	reach(id, things.size())
