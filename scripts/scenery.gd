class_name Scenery
extends Node3D
## Time of day and weather for each map: sky, sun, fog in banks, wet roads, lit windows, headlights, lightning
## and what falls from the sky ("weather": kind and strength, see Weather.KINDS).

const THEMES := {
	"sore": {"top": Color(0.20, 0.40, 0.70), "middle": Color(0.55, 0.66, 0.78), "horizon": Color(0.93, 0.80, 0.62), "glow": Color(1.0, 0.62, 0.30),
		"sun": Vector2(-26, -72), "light": Color(1, 0.88, 0.70), "energy": 1.7, "fog": Color(0.74, 0.68, 0.60), "haze": 0.0021, "wet": 0.62, "clouds": 0.5},
	"pagi": {"banks": 0.6, "top": Color(0.24, 0.48, 0.80), "middle": Color(0.62, 0.76, 0.88), "horizon": Color(0.95, 0.90, 0.80), "glow": Color(1.0, 0.85, 0.55),
		"sun": Vector2(-34, 40), "light": Color(1, 0.94, 0.82), "energy": 1.9, "fog": Color(0.80, 0.86, 0.90), "haze": 0.0030, "wet": 0.30, "clouds": 0.42},
	"fajar": {"top": Color(0.16, 0.26, 0.54), "middle": Color(0.72, 0.56, 0.62), "horizon": Color(1.0, 0.74, 0.46), "glow": Color(1.0, 0.66, 0.34),
		"sun": Vector2(-13, 62), "light": Color(1, 0.78, 0.55), "energy": 1.6, "fog": Color(0.84, 0.68, 0.60), "haze": 0.0026, "wet": 0.40, "clouds": 0.40,
		"cloud_dark": Color(0.46, 0.36, 0.48), "cloud_light": Color(1.0, 0.74, 0.58), "windows": 0.6, "lamps": 0.3, "beams": 2.0},
	"siang": {"top": Color(0.06, 0.32, 0.78), "middle": Color(0.30, 0.62, 0.92), "horizon": Color(0.78, 0.90, 0.96), "glow": Color(1.0, 0.95, 0.80),
		"sun": Vector2(-62, -30), "light": Color(1, 0.98, 0.93), "energy": 2.2, "fog": Color(0.74, 0.86, 0.94), "haze": 0.0013, "wet": 0.10, "clouds": 0.34},
	"senja": {"top": Color(0.10, 0.12, 0.34), "middle": Color(0.60, 0.28, 0.46), "horizon": Color(1.0, 0.50, 0.24), "glow": Color(1.0, 0.45, 0.20),
		"sun": Vector2(-9, -75), "light": Color(1, 0.62, 0.38), "energy": 1.5, "fog": Color(0.66, 0.38, 0.34), "haze": 0.0024, "wet": 0.75, "clouds": 0.62,
		"cloud_dark": Color(0.36, 0.22, 0.38), "cloud_light": Color(1.0, 0.56, 0.40), "windows": 0.9, "lamps": 0.5, "beams": 3.0},
	"malam": {"top": Color(0.010, 0.014, 0.040), "middle": Color(0.030, 0.034, 0.075), "horizon": Color(0.26, 0.17, 0.16), "glow": Color(0.10, 0.12, 0.20),
		"sun": Vector2(-50, 130), "light": Color(0.55, 0.65, 1.0), "energy": 0.30, "fog": Color(0.085, 0.072, 0.095), "haze": 0.0032, "wet": 0.92, "clouds": 0.40,
		"cloud_dark": Color(0.03, 0.03, 0.05), "cloud_light": Color(0.14, 0.11, 0.13), "windows": 1.5, "lamps": 2.6, "beams": 14.0, "stars": 0.9, "disc": 0.12, "ambient": Color(0.46, 0.48, 0.66)},
	"kabut": {"weather": ["rain", 0.7], "banks": 0.4, "sky_fog": 0.5, "top": Color(0.44, 0.50, 0.55), "middle": Color(0.60, 0.65, 0.68), "horizon": Color(0.72, 0.75, 0.76), "glow": Color(0.3, 0.3, 0.3),
		"sun": Vector2(-55, -20), "light": Color(0.86, 0.92, 1.0), "energy": 0.65, "fog": Color(0.68, 0.72, 0.74), "haze": 0.0048, "wet": 1.0, "clouds": 0.95,
		"cloud_dark": Color(0.46, 0.50, 0.54), "cloud_light": Color(0.70, 0.73, 0.75), "windows": 1.0, "lamps": 0.7, "beams": 4.0, "disc": 0.0},
	"badai": {"weather": ["rain", 1.0], "lightning": true, "top": Color(0.012, 0.014, 0.024), "middle": Color(0.030, 0.034, 0.050), "horizon": Color(0.11, 0.095, 0.10), "glow": Color(0.05, 0.06, 0.09),
		"sun": Vector2(-50, 130), "light": Color(0.50, 0.60, 0.95), "energy": 0.24, "fog": Color(0.070, 0.072, 0.090), "haze": 0.0039, "wet": 1.0, "clouds": 0.95,
		"cloud_dark": Color(0.02, 0.02, 0.03), "cloud_light": Color(0.10, 0.09, 0.11), "windows": 1.5, "lamps": 2.8, "beams": 15.0, "stars": 0.0, "disc": 0.0, "ambient": Color(0.44, 0.47, 0.62)},
	"sakura": {"weather": ["petals", 1.0], "top": Color(0.36, 0.44, 0.70), "middle": Color(0.90, 0.72, 0.74), "horizon": Color(1.0, 0.90, 0.80), "glow": Color(1.0, 0.62, 0.50),
		"sun": Vector2(-32, 52), "light": Color(1, 0.90, 0.84), "energy": 1.9, "fog": Color(0.96, 0.82, 0.80), "haze": 0.0011, "wet": 0.10, "clouds": 0.48, "cloud_dark": Color(0.80, 0.62, 0.70), "cloud_light": Color(1.0, 0.93, 0.88)},
	"canyon": {"weather": ["sand", 0.6], "top": Color(0.50, 0.34, 0.36), "middle": Color(0.96, 0.66, 0.42), "horizon": Color(1.0, 0.86, 0.58), "glow": Color(1.0, 0.72, 0.36),
		"sun": Vector2(-16, 14), "light": Color(1, 0.82, 0.60), "energy": 2.0, "fog": Color(0.96, 0.72, 0.50), "haze": 0.0016, "wet": 0.0, "clouds": 0.26, "cloud_dark": Color(0.80, 0.46, 0.36), "cloud_light": Color(1.0, 0.86, 0.66)},
	"pines": {"banks": 1.0, "sky_fog": 0.55, "disc": 0.35, "lights": true, "top": Color(0.42, 0.50, 0.50), "middle": Color(0.62, 0.69, 0.64), "horizon": Color(0.80, 0.84, 0.76), "glow": Color(1.0, 0.90, 0.56),
		"sun": Vector2(-30, -48), "light": Color(1, 0.95, 0.76), "energy": 1.15, "fog": Color(0.70, 0.76, 0.70), "haze": 0.0030, "wet": 0.45, "clouds": 0.85, "cloud_dark": Color(0.50, 0.58, 0.48), "cloud_light": Color(0.96, 0.95, 0.78)},
	"fjord": {"weather": ["rain", 0.4], "disc": 0.5, "lights": true, "top": Color(0.26, 0.38, 0.50), "middle": Color(0.58, 0.70, 0.76), "horizon": Color(0.92, 0.93, 0.86), "glow": Color(1.0, 0.94, 0.78),
		"sun": Vector2(-40, 34), "light": Color(1, 0.97, 0.90), "energy": 1.4, "fog": Color(0.76, 0.85, 0.88), "haze": 0.0020, "wet": 0.85, "clouds": 0.80, "cloud_dark": Color(0.58, 0.66, 0.72), "cloud_light": Color(1.0, 0.99, 0.95)},
	"savanna": {"top": Color(0.20, 0.46, 0.72), "middle": Color(0.72, 0.82, 0.80), "horizon": Color(1.0, 0.91, 0.66), "glow": Color(1.0, 0.86, 0.50),
		"sun": Vector2(-28, -36), "light": Color(1, 0.91, 0.70), "energy": 2.0, "fog": Color(0.94, 0.86, 0.68), "haze": 0.0010, "wet": 0.0, "clouds": 0.38, "cloud_dark": Color(0.74, 0.68, 0.62), "cloud_light": Color(1.0, 0.97, 0.88)},
	"alpine": {"top": Color(0.10, 0.34, 0.72), "middle": Color(0.44, 0.68, 0.90), "horizon": Color(0.86, 0.93, 0.96), "glow": Color(1.0, 0.96, 0.84),
		"sun": Vector2(-46, 46), "light": Color(1, 0.98, 0.94), "energy": 2.1, "fog": Color(0.76, 0.86, 0.94), "haze": 0.0010, "wet": 0.08, "clouds": 0.42, "cloud_dark": Color(0.60, 0.68, 0.80), "cloud_light": Color(1.0, 1.0, 1.0)},
	"snow": {"weather": ["snow", 1.0], "disc": 0.2, "lights": true, "top": Color(0.42, 0.52, 0.68), "middle": Color(0.66, 0.74, 0.86), "horizon": Color(0.88, 0.92, 0.98), "glow": Color(1.0, 0.94, 0.88),
		"sun": Vector2(-24, -50), "light": Color(0.96, 0.96, 1.0), "energy": 1.1, "fog": Color(0.82, 0.89, 0.97), "haze": 0.0028, "wet": 0.34, "clouds": 0.85, "cloud_dark": Color(0.58, 0.64, 0.74), "cloud_light": Color(1.0, 1.0, 1.0)},
	"autumn": {"weather": ["leaves", 1.0], "top": Color(0.30, 0.42, 0.62), "middle": Color(0.86, 0.74, 0.60), "horizon": Color(1.0, 0.88, 0.66), "glow": Color(1.0, 0.70, 0.36),
		"sun": Vector2(-22, -40), "light": Color(1, 0.86, 0.66), "energy": 1.9, "fog": Color(0.94, 0.80, 0.62), "haze": 0.0014, "wet": 0.22, "clouds": 0.50, "cloud_dark": Color(0.68, 0.56, 0.54), "cloud_light": Color(1.0, 0.94, 0.82)},
	"tropic": {"top": Color(0.05, 0.38, 0.74), "middle": Color(0.34, 0.74, 0.90), "horizon": Color(0.88, 0.97, 0.94), "glow": Color(1.0, 0.95, 0.80),
		"sun": Vector2(-52, 40), "light": Color(1, 0.98, 0.90), "energy": 2.2, "fog": Color(0.78, 0.92, 0.94), "haze": 0.0009, "wet": 0.06, "clouds": 0.40, "cloud_dark": Color(0.66, 0.78, 0.86), "cloud_light": Color(1.0, 1.0, 0.99)},
	"lavender": {"top": Color(0.34, 0.38, 0.72), "middle": Color(0.78, 0.68, 0.84), "horizon": Color(1.0, 0.86, 0.80), "glow": Color(1.0, 0.68, 0.56),
		"sun": Vector2(-18, -32), "light": Color(1, 0.88, 0.80), "energy": 1.8, "fog": Color(0.90, 0.78, 0.86), "haze": 0.0011, "wet": 0.06, "clouds": 0.44, "cloud_dark": Color(0.68, 0.56, 0.76), "cloud_light": Color(1.0, 0.92, 0.92)},
	"salt": {"top": Color(0.22, 0.44, 0.70), "middle": Color(0.66, 0.80, 0.86), "horizon": Color(1.0, 0.88, 0.84), "glow": Color(1.0, 0.80, 0.70),
		"sun": Vector2(-26, 44), "light": Color(1, 0.93, 0.88), "energy": 1.25, "fog": Color(0.95, 0.88, 0.87), "haze": 0.0009, "wet": 0.04, "clouds": 0.24, "cloud_dark": Color(0.80, 0.76, 0.84), "cloud_light": Color(1.0, 0.97, 0.95)},
	"jungle": {"weather": ["rain", 1.0], "disc": 0.25, "lights": true, "top": Color(0.26, 0.36, 0.36), "middle": Color(0.52, 0.62, 0.56), "horizon": Color(0.74, 0.80, 0.70), "glow": Color(0.95, 1.0, 0.70),
		"sun": Vector2(-44, 30), "light": Color(0.97, 1.0, 0.84), "energy": 1.15, "fog": Color(0.58, 0.68, 0.62), "haze": 0.0030, "wet": 1.0, "clouds": 0.88, "cloud_dark": Color(0.34, 0.42, 0.40), "cloud_light": Color(0.74, 0.80, 0.74)},
	"volcano": {"weather": ["ash", 0.8], "top": Color(0.12, 0.08, 0.10), "middle": Color(0.30, 0.24, 0.28), "horizon": Color(0.90, 0.56, 0.38), "glow": Color(1.0, 0.36, 0.12),
		"sun": Vector2(-14, -24), "light": Color(1, 0.88, 0.78), "energy": 1.5, "fog": Color(0.42, 0.33, 0.33), "haze": 0.0016, "wet": 0.12, "clouds": 0.72, "cloud_dark": Color(0.15, 0.12, 0.14), "cloud_light": Color(0.58, 0.42, 0.38), "windows": 0.6, "lamps": 0.5, "beams": 3.0},
	"night": {"top": Color(0.008, 0.016, 0.050), "middle": Color(0.030, 0.055, 0.125), "horizon": Color(0.115, 0.150, 0.240), "glow": Color(0.16, 0.20, 0.30),
		"sun": Vector2(-20, 24), "light": Color(0.62, 0.74, 1.0), "energy": 0.85, "fog": Color(0.075, 0.105, 0.180), "haze": 0.0013, "wet": 0.48, "clouds": 0.30,
		"cloud_dark": Color(0.03, 0.045, 0.085), "cloud_light": Color(0.17, 0.21, 0.31), "lamps": 2.0, "beams": 13.0, "stars": 1.0, "disc": 0.45, "ambient": Color(0.44, 0.52, 0.78)},
}

signal thunder(near: float)       # Game plays the sound. 1 is right overhead, 0 far away.

var weather: Weather
var _car: PlayerCar
var _air: Environment
var _sun: DirectionalLight3D
var _look := {}
var _travel := 0.0                # Metres driven under this sky. Fog banks come by with it.
var _flash := 0.0
var _flash_in := 0.0
var _thunder_in := -1.0
var _thunder_near := 0.0
var _beams: Array[SpotLight3D] = []


## The next one in the list; `way` is 1 or -1.
static func next_theme(theme: String, way := 1) -> String:
	var names := THEMES.keys()
	return names[posmod(names.find(theme) + way, names.size())]


## How hard it rains under this sky: 0 is dry.
static func rain_of(theme: String) -> float:
	var falls: Array = THEMES[theme].get("weather", ["", 0.0])
	return falls[1] if Weather.KINDS.get(falls[0], {}).get("wet", false) else 0.0


## How thick a fog bank is after this many metres: 0 between two banks, 1 in the middle of one.
static func bank_at(travel: float) -> float:
	var swell := 0.5 + 0.5 * sin(travel / 260.0 + 1.3 * sin(travel / 700.0))
	return swell * swell


func apply(theme: String, highway: Highway, environment: Environment, sun: DirectionalLight3D, player: PlayerCar) -> void:
	var look: Dictionary = THEMES[theme]
	environment.sky.process_mode = Sky.PROCESS_MODE_QUALITY      # Reflections change at once with the map.
	var sky: ShaderMaterial = environment.sky.sky_material
	sky.set_shader_parameter("top_color", look.top)
	sky.set_shader_parameter("middle_color", look.middle)
	sky.set_shader_parameter("horizon_color", look.horizon)
	sky.set_shader_parameter("sun_color", look.glow)
	sky.set_shader_parameter("cloud_dark", look.get("cloud_dark", Color(0.52, 0.53, 0.58)))
	sky.set_shader_parameter("cloud_light", look.get("cloud_light", Color(1.0, 0.92, 0.80)))
	sky.set_shader_parameter("cloud_cover", look.clouds)
	sky.set_shader_parameter("sun_disc", look.get("disc", 1.0))
	sky.set_shader_parameter("stars", look.get("stars", 0.0))
	sun.rotation_degrees = Vector3(look.sun.x, look.sun.y, 0)
	sun.light_color = look.light
	sun.light_energy = look.energy
	player.cockpit.set_daylight(sun)
	environment.fog_light_color = look.fog
	environment.fog_density = look.haze
	environment.fog_sky_affect = look.get("sky_fog", 0.0)      # Thick fog swallows the horizon too.
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if look.has("ambient") else Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_color = look.get("ambient", Color.WHITE)
	highway.road_look.set_shader_parameter("wetness", look.wet)
	highway.road_look.set_shader_parameter("lamp_light", look.get("lamps", 0.0))
	var dark: bool = look.energy < 0.9
	highway.peak_look.set_shader_parameter("air", (look.horizon as Color).lerp(look.middle, 0.45))
	highway.peak_look.set_shader_parameter("light", (look.light as Color) * (look.energy * 0.75))
	highway.peak_look.set_shader_parameter("sun", sun.basis.z)
	highway.peak_look.set_shader_parameter("clearness", 0.0 if look.haze > 0.0035 else 0.75 if dark else 0.62)
	CarModel.night = look.get("beams", 0.0) > 2.5 or look.get("lights", false)      # In rain, snow and fog everybody drives with lamps on.
	highway.light_landmark(1.0 if look.get("beams", 0.0) > 0.0 and look.energy < 0.9 else 0.0, look.haze < 0.004)
	_light_beams(look.get("beams", 0.0), player)
	if weather == null:
		weather = Weather.new()
		player.get_parent().add_child(weather)
	var falls: Array = look.get("weather", ["", 0.0])
	var daylight: float = clampf(look.energy / 1.7, 0.25, 1.0)
	weather.change(falls[0], falls[1], daylight, look.get("beams", 0.0) > 2.5)
	player.cockpit.set_weather(falls[0], falls[1], daylight)
	player.set_spray(Color(0.78 * daylight, 0.82 * daylight, 0.86 * daylight, 0.5))
	environment.background_energy_multiplier = 1.0
	environment.ambient_light_energy = 1.0
	_car = player
	_air = environment
	_sun = sun
	_look = look
	_flash = 0.0
	_flash_in = 4.0
	_thunder_in = -1.0


## Every drawn frame: the air moves past the car, fog comes in banks and a storm has lightning.
## `speed` is how fast the car really moves, so nothing rushes past a paused game.
func pass_time(delta: float, speed: float, route: Route, distance: float) -> void:
	if _car == null:
		return
	weather.pass_by(delta, _car, speed, route, distance)
	_car.wet_road = _look.wet >= 0.8 and not weather.covered
	_car.cockpit.pass_weather(delta, speed, weather.covered)
	_travel += speed * delta
	var banks: float = _look.get("banks", 0.0)
	if banks > 0.0:
		# In sixteen small steps: every change makes the engine light the sky again, which is too dear to do each frame.
		var thick: float = _look.haze * (1.0 + banks * snappedf(bank_at(_travel), 0.0625))
		if not is_equal_approx(thick, _air.fog_density):
			_air.fog_density = thick
	if _look.get("lightning", false):
		_strike(delta)


## A flash with one softer stroke after it, and the thunder a moment later.
func _strike(delta: float) -> void:
	_flash_in -= delta
	if _flash_in <= 0.0:
		_flash_in = randf_range(6.0, 16.0)
		_flash = 1.0
		_thunder_near = randf()
		_thunder_in = lerpf(1.8, 0.4, _thunder_near)      # Sound takes its time: the further the flash, the later the thunder.
	if _thunder_in >= 0.0:
		_thunder_in -= delta
		if _thunder_in < 0.0:
			thunder.emit(_thunder_near)
	_flash = maxf(_flash - delta * 2.2, 0.0)
	var bright := _flash * _flash * (0.6 + 0.4 * cos(_flash * 9.0))
	_sun.light_energy = _look.energy + 2.4 * bright
	_air.background_energy_multiplier = 1.0 + 24.0 * bright
	_air.ambient_light_energy = 1.0 + 2.5 * bright


func _light_beams(strength: float, player: PlayerCar) -> void:
	if _beams.is_empty():
		for side: float in [-0.6, 0.6]:
			var beam := SpotLight3D.new()
			beam.position = Vector3(side, 0.7, -2.4)
			beam.rotation_degrees = Vector3(-3.5, 0, 0)
			beam.spot_range = 95.0
			beam.spot_angle = 27.0
			beam.spot_attenuation = 0.7
			beam.light_color = Color(1, 0.96, 0.86)
			beam.light_specular = 0.3
			player.add_child(beam)
			_beams.append(beam)
	for beam in _beams:
		beam.visible = strength > 0.0
		beam.light_energy = strength

