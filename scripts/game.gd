class_name Game
extends Node3D
## Runs the game: menus, the two modes, crashing, checkpoints and records.
##   Journey: time attack over one map, against the ghost of your fastest drive. A hard crash costs speed and time.
##            In split screen a race between two players; see SplitScreen.
##   Endless: three lives on the chosen map, as far as you can. The route starts over after its end.

enum State { READY, DRIVING, PAUSED, CRASHED, FINISHED, REPLAY }
enum Mode { JOURNEY, ENDLESS }

const NEAR_MISS_GAP := 0.9        # Metres between the two cars.
const NEAR_MISS_CLOSING := 8.0    # Only counts when clearly faster than the other car.
const CRASH_MENU_DELAY := 1.6     # R or Enter retries at once, before the menu shows.
# What ends a run. Speeds are in metres per second.
const HARD_REAR := 14.0           # Running into the back of a vehicle this much faster than it (50 km/h).
const HARD_SWERVE := 8.0          # Swerving into the side of a vehicle this fast. Slower rubs only cost speed.
const HARD_WALL := 6.0            # Speed straight into the kerb or median...
const TOO_SLOW := 42.0           # Frames per second, over five seconds.
const DRAFT_LONG := 42.0         # Metres behind a car where its slipstream reaches.
const WRONG_WAY_NITRO := 0.075   # Of the tank per second.
const SOLID_SPEED := 14.0         # A tree or rock at more than this (50 km/h) is a crash, slower it only stops you.
const WALL_SPEED := 22.0          # ...while driving at least this fast (80 km/h).
const BIKE_SLOWDOWN := 0.72       # Speed kept after hitting a motorbike.
## Near misses in a row. Each must follow within this many seconds; a hard crash ends it.
const COMBO_TIME := 5.0
const COMBO_STEPS := [1, 3, 6, 10, 15]     # Near misses needed for x1, x2, x3, x4 and x5.
const LOOK_AHEAD := 32.0          # Metres; where the camera looks in bends.
const MENU_SPEED := 14.0

var state := State.READY
var mode := Mode.JOURNEY
var distance := 0.0
var time := 0.0
var near_misses := 0
var combo := 0
var combo_left := 0.0
var best_combo := 0
var rival: Ghost                 # A friend's ghost chosen in the menu, or null for your own.
var _replay: Replay
var _recover := 0.0              # After a head-on crash: seconds left to get back to your own side untouched.
var _ghost_note := 0.0           # Seconds its name is still shown.
var _ghost_ahead := false
var _sky := ""
var bikes_hit := 0
var race := Race.new()
var place := 1                   # In split screen, 1 is first.
var _recording: Ghost            # This drive.
var countdown := 0.0             # Seconds until the start.
var lives := 3                   # Hard crashes left in endless mode.
const LIVES := 3
var _seen_landmark := false
var _song_wait := 0.0            # Seconds until the title of an own song is shown, after the start.
var rubs := 0                     # Soft touches with other vehicles.
var crashes := 0
var checkpoint := 0
var scores: Scores
var career: Career
var achievements: Achievements
var _toast: Toast
var _last_pass := {}             # The vehicle passed just before this one, to tell a gap between two.
var _dirt_metres := 0.0
var _metres := 0.0
var hints := Hints.new()
var _draft_said := 0.0
var _frames := 0
var _frames_time := 0.0
var _stuck := 0.0                # Seconds behind somebody slow.
var _wrong_way := false
var _bend_is_red := false
var hints_in_tests := false      # Tests drive by hand and want no tips, except the one about them.
var _wrong_way_said := 0.0       # Not again before this moment.
var _result := {}                # Medal and record of the last run, for the result screen.
var split: SplitScreen           # Set when this is one of two views; see there.
var seat: Seat                   # Who drives, in split screen.
var number := 0                  # 0 or 1 in split screen. The second view follows the first.
var car_id := ""
var paint := Color.TRANSPARENT
var manual := false              # Tests set this and call simulate() themselves.
var _end_time := 0.0
var _final_distance := 0.0
var _record := false

@onready var world: Node3D = $World
@onready var highway: Highway = $World/Highway
@onready var traffic: Traffic = $World/Traffic
@onready var oncoming: OncomingTraffic = $World/Oncoming
@onready var player: PlayerCar = $World/Player
@onready var camera: ChaseCamera = $World/Camera
@onready var hud: Hud = $HUD
@onready var audio: GameAudio = $Audio
@onready var menu: GameMenu = $Menu
@onready var sound_menu: SoundMenu = $SoundMenu
@onready var career_menu: CareerMenu = $CareerMenu
@onready var scenery: Scenery = $Scenery


func _ready() -> void:
	Controls.register()
	Controls.load_settings()
	Display.load_settings()
	scenery.thunder.connect(audio.play_thunder)
	if split:
		_ready_for_split()
		return
	_apply_display()
	Input.joy_connection_changed.connect(_on_pad)
	print("Controllers at start: ", Input.get_connected_joypads().map(Input.get_joy_name))
	scores = Scores.new()
	career = Career.new()
	achievements = Achievements.new()
	_toast = Toast.new()
	add_child(_toast)
	menu.setup(highway.route)
	career_menu.setup(career)
	career_menu.closed.connect(show_main_menu)
	career_menu.start_map.connect(_start_map)
	career_menu.show_map.connect(load_map)
	career_menu.show_car.connect(_preview_car)
	sound_menu.setup(audio)
	sound_menu.closed.connect(_on_sound_closed)
	sound_menu.display_changed.connect(_apply_display)
	sound_menu.hints_reset.connect(func() -> void: hints = Hints.new())
	show_main_menu()


func _ready_for_split() -> void:
	highway.reach = mini(36, Display.REACH[Display.quality])
	manual = true
	scores = Scores.new()
	career = Career.new()
	achievements = Achievements.new()
	_toast = Toast.new()
	add_child(_toast)
	menu.setup(highway.route)
	career_menu.setup(career)
	sound_menu.setup(audio)
	audio.gain = 0.7
	highway.endless = false
	camera.seat = seat
	hud.make_narrow()
	camera.view = ChaseCamera.View.CHASE


func _rumble(light: float, heavy: float, seconds: float) -> void:
	if split:
		seat.bump(light, heavy, seconds)
	else:
		Controls.bump(light, heavy, seconds)


## Loads a map with its weather. Does nothing if it is already there.
func load_map(id: String) -> void:
	var info := Maps.find(id)
	var sky := split.sky_of(id) if split else career.sky_of(id)
	if highway.map.id != id or hud.route() != highway.route or sky != _sky:
		highway.load_map(info)
		player.set_ground(highway.dirt_color())
		hud.setup(highway.route)
		_sky = sky
		scenery.apply(sky, highway, $Environment.environment, $Sun, player)
		traffic.level = info.traffic
		traffic.lorries = info.get("lorries", 0.0)
		traffic.route = highway.route
		traffic.oncoming = oncoming
		TrafficVehicle.road = highway.route
		oncoming.route = highway.route
		oncoming.level = info.traffic
		var falls: Array = Scenery.THEMES[sky].get("weather", ["", 0.0])
		audio.set_weather(falls[0], falls[1])
	distance = 0.0
	oncoming.reset()
	_place_world()
	oncoming.update(0.0, distance, highway)


func use_car(id: String) -> void:
	car_id = id
	player.set_car(id, paint)
	audio.set_car(id)


func show_main_menu() -> void:
	_keep_achievements()
	audio.music.play_song("menu")
	race.clear()
	camera.showing_garage = false
	state = State.READY
	highway.endless = true
	traffic.clear()
	load_map(career.map)
	use_car(career.car)
	player.reset()
	var info := highway.map
	var medals := 0
	for each: Dictionary in Maps.all():
		medals += int(career.medal(each.id) > 0)
	menu.open_main([
		["Time Attack", _open_career.bind(true)],
		["Garage", _open_career.bind(false)],
		["Endless", new_round.bind(Mode.ENDLESS)],
		["Two players", _open_split],
		["Achievements", _open_achievements],
		["Settings", sound_menu.open],
		["Quit", get_tree().quit],
	], [["%d / %d MEDALS" % [medals, Maps.all().size()], UI.INK, UI.PAPER]],
		Cars.LIST[career.car].name, "%s     Endless best %.1f km" % [info.route, scores.endless_distance / 1000.0])
	camera.show_off(player, highway.frame_at(LOOK_AHEAD).origin)


func _open_achievements() -> void:
	menu.close()
	career_menu.open_achievements(achievements)


func _open_split() -> void:
	get_tree().change_scene_to_file("res://scenes/split.tscn")


func _open_career(maps: bool) -> void:
	camera.showing_garage = not maps
	menu.close()
	if maps:
		career_menu.open_maps()
	else:
		career_menu.open_garage()


func _start_map(id: String) -> void:
	career.choose_map(id)
	rival = career_menu.rival
	career_menu.is_open = false
	career_menu.visible = false
	load_map(id)
	use_car(career.car)
	new_round(Mode.JOURNEY)


func _preview_car(id: String) -> void:
	use_car(id)
	player.reset()


func new_round(new_mode := Mode.ENDLESS) -> void:
	mode = new_mode
	time = 0.0
	near_misses = 0
	_last_pass = {}
	_wrong_way = false
	_wrong_way_said = 0.0
	_draft_said = 0.0
	_stuck = 0.0
	hints.start()
	best_combo = 0
	_end_combo()
	_recover = 0.0
	bikes_hit = 0
	rubs = 0
	crashes = 0
	checkpoint = 0
	_record = false
	_result = {}
	highway.endless = mode == Mode.ENDLESS
	race.clear()
	place = 1
	_recording = null
	_replay = null
	countdown = 0.0
	lives = LIVES
	_seen_landmark = false
	if split:
		split.fill_race(self)
		countdown = 3.2
	elif mode == Mode.JOURNEY:
		_recording = Ghost.new()
		_recording.map = highway.map.id
		_recording.car = career.car
		_recording.length = highway.route.finish()
		var fastest := Ghost.load_for(highway.map.id, highway.route.finish(), career.car)
		_replay = Replay.new()
		if rival and rival.map == highway.map.id:
			race.add_ghost(rival, traffic)
			if fastest:
				race.add_ghost(fastest, traffic, false)
		elif fastest:
			race.add_ghost(fastest, traffic)
		countdown = 0.0 if manual else 3.2
	hud.show_racers(race.racers)
	if number == 0:
		audio.music.play_song(highway.map.id)
		_show_song()
	_start_from(0.0)
	if mode == Mode.JOURNEY:
		hud.show_popup("%s  -  %s  %.1f km" % [highway.map.from, highway.map.to, highway.route.finish() / 1000.0], UI.SIGN, 2.5)


func _start_from(at: float) -> void:
	distance = at
	_end_time = 0.0
	player.reset()
	player.position.x = highway.route.lane_x((highway.route.lanes_at(at) - 1) / 2.0, at)
	if split:
		# Side by side; on a narrow road half over each other, which racers may.
		var count := highway.route.lanes_at(at)
		player.position.x = highway.route.lane_x(0 if number == 0 else count - 1, at) + (0.0 if count > 1 else number * 1.2 - 0.6)
	traffic.reset(at)
	oncoming.reset()
	_place_world()
	camera.snap_to(player, _road_ahead())
	state = State.DRIVING
	hud.show_crash(false)
	menu.close()
	_update_hud()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == State.DRIVING and not manual:
		_toggle_pause()


func _show_song() -> void:
	if audio.music.title != "":
		hud.show_popup(audio.music.title.left(44), UI.PAPER, 2.0)


func _apply_display() -> void:
	Display.apply(get_window())
	Display.apply_quality(get_window(), $Environment.environment, $Sun)
	highway.reach = Display.REACH[Display.quality]


## Runs before any button sees the event.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed("full_screen") or (event is InputEventKey and event.pressed and not event.echo and event.alt_pressed and event.keycode == KEY_ENTER):
		sound_menu.step_choice("Screen", 1)
		get_viewport().set_input_as_handled()
		return
	if Controls.notice(event):
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if Controls.pad_used else Input.MOUSE_MODE_VISIBLE
		UI.refresh_keys(get_tree())
	if (event is InputEventJoypadButton or event is InputEventKey) and event.is_pressed() and get_viewport().gui_get_focus_owner() == null:
		if career_menu.is_open:
			career_menu.focus_first()
		elif menu.visible and not sound_menu.is_open:
			menu.focus_first()


## A gamepad that loses its battery or cable must not cost you the run.
func _on_pad(device: int, connected: bool) -> void:
	print("Controller %d %s: %s" % [device, "connected" if connected else "disconnected", Input.get_joy_name(device)])
	if not connected and Controls.pad_used and device == Controls.pad:
		if state == State.DRIVING:
			_toggle_pause()
	elif connected and state == State.DRIVING:
		hud.show_popup("CONTROLLER CONNECTED", UI.NITRO, 1.2)


func _unhandled_input(event: InputEvent) -> void:
	if state == State.REPLAY:
		if event.is_action_pressed("view"):
			_replay.next_shot()
		elif event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
			_end_replay()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("mute"):
		audio.toggle_mute()
		sound_menu.sync_mute()
	elif sound_menu.is_open or career_menu.is_open:
		return
	elif event.is_action_pressed("sound_menu"):
		if state == State.DRIVING:
			_toggle_pause()
		if menu.visible:
			sound_menu.open()
	elif event.is_action_pressed("pause") or (state == State.PAUSED and event.is_action_pressed("ui_cancel")):
		_toggle_pause()
	elif event.is_action_pressed("horn") and state == State.DRIVING and not event.is_echo():
		audio.play("horn", -8.0)
		traffic.honk(distance, player)
		player.cockpit.honk()
	elif event.is_action_pressed("next_song") and state == State.DRIVING:
		if audio.music.title != "" and audio.music.play_next():
			_show_song()
	elif event.is_action_pressed("view") and state != State.READY:
		var label := camera.next_view()
		hud.show_popup(label, UI.PAPER, 0.7)
	elif event.is_action_pressed("restart") and not event.is_echo():
		if state == State.CRASHED and _end_time > 0.3:
			_retry()


func _process(delta: float) -> void:
	if not manual:
		_advance(minf(delta, 0.1))
	audio.update(delta, player, state)
	scenery.pass_time(delta, 0.0 if state == State.PAUSED else player.speed, highway.route, distance)
	audio.roofed = scenery.weather.covered
	audio.inside = camera.view == ChaseCamera.View.SEAT
	audio.wet = player.wet_road
	audio.wiper = player.cockpit.glass.wipe if player.cockpit.glass.wiping else -1.0
	traffic.wet = player.wet_road
	traffic.spray_tone = player.spray_tone
	if split:
		seat.feel(delta, player, state == State.DRIVING)
	else:
		Controls.feel(delta, player, state == State.DRIVING)
	hud.visible = state != State.READY and not sound_menu.is_open and not menu.visible
	menu.layer = -1 if sound_menu.is_open else 1


## A computer that cannot keep up gets simpler graphics by itself, one step at a time, unless you chose them yourself.
func _watch_frames(delta: float) -> void:
	if split or Display.chosen or Display.quality == 0 or state != State.DRIVING or time < 3.0:
		_frames = 0
		_frames_time = 0.0
		return
	_frames += 1
	_frames_time += delta
	if _frames_time < 5.0:
		return
	if _frames / _frames_time < TOO_SLOW:
		Display.quality -= 1
		_apply_display()
		hud.show_hint("Graphics set to %s for a smoother drive" % Display.QUALITIES[Display.quality].to_lower(), 3.0)
	_frames = 0
	_frames_time = 0.0


## Runs once per drawn frame, not at a fixed 60 per second, so keys act at once and motion is smooth.
## Slow frames are split up to keep the physics stable.
func _advance(delta: float) -> void:
	_watch_frames(delta)
	if state == State.READY:
		_cruise(delta)
	elif state == State.REPLAY:
		_play_replay(delta)
	elif state != State.PAUSED:
		var steps := ceili(delta * 55.0)                           # Once per frame at 60 per second.
		var wheel := Controls.steering(delta)
		for i in steps:
			simulate(delta / steps, Input.get_action_strength("accelerate"), Input.get_action_strength("brake"),
				wheel, Input.is_action_pressed("nitro"))


## One step of the game. Tests call this directly with made-up input.
func simulate(delta: float, throttle: float, brake: float, steer: float, nitro := false) -> void:
	if state == State.FINISHED:
		throttle = 0.0
		brake = 0.35
		steer = player.steer_for(highway.route.lane_x(0, distance))
		nitro = false
	var was_boosting := player.nitro_on
	_measure_road()
	if _recover > 0.0:
		_recover -= delta
		if player.position.x + player.model.size.x / 2.0 > highway.route.line_at(Route.Line.RIGHT, distance) + 0.3 and highway.route.kind_at(distance) == Route.Kind.TWO_WAY:
			player.ghost = maxf(player.ghost, 0.5)
		elif player.ghost <= 0.0:
			_recover = 0.0
	player.bend = highway.route.bend_at(distance)
	player.grade = highway.route.grade_at(distance)
	player.hollow = highway.route.hollow_at(distance)
	player.under = highway.land_under(distance, player.position.x)
	player.wild = maxf(highway.route.wild_at(distance, player.position.x), smoothstep(0.5, 5.0, _beyond))
	player.bog = smoothstep(0.5, 10.0, _beyond)
	player.drive(delta, throttle, brake, steer, nitro)
	_meet_land()
	if countdown > 0.0:
		player.speed = PlayerCar.START_SPEED
		_count_down(delta)
	if player.nitro_on and not was_boosting:
		audio.play("nitro_start", -7.0)
		camera.add_shake(0.08)
		_rumble(0.7, 0.35, 0.22)
	var from := distance
	distance += player.travelled
	_race_on(delta)
	traffic.update(delta, distance, player)
	oncoming.update(delta, distance, highway, _threats())
	_hear_horns()
	_meet_middle(from, delta)
	_find_draft(delta)
	_place_world()
	var overtakes := traffic.take_overtakes(player)
	overtakes.append_array(oncoming.take_overtakes(player))
	if state == State.DRIVING:
		if combo > 0:
			combo_left -= delta
			if combo_left <= 0.0:
				_end_combo()
		time += delta if countdown <= 0.0 else 0.0
		var hit: TrafficVehicle = null
		if player.ghost <= 0.0:
			hit = traffic.find_hit(player)
			hit = hit if hit else oncoming.find_hit(player)
		if hit:
			_touch(hit)
		elif player.wall_impact > 0.0:
			_touch_wall()
		if state == State.DRIVING:
			for overtake in overtakes:
				_overtook(overtake)
			_watch_wrong_way(delta)
			_give_hints(delta)
			if not split:
				_watch_achievements()
			if mode == Mode.JOURNEY:
				_check_progress()
	else:
		_end_time += delta
		if not split and not menu.visible and not sound_menu.is_open and _end_time > (CRASH_MENU_DELAY if state == State.CRASHED else 2.0):
			_show_result()
	camera.follow(delta, player, _road_ahead())
	_update_hud()
	_show_next_bend()


func _count_down(delta: float) -> void:
	var before := ceili(countdown)
	countdown = maxf(0.0, countdown - delta)
	var now := ceili(countdown)
	if countdown <= 0.0:
		hud.show_popup("GO!", UI.GREEN, 0.8)
		audio.play("checkpoint", -8.0)
		_song_wait = 1.6
	elif now != before and now <= 3:
		hud.show_popup(str(now), UI.SIGN, 0.6)
		audio.play("click", -4.0)


## Moves the ghost, or the other player, and keeps track of your own drive for the next ghost.
func _race_on(delta: float) -> void:
	if mode != Mode.JOURNEY or menu.visible:
		return
	if countdown <= 0.0 and _song_wait > 0.0:
		_song_wait -= delta
		if _song_wait <= 0.0 and number == 0:
			_show_song()
	if _recording and state == State.DRIVING and countdown <= 0.0:
		_recording.record(time + delta, distance, player)
		_replay.record(time + delta, distance, player, traffic)
	# The clock is moved on later in this step, but everybody is already where they are at its end.
	race.follow(time + (delta if state == State.DRIVING and countdown <= 0.0 else _end_time), player, distance)
	_notice_ghost(delta)
	if race.ghost:
		if countdown > 0.0:                                       # They roll to the start beside you.
			for ghost in race.racers:
				ghost.road_position = distance
				ghost.position.z = 0.0
	if split and state == State.DRIVING:
		place = race.place_of_player(distance)


## The name of the ghost only shows for a moment: at the start, and when one of you passes the other.
func _notice_ghost(delta: float) -> void:
	_ghost_note = maxf(0.0, _ghost_note - delta)
	if race.ghost == null:
		return
	var ahead := race.racers[0].road_position > distance
	if countdown > 0.0:
		_ghost_note = 2.0
	elif ahead != _ghost_ahead and time > 3.0:
		_ghost_note = 1.6
	_ghost_ahead = ahead


## Seconds behind the ghost; below 0 you are ahead. 0 without a ghost.
func behind_ghost() -> float:
	return time - race.ghost.time_at(distance) if race.ghost and countdown <= 0.0 else 0.0


static func difference(seconds: float) -> String:
	return "%+.1f S" % seconds


## The car rolls along on its own behind the main menu.
func _cruise(delta: float) -> void:
	distance += MENU_SPEED * delta
	oncoming.update(delta, distance, highway)
	player.model.roll_wheels(MENU_SPEED * delta)
	_place_world()
	camera.show_off(player, highway.frame_at(distance + LOOK_AHEAD).origin)


func _place_world() -> void:
	highway.scroll_to(distance)
	traffic.show_on(highway)
	if race.ghost:
		for ghost in race.racers:
			traffic.show_one(ghost, highway)
	# Turn everything to the real compass bearing, so the sun stays in the west.
	world.rotation.y = -deg_to_rad(highway.route.bearing_at(distance))


func _road_ahead() -> Vector3:
	return highway.frame_at(distance + LOOK_AHEAD).origin


func _update_hud() -> void:
	var shown := distance if state == State.DRIVING or state == State.PAUSED else _final_distance
	var facts := []
	if mode == Mode.JOURNEY:
		facts = ["%s   %.1f KM LEFT" % [split.score_for(number) if split and split.best_of > 1 else highway.map.name, maxf(highway.route.finish() - shown, 0.0) / 1000.0], Scores.clock(time), "%s / 2" % Race.ORDINALS[place - 1] if split else "NO GHOST YET" if race.ghost == null else ("GHOST  " if race.ghost.who == "" else race.ghost.who + "  ") + difference(behind_ghost()), "" if split else _next_medal()]
	else:
		facts = ["ENDLESS   %s" % Scores.clock(time), "%.2f KM" % (shown / 1000.0), "BEST  %.2f KM" % (scores.endless_distance / 1000.0), "LIVES  %d" % lives]
	hud.show_drive(player, facts, shown)
	hud.show_standings(race.standings(shown, time if state == State.FINISHED else 0.0) if not race.racers.is_empty() else [], shown, camera, split != null, split != null or _ghost_note > 0.0)
	hud.fit_view(split != null, camera.view == ChaseCamera.View.SEAT)
	hud.show_combo(combo, multiplier(), combo_left / COMBO_TIME)
	hud.show_lead(0.0 if split or mode != Mode.JOURNEY else behind_ghost())
	player.cockpit.update_screen(get_process_delta_time(), highway.route, shown, highway.route.checkpoints[highway.route.checkpoint_before(fposmod(shown, highway.route.length))].name)


## The best medal that is still possible, and its time.
func _next_medal() -> String:
	for medal in [3, 2, 1]:
		if time < Maps.medal_time(highway.map.id, medal):
			return "%s  %s" % [Maps.MEDALS[medal], Scores.clock(Maps.medal_time(highway.map.id, medal))]
	return ""


## Points out the next bend, about three seconds ahead. Red when you are too fast to hold it: brake.
func _show_next_bend() -> void:
	var sharpest := 0.0
	if state == State.DRIVING:
		for metres in range(0, int(player.speed * 3.1) + 20, 10):
			var curve := highway.route.bend_at(distance + metres)
			if absf(curve) > absf(sharpest):
				sharpest = curve
	if absf(sharpest) < 1.0 / 320.0:
		sharpest = 0.0
	_bend_is_red = sharpest != 0.0 and player.speed > player.hold_speed(sharpest)
	hud.show_bend(sharpest, _bend_is_red)


func _check_progress() -> void:
	var to_landmark: float = highway.map.landmark.at - distance
	if not _seen_landmark and to_landmark < 330.0 and time > 2.5:
		_seen_landmark = true
		if to_landmark > -60.0:
			hud.show_popup(highway.map.landmark.name, UI.NITRO, 1.8)
	var reached := highway.route.checkpoint_before(distance)
	if reached <= checkpoint:
		return
	checkpoint = reached
	if distance >= highway.route.finish():
		state = State.FINISHED
		_final_distance = highway.route.finish()
		if split:
			place = race.place_of_player(distance)
			audio.play("medal" if place == 1 else "finish", -7.0)
			hud.show_popup("YOU WIN!" if place == 1 else "FINISH!  2ND", UI.GREEN if place == 1 else UI.PAPER, 3.0)
			return
		var beaten := race.ghost != null and time < race.ghost.time
		var fastest := Ghost.load_for(highway.map.id, highway.route.finish(), career.car)
		var faster := fastest == null or time < fastest.time
		_result = career.finish(highway.map.id, time)
		_result.beaten = beaten
		_result.behind = time - race.ghost.time if race.ghost else 0.0
		_record = _result.record
		_finish_achievements()
		_recording.finish(time, distance, player)
		if faster:
			_recording.save()
		_recording = null
		audio.play("medal" if _result.medal > 0 else "finish", -7.0)
		hud.show_popup("YOU BEAT %s!" % ("YOUR GHOST" if race.ghost.who == "" else race.ghost.who) if beaten else "FINISH!", UI.NITRO if beaten else UI.MEDALS[_result.medal], 3.0)
	else:
		audio.play("checkpoint", -10.0)
		var gap := behind_ghost()
		hud.show_popup(highway.route.checkpoints[reached].name + ("   " + difference(gap) if gap != 0.0 else ""), UI.SIGN if gap == 0.0 else UI.GREEN if gap < 0.0 else UI.RED, 1.8)


func _finish_achievements() -> void:
	achievements.reach("first", 1)
	achievements.reach("trip", Maps.all().filter(func(info: Dictionary) -> bool: return career.finished.has(info.id)).size())
	var gold := Maps.all().filter(func(info: Dictionary) -> bool: return career.medal(info.id) == 3).size()
	achievements.reach("gold_1", gold)
	achievements.reach("gold_all", gold)
	achievements.mark("cars", career.car)
	if _result.medal == 3 and career.car == "angkot":
		achievements.reach("angkot", 1)
	if crashes == 0:
		achievements.reach("clean", 1)
		if highway.map.id == "alpine":
			achievements.reach("clean_hard", 1)
	if _result.beaten:
		achievements.reach("ghost" if race.ghost.who == "" else "friend", 1)
	if audio.raining:
		achievements.reach("storm", 1)
	_keep_achievements()


## What adds up while driving is written down when a drive ends, not sixty times a second.
func _keep_achievements() -> void:
	if split:
		return
	achievements.add("far", _metres / 1000.0)
	achievements.add("dirt", _dirt_metres / 1000.0)
	_metres = 0.0
	_dirt_metres = 0.0
	achievements.save()
	_toast.show_all(achievements.fresh)


## Those who drive against the traffic: you, and in split screen the other one.
func _threats() -> Array:
	var list := []
	for one: Game in [self, traffic.partner]:
		if one and one.player.height < 1.0 and one.player.position.x > one.player.other_left - 1.5:
			list.append([one.distance, one.player.position.x, one.player.speed])
		elif one:
			list.append([-1e9, 0.0, 0.0])
	return list


func _hear_horns() -> void:
	for horn in oncoming.horns:
		if horn.threat != number:
			continue
		var away: float = horn.car.road_position - distance
		audio.play("horn", -9.0 - clampf(away / 14.0, 0.0, 14.0), randf_range(1.02, 1.28), signf(horn.car.position.x - player.position.x))


## The rough land in the middle: bumps, and bushes that brush along the car.
func _meet_middle(from: float, delta: float) -> void:
	if state != State.DRIVING or player.wild <= 0.0:
		return
	camera.add_shake(player.wild * clampf(player.speed / 60.0, 0.0, 1.0) * 0.14)
	if player.landed > 2.0:
		audio.play("thud", clampf(player.landed * 1.4 - 22.0, -18.0, -8.0), 0.75)
		camera.add_shake(clampf(player.landed * 0.03, 0.08, 0.30))
		_rumble(0.6, 0.8, 0.18)
	if highway.middle.touched(from, distance, player.position.x) > 0:
		player.speed *= 0.97
		audio.play("kerb", -16.0, randf_range(1.3, 1.6))


## Close behind somebody the air is already moving. The pull builds up fast and stays a moment after you pull out, so you
## can use it to get past.
func _find_draft(delta: float) -> void:
	var pull := 0.0
	if state == State.DRIVING and not player.flying() and player.speed > 22.0:
		for vehicle in traffic.vehicles:
			if vehicle.parked or vehicle.wrecked or (vehicle is Racer and not split):
				continue
			var gap := -vehicle.position.z - (vehicle.model.size.z + player.model.size.z) / 2.0
			if gap < 0.5 or gap > DRAFT_LONG or absf(vehicle.position.x - player.position.x) > 1.5:
				continue
			pull = maxf(pull, (1.0 - 0.6 * gap / DRAFT_LONG) * clampf(vehicle.model.size.y / 1.9, 0.7, 1.0))
	var before := player.draft
	player.draft = move_toward(player.draft, pull, delta * (1.9 if pull > player.draft else 0.55))
	if before < 0.55 and player.draft >= 0.55 and time > _draft_said:
		_draft_said = time + 9.0
		hud.show_popup("SLIPSTREAM", UI.PAPER, 0.7)


func _give_hints(delta: float) -> void:
	if split or manual and not hints_in_tests:
		return
	hints.pass_time(delta)
	var route := highway.route
	var ahead := INF
	for vehicle in traffic.vehicles:
		if not vehicle is Racer and absf(vehicle.position.x - player.position.x) < 1.6 and vehicle.position.z < 0.0 and vehicle.speed < player.speed + 3.0:
			ahead = minf(ahead, -vehicle.position.z)
	_stuck = _stuck + delta if ahead < 32.0 and player.speed < 46.0 else 0.0
	var tip := ""
	if player.rough > 0.6:
		tip = hints.ask("dirt")
	elif _wrong_way:
		tip = hints.ask("wrong")
	elif _stuck > 1.2:
		tip = hints.ask("horn")
	elif player.nitro > 0.45 and not player.nitro_on and player.speed > 25.0:
		tip = hints.ask("nitro")
	elif time > 3.0 and ahead < 130.0:
		tip = hints.ask("close")
	if tip == "" and _bend_is_red:
		tip = hints.ask("brake")
	if tip == "" and highway.middle.wide_at(floori(distance / Route.CHUNK) + 4) > 26.0:
		tip = hints.ask("middle")
	if tip == "" and time > 45.0 and ahead < 60.0:
		tip = hints.ask("draft")
	if tip == "" and time > 70.0:
		tip = hints.ask("look")
	if tip != "":
		hud.show_hint(tip, Hints.SHOWN)


## Racing against the traffic is dangerous, so it fills the tank.
func _watch_wrong_way(delta: float) -> void:
	var wrong := player.position.x > player.other_left and player.speed > 20.0
	if wrong:
		player.add_nitro(delta * WRONG_WAY_NITRO)
		if not split:
			achievements.add("wrong_way", player.travelled / 1000.0)
		if not _wrong_way and time > _wrong_way_said:
			hud.show_popup("WRONG WAY!  MORE NITRO", UI.RED, 1.1)
			_wrong_way_said = time + 12.0
	_wrong_way = wrong


func _watch_achievements() -> void:
	_metres += player.travelled
	if player.rough > 0.8:
		_dirt_metres += player.travelled
	achievements.reach("speed_360", floorf(player.speed * 3.6))
	if mode == Mode.ENDLESS:
		achievements.reach("endless_10", distance / 1000.0)
		achievements.reach("endless_25", distance / 1000.0)
	if not achievements.fresh.is_empty():
		_toast.show_all(achievements.fresh)


func _overtook(overtake: Dictionary) -> void:
	var gap: float = overtake.gap
	var closing: float = overtake.closing
	var side := signf(overtake.vehicle.position.x - player.position.x)
	audio.play_pass(side, gap, closing)
	if gap < 4.0 and closing > 8.0:
		# The air it pushes aside hits you, a lorry more than a car.
		camera.gust(side, clampf(closing / 60.0, 0.1, 1.5) * (1.0 - gap / 4.0) * (clampf(overtake.vehicle.model.size.y / 1.7, 0.8, 2.0) if overtake.vehicle.model else 1.0))
	if gap < NEAR_MISS_GAP and closing > NEAR_MISS_CLOSING:
		near_misses += 1
		# The closer the pass, the bigger the refill: 16% to 30% of the tank.
		combo += 1
		combo_left = COMBO_TIME
		best_combo = maxi(best_combo, combo)
		if not split:
			for id: String in ["near_100", "near_1000"]:
				achievements.add(id)
			achievements.reach("combo_10", combo)
			achievements.reach("combo_20", combo)
			if _last_pass and time - _last_pass.at < 0.40 and _last_pass.side != side:
				achievements.add("thread_1")
				achievements.add("thread_50")
				_last_pass = {}
			else:
				_last_pass = {"at": time, "side": side}
		# A combo fills the tank faster, up to twice as fast.
		player.add_nitro((0.16 + 0.14 * clampf(1.0 - gap / NEAR_MISS_GAP, 0.0, 1.0)) * (0.75 + 0.25 * multiplier()))
		if combo in COMBO_STEPS and combo > 1:
			hud.show_popup("COMBO x%d" % multiplier(), UI.SIGN, 0.8)
		else:
			if Hud.full or split:
				hud.show_near_miss(gap)
		audio.near_miss(side, combo)
		_rumble(0.45, 0.0, 0.09)


func multiplier() -> int:
	var level := 1
	for i in COMBO_STEPS.size():
		if combo >= COMBO_STEPS[i]:
			level = i + 1
	return level


func _end_combo() -> void:
	combo = 0
	combo_left = 0.0


## Decides what a contact with traffic does: motorbikes only slow you down, soft touches bounce, hard hits end the run.
func _touch(hit: TrafficVehicle) -> void:
	var side := signf(hit.position.x - player.position.x)
	if side == 0.0:
		side = 1.0
	var closing := player.speed - hit.speed
	if hit.kind == "motorbike":
		bikes_hit += 1
		traffic.knock_over(hit, side, player.speed)
		player.bump(player.speed * BIKE_SLOWDOWN, player.side_velocity * 0.5)
		audio.play("thud", -9.0, 1.3, side)
		camera.add_shake(0.22)
		_rumble(0.7, 0.8, 0.28)
		hud.show_popup("MOTORBIKE HIT", UI.RED, 0.8)
		return
	var reach := (hit.model.size + player.model.size) / 2.0
	var over_side := reach.x - Traffic.FORGIVING + 0.12 - absf(hit.position.x - player.position.x)
	var over_end := reach.z - absf(hit.position.z)
	# Little overlap sideways means the flanks or a corner touched, not the whole front.
	var flank := over_side < 1.0 and over_end > minf(0.9, over_side)
	# Mirrors touching at full speed is bad luck; anything more with an oncoming car is a head-on crash.
	var head_on := hit.oncoming and not hit.wrecked and over_side > 0.35
	if head_on or (flank and absf(player.side_velocity) > HARD_SWERVE) or (not flank and absf(closing) > HARD_REAR):
		_smash(hit, side, absf(closing) + absf(player.side_velocity), flank)
		return
	rubs += 1
	camera.add_shake(0.12)
	_rumble(0.6, 0.5, 0.16)
	audio.play("thud", -11.0, randf_range(0.92, 1.12), side if flank else 0.0)
	if flank:
		player.position.x = hit.position.x - side * (reach.x - Traffic.FORGIVING + 0.02)
		player.bump(player.speed * 0.93, -side * 1.8)
	else:
		# Stay just behind it (or just ahead, if it ran into you).
		var behind := hit.position.z < 0.0
		distance = hit.road_position + (-reach.z if behind else reach.z)
		if behind:
			player.bump(hit.speed * 0.85, player.side_velocity)
			hit.speed += maxf(closing, 0.0) * 0.4
			if hit.speed < PlayerCar.STANDING:
				player.ghost = PlayerCar.GHOST_STANDING
		traffic.place(distance)


## Beyond the dirt: trees, rocks and houses are solid, and where the land ends or the sea begins the car is put back.
func _meet_land() -> void:
	if state != State.DRIVING:
		player.lost = false
		return
	if _no_ground >= 0:
		# Beside a bridge there is nothing to drive on, and beside a tunnel stands the hill.
		if _no_ground == Route.Limit.SOLID and player.speed > SOLID_SPEED:
			_smash(null, 0.0, player.speed * 0.6, false)
			if state != State.DRIVING:
				return
		_back_on_road()
		return
	var solid := highway.solid_at(distance, player.position.x, player.model.size.x / 2.0, player.model.size.z * 0.45)
	if solid.z > 0.0:
		var side := 1.0 if player.position.x >= solid.x else -1.0
		player.position.x = solid.x + side * (solid.z + player.model.size.x / 2.0 + 0.15)
		if player.speed > SOLID_SPEED:
			_smash(null, -side, player.speed * 0.6, false)
			if state != State.DRIVING:
				return
		else:
			camera.add_shake(0.10)
			audio.play("kerb", -13.0, randf_range(0.92, 1.12), -side)
		player.speed = minf(player.speed, 5.0)
	if player.lost or highway.under_water(player.under):
		_back_on_road()


func _back_on_road() -> void:
	var half := player.model.size.x / 2.0 + 0.4
	var x := clampf(player.position.x, player.paved_left + half, player.paved_right - half)
	if player.other_left < INF:
		var far := clampf(player.position.x, player.other_left + half, player.other_right - half)
		if absf(far - player.position.x) < absf(x - player.position.x):
			x = far
	player.back_on_road(x)
	_beyond = 0.0
	_end_combo()
	camera.snap_to(player, _road_ahead())
	hud.blink()
	hud.show_popup("BACK ON THE ROAD", UI.SIGN, 1.4)
	audio.play("kerb", -12.0, 0.8)


## Which side of the road you are scraping along.
func _wall_side() -> float:
	return -1.0 if player.position.x - player.wall_left < player.wall_right - player.position.x else 1.0


var _beyond := 0.0               # Metres the car is into the rough land beyond the dirt.
var _no_ground := -1             # Route.Limit.DROP or SOLID where the car has no ground under it, otherwise -1.
var _walled := Vector2(-INF, INF)    # The room the car had in the last step.


## A fence, a rail or a tunnel wall begins here and the car is right in front of its end: that is a crash, not a push.
func _meet_wall_end(room: PackedFloat32Array) -> void:
	var half := player.model.size.x / 2.0
	var into := maxf(room[0] + half - player.position.x if int(room[2]) == Route.Limit.WALL else 0.0, player.position.x - (room[1] - half) if int(room[3]) == Route.Limit.WALL else 0.0)
	var was_free := player.position.x - half > _walled.x - 0.05 and player.position.x + half < _walled.y + 0.05
	_walled = Vector2(room[0] if int(room[2]) == Route.Limit.WALL else -INF, room[1] if int(room[3]) == Route.Limit.WALL else INF)
	if into > 0.3 and was_free and state == State.DRIVING and player.speed > SOLID_SPEED and player.ghost <= 0.0:
		_smash(null, 1.0 if player.position.x - room[0] < room[1] - player.position.x else -1.0, player.speed * 0.6, false)


## How wide the road is here, for the car.
func _measure_road() -> void:
	var lines := highway.route.lines_at(distance)
	var room := highway.route.room_at(distance, player.position.x)
	player.paved_left = lines[Route.Line.EDGE_LEFT]              # The emergency lane is asphalt, too.
	player.paved_right = highway.route.paved_right(distance)
	player.other_left = lines[Route.Line.OTHER_LEFT] if highway.route.kind_at(distance) == Route.Kind.DIVIDED else INF
	player.other_right = lines[Route.Line.EDGE_RIGHT]
	_no_ground = int(room[2]) if room[0] > room[1] else -1
	if _no_ground >= 0:
		return
	_meet_wall_end(room)
	player.wall_left = room[0]
	var far_side := player.position.x > (lines[Route.Line.RIGHT] + lines[Route.Line.OTHER_LEFT]) / 2.0 and highway.route.kind_at(distance) == Route.Kind.DIVIDED
	# Where the room ends without a wall, the land has ended: the car is put back on the road.
	player.open_land = int(room[2]) == Route.Limit.END
	player.open_right = int(room[3]) == Route.Limit.END
	# Metres into the rough land beyond the dirt, on either side.
	_beyond = 0.0
	if player.position.x < lines[Route.Line.EDGE_LEFT]:
		_beyond = maxf(0.0, lines[Route.Line.EDGE_LEFT] - player.position.x - highway.route.dirt_at(distance))
	elif far_side and player.position.x > lines[Route.Line.EDGE_RIGHT]:
		_beyond = maxf(0.0, player.position.x - lines[Route.Line.EDGE_RIGHT] - highway.route.far_dirt_at(distance))
	player.wall_right = room[1]


func _touch_wall() -> void:
	if player.wall_impact > HARD_WALL and player.speed > WALL_SPEED:
		_smash(null, _wall_side(), player.speed * 0.6, true)
	else:
		camera.add_shake(0.10)
		audio.play("kerb", -13.0, randf_range(0.92, 1.12), _wall_side())


## A hard crash. In a race it costs a lot of speed and a moment to recover, and you drive on.
## In endless mode it costs one of three lives. `hit` is null when it was the wall.
func _smash(hit: TrafficVehicle, side: float, impact: float, flank: bool) -> void:
	crashes += 1
	_end_combo()
	if mode == Mode.ENDLESS:
		lives -= 1
		if lives <= 0:
			_crash(hit, impact)
			return
	var before := player.speed
	var after := before * (0.62 if flank else 0.5)
	if hit:
		if not flank:
			after = PlayerCar.speed_after(before, player.car.mass, hit.speed, PlayerCar.MASSES.get(hit.kind, 1500.0))
		if hit.oncoming:
			oncoming.wreck(hit)
			_recover = 6.0
		else:
			traffic.wreck(hit, side, after * 1.08)
	player.smash(after, -side * (4.5 if hit == null else 2.2))
	audio.play_crash(clampf(impact * 0.25 - 11.0, -9.0, -2.0), side if flank else 0.0)
	camera.add_shake(clampf(impact * 0.014, 0.2, 0.65))
	_rumble(1.0, 1.0, 0.5)
	var text := ("HEAD-ON!  " if hit and hit.oncoming else "CRASH!  ") + "-%d KM/H" % roundi((before - after) * 3.6)
	if mode == Mode.ENDLESS:
		text += "    %s LEFT" % ("1 LIFE" if lives == 1 else "%d LIVES" % lives)
	hud.show_popup(text, UI.RED, 1.2)


## The end of an endless run.
func _crash(hit: TrafficVehicle, impact: float) -> void:
	state = State.CRASHED
	_final_distance = distance
	_record = scores.add_endless(distance, near_misses)
	_keep_achievements()
	if hit:
		hit.wrecked = true
		hit.speed = (hit.speed + player.speed) / 2.0
	player.crash(impact)
	hud.show_crash(true)
	audio.play_crash(clampf(impact * 0.25 - 9.0, -7.0, -1.0))
	camera.add_shake(clampf(impact * 0.012, 0.1, 0.6))
	_rumble(1.0, 1.0, 0.65)


func _retry() -> void:
	new_round(mode)


func _show_result() -> void:
	hud.show_crash(false)
	var to_menu := ["Main menu", _leave]
	if state == State.FINISHED:
		var rows := [["TIME", Scores.clock(time), UI.PAPER], ["BEST", Scores.clock(career.times[highway.map.id]), UI.GREEN if _record else UI.DIM], ["%d NEAR MISSES, BEST COMBO" % near_misses, str(best_combo), UI.NITRO], ["CRASHES", str(crashes) if crashes > 0 else "NONE", UI.PAPER if crashes > 0 else UI.GREEN]]
		if _result.behind != 0.0:
			rows.insert(2, ["GHOST" if race.ghost.who == "" else race.ghost.who, difference(_result.behind), UI.GREEN if _result.behind < 0.0 else UI.RED])
		var title: String = Maps.MEDALS[_result.medal] if _result.medal > 0 else "FINISHED"
		menu.open(title, highway.map.route, rows, [["Drive again", _retry], ["Replay", _start_replay], ["Maps", _leave_to.bind(true)], ["Garage", _leave_to.bind(false)], to_menu], UI.MEDALS[_result.medal])
	else:
		menu.open("NEW RECORD" if _record else "CRASHED", highway.map.route, [["DISTANCE", "%.2f km" % (_final_distance / 1000.0)], ["BEST", "%.2f km" % (scores.endless_distance / 1000.0), UI.GREEN if _record else UI.DIM],
			["%d NEAR MISSES, BEST COMBO %d" % [near_misses, best_combo], "", UI.PAPER]], [["Try again", _retry], to_menu], UI.SIGN if _record else UI.PAPER)


## Shows the drive again from beside the road. The ghosts drive along.
func _start_replay() -> void:
	if _replay == null or _replay.length() < 1.0:
		return
	state = State.REPLAY
	_replay.start(traffic)
	oncoming.clock = _replay.clock
	player.show_from(false, true)
	player.model.set_fade(0.0)
	camera._was = -1
	menu.open_replay("REPLAY     %s     %s" % [highway.map.name, Scores.clock(time)])


func _play_replay(delta: float) -> void:
	player.grade = highway.route.grade_at(distance)
	var at := _replay.play(delta, player, traffic)
	if at < 0.0:
		_end_replay()
		return
	distance = at
	race.follow(_replay._now, player, distance)
	oncoming.update(delta, distance, highway, _threats())
	_place_world()
	_replay.film(delta, camera, player, highway, distance)


func _end_replay() -> void:
	traffic.clear()
	_replay._twins.clear()
	state = State.FINISHED
	distance = _final_distance
	player.speed = 0.0
	player.boost = 0.0
	player._flames.show_boost(0.0)
	_place_world()
	camera.snap_to(player, _road_ahead())
	_show_result()


func _leave() -> void:
	_keep_endless()
	show_main_menu()


func _start_over() -> void:
	_keep_endless()
	new_round(mode)


## A paused endless run that ends here still counts.
func _keep_endless() -> void:
	if mode == Mode.ENDLESS and state == State.PAUSED:
		scores.add_endless(distance, near_misses)


func _leave_to(maps: bool) -> void:
	show_main_menu()
	_open_career(maps)


func _toggle_pause() -> void:
	if state == State.DRIVING:
		state = State.PAUSED
		Controls.quiet()
		menu.open("PAUSED", highway.map.route, [["TIME", Scores.clock(time)]], [["Continue", _toggle_pause], ["Start over", _start_over],
			["Settings", sound_menu.open], ["Give up", _leave]], UI.PAPER, GameMenu.DRIVE_HINTS)
	elif state == State.PAUSED:
		state = State.DRIVING
		menu.close()


func _on_sound_closed() -> void:
	menu.focus_first()
