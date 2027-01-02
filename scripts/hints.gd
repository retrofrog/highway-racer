class_name Hints
extends RefCounted
## Short tips in your first drives, each at the moment it is useful, and each only once. Off under Settings.

## What it says, with the key where %s stands, and which key that is.
const LIST := {
	"close": ["Pass other cars closely: near misses fill your nitro", ""],
	"nitro": ["%s: nitro", "SHIFT"],
	"horn": ["%s: horn. Drivers ahead make room", "H"],
	"brake": ["A red sign means: brake for this bend", ""],
	"draft": ["Stay close behind a car: its slipstream pulls you along", ""],
	"dirt": ["Dirt slows you down, but it never crashes you", ""],
	"middle": ["The land in the middle is rough: only for emergencies", ""],
	"wrong": ["Against the traffic your nitro fills by itself", ""],
	"look": ["%s: look around.   %s: other camera", "RMB", "C"],
}
const SHOWN := 3.6               # Seconds on screen.
const PAUSE := 5.0               # And nothing for this long after it.

static var on := true

var seen := {}
var _wait := 4.0                 # Not in the first seconds of a drive.


func _init() -> void:
	var file := ConfigFile.new()
	file.load(GameAudio.settings_path)
	on = bool(file.get_value("hints", "on", true))
	var list: Variant = file.get_value("hints", "seen", [])
	if list is Array:
		for id: Variant in list:
			seen[id] = true


static func save(on_now: bool, seen_now: Array) -> void:
	var file := ConfigFile.new()
	file.load(GameAudio.settings_path)
	file.set_value("hints", "on", on_now)
	file.set_value("hints", "seen", seen_now)
	file.save(GameAudio.settings_path)


func start() -> void:
	_wait = 4.0


func pass_time(delta: float) -> void:
	_wait -= delta


## The text if this tip should be shown now, or nothing.
func ask(id: String) -> String:
	if not on or _wait > 0.0 or seen.has(id):
		return ""
	seen[id] = true
	_wait = SHOWN + PAUSE
	save(on, seen.keys())
	var tip: Array = LIST[id]
	var keys := tip.slice(1).filter(func(key: String) -> bool: return key != "").map(func(key: String) -> String: return Controls.key_name(key))
	return tip[0] % keys if not keys.is_empty() else tip[0]
