class_name Cars
extends RefCounted
## The cars you can own. Numbers are before upgrades.
##   power: watts at the wheels, top: km/h, grip and grip_fast: sideways hold when slow and per m/s,
##   steer: how quick the wheel is, nitro: seconds in a full tank, dirt: grip left off the road.

const ORDER := ["sedan", "angkot", "hachi", "suv", "sport", "gt", "hyper"]
const LIST := {
	"sedan": {"name": "HARIAN", "about": "Your everyday sedan. Honest, light, a little slow.", "price": 0, "color": Color(0.78, 0.79, 0.80),
		"power": 275000.0, "mass": 1250.0, "top": 260.0, "grip": 24.0, "grip_fast": 0.46, "steer": 1.0, "brakes": 1.0, "nitro": 3.0, "dirt": 0.50, "seat": 0.12, "turbo": 0.0},
	"angkot": {"name": "ANGKOT TURBO", "about": "A minibus with a secret. Huge nitro tank, wobbly in bends.", "price": 9000000, "color": Color(0.90, 0.72, 0.06),
		"power": 320000.0, "mass": 1150.0, "top": 268.0, "grip": 22.0, "grip_fast": 0.44, "steer": 1.12, "brakes": 0.9, "nitro": 6.5, "dirt": 0.55, "seat": 0.42, "turbo": 1.0},
	"hachi": {"name": "HACHIROKU", "about": "AE86, white over black. Weighs nothing and turns like a thought.", "price": 16000000, "color": Color(0.86, 0.86, 0.84),
		"power": 245000.0, "mass": 940.0, "top": 275.0, "grip": 25.5, "grip_fast": 0.50, "steer": 1.30, "brakes": 1.05, "nitro": 3.6, "dirt": 0.48, "seat": 0.0, "turbo": 0.0},
	"suv": {"name": "RIMBA", "about": "Does not care where the road ends. Overtake on the dirt.", "price": 24000000, "color": Color(0.10, 0.22, 0.14),
		"power": 430000.0, "mass": 1750.0, "top": 280.0, "grip": 23.0, "grip_fast": 0.47, "steer": 0.92, "brakes": 1.0, "nitro": 4.0, "dirt": 0.92, "seat": 0.36, "turbo": 0.45},
	"sport": {"name": "KILAT", "about": "Old-school racer. Light, eager, very sharp steering.", "price": 48000000, "color": Color(0.80, 0.05, 0.06),
		"power": 410000.0, "mass": 1180.0, "top": 305.0, "grip": 27.0, "grip_fast": 0.50, "steer": 1.18, "brakes": 1.1, "nitro": 4.0, "dirt": 0.45, "seat": 0.0, "turbo": 0.0},
	"gt": {"name": "SAMUDRA GT", "about": "Fast, calm and planted. Good at everything.", "price": 95000000, "color": Color(0.02, 0.24, 0.72),
		"power": 520000.0, "mass": 1420.0, "top": 335.0, "grip": 28.0, "grip_fast": 0.54, "steer": 1.05, "brakes": 1.15, "nitro": 4.5, "dirt": 0.50, "seat": 0.0, "turbo": 0.6},
	"hyper": {"name": "GARUDA", "about": "The fastest thing between Sabang and Merauke.", "price": 220000000, "color": Color(0.95, 0.42, 0.02),
		"power": 850000.0, "mass": 1380.0, "top": 390.0, "grip": 31.0, "grip_fast": 0.64, "steer": 1.12, "brakes": 1.3, "nitro": 5.0, "dirt": 0.42, "seat": 0.0, "turbo": 0.35},
}

const UPGRADES := ["engine", "tyres", "nitro", "brakes"]
const UPGRADE_NAMES := {"engine": "Engine", "tyres": "Tyres", "nitro": "Nitro", "brakes": "Brakes"}
const MOST_LEVELS := 3


## Everything PlayerCar needs, with upgrades worked in.
static func stats(id: String, levels: Dictionary) -> Dictionary:
	var out: Dictionary = LIST[id].duplicate()
	var engine: int = levels.get("engine", 0)
	var tyres: int = levels.get("tyres", 0)
	var tank: int = levels.get("nitro", 0)
	out.power *= 1.0 + 0.09 * engine
	out.top *= 1.0 + 0.025 * engine
	out.grip *= 1.0 + 0.06 * tyres
	out.grip_fast *= 1.0 + 0.06 * tyres
	out.steer *= 1.0 + 0.04 * tyres
	out.nitro *= 1.0 + 0.22 * tank
	out.nitro_power = 230000.0 + out.power * 0.40 * (1.0 + 0.12 * tank)
	out.brakes *= 1.0 + 0.10 * levels.get("brakes", 0)
	return out


static func upgrade_price(id: String, level: int) -> int:
	var base := maxf(LIST[id].price, 12000000.0)
	return roundi(base * [0.12, 0.20, 0.32][clampi(level, 0, 2)] / 100000.0) * 100000


## 0 to 1 for the bars in the garage.
static func bars(values: Dictionary) -> Dictionary:
	return {
		"Top speed": inverse_lerp(215.0, 425.0, values.top),
		"Acceleration": inverse_lerp(120.0, 800.0, values.power / values.mass),
		"Grip": inverse_lerp(16.0, 38.0, values.grip),
		"Steering": inverse_lerp(0.75, 1.40, values.steer),
		"Nitro": inverse_lerp(1.0, 11.0, values.nitro),
		"Brakes": inverse_lerp(0.6, 1.75, values.brakes),
		"Off-road": inverse_lerp(0.25, 1.0, values.dirt),
	}


static func money(amount: float) -> String:
	var digits := str(absi(roundi(amount)))
	var out := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += "."
		out += digits[i]
	return ("-Rp " if amount < 0 else "Rp ") + out
