class_name GameAudio
extends Node
## Plays and mixes all sound. The clips come from blender/sounds.py, the songs from blender/music.py.

const LOOPS := ["engine_low", "engine_high", "wind", "road", "nitro_loop", "scrape", "skid", "gravel", "rain", "turbo"]
const CLIPS := ["crash", "crash_2", "crash_3", "thud", "kerb", "nitro_start", "near_miss", "whoosh", "horn", "thunder", "blowoff", "shift", "click", "select",
	"checkpoint", "medal", "finish"]
const SILENT := 0.0005
const DEFAULT_VOLUMES := {"Master": 0.5, "Music": 0.75, "Engine": 0.8, "Effects": 0.8}

static var settings_path := "user://settings.cfg"
static var current: GameAudio      # So buttons anywhere can click.

var volumes := DEFAULT_VOLUMES.duplicate()     # Slider positions, 0 to 1.
var muted := false
var gain := 1.0                  # Below 1 in split screen, where two cars are heard.
var preview := false             # Lets the sound menu play the engine while adjusting.
var rpm := PlayerCar.IDLE_RPM
var _loops := {}
var _levels := {}
var _clips := {}
var _shift_dip := 0.0
var _gear := 0
var _filter: AudioEffectLowPassFilter
var _rng := RandomNumberGenerator.new()
var music := Music.new()
var raining := false
var rain := 1.0                   # How hard: a drizzle is quieter than a downpour.
var roofed := false               # In a tunnel you hear the rain only from its mouth.
var _turbo := 0.0                 # How strong this car's turbo sounds.
var _spool := 0.0
var _last_crash := 0


func _ready() -> void:
	_rng.randomize()
	_make_buses()
	load_settings()
	current = self
	add_child(music)
	music.setup(AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0))
	for sound: String in LOOPS:
		var player := AudioStreamPlayer.new()
		player.stream = _loop(sound.replace("engine_", "engine_sedan_"))
		player.volume_linear = 0.0
		player.bus = "Engine" if sound.begins_with("engine") else "Effects"
		add_child(player)
		player.play()
		_loops[sound] = player
		_levels[sound] = 0.0
	for sound: String in CLIPS:
		_clips[sound] = load("res://sounds/%s.wav" % sound)


func _loop(file: String) -> AudioStreamWAV:
	var stream: AudioStreamWAV = load("res://sounds/%s.wav" % file).duplicate()
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = roundi(stream.get_length() * stream.mix_rate)
	return stream


## Every car has its own engine.
func set_car(id: String) -> void:
	_turbo = Cars.LIST[id].turbo
	for part: String in ["low", "high"]:
		var player: AudioStreamPlayer = _loops["engine_" + part]
		player.stream = _loop("engine_%s_%s" % [id, part])
		player.play()


func toggle_mute() -> void:
	set_muted(not muted)
	save_settings()


func set_muted(on: bool) -> void:
	muted = on
	AudioServer.set_bus_mute(0, on)


func set_volume(bus: String, value: float) -> void:
	volumes[bus] = clampf(value, 0.0, 1.0)
	# Squared, because ears hear loudness that way: half the slider sounds about half as loud.
	AudioServer.set_bus_volume_linear(AudioServer.get_bus_index(bus), volumes[bus] * volumes[bus])


func load_settings() -> void:
	var file := ConfigFile.new()
	file.load(settings_path)     # A missing file just means defaults.
	for bus: String in DEFAULT_VOLUMES:
		set_volume(bus, float(file.get_value("sound", bus, DEFAULT_VOLUMES[bus])))
	set_muted(bool(file.get_value("sound", "muted", false)))


func save_settings() -> void:
	var file := ConfigFile.new()
	file.load(settings_path)
	for bus: String in volumes:
		file.set_value("sound", bus, volumes[bus])
	file.set_value("sound", "muted", muted)
	var error := file.save(settings_path)
	if error != OK:
		push_warning("Could not save sound settings: %s" % error_string(error))


func update(delta: float, car: PlayerCar, state: Game.State) -> void:
	var driving := state == Game.State.DRIVING or state == Game.State.FINISHED or state == Game.State.REPLAY
	var pushing := clampf(inverse_lerp(Music.SLOW, Music.FAST, car.speed) + car.boost * 0.3, 0.0, 1.0)
	music.update(delta, pushing if driving else 0.9 if state == Game.State.READY else 0.0,
		state == Game.State.PAUSED or state == Game.State.CRASHED or (driving and car.stun > 0.4))      # A hard blow dulls the ears.
	var paused := state == Game.State.PAUSED and not preview
	for sound: String in _loops:
		_loops[sound].stream_paused = paused
	if paused:
		return
	if preview:
		_play_preview(delta)
		return
	var moving := state != Game.State.READY
	var speed := car.speed if moving else 0.0
	var fast := clampf(speed / PlayerCar.TOP_SPEED, 0.0, 1.25)
	var running := not car.crashed
	var load_ := maxf(car.throttle, car.boost) if moving else 0.0
	if car.gear > _gear and moving:
		_shift_dip = 1.0
		play("shift", -21.0, _rng.randf_range(0.92, 1.08))
	_gear = car.gear
	_shift_dip = move_toward(_shift_dip, 0.0, delta * 5.0)
	var wanted := (car.rpm + load_ * 150.0 if moving else PlayerCar.IDLE_RPM) if running else 300.0
	rpm = lerpf(rpm, wanted, 1.0 - exp(-delta * 20.0))

	# Blend a low and a high engine recording, each pitched to the current rpm.
	var high := smoothstep(2600.0, 5200.0, rpm)
	var engine := (0.14 + 0.09 * load_) * (1.0 - 0.55 * _shift_dip) if running else 0.0
	if not moving:
		engine *= 0.35      # A quiet idle behind the menu music.
	_mix(delta, "engine_low", engine * sqrt(1.0 - high), maxf(rpm / 2400.0, 0.55))
	_mix(delta, "engine_high", engine * sqrt(high) * 0.85, rpm / 5400.0)
	_filter.cutoff_hz = lerpf(_filter.cutoff_hz, lerpf(1300.0, 7500.0, load_), minf(1.0, delta * 9.0))

	# Always below the music, however fast you go. All sound shares one limiter, so loud wind would push the song away.
	_mix(delta, "wind", 0.15 * minf(fast * fast, 1.0), 0.7 + 0.5 * fast)
	_mix(delta, "road", 0.12 * minf(fast * 1.6, 1.0), 0.7 + 0.45 * fast)
	_mix(delta, "nitro_loop", 0.20 * car.boost if running else 0.0, 0.9 + 0.2 * car.boost)
	_mix(delta, "scrape", 0.8 * minf(1.0, speed / 30.0) if car.scraping and moving else 0.0, 0.85 + 0.3 * fast)
	var tyres := 0.0
	if car.crashed:
		tyres = 0.32 if speed > 8.0 else 0.0
	elif speed > 6.0 and moving:
		tyres = maxf(0.26 * car.brake_force, 0.34 * car.sliding)
	_mix(delta, "skid", tyres, 0.8 + 0.25 * fast)
	_mix(delta, "gravel", 0.85 * car.rough * clampf(speed / 25.0, 0.0, 1.0) if moving else 0.0, 0.7 + 0.5 * fast)
	_mix(delta, "rain", 1.5 * (0.6 + 0.4 * fast) * lerpf(0.45, 1.0, rain) * (0.15 if roofed else 1.0) if raining else 0.0, 0.9 + 0.25 * fast)
	# The turbo spools up under load and sighs when you lift off.
	var spin := load_ * smoothstep(1800.0, 5500.0, rpm) if running and moving else 0.0
	if _spool > 0.65 and spin < 0.1 and _turbo > 0.2:
		play("blowoff", linear_to_db(_turbo) - 11.0, _rng.randf_range(0.93, 1.07))
		_spool = 0.0
	_spool = lerpf(_spool, spin, 1.0 - exp(-delta * (2.2 if spin > _spool else 7.0)))
	_mix(delta, "turbo", 0.085 * _turbo * _spool, 0.45 + 0.75 * _spool)


## A steady drive at about 150 km/h, so the sliders can be judged by ear.
func _play_preview(delta: float) -> void:
	rpm = lerpf(rpm, 4200.0, 1.0 - exp(-delta * 5.0))
	var high := smoothstep(2600.0, 5200.0, rpm)
	_filter.cutoff_hz = 4500.0
	for sound: String in LOOPS:
		match sound:
			"engine_low": _mix(delta, sound, 0.21 * sqrt(1.0 - high), rpm / 2400.0)
			"engine_high": _mix(delta, sound, 0.18 * sqrt(high), rpm / 5400.0)
			"wind": _mix(delta, sound, 0.08, 1.0)
			"road": _mix(delta, sound, 0.11, 1.0)
			_: _mix(delta, sound, 0.0, 1.0)


## A hard crash. Never quite the same one twice.
func play_crash(volume_db: float, side := 0.0) -> void:
	_last_crash = posmod(_last_crash + _rng.randi_range(1, 2), 3)
	play(["crash", "crash_2", "crash_3"][_last_crash], volume_db, _rng.randf_range(0.90, 1.05), side)


## Plays a one-off sound. `side` pans it: -1 left, 1 right.
func play(sound: String, volume_db := 0.0, pitch := 1.0, side := 0.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = _clips[sound]
	player.volume_db = volume_db + linear_to_db(gain)
	player.pitch_scale = pitch
	player.bus = ["Left", "Effects", "Right"][int(signf(side)) + 1]
	player.finished.connect(player.queue_free)
	add_child(player)
	player.play()


## The rush of air when passing a car. Louder when closer and faster.
func play_pass(side: float, gap: float, closing: float) -> void:
	if gap > 5.0 or closing < 6.0:
		return
	var strength := clampf(closing / 45.0, 0.15, 1.0) * lerpf(1.0, 0.3, clampf(gap / 5.0, 0.0, 1.0))
	play("whoosh", linear_to_db(strength) - 8.0, clampf(0.75 + closing * 0.008, 0.8, 1.4), side)


## Every near miss of a combo sounds a little higher.
func near_miss(side: float, combo := 1) -> void:
	play("near_miss", -9.0, 1.0 + 0.045 * mini(combo - 1, 16))
	if _rng.randf() < 0.35:
		play("horn", -13.0, _rng.randf_range(0.82, 1.0), side)


func _mix(delta: float, sound: String, level: float, pitch: float) -> void:
	_levels[sound] = lerpf(_levels[sound], level, 1.0 - exp(-delta * 16.0))
	var player: AudioStreamPlayer = _loops[sound]
	player.volume_linear = _levels[sound] * gain if _levels[sound] > SILENT else 0.0
	player.pitch_scale = clampf(pitch, 0.1, 3.0)


func _make_buses() -> void:
	if AudioServer.get_bus_index("Effects") >= 0:
		_filter = AudioServer.get_bus_effect(AudioServer.get_bus_index("Engine"), 0)
		return
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	for bus: String in ["Effects", "Engine", "Music", "Left", "Right"]:
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, "Effects" if bus in ["Left", "Right"] else "Master")
		if bus in ["Engine", "Music"]:
			AudioServer.add_bus_effect(index, AudioEffectLowPassFilter.new())
		elif bus != "Effects":
			var pan := AudioEffectPanner.new()
			pan.pan = -0.65 if bus == "Left" else 0.65
			AudioServer.add_bus_effect(index, pan)
	_filter = AudioServer.get_bus_effect(AudioServer.get_bus_index("Engine"), 0)
	_filter.cutoff_hz = 1300.0
	AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0).cutoff_hz = 20000.0


func _exit_tree() -> void:
	if current == self:
		current = null
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
