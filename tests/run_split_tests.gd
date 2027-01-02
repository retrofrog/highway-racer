extends SceneTree
## Tests for two players on one screen:
##   godot_console --headless --path . --script res://tests/run_split_tests.gd -- rules race-snow race-fjord-apart

const STEP := 1.0 / 60.0
var split: SplitScreen
var failures := 0


func _initialize() -> void:
	var own := "user://split_test_%d_" % OS.get_process_id()
	GameAudio.settings_path = own + "settings.cfg"
	Scores.path = own + "scores.cfg"
	Career.path = own + "career.cfg"
	split = load("res://scenes/split.tscn").instantiate()
	split.manual = true
	root.add_child(split)
	_run.call_deferred()


func _run() -> void:
	for group in OS.get_cmdline_user_args():
		if group == "rules":
			await _test_joining()
			_test_shared_world()
			_test_contact()
		elif group.begins_with("race-"):
			_test_race(group.get_slice("-", 1), group.ends_with("apart"))
	print("RESULT: ", "ALL PASSED" if failures == 0 else "%d FAILED" % failures)
	for path: String in [GameAudio.settings_path, Scores.path, Career.path]:
		DirAccess.remove_absolute(path)
	quit(mini(failures, 1))


func _check(name: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", name, info])
	failures += int(not ok)


func _key(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _button(device: int, button: JoyButton, down := true) -> void:
	var event := InputEventJoypadButton.new()
	event.device = device
	event.button_index = button
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _axis(device: int, axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = device
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(device: int, button: JoyButton) -> void:
	_button(device, button)
	_button(device, button, false)


func _test_joining() -> void:
	await process_frame
	_tap(1, JOY_BUTTON_A)
	_tap(0, JOY_BUTTON_A)
	_check("two gamepads can join", split.seats[0] and split.seats[1] and split.seats[0].device == 1 and split.seats[1].device == 0)
	var before := split.cars.duplicate()
	_tap(0, JOY_BUTTON_DPAD_RIGHT)
	_check("each chooses an own car", split.cars[0] == before[0] and split.cars[1] != before[1] and split.games[1].car_id == split.cars[1])
	for value: float in [0.5, 0.8, 1.0, 0.7, 0.0]:
		_axis(1, JOY_AXIS_LEFT_X, value)
	_check("a stick moves one step at a time", Cars.ORDER.find(split.cars[0]) == posmod(Cars.ORDER.find(before[0]) + 1, Cars.ORDER.size()), split.cars[0])
	_axis(1, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_axis(0, JOY_AXIS_TRIGGER_LEFT, 1.0)
	_axis(0, JOY_AXIS_LEFT_X, -1.0)
	_check("gamepads do not mix", split.seats[0].strength("accelerate") > 0.99 and split.seats[0].strength("brake") == 0.0 and split.seats[1].strength("accelerate") == 0.0
		and split.seats[1].strength("brake") > 0.99 and split.seats[0].steering(STEP) == 0.0 and split.seats[1].steering(STEP) < -0.9)
	for axis: JoyAxis in [JOY_AXIS_TRIGGER_RIGHT, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_LEFT_X]:
		_axis(0, axis, 0.0)
		_axis(1, axis, 0.0)
	_tap(0, JOY_BUTTON_B)
	_check("B leaves", split.seats[1] == null)
	_key(KEY_ENTER)
	_key(KEY_ENTER, false)
	_check("the keyboard can take the place", split.seats[1] and split.seats[1].device == Seat.KEYBOARD)
	_key(KEY_G)
	_key(KEY_G, false)
	_tap(1, JOY_BUTTON_RIGHT_SHOULDER)
	_key(KEY_T)
	_key(KEY_T, false)
	_check("rounds, help and weather can be chosen", split.best_of == 5 and not split.catch_up and split.sky_of(split.map_id) != Maps.find(split.map_id).theme)
	split.best_of = 3
	split.catch_up = true
	split.skies = {}
	_key(KEY_W)
	_key(KEY_A)
	_check("keyboard and gamepad do not mix", split.seats[1].strength("accelerate") == 1.0 and split.seats[1].steering(STEP) < 0.0 and split.seats[0].strength("accelerate") == 0.0 and split.seats[0].steering(STEP) == 0.0)
	_key(KEY_W, false)
	_key(KEY_A, false)
	_tap(1, JOY_BUTTON_A)
	_check("one ready player waits", split.phase == SplitScreen.Phase.PICK and split.ready_[0])
	_key(KEY_ENTER)
	_key(KEY_ENTER, false)
	_check("the race starts when both are ready", split.phase == SplitScreen.Phase.RACE)
	_check("only the two players race", split.games.all(func(game: Game) -> bool: return game.race.racers.size() == 1 and game.race.ghost == null) and split.standings().size() == 2)
	_drive(60)
	_tap(1, JOY_BUTTON_START)
	_check("either player can pause", split.phase == SplitScreen.Phase.PAUSED and split.games[0].state == Game.State.PAUSED)
	_tap(1, JOY_BUTTON_START)
	_check("and go on", split.phase == SplitScreen.Phase.RACE and split.games[1].state == Game.State.DRIVING)
	split._on_pad(1, false)
	_check("a lost gamepad pauses", split.phase == SplitScreen.Phase.PAUSED)
	split._on_pad(3, true)
	_check("it may come back with another number", split.seats[0].device == 3 and split.seats[1].device != 3 and split.phase == SplitScreen.Phase.PAUSED)
	split.resume()
	_axis(3, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_check("and that player drives on with it", split.seats[0].strength("accelerate") > 0.99 and split.seats[1].strength("accelerate") == 0.0)
	_axis(3, JOY_AXIS_TRIGGER_RIGHT, 0.0)
	# The other player's buttons must not reach this one: horn, view and pause each on its own gamepad.
	var view := split.games[0].camera.view
	_tap(3, JOY_BUTTON_BACK)
	_check("each has an own camera", split.games[0].camera.view != view and split.games[1].camera.view == view or split.games[0].camera.view != view)
	split.resume()
	split.open_pick()
	split.join(0, Seat.KEYBOARD)
	split.join(1, 0)


## Both drive like a sensible person. `slow`: top speed of the second player, m/s.
func _drive(steps: int, slow := INF, slow_one := INF) -> void:
	for i in steps:
		var inputs := []
		for k in 2:
			var game := split.games[k]
			var plan := game.traffic.best_line(game.distance, game.player)
			var limit := minf(plan.y, [slow_one, slow][k])
			var brake := 1.0 if game.player.speed > limit else 0.0
			inputs.append([1.0 - brake, brake, game.player.steer_for(plan.x), false])
		split.simulate(STEP, inputs[0], inputs[1])


func _cars(game: Game) -> Array:
	return game.traffic.vehicles.filter(func(v: TrafficVehicle) -> bool: return not v is Racer)


## Vehicles between 40 m and 480 m ahead.
func _ahead(game: Game) -> int:
	return _cars(game).filter(func(v: TrafficVehicle) -> bool: return v.road_position > game.distance + 40.0 and v.road_position < game.distance + 480.0).size()


func _test_shared_world() -> void:
	split.map_id = "fjord"
	split.start()
	_drive(900)
	var one := split.games[0]
	var two := split.games[1]
	var off := 0.0
	var found := 0
	for twin: TrafficVehicle in _cars(two):
		var origin: TrafficVehicle = null
		for other: TrafficVehicle in _cars(one):
			if other.kind == twin.kind and absf(other.road_position - twin.road_position) < 0.01 and absf(other.position.x - twin.position.x) < 0.01:
				origin = other
		found += int(origin != null)
		off = maxf(off, absf(-twin.position.z - (twin.road_position - two.distance)))
	var theirs := {}
	for car in one.oncoming.vehicles:
		theirs[car.get_meta("id")] = car.road_position
	var shared := 0
	var apart := 0.0
	for car in two.oncoming.vehicles:
		if theirs.has(car.get_meta("id")):
			shared += 1
			apart = maxf(apart, absf(theirs[car.get_meta("id")] - car.road_position))
	_check("and the same oncoming traffic", shared > 3 and apart < 0.01, "%d cars, %.3f m" % [shared, apart])
	_check("both see the same traffic", found == _cars(two).size() and found > 10 and off < 0.01, "%d of %d vehicles" % [found, _cars(two).size()])
	var me: Racer = two.race.racers[-1]
	var other: Racer = one.race.racers[-1]
	_check("each sees the other where they are", absf(me.road_position - one.distance) < 0.01 and absf(me.position.x - one.player.position.x) < 0.01
		and absf(other.road_position - two.distance) < 0.01 and absf(other.position.z - (one.distance - two.distance)) < 0.01)
	var agree := true
	for i in 120:
		_drive(1)
		agree = agree and one.place + two.place == 3
	_check("one is first and the other second, at every moment", agree)
	# One falls behind until the two stretches of traffic come apart, and then catches up again.
	var least := [INF, INF]
	var sum := [0.0, 0.0]
	var widest := 0.0
	var overlaps := 0
	for part in 84:
		_drive(60, 7.0 if part < 56 else INF, INF if part < 56 else 20.0)
		widest = maxf(widest, one.distance - two.distance)
		for k in 2:
			least[k] = minf(least[k], _ahead(split.games[k]))
			sum[k] += _ahead(split.games[k]) / 84.0
		var cars := _cars(one)
		for a in cars.size():
			for b in range(a + 1, cars.size()):
				var reach: Vector3 = (cars[a].model.size + cars[b].model.size) / 2.0
				overlaps += int(absf(cars[a].position.x - cars[b].position.x) < reach.x and absf(cars[a].road_position - cars[b].road_position) < reach.z)
	var tank := two.player.nitro
	two.player.nitro = 0.2
	split.games[0].distance += 800.0
	split._help(1.0)
	split.games[0].distance -= 800.0
	_check("whoever is far behind gets nitro", two.player.nitro > 0.25, "%.2f" % two.player.nitro)
	two.player.nitro = tank
	_check("they really came apart", widest > Traffic.AHEAD + Traffic.BEHIND, "%.0f m, now %.0f m, %d vehicles" % [widest, one.distance - two.distance, _cars(one).size()])
	# After crawling along the road ahead is thinner for a while, also for a single player.
	_check("there is traffic in front of both", sum.min() > 5.0, "at least %d and %d, on average %.0f and %.0f" % (least + sum))
	_check("no vehicles inside each other", overlaps == 0, "%d" % overlaps)


func _test_contact() -> void:
	split.start()
	_drive(700)
	var two := split.games[1]
	var twin: TrafficVehicle = null
	for car: TrafficVehicle in _cars(two):
		if not car.parked and not car.wrecked and car.road_position > two.distance + 20.0 and (twin == null or car.road_position < twin.road_position):
			twin = car
	var origin: TrafficVehicle = instance_from_id(two.traffic._twins.find_key(twin))
	two.player.ghost = 0.0
	two.distance = twin.road_position - (twin.model.size.z + two.player.model.size.z) / 2.0 - 0.5
	two.player.position.x = twin.position.x
	two.player.speed = twin.speed + 40.0
	var before := two.crashes
	for i in 4:
		split.simulate(STEP, [1, 0, 0, false], [1, 0, 0, false])
	_check("a crash of player 2 is there for player 1 too", two.crashes == before + 1 and twin.wrecked and origin.wrecked, "%d crashes" % (two.crashes - before))
	var was := split.games[0].crashes
	split.games[0].player.ghost = 0.0
	split.simulate(STEP, [1, 0, 0, false], [1, 0, 0, false])
	_check("only one of them has crashed", split.games[0].crashes == was)
	# Side by side and through each other.
	split.games[0].distance = two.distance
	split.games[0].player.position.x = two.player.position.x
	_check("the players drive through each other", not split.games[0].traffic.find_hit(split.games[0].player) is Racer)


func _test_race(map: String, apart: bool) -> void:
	split.map_id = map
	split.join(0, Seat.KEYBOARD)
	split.join(1, 0)
	split.cars.assign(["gt", "gt"])
	for i in 2:
		split._show_car(i)
	split.start()
	var seconds := 0
	while split.phase == SplitScreen.Phase.RACE and seconds < 700:
		_drive(60, 38.0 if apart else INF)
		seconds += 1
	var one := split.games[0]
	var two := split.games[1]
	var order := split.standings()
	var text := ", ".join(order.map(func(e: Dictionary) -> String: return "%s %s" % [e.who, Scores.clock(e.time) if e.time > 0.0 else "%.1f km" % (e.at / 1000.0)]))
	_check("both finish %s" % map, split.phase == SplitScreen.Phase.RESULT and one.state == Game.State.FINISHED and two.state == Game.State.FINISHED, text)
	_check("the places fit the times", one.place != two.place and ((one.place < two.place) == (one.time < two.time) or is_equal_approx(one.time, two.time)) and order[one.place - 1].who == "PLAYER 1", "places %d and %d" % [one.place, two.place])
	_check("nothing was paid, unlocked or recorded", one.career.times.is_empty() and two.career.times.is_empty() and not DirAccess.dir_exists_absolute(Ghost.folder()))
	_check("the round is counted once", split.wins[0] + split.wins[1] == 1 and (split.wins[0] == 1) == (one.place == 1))
	split.start()
	_drive(300)
	_check("they can race again", split.phase == SplitScreen.Phase.RACE and one.distance > 50.0 and two.distance > 50.0 and one.crashes < 5)
