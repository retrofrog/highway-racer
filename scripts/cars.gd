class_name Cars
extends RefCounted
## The cars. All of them are free to use and equally quick over a whole map: what one is good at, it pays for elsewhere.
## After changing a number, drive them all again: tests/balance.gd.
##   power: watts at the wheels, top: km/h, grip and grip_fast: sideways hold when slow and per m/s, steer: how quick
##   the wheel is, nitro: seconds in a full tank, tough: how little a crash costs, slim: how narrow a gap it fits through.

const ORDER := ["sedan", "angkot", "hachi", "suv", "sport", "gt", "hyper"]
const LIST := {
	"sedan": {"name": "HARIAN", "about": "The honest all-rounder. No weak side, no party trick.", "best": "EVERYTHING A BIT", "weak": "NOTHING MUCH", "color": Color(0.78, 0.79, 0.80),
		"power": 440000.0, "mass": 1300.0, "top": 331.0, "grip": 27.0, "grip_fast": 0.52, "steer": 1.08, "brakes": 1.12, "nitro": 4.5, "tough": 1.0, "seat": 0.12, "turbo": 0.0},
	"angkot": {"name": "ANGKOT TURBO", "about": "A minibus with a secret: twice the nitro of anybody else.", "best": "NITRO", "weak": "GRIP, BRAKES", "color": Color(0.90, 0.72, 0.06),
		"power": 400000.0, "mass": 1250.0, "top": 318.0, "grip": 24.5, "grip_fast": 0.47, "steer": 1.05, "brakes": 1.0, "nitro": 6.2, "tough": 1.0, "seat": 0.42, "turbo": 1.0},
	"hachi": {"name": "HACHIROKU", "about": "AE86, white over black. Weighs nothing and turns like a thought.", "best": "CORNERS, TIGHT GAPS", "weak": "TOP SPEED, CRASHES", "color": Color(0.86, 0.86, 0.84),
		"power": 352000.0, "mass": 960.0, "top": 321.0, "grip": 30.0, "grip_fast": 0.58, "steer": 1.32, "brakes": 1.15, "nitro": 4.0, "tough": 0.8, "seat": 0.0, "turbo": 0.0},
	"suv": {"name": "RIMBA", "about": "Two tonnes of confidence. Shrugs off crashes that stop the others.", "best": "CRASHES, POWER", "weak": "CORNERS, TIGHT GAPS", "color": Color(0.10, 0.22, 0.14),
		"power": 612000.0, "mass": 2000.0, "top": 326.0, "grip": 24.5, "grip_fast": 0.48, "steer": 0.95, "brakes": 1.1, "nitro": 5.0, "tough": 1.8, "seat": 0.36, "turbo": 0.45},
	"sport": {"name": "KILAT", "about": "Old-school racer. Jumps out of every corner, small tank.", "best": "ACCELERATION", "weak": "NITRO, CRASHES", "color": Color(0.80, 0.05, 0.06),
		"power": 556000.0, "mass": 1180.0, "top": 332.0, "grip": 27.5, "grip_fast": 0.52, "steer": 1.18, "brakes": 1.1, "nitro": 3.2, "tough": 0.85, "seat": 0.0, "turbo": 0.0},
	"gt": {"name": "SAMUDRA GT", "about": "Calm and planted. Brakes later than anybody dares.", "best": "BRAKES, FAST BENDS", "weak": "STEERING, NITRO", "color": Color(0.02, 0.24, 0.72),
		"power": 512000.0, "mass": 1450.0, "top": 337.0, "grip": 28.5, "grip_fast": 0.56, "steer": 1.0, "brakes": 1.3, "nitro": 3.8, "tough": 1.05, "seat": 0.0, "turbo": 0.6},
	"hyper": {"name": "GARUDA", "about": "The fastest in a straight line, and nervous everywhere else.", "best": "TOP SPEED", "weak": "GRIP, NITRO", "color": Color(0.95, 0.42, 0.02),
		"power": 568000.0, "mass": 1450.0, "top": 356.0, "grip": 25.0, "grip_fast": 0.49, "steer": 1.0, "brakes": 1.05, "nitro": 3.4, "tough": 0.9, "seat": 0.0, "turbo": 0.35},
}


## Everything PlayerCar needs.
static func stats(id: String) -> Dictionary:
	var out: Dictionary = LIST[id].duplicate()
	out.nitro_power = 230000.0 + out.power * 0.40
	return out


## 0 to 1 for the bars in the garage.
static func bars(id: String) -> Dictionary:
	var values: Dictionary = LIST[id]
	return {
		"Top speed": inverse_lerp(300.0, 362.0, values.top),
		"Acceleration": inverse_lerp(240.0, 480.0, values.power / values.mass),
		"Corners": inverse_lerp(22.0, 31.0, values.grip),
		"Steering": inverse_lerp(0.85, 1.36, values.steer),
		"Brakes": inverse_lerp(0.85, 1.34, values.brakes),
		"Nitro": inverse_lerp(1.5, 8.4, values.nitro),
		"Strength": inverse_lerp(0.55, 1.9, values.tough),
	}
