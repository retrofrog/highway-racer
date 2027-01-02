extends SceneTree
## Headless gameplay checks:
##   godot_console --headless --path . --script res://tests/run_tests.gd
## Add "-- basics", "-- traffic", "-- finish" or "-- bot" to run one group. "bot1" to "bot4" and
## "finish1" to "finish4" are quarters, to run side by side.

const STEP := 1.0 / 60.0

var game: Game
var failures := 0
var _seen: Array[float] = []
var _tick := 0
var _finger := 0.0
var _sloppy := 1.0                # 1 = ordinary player, 2 = twice as late and inaccurate.
var _bend_end := 0
var _brakes: Array[bool] = []


func _initialize() -> void:
	GameAudio.settings_path = "user://test_settings_%d.cfg" % OS.get_process_id()
	Scores.path = "user://test_scores_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Scores.path)
	Career.path = "user://test_career_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Career.path)
	DirAccess.remove_absolute(GameAudio.settings_path)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	_run.call_deferred()


func _run() -> void:
	game.manual = true
	game.career.car = "gt"
	game.use_car("gt")
	var groups := OS.get_cmdline_user_args()
	if groups.is_empty():
		groups = PackedStringArray(["basics", "hands", "career", "traffic", "bot"])
	if "basics" in groups:
		_test_models()
		_test_speed()
		_test_route()
		_test_journey()
		_test_brakes()
		_test_contacts()
		_test_city()
		_test_bends_need_care()
		await _test_keys()
		_test_views()
		_test_driver()
		_test_bends_are_drawn()
		_test_steering_and_barriers()
		_test_steering_feel()
		_test_off_road()
		_test_nitro()
		_test_near_miss()
		_test_sound()
		_test_sound_menu()
		_test_display()
		_test_crash_and_restart()
		_test_standing_wreck()
		_test_pause_and_keys()
		await _test_gamepad()
	if "career" in groups:
		_test_career()
		_test_music()
		_test_own_music()
		_test_wind_is_quiet()
		_test_rough_middle()
		_test_walls()
		_test_open_ground()
		_test_slipstream()
		_test_oncoming_react()
		_test_hints()
		_test_menus()
		_test_achievements()
		_test_dirt()
		_test_middle()
	for group in groups:
		if group.begins_with("drive-"):
			_test_map(group.get_slice("-", 1), group.get_slice("-", 2), group.get_slice("-", 3))
	if "hands" in groups:
		_test_hands()
	if "traffic" in groups:
		_test_ghost()
		_test_ghost_is_smooth()
		_test_friends()
		_test_combo()
		_test_sky()
		_test_weather()
		_test_sounds()
		_test_replay()
		_test_hills()
		_test_traffic_behaves()
		_test_oncoming()
		_test_variety()
	if "bot" in groups:
		_test_bot(range(12))
	# The same drives in four parts, to run side by side.
	for part in 4:
		if "bot%d" % (part + 1) in groups:
			_test_bot(range(part * 3, part * 3 + 3))
	print("RESULT: ", "ALL PASSED" if failures == 0 else "%d FAILED" % failures)
	DirAccess.remove_absolute(GameAudio.settings_path)
	DirAccess.remove_absolute(Scores.path)
	Ghost.forget_all()
	DirAccess.remove_absolute(Career.path)
	quit(mini(failures, 1))


func _check(name: String, ok: bool, info := "") -> void:
	print("%s  %s  %s" % ["ok  " if ok else "FAIL", name, info])
	if not ok:
		failures += 1


func _start(seed_value: int, with_traffic := true) -> void:
	game.traffic.road_seed = seed_value
	game.new_round()
	if not with_traffic:
		_clear_traffic()


## For tests about speed: keeps the car straight in the middle, whatever the road does.
func _hold_lane() -> void:
	game.player.position.x = 0.0
	game.player.heading = 0.0


func _clear_traffic() -> void:
	game.race.clear()
	game.traffic.stop_spawning()


## What you see must match what you can hit.
func _test_models() -> void:
	for kind: String in CarModel.SPECS:
		var car := CarModel.create(kind, Color.RED)
		game.add_child(car)
		var body: MeshInstance3D = car.find_child("Body", true, false)
		var box := body.global_transform * body.get_aabb()
		var off := (box.size - car.size).abs()
		_check(kind + " model fits its collision box", car._wheels.size() >= 2 and off.x < 0.45 and off.z < (0.45 if kind == "motorbike" else 0.25)
			and box.end.y <= car.size.y + 0.1 and absf(box.get_center().z) < 0.12, "%.2f x %.2f x %.2f m" % [box.size.x, box.end.y, box.size.z])
		car.free()


func _test_speed() -> void:
	_start(1, false)
	game.player.speed = 0.0
	var times := {}
	var peak := 0.0
	for i in 60 * 120:
		game.simulate(STEP, 1, 0, 0)
		peak = maxf(peak, game.player.speed)
		game.distance = 40.0           # Stay on the straight at the start.
		_hold_lane()
		for kmh: int in [100, 200, 250, 300]:
			if not times.has(kmh) and game.player.speed * 3.6 >= kmh:
				times[kmh] = i * STEP
	_check("0-100 like a sports car", times.has(100) and times[100] > 2.0 and times[100] < 4.0, "%.1f s" % times.get(100, INF))
	_check("200 comes quickly", times.has(200) and times[200] > 4.5 and times[200] < 9.0, "%.1f s" % times.get(200, INF))
	_check("250 fits on the longer straights", times.has(250) and times[250] > 7.0 and times[250] < 15.0, "%.1f s, 300 after %.1f s" % [times.get(250, INF), times.get(300, INF)])
	_check("tops out at its rated speed", absf(peak - game.player.top_speed) < 2.0, "%.0f km/h" % (peak * 3.6))
	_check_road()
	var stopping := 0.0
	while game.player.speed > 0.0 and stopping < 20.0:
		game.simulate(STEP, 0, 1, 0)
		stopping += STEP
	_check("brakes hard from top speed", stopping > 2.0 and stopping < 5.0, "%.1f s" % stopping)


## Every road piece must start exactly where the previous one ends, near and far.
func _check_road() -> void:
	var worst := 0.0
	for distance: float in [0.0, 730.0, 1399.0, 9001.0, 13399.0, 13430.0, 50000.0, game.distance]:
		game.highway.scroll_to(distance)
		worst = maxf(worst, game.highway.frame_at(distance).origin.length())
		for i in range(-8, 66):
			var joint := (floorf(distance / Route.NODE) + i) * Route.NODE
			var before := game.highway.frame_at(joint - 0.001)
			var after := game.highway.frame_at(joint + 0.001)
			worst = maxf(worst, maxf(before.origin.distance_to(after.origin), before.basis.z.distance_to(after.basis.z)))
	game.highway.scroll_to(game.distance)
	_check("road joins up everywhere", worst < 0.01, "worst gap %.4f m" % worst)


func _test_route() -> void:
	var route := game.highway.route
	_check("the route is as long as designed", absf(route.length - Maps.find("sakura").track.km * 1000.0) < 90.0, "%.2f km" % (route.length / 1000.0))
	_test_as_designed()
	var steepest := 0.0
	for metres in range(0, int(route.length), 5):
		steepest = maxf(steepest, absf(route.bend_at(metres + 1.0) - route.bend_at(metres)))
	_check("bends tighten gradually", steepest < 0.02, "%.5f per m" % steepest)
	_test_lanes()
	_check("all road strips exist", game.highway._strips.size() == Highway.Strip.size() and game.highway._strips.all(func(m: ArrayMesh) -> bool: return m.get_surface_count() > 0))


## Every road must have room for its lanes.
func _test_lanes() -> void:
	var narrow := INF
	var wide := 0.0
	var wrong := []
	var counts := {}
	var few := 0
	for info: Dictionary in Maps.all():
		var road := Route.new(info.id)
		for chunk in road.chunks:
			var at := (chunk + 0.5) * Route.CHUNK
			var l := road.lines_at(at)
			counts["%d+%d" % [road.lanes_at(at), road.other_lanes_at(at)]] = true
			few += int(road.lanes_at(at) < 3 or road.other_lanes_at(at) in [1, 2])
			narrow = minf(narrow, road.lane_width(at))
			wide = maxf(wide, road.lane_width(at))
			var sorted := l[0] <= l[1] and l[1] < l[2] and l[5] >= l[2]
			if road.other_lanes_at(at) > 0:
				sorted = sorted and l[2] <= l[3] + 0.001 and l[3] < l[4] and l[4] <= l[5]
			if not sorted or (road.kind_at(at) == Route.Kind.ONE_WAY) != (road.other_lanes_at(at) == 0):
				wrong.append("%s %d" % [info.id, at])
	# Land beside one stretch must not reach over another one, behind a corner or between hairpins.
	var covered := 0
	var checked := 0
	for info: Dictionary in Maps.all():
		var road := Route.new(info.id)
		for node in road.room.size() - 1:
			var l := road.lines_at(node * Route.NODE)
			for side: int in [-1, 1]:
				var reach: float = road.room[node].x if side < 0 else road.room[node].y
				var edge := -l[0] if side < 0 else l[5]
				if reach > 100.0 or reach < edge + 0.5:
					continue
				checked += 1
				var spot := road.pose_at(node * Route.NODE) * Vector3(side * (reach - 0.3), 0, 0)
				for other in range(maxi(0, node - 60), mini(road.room.size() - 1, node + 61)):
					if absi(other - node) < 4:
						continue                                # The same stretch.
					var seen := road._poses[other].affine_inverse() * spot
					var m := road.lines_at(other * Route.NODE)
					var above := road.height_at(node * Route.NODE) - road.lift_at(node * Route.NODE) - road.height_at(other * Route.NODE)
					covered += int(above > -3.0 and absf(seen.z) < 5.0 and seen.x > m[0] + 1.0 and seen.x < m[5] - 1.0)
	_check("land never covers the road", covered == 0 and checked > 50, "%d of %d spots" % [covered, checked])
	_check("there are at least three lanes each way to race on", few == 0, "%d stretches with fewer" % few)
	_check("lanes are wide enough", narrow > 2.6 and wide < 7.0, "%.1f to %.1f m" % [narrow, wide])
	_check("every stretch is laid out properly", wrong.is_empty(), str(wrong.slice(0, 6)))
	_check("not every road has as many lanes", counts.size() >= 2, str(counts.keys()))


## Every kilometre you drive lies on the same kilometre of the map in the menu.
func _test_as_designed() -> void:
	for info: Dictionary in Maps.all():
		var road := Route.new(info.id)
		var driven := PackedVector2Array([Vector2.ZERO])
		var north := Basis(Vector3.UP, -deg_to_rad(road._bearings[0]))
		for i in road.chunks:
			var spot := north * road.pose_at((i + 1) * Route.CHUNK).origin
			driven.append(Vector2(spot.x, spot.z))
		var sum := 0.0
		var count := 0
		for from in range(0, road.shape.size() - 26, 5):
			var here := Vector2.ZERO
			var there := Vector2.ZERO
			for k in 26:
				here += driven[from + k] / 26.0
				there += road.shape[from + k] / 26.0
			for k in 26:
				sum += (driven[from + k] - here).distance_to(road.shape[from + k] - there)
				count += 1
		_check("%s is drawn as it was designed" % info.name, sum / count < 5.0, "%.1f m off on average" % (sum / count))


## Traffic must be drawn on the bent road, not on the straight line used by the game logic.
func _test_bends_are_drawn() -> void:
	_start(1, false)
	var at := _sharpest_bend() - 60.0
	game.distance = at
	game.traffic._try_spawn(at + 300.0, at, "sedan", 1)
	game._place_world()
	var car := game.traffic.vehicles[0]
	var seen := game.world.to_local(car.model.global_position)
	var sideways := absf(seen.x - car.position.x)
	var chunk := game.highway._chunks[posmod(floori((at + 300.0) / Route.CHUNK), Highway.CHUNK_COUNT)]
	_check("cars and road follow the bend", sideways > 20.0 and seen.distance_to(chunk.root.position) < 45.0, "%.0f m sideways at 300 m" % sideways)


## The surroundings come from the map, so they must exist and stay off the road.
func _test_city() -> void:
	for info: Dictionary in Maps.all():
		game.load_map(info.id)
		var mark: Dictionary = info.landmark
		if mark.model == "":
			continue
		# At its real distance from the road, except where the game road needs the room.
		game.highway.scroll_to(mark.at - 300.0)
		var spot := game.highway._landmark.position
		var beside := game.highway.frame_at(mark.at).origin
		var away := Vector2(beside.x - spot.x, beside.z - spot.z).length()
		_check("%s stands in its place" % mark.name, game.highway._landmark.visible and absf(away - Vector2(mark.x, mark.ahead).length()) < 8.0, "%.0f m from it" % away)
	game.load_map("sakura")
	# Trees and rocks stand beside the road, never on it, and every map has plenty of them.
	var on_road := 0
	var fewest := INF
	for info: Dictionary in Maps.all():
		game.load_map(info.id)
		var plants := 0
		for spot in [1500.0, 5200.0, 9000.0]:
			game.highway.scroll_to(spot)
			for chunk in game.highway._chunks:
				plants += chunk.planted.size()
				for plant in chunk.planted:
					var at := game.highway.route._pose_of(chunk.index * 4) * Vector3(plant.x, 0, plant.z)
					var along := chunk.index * Route.CHUNK - plant.z
					var beside := Vector3.ZERO
					for step in 5:
						beside = game.highway.route.pose_at(along).affine_inverse() * at
						along -= beside.z
					var lines := game.highway.route.lines_at(along)
					on_road += int(absf(beside.z) < 1.0 and beside.x > lines[0] - 1.0 and beside.x < lines[5] + 1.0)
		fewest = minf(fewest, plants)
	_check("nothing grows on the road", on_road == 0, "%d plants" % on_road)
	_check("every map is full of life", fewest > 250, "at least %d plants and rocks" % fewest)
	game.load_map("sakura")
	var same: Array = []
	for again in 2:
		_start(77)
		same.append(game.traffic.vehicles.map(func(v: TrafficVehicle) -> Array: return [v.kind, v.lane, snappedf(v.road_position, 0.01)]))
	_check("traffic is the same every run", same[0] == same[1] and same[0].size() > 8, "%d vehicles" % same[0].size())


## Drives through the sharpest bend. `steer_it` lets the computer driver turn the wheel.
func _take_bend(speed: float, steer_it: bool) -> float:
	_start(1, false)
	var bend := _sharpest_bend()
	game.distance = bend - 120.0
	game.player.position.x = 0.0
	game.player.speed = speed
	var widest := 0.0
	while game.distance < bend + 160.0 and game.state == Game.State.DRIVING:
		game.player.speed = speed
		game.simulate(STEP, 0.5, 0, _steer_towards(0.0) if steer_it else 0.0)
		widest = maxf(widest, absf(game.player.position.x))
	_bend_end = game.state
	return widest


func _test_bends_need_care() -> void:
	var bend := _sharpest_bend()
	var tightest := 0.0
	for metres in range(-40, 160, 5):
		tightest = maxf(tightest, absf(game.highway.route.bend_at(bend + metres)))
	var most := game.player.hold_speed(tightest) * 0.88
	var good := _take_bend(most, true)
	var good_end := _bend_end
	var hands_off := _take_bend(most, false)
	_check("the sharpest real corner can be taken fast, but not at any speed", good < 2.5 and good_end == Game.State.DRIVING and most > 5.0, "radius %.0f m, %.1f m off the middle at %.0f km/h" % [1.0 / tightest, good, most * 3.6])
	_check("but you do have to steer", hands_off > good + 2.0, "%.1f m off without steering" % hands_off)


## Real key presses through the real game loop.
func _test_keys() -> void:
	_start(1, false)
	game.player.speed = 60.0
	game.manual = false
	var key := _press(KEY_S)
	Input.parse_input_event(key)
	var frames := 0
	var start := Time.get_ticks_usec()
	var before := game.player.speed
	while game.player.brake_force < 0.99 and frames < 200:
		await process_frame
		frames += 1
	var delay := (Time.get_ticks_usec() - start) / 1000.0
	_check("brake key reaches full force within 0.15 s", delay < 170.0, "%.0f ms, %d frames, %.1f km/h already gone" % [delay, frames, (before - game.player.speed) * 3.6])
	key = _press(KEY_S)
	key.pressed = false
	Input.parse_input_event(key)
	game.manual = true


## The driver in the cockpit: hands on the wheel, feet on the pedals, legs on the feet, hand on the gear lever.
func _test_driver() -> void:
	_start(1, false)
	game.camera.view = ChaseCamera.View.SEAT
	var c := game.player.cockpit
	var p := game.player
	# Steering: both hands stay where they hold the rim, however far it turns.
	c._to_lever = 0.0
	c._horn = 0.0
	c._nitro = -1.0
	var slipped := 0.0
	var stretched := 0.0
	for turn: float in [0.0, 0.5, -0.5, Cockpit.WHEEL_LOCK, -Cockpit.WHEEL_LOCK]:
		c._pose(turn)
		for side: String in ["R", "L"]:
			var held: Transform3D = c._parts.SteeringWheel.transform.affine_inverse() * c._parts["Hand" + side].transform
			slipped = maxf(slipped, held.origin.distance_to(c._grip["Hand" + side].origin))
			stretched = maxf(stretched, _limb_gap(c, "UpperArm" + side, "Forearm" + side, Cockpit.UPPER_ARM))
	_check("hands hold the wheel while it turns", slipped < 0.001, "%.3f m" % slipped)
	_check("arms stay in one piece at full lock", stretched < 0.002, "%.3f m" % stretched)
	c._pose(0.0)
	var bent: float = rad_to_deg((-c._parts.UpperArmR.basis.z).angle_to(-c._parts.ForearmR.basis.z))
	_check("elbows are bent on the straight", bent > 25.0, "%.0f degrees" % bent)
	# Pedals: gas down under the right foot, then the foot goes over to the brake, and the leg with it.
	for i in 40:
		_hold_lane()
		game.simulate(STEP, 1, 0, 0)
	var gas_foot: Vector3 = c._parts.ShoeR.position
	_check("gas pedal goes down under the foot", c._gas > 0.9 and c._brake < 0.05 and c._parts.PedalGas.basis.get_euler().x > 0.2 and c._parts.PedalBrake.basis.is_equal_approx(c._rest.PedalBrake.basis), "%.2f %.2f" % [c._gas, c._brake])
	for i in 40:
		_hold_lane()
		game.simulate(STEP, 0, 1, 0)
	_check("right foot goes over to the brake", c._parts.ShoeR.position.x < gas_foot.x - 0.09 and c._brake > 0.9 and c._gas < 0.05 and c._parts.PedalBrake.basis.get_euler().x > 0.2, "%.3f m, brake %.2f" % [gas_foot.x - c._parts.ShoeR.position.x, c._brake])
	var loose := 0.0
	for side: String in ["R", "L"]:
		var ankle: Vector3 = c._parts["Shoe" + side].transform * Cockpit.ANKLE
		var shin: Transform3D = c._parts["Shin" + side].transform
		loose = maxf(loose, (shin.origin - shin.basis.z * Cockpit.SHIN).distance_to(ankle))
		loose = maxf(loose, _limb_gap(c, "Thigh" + side, "Shin" + side, Cockpit.THIGH))
	_check("legs follow the feet", loose < 0.002, "%.3f m" % loose)
	# A gear change: the lever never moves without the hand on it, and the hand comes back to the wheel.
	_start(1, false)
	var alone := 0
	var changes := 0
	var on_wheel := 0
	var before := c._stick
	var gear := p.gear
	var clutch_at_change := 1.0
	for i in 60 * 9:
		_hold_lane()
		game.simulate(STEP, 1, 0, 0)
		if p.gear != gear:
			gear = p.gear
			changes += 1
			clutch_at_change = minf(clutch_at_change, c._left_foot)
		if not c._stick.is_equal_approx(before) and c._to_lever < 1.0:
			alone += 1
		before = c._stick
		on_wheel += 1 if c._to_lever <= 0.0 else 0
	_check("the gear lever only moves in the hand", changes >= 3 and alone == 0, "%d changes, %d frames alone" % [changes, alone])
	_check("the lever ends where the gear is", c._stick.is_equal_approx(Cockpit.gate(p.gear)), "%s in gear %d" % [c._stick, p.gear + 1])
	_check("the left foot is at the clutch for a change", clutch_at_change > 0.5, "%.2f" % clutch_at_change)
	_check("the hand is on the wheel most of the time", on_wheel > 60 * 9 * 0.6 and c._to_lever <= 0.0, "%d of %d frames" % [on_wheel, 60 * 9])
	# Nitro: the right thumb stretches from the rim to the button on the spoke and pushes it in, and is back on the rim
	# while the nitro still burns. The fingers stay round the rim. The button stays in and lit.
	_start(1, false)
	p.nitro = 1.0
	var button: Vector3 = c._rest.NitroButton.origin
	var nearest := INF
	var back_after := -1.0
	var lit_while_burning := true
	var slid := 0.0
	var went_in := 0.0
	for i in 90:
		_hold_lane()
		game.simulate(STEP, 1, 0, 0, true)
		var cap: Vector3 = (c._parts.HandR.transform as Transform3D).affine_inverse() * (c._parts.SteeringWheel.transform * c._parts.NitroButton.position)
		if c._nitro >= 0.0:
			for point in Cockpit.shaped(c._parts.HandR):
				nearest = minf(nearest, point.distance_to(cap))
		went_in = maxf(went_in, (c._parts.NitroButton.position as Vector3).distance_to(button))
		if i > 8 and back_after < 0.0 and c._nitro < 0.0:
			back_after = (i + 1) * STEP
		if i > 12 and (not p.nitro_on or c._pressed < 0.99 or c._nitro_look.emission_energy_multiplier < 3.0):
			lit_while_burning = false
		for side: String in (["R", "L"] if c._to_lever <= 0.0 else ["R"]):
			slid = maxf(slid, (c._parts.SteeringWheel.transform.affine_inverse() * c._parts["Hand" + side].transform).origin.distance_to(c._grip["Hand" + side].origin))
	_check("for nitro the right thumb pushes the button on the spoke in, and both hands stay on the rim", nearest < 0.004 and went_in > 0.0015 and back_after > 0.2 and back_after < 0.7 and slid < 0.002,
		"glove %.1f mm from the cap, which goes in %.1f mm; back after %.2f s; hands moved %.1f mm" % [nearest * 1000.0, went_in * 1000.0, back_after, slid * 1000.0])
	_check("the nitro button is on the right spoke where the thumb reaches it, and stays lit while it burns", button.x > 0.10 and button.x < 0.15 and absf(button.y) < 0.03 and lit_while_burning, "%.3f m right, %.3f m up" % [button.x, button.y])
	for i in 40:
		_hold_lane()
		game.simulate(STEP, 1, 0, 0)
	_check("and it goes out when the nitro stops", c._pressed < 0.01 and c._nitro < 0.0, "%.2f" % c._pressed)


## How far the end of one limb is from the start of the next.
func _limb_gap(c: Cockpit, first: String, second: String, length: float) -> float:
	var limb: Transform3D = c._parts[first].transform
	return (limb.origin - limb.basis.z * length).distance_to(c._parts[second].position)


func _test_views() -> void:
	_start(1, false)
	game.camera.view = ChaseCamera.View.SEAT
	game.simulate(STEP, 1, 0, 0)
	var eye := game.camera.position - game.player.position
	_check("driver sits on the right", game.player.cockpit.visible and eye.x > 0.2 and eye.y > 0.9 and eye.y < 1.3)
	var seen := {}
	for i in 5:
		var view := game.camera.view
		var where := game.camera.position - game.player.position
		var solid := game.player.model._detail.visible
		seen[view] = [where.z, where.y, game.player.cockpit.visible, solid]
		game._unhandled_input(_press(KEY_C))
		game.simulate(STEP, 1, 0, 0)
	var V := ChaseCamera.View
	_check("C goes through five views and back", seen.size() == 5 and game.camera.view == V.SEAT, str(seen))
	_check("bumper view: in front of the car, nothing in the way", seen[V.BUMPER][0] < -2.0 and not seen[V.BUMPER][2] and not seen[V.BUMPER][3])
	_check("close, chase and far step back", seen[V.CLOSE][0] > 3.0 and seen[V.CHASE][0] > seen[V.CLOSE][0] + 0.5 and seen[V.FAR][0] > seen[V.CHASE][0] + 2.5 and seen[V.FAR][3])


func _sharpest_bend() -> float:
	var route := game.highway.route
	var best := 0
	for i in range(5, route.chunks - 10):
		var total := absf(route.turn_of(i) + route.turn_of(i + 1) + route.turn_of(i + 2))
		if total > absf(route.turn_of(best) + route.turn_of(best + 1) + route.turn_of(best + 2)):
			best = i
	return best * Route.CHUNK


func _drive_into(kind: String, closing: float, sideways := 0.0) -> void:
	_start(3, false)
	game.traffic._try_spawn(80.0, 0.0, kind, 1)
	var other := game.traffic.vehicles[0]
	other.lane_timer = INF
	other.offset = 0.0
	other.position.x = 0.0
	game.distance = 80.0 - 6.0 - closing * 0.5      # Contact comes half a second later.
	game.player.speed = other.speed + closing
	game.player.gear = 3
	game.player.position.x = sideways
	for i in 90:
		game.simulate(STEP, 0.35, 0, 0)
		if game.crashes > 0 or other.knocked:
			break


func _test_brakes() -> void:
	_start(1, false)
	game.player.speed = 100.0 / 3.6
	var from := game.distance
	var first := 0.0
	for i in 300:
		game.simulate(STEP, 0, 1, 0)
		if i == 11:
			first = 100.0 - game.player.speed * 3.6
		if game.player.speed <= 0.0:
			break
	_check("brakes bite at once", first > 9.0, "%.0f km/h gone after 0.2 s, 100-0 in %.0f m" % [first, game.distance - from])


func _test_contacts() -> void:
	_drive_into("motorbike", 25.0)
	var bike := game.traffic.vehicles[0]
	var kept := game.player.speed
	_check("a motorbike only slows you down", game.state == Game.State.DRIVING and bike.knocked and game.bikes_hit == 1, "%.0f km/h left" % (kept * 3.6))
	for i in 60:
		game.simulate(STEP, 1, 0, 0)
	_check("and you can drive on", game.state == Game.State.DRIVING and game.bikes_hit == 1 and game.player.speed > kept)
	_drive_into("sedan", 25.0)
	var wreck := game.traffic.vehicles[0]
	_check("hitting a car hard costs speed and a life, not the run", game.state == Game.State.DRIVING and game.crashes == 1 and game.lives == 2 and wreck.wrecked and game.player.stun > 0.5, "%.0f km/h left" % (game.player.speed * 3.6))
	var after := game.player.speed
	for i in 240:
		game.simulate(STEP, 1, 0, 0)
		game.player.position.x = 0.0
		game.player.heading = 0.0
	_check("and you get going again", game.crashes == 1 and game.player.speed > after + 8.0 and game.player.stun == 0.0 and (not is_instance_valid(wreck) or wreck.parked), "%.0f km/h four seconds later" % (game.player.speed * 3.6))
	_drive_into("truck", 25.0)
	_check("a truck stops you more than a car", game.player.speed < after - 1.0, "%.0f km/h left" % (game.player.speed * 3.6))
	_drive_into("sedan", 5.0)
	_check("a soft touch does not", game.state == Game.State.DRIVING and game.traffic.find_hit(game.player) == null)
	for angle: float in [0.35, 0.05]:
		_start(1, false)
		var bridge := _on_bridge()
		game.distance = bridge
		game._measure_road()
		game.player.speed = 45.0
		game.player.position.x = game.player.wall_left + (3.6 if angle > 0.2 else 1.3)
		game.player.heading = -angle
		for i in 200:
			game.distance = minf(game.distance, bridge + 60.0)
			game.player.speed = maxf(game.player.speed, 35.0)
			game.simulate(STEP, 0.5, 0, 0)
			if game.player.scraping:
				break
		if angle > 0.2:
			_check("hitting the kerb hard costs speed and pushes you back", game.state == Game.State.DRIVING and game.crashes == 1 and game.player.speed < 30.0 and game.player.side_velocity > 0.0)
		else:
			_check("brushing the kerb does not", game.state == Game.State.DRIVING and game.player.scraping)


## Somewhere on a viaduct, where the edge is a rail and not dirt.
func _on_bridge() -> float:
	var road := game.highway.route
	for i in range(20, road.chunks - 6):
		if range(5).all(func(k: int) -> bool: return road.dirt[i + k] == 0.0 and road.has(Route.BRIDGE, (i + k) * Route.CHUNK + 1.0)):
			return i * Route.CHUNK + 20.0
	return 0.0


func _test_journey() -> void:
	var route := game.highway.route
	game.new_round(Game.Mode.JOURNEY)
	_clear_traffic()
	game.distance = route.checkpoints[1].at - 5.0
	for i in 60:
		game.simulate(STEP, 1, 0, 0)
	_check("checkpoint is reached", game.checkpoint == 1 and game.state == Game.State.DRIVING)
	_clear_traffic()
	game.distance = route.finish() - 5.0
	for i in 240:
		game.simulate(STEP, 1, 0, 0)
	_check("the end finishes the journey", game.state == Game.State.FINISHED and game.menu.visible and game.career.times.sakura == game.time)
	game.scores.add_endless(1234.0, 5)
	var loaded := Scores.new()
	_check("scores are saved", loaded.endless_distance == 1234.0 and loaded.near_misses == 5)
	game.scores.endless_distance = 0.0


func _test_steering_and_barriers() -> void:
	_start(1, false)
	game.player.speed = 50.0
	var from := game.player.position.x
	var needed := 0.0
	var furthest := 0.0
	for i in 180:
		game.distance = minf(game.distance, 200.0)
		game.simulate(STEP, 0.5, 0, _steer_towards(from + 3.4))
		if needed == 0.0 and game.player.position.x > from + 3.4 - 0.4:
			needed = i * STEP
		furthest = maxf(furthest, game.player.position.x - from - 3.4)
	_check("a lane change takes a moment", needed > 0.5 and needed < 2.2 and furthest < 0.5, "%.2f s, %.2f m too far" % [needed, furthest])
	_start(1, false)
	var bridge := _on_bridge()
	game.distance = bridge
	game.player.speed = 30.0
	game.player.position.x = 7.0
	for i in 300:
		game.distance = minf(game.distance, bridge + 60.0)
		game.simulate(STEP, 0.3, 0, _steer_towards(11.0))
	var limit := game.highway.route.drivable_right(game.distance) - game.player.model.size.x / 2.0
	_check("the kerb holds and slows", game.player.position.x <= limit + 0.001 and game.player.speed < 30.0 and game.state == Game.State.DRIVING, "%.0f km/h" % (game.player.speed * 3.6))


## The car must be driven, not guided: it only turns when the wheel is turned.
func _test_steering_feel() -> void:
	var route := game.highway.route
	var bend := _sharpest_bend()
	_start(1, false)
	game.distance = bend - 20.0
	game.player.position.x = 0.0
	game.player.speed = 40.0
	var road_before := route.bearing_at(game.distance)
	for i in 75:
		game.simulate(STEP, 0.3, 0, 0)
	var own := absf(route.bearing_at(game.distance) + rad_to_deg(game.player.heading) - road_before)
	_check("nothing steers for you in a bend", own < 1.5, "the road turned %.0f degrees, the car %.1f" % [absf(route.bearing_at(game.distance) - road_before), own])
	var last := 0.0
	var smallest := INF
	for tenth in range(1, 11):
		_start(1, false)
		for i in 30:
			game.player.speed = 45.0
			game.player.position.x = 0.0
			game.player.bend = 0.0
			game.player.drive(STEP, 0.3, 0, tenth / 10.0)
		smallest = minf(smallest, rad_to_deg(game.player.heading) - last)
		last = rad_to_deg(game.player.heading)
	_check("more wheel always turns the car more", smallest > 0.3, "%.1f degrees or more per 10%%, %.0f at full lock after 0.5 s" % [smallest, last])
	for kmh: int in [90, 250]:
		_start(1, false)
		var turned := 0.0
		for i in 60:
			game.player.speed = kmh / 3.6
			game.player.bend = 0.0
			game.player.drive(STEP, 0.3, 0, 1.0 if i < 7 else 0.0)
			if i == 20:
				turned = rad_to_deg(game.player.heading)
		var kept := rad_to_deg(game.player.heading)
		_check("a tap at %d km/h turns the car and it keeps that direction" % kmh, turned > 0.3 and turned < 9.0 and kept > turned * 0.6, "%.1f degrees, %.1f after a second" % [turned, kept])
	# The car has weight. Hard cornering slides the tyres, lets the tail step out and costs speed; full lock is
	# all the tyres have, and turns the car most.
	var turned_by := {}
	var lost := {}
	var slid := {}
	for wheel: float in [0.5, 1.0]:
		_start(1, false)
		game.player.speed = 250.0 / 3.6
		for i in 60:
			game.player.bend = 0.0
			game.player.position.x = 0.0
			game.player.drive(STEP, 0.0, 0, wheel)
		turned_by[wheel] = rad_to_deg(game.player.heading)
		lost[wheel] = 250.0 - game.player.speed * 3.6
		slid[wheel] = game.player.sliding
	_check("hard cornering slides the tyres, swings the tail out and costs speed", slid[1.0] > 0.8 and slid[0.5] < 0.3 and lost[1.0] > lost[0.5] + 8.0 and turned_by[1.0] > turned_by[0.5] * 1.5 and absf(game.player._slip) > 0.03,
		"half wheel: %.0f degrees, %.0f km/h lost; full lock: %.0f degrees, %.0f km/h lost, tail %.1f degrees out" % [turned_by[0.5], lost[0.5], turned_by[1.0], lost[1.0], rad_to_deg(absf(game.player._slip))])
	# Braking takes grip away from turning.
	var hold := {}
	for brake: float in [0.0, 1.0]:
		_start(1, false)
		for i in 40:
			game.player.speed = 200.0 / 3.6
			game.player.bend = 0.0
			game.player.position.x = 0.0
			game.player.drive(STEP, 0.0, brake, 1.0)
		hold[brake] = absf(game.player.side_acceleration)
	_check("braking hard leaves less grip for the bend", hold[1.0] < hold[0.0] * 0.85 and hold[1.0] > hold[0.0] * 0.55, "%.1f m/s2 instead of %.1f" % [hold[1.0], hold[0.0]])
	# A heavy car answers the wheel later and leans further than a light one.
	var answer := {}
	var lean := {}
	for car: String in ["hachi", "suv"]:
		game.use_car(car)
		_start(1, false)
		answer[car] = 0.0
		lean[car] = 0.0
		var final := 0.0
		var trace := []
		for i in 90:
			game.player.speed = 160.0 / 3.6
			game.player.bend = 0.0
			game.player.position.x = 0.0
			game.player.drive(STEP, 0.3, 0, 0.5)
			trace.append(absf(game.player.side_acceleration))
			lean[car] = maxf(lean[car], absf(rad_to_deg(game.player.model.rotation.z)))
		final = trace[-1]
		for i in trace.size():
			if trace[i] > final * 0.63:
				answer[car] = (i + 1) * STEP
				break
	game.use_car("sedan")
	_check("a heavy car answers later and leans further than a light one", answer["suv"] > answer["hachi"] + 0.015 and lean["suv"] > lean["hachi"] * 1.1 and lean["hachi"] > 1.0 and answer["suv"] < 0.45,
		"light: %.2f s and %.1f degrees, heavy: %.2f s and %.1f degrees" % [answer["hachi"], lean["hachi"], answer["suv"], lean["suv"]])
	_start(1, false)
	game.distance = 3900.0
	var yaw := game.camera.global_rotation.y
	var rate := 0.0
	var worst := 0.0
	for i in 700:
		game.player.speed = minf(40.0, game.highway.route.corner_speed(game.distance) * 1.3)
		game.simulate(STEP, 0.3, 0, _steer_towards(0.0))
		var now := angle_difference(yaw, game.camera.global_rotation.y) / STEP
		yaw = game.camera.global_rotation.y
		if i > 90:
			worst = maxf(worst, absf(now - rate) / STEP)
		rate = now
	_check("the view turns smoothly through bends", worst < 6.0, "%.2f rad/s2" % worst)


## The emergency lane can be driven, up to the guard rail. Lorries that broke down stand there.
func _test_off_road() -> void:
	_start(1, false)
	var route := game.highway.route
	game.distance = 1200.0
	var aim := route.line_at(Route.Line.EDGE_LEFT, 1400.0) + 1.5
	game.player.position.x = aim
	game.player.speed = 50.0
	for i in 200:
		game.distance = minf(game.distance, 1500.0)
		game.simulate(STEP, 1, 0, _steer_towards(aim))
	_check("the emergency lane can be driven", game.state == Game.State.DRIVING and not game.player.scraping and game.player.rough < 0.1 and game.player.speed > 50.0 and game.player.position.x < route.line_at(Route.Line.LEFT, game.distance), "%.0f km/h" % (game.player.speed * 3.6))
	game.distance = _on_bridge()
	var most := game.distance + 60.0
	game.player.speed = 30.0
	game.player.position.x = route.line_at(Route.Line.EDGE_LEFT, game.distance) + 1.5
	for i in 200:
		game.distance = minf(game.distance, most)
		game.simulate(STEP, 0.4, 0, _steer_towards(aim - 6.0))
	_check("the guard rail holds", game.player.position.x - game.player.model.size.x / 2.0 > route.line_at(Route.Line.EDGE_LEFT, game.distance) - 0.01, "%.1f m" % game.player.position.x)


func _test_nitro() -> void:
	_start(1, false)
	var hills := game.highway.route.grades.duplicate()
	game.highway.route.grades.fill(0.0)            # On the level, or a hill decides.
	game.player.speed = game.player.top_speed - 3.0
	game.player.gear = 5
	game.player.nitro = 1.0
	var burned := 0.0
	while burned < 10.0:
		game.simulate(STEP, 1, 0, 0, true)
		_hold_lane()
		if not game.player.nitro_on:
			break
		burned += STEP
	var peak := game.player.speed
	_check("full tank lasts as long as set", absf(burned - game.player.car.nitro) < 0.1, "%.2f s" % burned)
	_check("nitro beats top speed", peak > game.player.top_speed + 2.0 and peak <= game.player.top_speed * PlayerCar.NITRO_OVER, "%.0f km/h" % (peak * 3.6))
	var flickers := 0
	for i in 120:
		game.simulate(STEP, 1, 0, 0, true)
		_hold_lane()
		flickers += int(game.player.nitro_on)
	_check("empty tank does not sputter", flickers == 0)
	for i in 1200:
		game.simulate(STEP, 1, 0, 0)
		_hold_lane()
	_check("drag brings it back to top speed", game.player.speed <= game.player.top_speed + 1.0 and game.player.nitro > 0.05, "%.1f km/h, tank %.0f%%, %s" % [game.player.speed * 3.6, game.player.nitro * 100, Game.State.keys()[game.state]])
	game.player.nitro = 1.0
	game.simulate(STEP, 0, 1, 0, true)
	_check("braking cancels nitro", not game.player.nitro_on)
	game.highway.route.grades = hills


func _pass_car(offset: float) -> void:
	_start(3, false)
	game.traffic._try_spawn(60.0, 0.0, "sedan", 0)
	var car := game.traffic.vehicles[0]
	car.lane_timer = INF
	game.player.speed = 60.0
	game.player.nitro = 0.0
	game.player.position.x = car.position.x + (car.model.size.x + game.player.model.size.x) / 2.0 + offset
	var line := game.player.position.x
	for i in 180:
		game.simulate(STEP, 1, 0, 0)
		game.player.position.x = line
		game.player.heading = 0.0


func _test_near_miss() -> void:
	_pass_car(0.1)
	_check("near miss fills nitro once", game.near_misses == 1 and game.state == Game.State.DRIVING and game.player.nitro > 0.17,
		"%d%%" % roundi(game.player.nitro * 100))
	_pass_car(1.6)
	_check("a wide pass does not count", game.near_misses == 0 and game.player.nitro < 0.1)


func _test_sound() -> void:
	_start(1, false)
	var shifts := 0
	var gear := game.player.gear
	var highest := 0.0
	for i in 3000:
		game.simulate(STEP, 1, 0, 0)
		_hold_lane()
		game.audio.update(STEP, game.player, game.state)
		shifts += int(game.player.gear != gear)
		gear = game.player.gear
		highest = maxf(highest, game.audio.rpm)
	_check("engine shifts up cleanly", gear == 5 and shifts <= 5 and highest < 7600.0, "%d shifts, peak %.0f rpm" % [shifts, highest])
	var looping := true
	for sound: String in game.audio._loops:
		var stream: AudioStreamWAV = game.audio._loops[sound].stream
		looping = looping and stream.loop_end > 80000 and stream.loop_mode == AudioStreamWAV.LOOP_FORWARD
	_check("loops are seamless loops", looping)


func _press(key: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = true
	return event


func _test_display() -> void:
	var was := [Display.full_screen, Display.size, Display.quality]
	game.show_main_menu()
	game.sound_menu.open()
	Display.size = 2
	game.sound_menu.step_choice("Resolution", 1)
	_check("the resolution can be set to 1440p", Display.SIZES[Display.size] == Vector2i(2560, 1440) and "1440p" in game.sound_menu._choices.Resolution.button.text)
	game.sound_menu.step_choice("Screen", 1)
	game.sound_menu.step_choice("Graphics", -1)
	var chosen := [Display.full_screen, Display.size, Display.quality]
	Display.full_screen = not chosen[0]
	Display.size = 0
	Display.quality = 0
	Display.load_settings()
	_check("screen settings are remembered", [Display.full_screen, Display.size, Display.quality] == chosen, str(chosen))
	_check("graphics below high have no mirror reflections", not (game.get_node("Environment").environment as Environment).ssr_enabled)
	game.sound_menu.close()
	Display.full_screen = was[0]
	Display.size = was[1]
	Display.quality = was[2]
	Display.save_settings()
	game._apply_display()


func _test_sound_menu() -> void:
	_start(1, false)
	var menu := game.sound_menu
	var audio := game.audio
	_check("starts at half volume", audio.volumes["Master"] == 0.5
		and is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.25), "%.0f dB" % AudioServer.get_bus_volume_db(0))
	game._unhandled_input(_press(KEY_O))
	_check("O pauses and opens the menu", menu.is_open and game.state == Game.State.PAUSED)
	game._unhandled_input(_press(KEY_ENTER))
	_check("Enter does not resume behind the menu", game.state == Game.State.PAUSED)
	menu.sliders["Master"].value = 20
	menu.sliders["Engine"].value = 0
	_check("sliders change volume", is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.04)
		and AudioServer.get_bus_volume_linear(AudioServer.get_bus_index("Engine")) == 0.0)
	menu._input(_press(KEY_ESCAPE))
	_check("Esc closes it and stays paused", not menu.is_open and not audio.preview and game.state == Game.State.PAUSED)
	audio.set_volume("Master", 1.0)
	audio.load_settings()
	_check("volumes are remembered", audio.volumes["Master"] == 0.2 and audio.volumes["Engine"] == 0.0)
	audio.toggle_mute()
	audio.set_muted(false)
	audio.load_settings()
	_check("mute is remembered", audio.muted and AudioServer.is_bus_mute(0))
	menu.open()
	menu._reset()
	menu.close()
	_check("reset restores defaults", audio.volumes == GameAudio.DEFAULT_VOLUMES and not audio.muted)


## Nose against a wreck and no reverse gear: you must still get away.
func _test_standing_wreck() -> void:
	game.load_map("sakura")
	_start(5)
	game.race.clear()
	game.distance = 700.0
	game.traffic.reset(700.0)
	var wreck: TrafficVehicle = game.traffic.vehicles.filter(func(v: TrafficVehicle) -> bool: return v.kind != "motorbike")[0]
	for other: TrafficVehicle in game.traffic.vehicles.duplicate():
		if other != wreck:
			other.road_position -= 5000.0
	wreck.wrecked = true
	wreck.speed = 0.0
	var side := game.highway.route.line_at(Route.Line.LEFT, 700.0) - 1.0       # On the emergency lane, where it stays.
	wreck.position.x = side
	wreck.road_position = 700.0 + (wreck.model.size.z + game.player.model.size.z) / 2.0 + 0.2
	wreck.parked = true
	game.traffic._next_at = INF                      # Nobody else joins.
	game.traffic._behind_timer = INF
	game.traffic.place(game.distance)
	game.player.position.x = side
	game.player.speed = 2.0
	var touched := game.rubs
	for i in 300:
		game.simulate(STEP, 1.0, 0.0, 0.0)
	touched = game.rubs - touched
	_check("nobody gets stuck behind a wreck", touched > 0 and touched < 5 and game.distance > 735.0, "%.0f m further after 5 s, touched it %d times" % [game.distance - 700.0, touched])



func _test_crash_and_restart() -> void:
	_start(3, false)
	game.traffic._try_spawn(60.0, 0.0, "sedan", 1)
	var car := game.traffic.vehicles[0]
	game.player.position.x = car.position.x
	car.lane_timer = INF
	for i in 600:
		game.simulate(STEP, 1, 0, 0)
		game.player.position.x = car.position.x
		game.player.heading = 0.0
		if game.crashes > 0:
			break
	_check("the first hard crash in endless mode leaves two lives", game.state == Game.State.DRIVING and game.lives == 2)
	game._smash(null, 1.0, 20.0, true)
	game._smash(null, 1.0, 20.0, true)
	_check("the third one ends it", game.state == Game.State.CRASHED and game.lives == 0 and game.scores.endless_distance > 0.0)
	var reached := game.scores.endless_distance
	for i in 300:
		game.simulate(STEP, 1, 0, 0)
	_check("crashed car stops", game.player.speed == 0.0 and game.scores.endless_distance == reached and reached > 0.0)
	_start(4)
	_check("restart is clean", game.state == Game.State.DRIVING and game.distance == 0.0
		and not game.player.crashed and game.player.rotation == Vector3.ZERO and game.traffic.vehicles.size() > 5)


func _test_pause_and_keys() -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	game._unhandled_input(key)
	_check("Esc pauses", game.state == Game.State.PAUSED)
	game._unhandled_input(key)
	_check("Esc resumes", game.state == Game.State.DRIVING)
	var up := InputEventKey.new()
	up.physical_keycode = KEY_UP
	var pad := InputEventJoypadMotion.new()
	pad.axis = JOY_AXIS_TRIGGER_RIGHT
	pad.axis_value = 1.0
	_check("key and trigger accelerate", up.is_action("accelerate") and pad.is_action("accelerate"))


func _button(button: JoyButton, pressed := true) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	await process_frame


func _stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	await process_frame


func _tap(button: JoyButton) -> void:
	await _button(button)
	await _button(button, false)


## Own music files are played while driving, one after the other. Uses a song of the game as the test file.
func _test_own_music() -> void:
	var music := game.audio.music
	Music.own_folder = ProjectSettings.globalize_path("user://test_music_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(Music.own_folder)
	game.show_main_menu()
	game.new_round(Game.Mode.ENDLESS)
	_check("an empty music folder plays the song of the map", music.title == "" and music.song == game.highway.map.id)
	for name: String in ["One", "Two"]:
		DirAccess.copy_absolute(ProjectSettings.globalize_path("res://music/menu_base.ogg"), Music.own_folder.path_join(name + ".ogg"))
	FileAccess.open(Music.own_folder.path_join("broken.mp3"), FileAccess.WRITE).store_string("this is not music")
	game.show_main_menu()
	_check("the menu keeps its own song", music.title == "" and music.song == "menu")
	game.new_round(Game.Mode.ENDLESS)
	var first := music.title
	_check("your own music plays while driving", first in ["One", "Two"], first)
	game._unhandled_input(_press(KEY_N))
	_check("N plays the next song", music.title in ["One", "Two"] and music.title != first, music.title)
	for file in DirAccess.get_files_at(Music.own_folder):
		DirAccess.remove_absolute(Music.own_folder.path_join(file))
	DirAccess.remove_absolute(Music.own_folder)
	game.show_main_menu()


## Plays through the menus and drives with nothing but a gamepad.
func _test_gamepad() -> void:
	Controls.shape(0.0, STEP)
	var tap := Controls.shape(1.0, STEP)
	for i in 40:
		Controls.shape(1.0, STEP)
	_check("a steering key starts gently and turns further when held", tap < 0.65 and Controls.shape(1.0, STEP) > 0.99 and Controls.shape(-1.0, STEP) > -0.65)
	Controls.shape(0.0, STEP)
	Controls.vibration = 0.0                 # Do not shake a real gamepad during tests.
	game.show_main_menu()
	await process_frame
	await _tap(JOY_BUTTON_DPAD_DOWN)
	_check("hints change to gamepad buttons", Controls.pad_used and Controls.key_name("ENTER") != "ENTER" and Controls.key_name("SHIFT") != "SHIFT")
	var focus := root.gui_get_focus_owner() as Button
	_check("D-pad moves through the main menu", focus != null and focus.text == "GARAGE", focus.text if focus else "nothing chosen")
	await _tap(JOY_BUTTON_A)
	_check("A opens the garage", game.career_menu.is_open)
	var before := root.gui_get_focus_owner()
	await _tap(JOY_BUTTON_DPAD_RIGHT)
	await _tap(JOY_BUTTON_DPAD_UP)
	_check("D-pad moves in the garage", root.gui_get_focus_owner() != null and root.gui_get_focus_owner() != before)
	await _tap(JOY_BUTTON_B)
	_check("B goes back", not game.career_menu.is_open and game.menu.visible)
	await _tap(JOY_BUTTON_Y)
	_check("Y opens the settings", game.sound_menu.is_open)
	var volume: float = game.sound_menu.sliders["Master"].value
	await _tap(JOY_BUTTON_DPAD_LEFT)
	_check("D-pad changes a slider", game.sound_menu.sliders["Master"].value < volume)
	game.sound_menu._reset()
	Controls.vibration = 0.0
	await _tap(JOY_BUTTON_B)
	game.menu.focus_first()
	await _tap(JOY_BUTTON_A)
	_check("A opens the campaign", game.career_menu.is_open)
	await _tap(JOY_BUTTON_A)
	_check("A starts a map", game.state == Game.State.DRIVING and not game.career_menu.is_open)
	_clear_traffic()
	game.manual = false
	await _stick(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	var speed := game.player.speed
	await create_timer(0.6).timeout
	_check("right trigger is the gas", game.player.speed > speed + 2.0)
	await _stick(JOY_AXIS_LEFT_X, 0.5)
	var half := Controls.steering(0.0)
	await _stick(JOY_AXIS_LEFT_X, 1.0)
	_check("the stick steers by how far you push it", half > 0.15 and half < 0.5 and Controls.steering(0.0) > 0.98, "half way %.2f, all the way %.2f" % [half, Controls.steering(0.0)])
	await _stick(JOY_AXIS_LEFT_X, 0.0)
	await _stick(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	speed = game.player.speed
	await _stick(JOY_AXIS_TRIGGER_LEFT, 0.5)
	await create_timer(0.3).timeout
	_check("left trigger brakes, half way is half force", game.player.speed < speed - 1.0 and game.player.brake_force > 0.3 and game.player.brake_force < 0.6, "%.2f" % game.player.brake_force)
	await _stick(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _tap(JOY_BUTTON_START)
	_check("Start pauses", game.state == Game.State.PAUSED)
	await _tap(JOY_BUTTON_B)
	_check("B resumes", game.state == Game.State.DRIVING)
	game._on_pad(Controls.pad, false)
	_check("losing the gamepad pauses", game.state == Game.State.PAUSED)
	game.manual = true
	Input.parse_input_event(_press(KEY_CTRL))
	await process_frame
	_check("a key brings the keyboard hints back", not Controls.pad_used and Controls.key_name("SHIFT") == "SHIFT")
	Controls.vibration = 0.8


## Opponents obey the rules of the player.
## Time attack against a recording of your own drive.
func _test_ghost() -> void:
	Ghost.forget_all()
	game.career.times = {}
	game.load_map("sakura")
	var finish := game.highway.route.finish()
	game.new_round(Game.Mode.JOURNEY)
	_check("the first drive has no ghost and no opponents", game.race.racers.is_empty() and game.race.ghost == null and game.hud._goal.get_child(0).text == "NO GHOST YET")
	# A short drive: the middle of the road is skipped.
	var seen: Array[Vector3] = []
	_drive_short(finish, 50.0, seen)
	_check("finishing keeps the drive", game.state == Game.State.FINISHED and Ghost.load_for("sakura", finish, game.career.car) != null and not game._result.beaten)
	var first := Ghost.load_for("sakura", finish, game.career.car)
	_check("the recording is whole", absf(first.time - game.time) < 0.01 and absf(first.at(first.time)[0] - finish) < 12.0 and first.car == game.career.car, "%.1f s, %d samples" % [first.time, first.count()])
	# It drives exactly as I did.
	game.new_round(Game.Mode.JOURNEY)
	_check("now a ghost drives along", game.race.racers.size() == 1 and game.race.racers[0].ghost != null and game.race.racers[0].who == "GHOST")
	_check("traffic does not see a ghost", not game.race.racers[0] in game.traffic.vehicles and game.traffic.racers.is_empty())
	var off := 0.0
	for spot in seen:
		game.race.follow(spot.x, game.player, game.distance)
		off = maxf(off, Vector2(game.race.racers[0].road_position - spot.y, game.race.racers[0].position.x - spot.z).length())
	_check("the ghost is where I was", off < 1.2 and seen.size() > 100, "at most %.2f m off" % off)
	# Slower: the ghost stays. Faster: it is replaced and pays extra.
	_drive_short(finish, 40.0, [] as Array[Vector3])
	_check("a slower drive keeps the old ghost", not game._result.beaten and game._result.behind > 0.5 and is_equal_approx(Ghost.load_for("sakura", finish, game.career.car).time, first.time), "%.1f s behind" % game._result.behind)
	game.new_round(Game.Mode.JOURNEY)
	_drive_short(finish, 62.0, [] as Array[Vector3])
	_check("a faster drive beats it and becomes the ghost", game._result.beaten and game._result.behind < 0.0 and Ghost.load_for("sakura", finish, game.career.car).time < first.time, "%.1f s" % game._result.behind)
	# Every car has its own ghost: another car starts without one and leaves this one alone.
	var mine: String = game.career.car
	var fastest := Ghost.load_for("sakura", finish, mine).time
	game.career.car = "sedan"
	game.use_car("sedan")
	game.new_round(Game.Mode.JOURNEY)
	_check("another car starts without a ghost", mine != "sedan" and game.race.ghost == null)
	_drive_short(finish, 45.0, [] as Array[Vector3])
	_check("and gets its own, next to the first", Ghost.load_for("sakura", finish, "sedan").car == "sedan" and is_equal_approx(Ghost.load_for("sakura", finish, mine).time, fastest))
	game.career.car = mine
	game.use_car(mine)
	game.new_round(Game.Mode.ENDLESS)
	_check("endless has no ghost", game.race.racers.is_empty())
	# A road that has changed since makes a ghost useless, and a broken file is no reason to crash.
	_check("a ghost of another road is not used", Ghost.load_for("sakura", finish + 40.0, game.career.car) == null)
	Ghost.forget_all()
	game.career.times = {}


## 8 seconds at the start and the last 300 m, at one speed, with a slow weave.
func _drive_short(finish: float, pace: float, seen: Array[Vector3]) -> void:
	game.traffic.stop_spawning()
	while game.state == Game.State.DRIVING and game.time < 60.0:
		game.player.speed = pace
		if game.time >= 8.0 and game.distance < finish - 400.0:
			game.distance = finish - 300.0
			game.checkpoint = game.highway.route.checkpoints.size() - 2
		if game.time < 7.5:
			seen.append(Vector3(game.time, game.distance, game.player.position.x))
		game.simulate(STEP, 0.5, 0.0, game.player.steer_for(2.5 * sin(game.time)))


## Ghosts as files: what you send and what you get.
func _test_friends() -> void:
	Ghost.own_folder = "user://test_ghosts_%d" % OS.get_process_id()
	var folder := Ghost.own_folder
	game.load_map("sakura")
	var finish := game.highway.route.finish()
	game.rival = null
	game.new_round(Game.Mode.JOURNEY)
	_drive_short(finish, 50.0, [] as Array[Vector3])
	var mine := Ghost.load_for("sakura", finish, game.career.car)
	_check("there is nobody else at first", Ghost.friends("sakura", finish).is_empty())
	var path := mine.share("Budi!! _x")
	_check("a ghost to send is a small file with a name", FileAccess.file_exists(path) and path.get_file().begins_with("BUDI") and FileAccess.open(path, FileAccess.READ).get_length() < 100000, path.get_file())
	DirAccess.copy_absolute(path, folder.path_join("from_budi.ghost"))
	var friends := Ghost.friends("sakura", finish)
	_check("a friend puts it in the folder and sees it", friends.size() == 1 and friends[0].who == "BUDI X" and is_equal_approx(friends[0].time, mine.time), friends[0].who if friends else "")
	_check("it only shows on its own map", Ghost.friends("fjord", Maps.length_of("fjord")).is_empty())
	# Files come from other people: none of these may get in, or stop the game.
	var bad := 0
	var good := {"version": 1, "map": "sakura", "car": "gt", "time": mine.time, "length": mine.length, "samples": mine.samples, "who": "X"}
	var wrong := PackedFloat32Array(mine.samples)
	wrong[7] = NAN
	var far := PackedFloat32Array(mine.samples)
	far[6] = 400.0
	for change: Dictionary in [{"version": 9}, {"map": 5}, {"car": "tank"}, {"time": -1.0}, {"time": 1.0e9}, {"time": NAN}, {"length": "x"}, {"samples": PackedFloat32Array()}, {"samples": wrong}, {"samples": far}, {"samples": "no"}]:
		var file := FileAccess.open_compressed(folder.path_join("bad%d.ghost" % bad), FileAccess.WRITE)
		file.store_var(good.merged(change, true))
		file.close()
		bad += 1
	FileAccess.open(folder.path_join("text.ghost"), FileAccess.WRITE).store_string("this is not a ghost at all, but it is long enough")
	_check("broken files are left out", Ghost.friends("sakura", finish).size() == 1, "%d bad files" % (bad + 1))
	# Racing against a friend.
	game.rival = friends[0]
	game.new_round(Game.Mode.JOURNEY)
	_check("the friend and your own ghost drive along", game.race.racers.size() == 2 and game.race.ghost == friends[0] and game.race.racers[0].who == "BUDI X" and game.race.racers[1].who == "GHOST")
	_drive_short(finish, 60.0, [] as Array[Vector3])
	_check("beating a friend shows in the result", game._result.behind < 0.0 and game.state == Game.State.FINISHED)
	game.rival = null
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	for file in DirAccess.get_files_at(folder.path_join("send_these")):
		DirAccess.remove_absolute(folder.path_join("send_these").path_join(file))
	DirAccess.remove_absolute(folder.path_join("send_these"))
	DirAccess.remove_absolute(folder)
	Ghost.own_folder = ""
	Ghost.forget_all()
	game.career.times = {}


func _test_combo() -> void:
	_start(3, false)
	var car := TrafficVehicle.new()
	car.position.x = 2.0
	var levels: Array[int] = []
	for i in 15:
		game._overtook({"vehicle": car, "gap": 0.2, "closing": 30.0})
		levels.append(game.multiplier())
	_check("near misses in a row multiply", levels == ([1, 1, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 4, 5] as Array[int]) and game.near_misses == 15, str(levels))
	for i in 240:
		game.simulate(STEP, 0.2, 0, 0)
	_check("a combo lasts a few seconds", game.combo == 15)
	for i in 70:
		game.simulate(STEP, 0.2, 0, 0)
	_check("and ends without a new near miss", game.combo == 0 and game.best_combo == 15 and not game.hud._combo.visible)
	game._overtook({"vehicle": car, "gap": 0.2, "closing": 30.0})
	game._smash(null, 1.0, 30.0, true)
	_check("a hard crash ends it at once", game.combo == 0)
	car.free()


func _test_sky() -> void:
	game.load_map("fjord")
	var seen := {}
	for i in Scenery.THEMES.size():
		game.career.choose_sky("fjord", Scenery.next_theme(game.career.sky_of("fjord")))
		game.load_map("fjord")
		seen[game.career.sky_of("fjord")] = true
		if not CareerMenu.WEATHER.has(game.career.sky_of("fjord")) or game.audio.raining != (Scenery.rain_of(game.career.sky_of("fjord")) > 0.0):
			seen.clear()
	_check("every map can have every time and weather", seen.size() == Scenery.THEMES.size() and game.career.sky_of("fjord") == "fjord")
	game.career.sky = {"fjord": "nonsense"}
	_check("an unknown one falls back to that of the map", game.career.sky_of("fjord") == "fjord")
	game.career.sky = {}
	var missing := []
	for info: Dictionary in Maps.all():
		for kind: Array in info.biome.scatter:
			var thing: String = kind[0]
			if not game.highway._props.has(thing):
				missing.append(thing)
	_check("everything that grows somewhere exists", missing.is_empty(), str(missing))


func _test_weather() -> void:
	var odd := []
	for name: String in Scenery.THEMES:
		var falls: Array = Scenery.THEMES[name].get("weather", ["", 0.0])
		if falls[0] != "" and (not Weather.KINDS.has(falls[0]) or falls[1] <= 0.0 or falls[1] > 1.0):
			odd.append(name)
	_check("every sky names weather the game knows", odd.is_empty(), str(odd))
	var own := 0
	var clear := 0
	for info: Dictionary in Maps.all():
		var look: Dictionary = Scenery.THEMES[info.theme]
		if look.has("weather") or look.get("banks", 0.0) > 0.0:
			own += 1
		else:
			clear += 1
	_check("some maps have weather of their own and others stay clear", own >= 6 and clear >= 4, "%d with weather, %d clear" % [own, clear])
	game.career.sky = {}
	game.load_map("jungle")
	game.use_car("gt")
	game.new_round(Game.Mode.JOURNEY)
	var air: Weather = game.scenery.weather
	var glass: Windscreen = game.player.cockpit.glass
	var route := game.highway.route
	game.scenery.pass_time(0.016, 60.0, route, 1500.0)
	_check("in the jungle it rains, you hear it and the wheels throw up water", air.kind == "rain" and air.visible and game.audio.raining and game.player.wet_road)
	_check("the rain comes at the car as fast as the car drives", absf(air.air.z - 60.0) < 3.0 and air.air.y < -5.0, str(air.air))
	var right := 0
	for index in 10:
		var before := air.speck(index)
		game.scenery.pass_time(0.01, 60.0, route, 1500.0)
		if (air.speck(index) - before).distance_to(air.air * 0.01) < 0.02:
			right += 1
	_check("every drop moves with that air", right >= 8, "%d of 10" % right)
	var size := game.player.model.size
	var cabin: Vector3 = air._look.get_shader_parameter("cabin")
	_check("nothing falls inside the car", cabin.x >= size.x / 2.0 and cabin.y * 2.0 >= size.y and cabin.z >= size.z / 2.0, "%s round a car of %s" % [cabin * 2.0, size])
	for i in 150:
		game.scenery.pass_time(1.0 / 60.0, 40.0, route, 1500.0)
	_check("rain lands on the windscreen and the wiper sweeps", glass.lands > 0.0 and glass.wiping and glass._wetness > 0.5, "wet %.2f" % glass._wetness)
	var wiped := 0
	var places := 0
	var slope := Vector2(Windscreen.HIGH.y - Windscreen.LOW.y, Windscreen.HIGH.z - Windscreen.LOW.z).length()
	for row in range(1, int(slope / 0.02)):
		var up := row * 0.02
		var half := lerpf(Windscreen.LOW.x, Windscreen.HIGH.x, up / slope)
		for column in range(int(-half / 0.02) + 1, int(half / 0.02)):
			places += 1
			wiped += int(Windscreen.wipes(Vector2(column * 0.02, up)))
	_check("the wiper clears the whole windscreen, into the corners", wiped > places * 0.96, "%.1f%% of the glass" % (100.0 * wiped / places))
	var door: Windscreen = game.player.cockpit._door_glass[0]
	_check("the door windows get wet too, and nothing wipes them", door.lands > 0.0 and not door.wiping and door._wetness > 0.5)
	game._process(0.016)
	for i in 90:
		game.simulate(1.0 / 60.0, 1.0, 0.0, 0.0)
	var clouds := 0
	for vehicle: TrafficVehicle in game.traffic.vehicles:
		clouds += int(vehicle.spray != null and vehicle.spray.emitting)
	_check("on a wet road the traffic near you throws up water", clouds >= 2, "%d vehicles" % clouds)
	game.scenery.pass_time(0.016, 0.0, route, 1500.0)
	_check("a paused game has no wind of its own", absf(air.air.z) < 3.0, str(air.air))
	# A tunnel keeps the weather out.
	game.load_map("snow")
	route = game.highway.route
	var mouth := -1.0
	for at in range(200, int(route.finish()) - 200, 2):
		if route.has(Route.TUNNEL, at) and not route.has(Route.TUNNEL, at - 2):
			mouth = at
			break
	game.scenery.pass_time(0.016, 30.0, route, mouth - 20.0)
	_check("on the snow map it snows", air.kind == "snow" and not game.audio.raining and mouth > 0.0)
	_check("the snow stops at the mouth of a tunnel", not air.covered and air.roof.x > 14.0 and air.roof.x < 24.0 and glass.lands > 0.0, "roof from %.0f m ahead" % air.roof.x)
	for i in 420:
		game.scenery.pass_time(1.0 / 60.0, 30.0, route, mouth + 30.0)
	_check("inside nothing lands on the glass, and the wipers park", air.covered and glass.lands == 0.0 and not glass.wiping and glass.wipe == 0.0)
	# Fog.
	game.load_map("pines")
	var sky: Environment = game.get_node("Environment").environment
	var haze: float = Scenery.THEMES.pines.haze
	var thin := INF
	var thick := 0.0
	for i in 400:
		game.scenery.pass_time(0.1, 50.0, game.highway.route, 1000.0)
		thin = minf(thin, sky.fog_density)
		thick = maxf(thick, sky.fog_density)
	_check("fog comes in banks, and never hides traffic 150 m ahead", thin < haze * 1.15 and thick > haze * 1.7 and exp(-thick * 150.0) > 0.35, "from %.4f to %.4f" % [thin, thick])
	# A storm.
	game.career.sky = {"sakura": "badai"}
	game.load_map("sakura")
	var heard := [0]
	var count := func(_near: float) -> void: heard[0] += 1
	game.scenery.thunder.connect(count)
	var brightest := 0.0
	for i in 600:
		game.scenery.pass_time(0.05, 40.0, game.highway.route, 1000.0)
		brightest = maxf(brightest, game.get_node("Sun").light_energy)
	game.scenery.thunder.disconnect(count)
	_check("a storm has lightning, and thunder after it", heard[0] >= 1 and brightest > Scenery.THEMES.badai.energy + 1.0 and game.audio._clips.has("thunder"), "%d claps" % heard[0])
	var ends := []
	for choice: String in ["siang", "siang", "badai", "siang"]:             # The first two settle what an earlier test left behind.
		game.career.sky = {"sakura": choice}
		game.load_map("sakura")
		game.use_car("gt")
		game.new_round(Game.Mode.JOURNEY)
		for i in 240:
			game.simulate(1.0 / 60.0, 1.0, 0.0, 0.3 if i > 120 else 0.0)
		ends.append(Vector2(game.distance, game.player.position.x))
	_check("weather never changes the grip: the same drive ends in the same place in a storm and in the sun", ends[2].distance_to(ends[3]) < 0.002, str(ends.slice(2)))
	game.career.sky = {}


func _test_replay() -> void:
	game.load_map("sakura")
	game.new_round(Game.Mode.JOURNEY)
	var seen: Array[Vector3] = []
	var cars := 0
	for i in 600:
		var plan := game.traffic.best_line(game.distance, game.player)
		game.simulate(STEP, 1.0 if game.player.speed < plan.y else 0.0, 1.0 if game.player.speed > plan.y else 0.0, game.player.steer_for(plan.x))
		if i % 60 == 30:
			seen.append(Vector3(game.time, game.distance, game.player.position.x))
	cars = game.traffic.vehicles.size()
	var end := game.highway.route.finish()
	game._final_distance = end
	game.state = Game.State.FINISHED
	game._result = {"medal": 0, "behind": 0.0, "beaten": false}
	game.career.times["sakura"] = 300.0
	game._start_replay()
	_check("the replay starts", game.state == Game.State.REPLAY and game.menu.visible)
	var off := 0.0
	var most := 0
	var k := 0
	var steps := 0
	while game.state == Game.State.REPLAY and steps < 1000:
		game._play_replay(STEP)
		steps += 1
		most = maxi(most, game.traffic.vehicles.size())
		if k < seen.size() and game._replay._now >= seen[k].x:
			off = maxf(off, Vector2(game.distance - seen[k].y, game.player.position.x - seen[k].z).length())
			k += 1
		if not game.camera.position.is_finite() or game.camera.position.y < game.highway.frame_at(game.distance).origin.y - 30.0:
			off = INF
	_check("it shows the same drive", off < 3.0 and k >= seen.size() - 1, "at most %.1f m off" % off)
	_check("with the same traffic", most > 5 and most <= cars + 25, "%d vehicles" % most)
	_check("and ends at the result", game.state == Game.State.FINISHED and game.distance == end and game._replay._twins.is_empty())
	game.new_round(Game.Mode.JOURNEY)
	_check("then you can drive again", game.state == Game.State.DRIVING and game.traffic.vehicles.size() > 5)
	game.career.times = {}


## The ghost must glide, also when frames are never equally long; and its name must not stay on screen.
func _test_ghost_is_smooth() -> void:
	Ghost.forget_all()
	game.load_map("sakura")
	var finish := game.highway.route.finish()
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for run in 2:
		game.new_round(Game.Mode.JOURNEY)
		game.traffic.stop_spawning()
		var last := 0.0
		var pace := 0.0
		var jerk := 0.0
		var shown := 0
		var steps := 0
		while game.state == Game.State.DRIVING and steps < 3000:
			var delta := rng.randf_range(0.010, 0.019)
			if game.time > 9.0 and game.distance < finish - 400.0:
				game.distance = finish - 300.0
				game.checkpoint = game.highway.route.checkpoints.size() - 2
			game.player.speed = 45.0
			game.simulate(delta, 0.5, 0, game.player.steer_for(0.0))
			steps += 1
			if run == 1 and game.time < 8.0:
				var gap: float = game.race.racers[0].road_position - game.distance
				if steps > 20:
					jerk = maxf(jerk, absf((gap - last) / delta - pace) * delta)
				pace = (gap - last) / delta
				last = gap
				shown += int(game.hud._names.visible)
		if run == 1:
			_check("the ghost glides", jerk < 0.08, "at most %.1f cm off per frame" % (jerk * 100.0))
			_check("its name does not stay on screen", shown < 260, "%d of about 550 frames" % shown)
	Ghost.forget_all()
	game.career.times = {}


func _test_hills() -> void:
	# Hills: what goes up costs speed, and a crest takes weight off the wheels.
	var speeds := []
	for slope: float in [0.10, -0.10]:
		game.player.reset()
		game.player.speed = 40.0
		game.player.grade = slope
		for i in 120:
			game.player.drive(STEP, 0, 0, 0)
		speeds.append(game.player.speed)
	_check("rolling uphill slows down, downhill does not", speeds[0] < speeds[1] - 3.0, "%.0f and %.0f km/h" % [speeds[0] * 3.6, speeds[1] * 3.6])
	game.player.reset()
	game.player.speed = 70.0
	game.player.grade = 0.0
	game.player.hollow = -0.001
	for i in 30:
		game.player.drive(STEP, 1, 0, 0)
	_check("a crest makes the car light", game.player.load < 0.7, "%.2f of its weight" % game.player.load)
	game.player.hollow = 0.0
	# Every road has steep hills, and none of them is sharp enough to throw a car off the road at any speed.
	var odd := []
	for info: Dictionary in Maps.all():
		var road := Route.new(info.id)
		var steepest := 0.0
		var sharpest := 0.0
		for i in road.grades.size():
			steepest = maxf(steepest, absf(road.grades[i]))
			sharpest = minf(sharpest, road.hollow_at(i * Route.CHUNK + 1.0))
		if steepest < 0.06:
			odd.append("%s is flat: %.0f%%" % [info.id, steepest * 100.0])
		if 1.0 + 100.0 * 100.0 * sharpest / PlayerCar.GRAVITY < 0.25:
			odd.append("%s has a crest that throws the car" % info.id)
	_check("every road has steep hills, and the wheels stay on it", odd.is_empty(), str(odd.slice(0, 4)))


## Long run with the player out of the way: vehicles must never overlap each other.
func _test_traffic_behaves() -> void:
	var overlaps := 0
	var changes := 0
	var walls := 0
	var samples := 0
	for seed_value in 4:
		_start(100 + seed_value)
		game.distance = 8000.0
		game.traffic.reset(8000.0)
		game.player.position.x = 500.0
		for i in 60 * 60:
			game.player.speed = 45.0
			game.distance += 45.0 * STEP
			game.traffic.update(STEP, game.distance, game.player)
			if i % 6:
				continue
			samples += 1
			var cars := game.traffic.vehicles
			for a in cars.size():
				if cars[a].from_lane != cars[a].lane:
					changes += 1
				for b in range(a + 1, cars.size()):
					var reach := (cars[a].model.size + cars[b].model.size) / 2.0
					if absf(cars[a].position.x - cars[b].position.x) < reach.x \
							and absf(cars[a].position.z - cars[b].position.z) < reach.z:
						overlaps += 1
			walls += int(_is_walled(cars))
	_check("traffic never overlaps", overlaps == 0, "%d overlaps" % overlaps)
	_check("traffic changes lanes", changes > 0)
	_check("there is always a gap to go through", walls == 0, "%d of %d samples closed" % [walls, samples])
	_test_never_blocked()


## The other direction: a timetable, so it must be the same every time, stay in its lanes and be solid.
func _test_oncoming() -> void:
	var strays := 0
	var overlaps := 0
	var ghosts := 0
	var most := 0
	var jumps := 0
	for map: String in ["alpine", "pines", "night"]:
		game.load_map(map)
		game.new_round(Game.Mode.JOURNEY)
		game.traffic.stop_spawning()
		var route := game.highway.route
		var was := {}
		for i in 60 * 50:
			game.distance = 200.0 + i * 1.2
			game.oncoming.update(STEP, game.distance, game.highway)
			if i % 5:
				continue
			var cars := game.oncoming.vehicles
			most = maxi(most, cars.size())
			var now := {}
			for a in cars.size():
				var car := cars[a]
				var id: Vector2i = car.get_meta("id")
				now[id] = car.road_position
				if was.has(id) and (car.road_position > was[id] + 0.01 or was[id] - car.road_position > 40.0 * STEP * 5.0):
					jumps += 1
				strays += int(car.position.x < route.line_at(Route.Line.OTHER_LEFT, car.road_position) - 0.4 or car.position.x > route.line_at(Route.Line.OTHER_RIGHT, car.road_position) + 0.4)
				ghosts += int(route.other_lanes_at(car.road_position) == 0)
				if car.model._fade > 0.5:
					continue                                  # Its lane ends here; it is nearly gone.
				for b in range(a + 1, cars.size()):
					if cars[b].model._fade > 0.5:
						continue
					var reach := (car.model.size + cars[b].model.size) / 2.0
					overlaps += int(absf(car.position.x - cars[b].position.x) < reach.x - 0.3 and absf(car.road_position - cars[b].road_position) < reach.z)
			was = now
	_check("oncoming cars keep to their own side", strays == 0 and ghosts == 0, "%d and %d, at most %d cars" % [strays, ghosts, most])
	_check("they come closer smoothly", jumps == 0, "%d jumps" % jumps)
	_check("and never drive into each other", overlaps == 0, "%d" % overlaps)
	var same := []
	for again in 2:
		game.load_map("pines")
		game.new_round(Game.Mode.JOURNEY)
		for i in 300:
			game.oncoming.update(STEP, 500.0, game.highway)
		var seen := game.oncoming.vehicles.map(func(v: TrafficVehicle) -> Array: return [v.kind, snappedf(v.road_position, 0.01)])
		seen.sort()
		same.append(seen)
	_check("they are the same every run", same[0] == same[1] and same[0].size() > 2, "%d cars" % same[0].size())
	game.load_map("sakura")


## Traffic is a mix: crawlers, ordinary people and a few who race; and all kinds of vehicles.
func _test_variety() -> void:
	var kinds := {}
	var speeds := []
	var off := 0
	for map: String in ["sakura", "night", "snow"]:
		game.load_map(map)
		_start(5)
		game.load_map(map)
		game.distance = 2500.0
		game.traffic.reset(2500.0)
		game.player.position.x = 500.0
		var route := game.highway.route
		for i in 60 * 60:
			game.distance += 45.0 * STEP
			game.player.speed = 45.0
			game.traffic.update(STEP, game.distance, game.player)
			if i % 30:
				continue
			for car in game.traffic.vehicles:
				kinds[car.kind] = true
				if not car.parked and car.speed > 1.0:
					speeds.append(car.speed * 3.6)
				if not car.parked and not car.stopping and not car.wrecked:
					off += int(car.position.x + car.half_width() > route.line_at(Route.Line.RIGHT, car.road_position) + 1.0)
	speeds.sort()
	var low: float = speeds[int(speeds.size() * 0.05)]
	var top: float = speeds[-1]
	_check("some crawl and some fly", low < 75.0 and top > 165.0 and speeds[speeds.size() / 2] < 120.0, "5%% below %.0f, half below %.0f, fastest %.0f km/h" % [low, speeds[speeds.size() / 2], top])
	_check("all kinds of vehicles are about", kinds.size() >= 11, str(kinds.keys()))
	_check("traffic stays on its own side", off == 0, "%d" % off)
	game.load_map("sakura")


## The rule of the road: never, on any map, are all lanes taken at once. With a player who drives, brakes and crashes.
func _test_never_blocked() -> void:
	var blocked := []
	var samples := 0
	var tightest := INF
	for info: Dictionary in Maps.all():
		game.load_map(info.id)
		game.traffic.road_seed = 31
		game.new_round(Game.Mode.JOURNEY)
		for i in 60 * 50:
			var plan := game.traffic.best_line(game.distance, game.player)
			var brake := 1.0 if game.player.speed > plan.y else 0.0
			game.simulate(STEP, 1.0 - brake, brake, _steer_towards(plan.x))
			if i % 6:
				continue
			samples += 1
			var free := _narrowest(game.traffic.vehicles)
			tightest = minf(tightest, free)
			if free < 12.0:
				blocked.append("%s %.0f" % [info.id, game.distance])
	_check("all lanes are never blocked, on any map", blocked.is_empty(), "%d of %d moments, tightest %.0f m %s" % [blocked.size(), samples, tightest, str(blocked.slice(0, 6))])
	game.load_map("sakura")


## The clear metres between the first and the last of those who together leave no opening as wide as a car: how much room
## there is to change lanes between them. Looks at where everybody really is, not at what they plan.
func _narrowest(cars: Array[TrafficVehicle]) -> float:
	var route := game.highway.route
	var least := INF
	var sorted := cars.filter(func(car: TrafficVehicle) -> bool: return not car is Racer and not car.parked and not car.wrecked)
	sorted.sort_custom(func(a: TrafficVehicle, b: TrafficVehicle) -> bool: return a.road_position < b.road_position)
	for i in sorted.size():
		var first: TrafficVehicle = sorted[i]
		var left := route.line_at(Route.Line.LEFT, first.road_position)
		var right := route.line_at(Route.Line.RIGHT, first.road_position)
		var taken: Array[Vector2] = []
		for k in range(i, sorted.size()):
			var car: TrafficVehicle = sorted[k]
			var span := maxf(0.0, car.road_position - car.half_length() - first.road_position - first.half_length())
			if span > 60.0:
				break
			taken.append(Vector2(car.position.x - car.half_width(), car.position.x + car.half_width()))
			var row := taken.duplicate()
			row.sort()
			var free := left
			var widest := 0.0
			for block: Vector2 in row:
				widest = maxf(widest, block.x - free)
				free = maxf(free, block.y)
			if maxf(widest, right - free) < 2.3:
				least = minf(least, span)
				break
	return least


## True if somewhere ahead no opening is wide enough for the car, looking at real widths.
func _is_walled(cars: Array[TrafficVehicle]) -> bool:
	for car in cars:
		var blocks: Array[Vector2] = []
		for other in cars:
			if absf(other.road_position - car.road_position) < 3.0 + other.half_length():
				blocks.append(Vector2(other.position.x - other.model.size.x / 2.0, other.position.x + other.model.size.x / 2.0))
		blocks.sort()
		var free := game.highway.route.line_at(Route.Line.LEFT, car.road_position)
		var widest := 0.0
		for block in blocks:
			widest = maxf(widest, block.x - free)
			free = maxf(free, block.y)
		if maxf(widest, game.highway.route.paved_right(car.road_position) - free) < 2.1:
			return true
	return false


## A simple driver that looks for the clearest lane. It shows the game can be played.
func _test_bot(seeds: Array) -> void:
	var crashed := 0
	var peak := 0.0
	var results: Array[float] = []
	for seed_value: int in seeds:
		_start(1000 + seed_value)
		var fastest := 0.0
		while game.state == Game.State.DRIVING and game.time < 120.0:
			var plan := game.traffic.best_line(game.distance, game.player)
			var brake := 1.0 if game.player.speed > plan.y else 0.0
			game.simulate(STEP, 1.0 - brake, brake, _steer_towards(plan.x))
			fastest = maxf(fastest, game.player.speed)
		results.append(game.distance)
		if game.state == Game.State.CRASHED:
			crashed += 1
		peak = maxf(peak, fastest)
	results.sort()
	_check("a cautious driver can get through", results[results.size() / 2] > 2500.0,
		"in 2 minutes: worst %.0f m, median %.0f m, best %.0f m, %d of %d crashed, fastest %.0f km/h" % [results[0], results[results.size() / 2], results[-1], crashed, results.size(), peak * 3.6])


## A person on a keyboard: keys are fully down or up, changed at most 8 times a second, distances are
## misjudged by up to about 35 cm, and a new opening is noticed 0.35 s late. They see the bend coming.
func _finger_steer(x: float) -> float:
	var player := game.player
	_seen.append(x)
	if _seen.size() > int(21 * _sloppy):
		_seen.pop_front()
	_tick += 1
	if _tick % int(8 * _sloppy) == 0:
		var misjudged := 0.35 * _sloppy * sin(game.time * 2.3) * cos(game.time * 0.9 + 1.0)
		var aim := clampf((_seen[0] + misjudged - player.position.x) / maxf(player.speed * 0.9, 6.0), -0.12, 0.12)
		var curve := game.highway.route.bend_at(game.distance + player.speed * 0.2)
		var soon := player.heading + (player.side_acceleration / maxf(player.speed, 4.0) - curve * player.speed) * 0.22
		_finger = signf(aim - soon) if absf(aim - soon) > 0.014 else 0.0
	return _finger


## A whole map: twice by a quick, attentive driver, three times by an ordinary one who sees everything 0.35 s late.
## Run as "drive-<map>-<car>", e.g. drive-fjord-suv, or with "-attentive" or "-ordinary" behind it.
func _test_map(map: String, car: String, who := "") -> void:
	game.load_map(map)
	game.use_car(car)
	var goal := game.highway.route.finish()
	for human: bool in [false, true]:
		if who != "" and human != (who == "ordinary"):
			continue
		var arrived := 0
		var best := INF
		var total := 0.0
		var crashes := 0
		var braked := 0.0
		var places := ""
		var tries := 1
		for attempt in tries:
			game.traffic.road_seed = 1 + attempt * 77
			game.new_round(Game.Mode.JOURNEY)
			_seen.clear()
			_brakes.clear()
			while game.time < 900.0 and game.state != Game.State.FINISHED:
				var plan := game.traffic.best_line(game.distance, game.player)
				_brakes.append(game.player.speed > plan.y * (0.80 if human else 1.0))
				if _brakes.size() > (21 if human else 1):
					_brakes.pop_front()
				var brake := 1.0 if _brakes[0] else 0.0
				if brake > 0.0 and fmod(game.time, 1.5) < STEP:
					game.traffic.honk(game.distance, game.player)
				braked += brake * STEP
				var gas := 0.0 if brake > 0.0 or (human and game.player.speed > 75.0) else 1.0      # Nobody keeps their foot down at 300 in traffic.
				game.simulate(STEP, gas, brake, _finger_steer(plan.x) if human else _steer_towards(plan.x))
			arrived += int(game.state == Game.State.FINISHED)
			crashes += game.crashes
			places += Maps.MEDALS[Maps.medal_for(map, game.time)]
			best = minf(best, game.time)
			total += game.time
		var ok: bool = arrived == tries and crashes <= tries * (14 if human else 5)
		_check("%s with %s, %s" % [map, car, "ordinary player" if human else "attentive driver"], ok,
			"%.1f km in %s on average, best %s, %.1f crashes per run, braking %.0f%% of the time, %s" % [goal / 1000.0, Scores.clock(total / tries), Scores.clock(best), float(crashes) / tries, 100.0 * braked / total, places])
	game.traffic.road_seed = 1


func _test_career() -> void:
	DirAccess.remove_absolute(Career.path)
	var c := Career.new()
	_check("every car and every road is free from the start", Maps.all().all(func(info: Dictionary) -> bool: return c.is_open(info.id)) and not c.is_open("nowhere"))
	var silver := Maps.medal_time("sakura", 2) - 1.0
	var result := c.finish("sakura", silver)
	_check("a good drive earns its medal and is the record", result.medal == 2 and result.record and is_equal_approx(c.times.sakura, silver))
	_check("a worse one keeps the record", not c.finish("sakura", silver + 90.0).record and is_equal_approx(c.times.sakura, silver))
	c.choose_car("angkot")
	var loaded := Career.new()
	_check("the career is saved", loaded.car == "angkot" and is_equal_approx(loaded.times.sakura, silver))
	# Nobody can have the better car: what is best at something must be weak at something else.
	var tops := {}
	for id: String in Cars.ORDER:
		var bars := Cars.bars(id)
		for stat: String in bars:
			if bars[stat] > tops.get(stat, [-1.0, ""])[0]:
				tops[stat] = [bars[stat], id]
	var winners := {}
	for stat: String in tops:
		winners[tops[stat][1]] = winners.get(tops[stat][1], 0) + 1
	_check("no car is the best at more than two things", winners.values().max() <= 2 and winners.size() >= 5, str(winners))
	# A damaged file must not stop the game, nor cost the good half of it.
	var file := ConfigFile.new()
	for entry: Array in [["car", 7], ["map", {}], ["times", {"sakura": silver, "canyon": "fast", "fjord": -3.0, 5: 1.0}], ["sky", "blue"], ["roads", {"sakura": Maps.road_of("sakura")}], ["old_times", []], ["money", "lots"]]:
		file.set_value("career", entry[0], entry[1])
	file.save(Career.path)
	var mended := Career.new()
	_check("a damaged save keeps what is good", mended.times == {"sakura": silver} and mended.car == "sedan" and mended.map == "sakura" and mended.sky == {}, str(mended.times))
	# Records on roads that are gone are kept apart, and do not get in the way.
	c.times = {"sakura": 300.0, "surabaya": 200.0}
	c.roads = {"sakura": Maps.road_of("sakura"), "surabaya": 1}
	c.map = "surabaya"
	c.save()
	var moved := Career.new()
	_check("records of old roads are put away", moved.times.keys() == ["sakura"] and moved.old_times.get("surabaya") == 200.0 and moved.map == "sakura")
	for id: String in Cars.ORDER:
		game.use_car(id)
		var steepest := INF
		for info: Dictionary in Maps.all():
			if not ResourceLoader.exists("res://models/city_%s.glb" % info.id):
				continue
			var route := Route.new(info.id)
			for metres in range(0, int(route.length), 20):
				steepest = minf(steepest, game.player.hold_speed(route.bend_at(metres)))
		_check("%s can get round the tightest real corner" % id, steepest > 15.0, "top %.0f, limit %.0f km/h" % [game.player.top_speed * 3.6, steepest * 3.6])
	DirAccess.remove_absolute(Career.path)
	game.use_car("gt")


func _test_music() -> void:
	var music := game.audio.music
	var fits := true
	for id: String in Music.SONGS:
		var base: AudioStreamOggVorbis = load("res://music/%s_base.ogg" % id)
		var drive: AudioStreamOggVorbis = load("res://music/%s_drive.ogg" % id)
		fits = fits and absf(base.get_length() - drive.get_length()) < 0.001 and base.get_length() > 60.0
	_check("both layers of every song are equally long", fits)
	var covered := true
	for info: Dictionary in Maps.all():
		covered = covered and info.get("song", info.id) in Music.SONGS
	_check("every map has a song", covered)
	game.show_main_menu()
	_check("the menu has its song", music.song == "menu")
	game.load_map("fjord")
	game.new_round(Game.Mode.JOURNEY)
	_check("a drive plays the song of the map", music.song == "fjord")
	for speed: float in [15.0, 70.0]:
		game.player.speed = speed
		for i in 300:
			game.audio.update(STEP, game.player, Game.State.DRIVING)
		_check("the melody layer is %s at %.0f km/h" % ["silent" if speed < 20.0 else "full", speed * 3.6], music.energy < 0.05 if speed < 20.0 else music.energy > 0.95)
	for i in 60:
		game.audio.update(STEP, game.player, Game.State.CRASHED)
	_check("a crash muffles the music", music.energy < 0.05 and music._filter.cutoff_hz < 1000.0)
	for id: String in Cars.ORDER:
		game.use_car(id)
		if not (game.audio._loops["engine_1"].stream is AudioStreamWAV and ResourceLoader.exists("res://sounds/engine_%s_4.wav" % id)):
			_check("%s has an engine sound" % id, false)
	game.career.sky = {"alpine": "kabut"}
	game.load_map("alpine")
	_check("it rains where you choose rain", game.audio.raining)
	game.career.sky = {}
	game.load_map("sakura")
	_check("and stays dry elsewhere", not game.audio.raining)
	game.use_car("gt")


func _test_achievements() -> void:
	var file := Career.path.get_basename() + "_achievements.cfg"
	DirAccess.remove_absolute(file)
	game.achievements = Achievements.new()
	var a := game.achievements
	_check("nothing is earned at the start", a.count() == 0 and a.fresh.is_empty())
	a.add("near_100", 99.0)
	a.mark("cars", "gt")
	a.mark("cars", "gt")
	_check("nearly is not enough, and the same car counts once", a.count() == 0 and a.progress.cars == 1.0)
	a.add("near_100")
	a.reach("speed_360", 365.0)
	a.reach("speed_360", 370.0)
	_check("earned once, and said once", a.count() == 2 and a.fresh == (["near_100", "speed_360"] as Array[String]))
	a.save()
	var again := Achievements.new()
	_check("they are remembered", again.count() == 2 and again.progress.cars == 1.0 and again.seen.cars == {"gt": true} and again.fresh.is_empty())
	a.fresh.clear()
	# Between two vehicles at once, and then two on the same side.
	_start(3, false)
	var left := TrafficVehicle.new()
	var right := TrafficVehicle.new()
	left.position.x = game.player.position.x - 2.0
	right.position.x = game.player.position.x + 2.0
	game._overtook({"vehicle": left, "gap": 0.3, "closing": 30.0})
	game._overtook({"vehicle": left, "gap": 0.3, "closing": 30.0})
	var same_side: bool = a.done.get("thread_1", false)
	game._overtook({"vehicle": right, "gap": 0.3, "closing": 30.0})
	_check("threading the needle needs one on each side", not same_side and a.done.get("thread_1", false))
	left.free()
	right.free()
	var bad := ConfigFile.new()
	bad.set_value("done", "first", "yes")
	bad.set_value("progress", "far", [])
	bad.set_value("seen", "cars", 3)
	bad.save(file)
	_check("a damaged file does no harm", Achievements.new().count() == 0)
	DirAccess.remove_absolute(file)
	game.achievements = Achievements.new()


## Both directions come close and drift apart, never at once, and are as built for at bridges, tunnels, gates and the finish.
func _test_middle() -> void:
	var wrong := []
	for info: Dictionary in Maps.all():
		var road := Route.new(info.id)
		var least := INF
		var most := 0.0
		for i in road.chunks - 1:
			var wide := road.lines[i][Route.Line.OTHER_LEFT] - road.lines[i][Route.Line.RIGHT]
			least = minf(least, wide)
			most = maxf(most, wide)
			if absf(road.other_drift(i * Route.CHUNK)) > 0.20:
				wrong.append("%s drifts too fast at %d m" % [info.id, i * Route.CHUNK])
			if (road.has(Route.BRIDGE, i * Route.CHUNK + 1.0) or road.has(Route.TUNNEL, i * Route.CHUNK + 1.0)) and absf(wide - 5.0) > 0.01:
				wrong.append("%s has the wrong width at %d m" % [info.id, i * Route.CHUNK])
			if road.lines[i][Route.Line.EDGE_RIGHT] * road.bend_at(i * Route.CHUNK) > 0.75:
				wrong.append("%s folds over itself at %d m" % [info.id, i * Route.CHUNK])
		if least > 7.0 or most < 30.0:
			wrong.append("%s goes only from %.0f to %.0f m" % [info.id, least, most])
	_check("the middle is narrow here and wide there", wrong.is_empty(), str(wrong.slice(0, 4)))
	# Across it and back at speed, where it is wide.
	game.load_map("savanna")
	_start(3, false)
	game.traffic.stop_spawning()
	var route := game.highway.route
	game.distance = 1200.0
	while route.line_at(Route.Line.OTHER_LEFT, game.distance) - route.line_at(Route.Line.RIGHT, game.distance) < 30.0 or route.crossing[int(game.distance / Route.CHUNK) + 6] < 1.0:
		game.distance += 40.0
	game.player.speed = 50.0
	game.crashes = 0
	var reached := false
	for i in 480:
		game.player.ghost = 1.0
		game.simulate(STEP, 1.0, 0.0, game.player.steer_for(route.other_lane_x(1, game.distance)))
		reached = reached or game.player.position.x > player_side(route)
	_check("you can cross a wide middle to the other side", reached and game.crashes == 0 and game.player.speed > 15.0, "%.0f km/h" % (game.player.speed * 3.6))


func player_side(route: Route) -> float:
	return route.line_at(Route.Line.OTHER_LEFT, game.distance)


## No walls: beside the road is dirt that slows you, and the land behind it turns you back without a crash.
func _test_dirt() -> void:
	var fenced := []
	for info: Dictionary in Maps.all():
		var road := Route.new(info.id)
		var open := 0
		for i in road.chunks:
			var built := road.has(Route.BRIDGE, i * Route.CHUNK + 1.0) or road.has(Route.TUNNEL, i * Route.CHUNK + 1.0)
			open += int(road.dirt[i] > Route.DIRT * 0.6)
			if built and road.dirt[i] > 0.0:
				fenced.append("%s has dirt on a bridge or in a tunnel" % info.id)
		if open < road.chunks * 0.25:
			fenced.append("%s is open for only %d%%" % [info.id, 100 * open / road.chunks])
	_check("open dirt beside every road, but not on bridges", fenced.is_empty(), str(fenced))
	game.load_map("savanna")
	var speeds := []
	for off: bool in [false, true]:
		_start(3, false)
		game.traffic.stop_spawning()
		game.distance = 2000.0
		while game.highway.route.dirt_at(game.distance) < 12.0 or game.highway.route.dirt_at(game.distance + 500.0) < 12.0:
			game.distance += 40.0
		game.player.speed = 80.0
		for i in 240:
			var edge := game.highway.route.line_at(Route.Line.EDGE_LEFT, game.distance)
			game.player.position.x = edge - 4.0 if off else edge + 6.0
			game.simulate(STEP, 1.0, 0.0, game.player.steer_for(game.player.position.x))
		speeds.append(game.player.speed * 3.6)
	_check("dirt makes you much slower", speeds[1] < speeds[0] * 0.85 and speeds[1] > 90.0, "%.0f km/h on the road, %.0f in the dirt" % speeds)
	# No wall where the dirt ends. The car drives on into rough land, which gets slower the deeper it goes, and only
	# where the land ends is it put back on the asphalt.
	for way: float in [-1.0, 1.0]:
		game.player.position.x = game.highway.route.lane_x(1, game.distance)
		game.player.speed = 70.0
		game.crashes = 0
		var far := -INF
		var deep := 0.0
		var deep_speed := 0.0
		var back := false
		# First along the land, a few metres in, flat out: it must be slow there.
		for i in 600:
			game.player.ghost = 1.0
			var edge := game.highway.route.line_at(Route.Line.EDGE_LEFT if way < 0.0 else Route.Line.EDGE_RIGHT, game.distance)
			game.simulate(STEP, 1.0, 0.0, game.player.steer_for(edge + way * (Route.DIRT + 12.0)))
		deep_speed = game.player.speed
		deep = game._beyond
		for i in 3000:
			game.player.ghost = 1.0                            # No cars from the other side in this test.
			game.simulate(STEP, 1.0, 0.0, way)
			far = maxf(far, maxf(game.player.wall_left - game.player.position.x, game.player.position.x - game.player.wall_right))
			deep = maxf(deep, game._beyond)
			var x := game.player.position.x
			if deep > 15.0 and game._beyond <= 0.0 and ((x > game.player.paved_left and x < game.player.paved_right) or (x > game.player.other_left and x < game.player.other_right)):
				back = true
				break
		var side := "left" if way < 0.0 else "right"
		_check("no wall at the %s edge of the dirt" % side, deep > 15.0 and far < 0.01, "%.0f m beyond the dirt" % deep)
		_check("the land far out on the %s is slow" % side, deep_speed * 3.6 < 75.0 and deep_speed * 3.6 > 25.0, "%.0f km/h" % (deep_speed * 3.6))
		_check("where the land ends on the %s you are put back on the road" % side, back and game.player.speed <= 14.5 and game.state == Game.State.DRIVING, "x %.1f, %.0f km/h" % [game.player.position.x, game.player.speed * 3.6])
	# Trees and rocks are solid.
	_start(3, false)
	game.traffic.stop_spawning()
	game.distance = 2000.0
	game.simulate(STEP, 1.0, 0.0, 0.0)
	var rock := Vector3.ZERO
	for chunk in game.highway._chunks:
		for solid in chunk.solids:
			if solid.y > game.distance + 60.0 and (rock.z == 0.0 or solid.y < rock.y) and solid.x < 0.0 and solid.x > game.highway.route.limits_at(solid.y, 0.0).x + 5.0:
				rock = solid
	game.distance = rock.y - 25.0
	game.player.position.x = rock.x
	game.player.speed = 25.0
	game.crashes = 0
	var inside := false
	var slowest := INF
	var aside := rock.x
	for i in 240:
		game.player.ghost = 0.0
		game.simulate(STEP, 1.0, 0.0, game.player.steer_for(aside))
		inside = inside or (absf(game.player.position.x - rock.x) < rock.z and absf(game.distance - rock.y) < rock.z)
		if game.player.speed <= 5.0 and slowest > 5.0:
			aside = game.player.position.x                 # Stopped by it and moved aside: now drive on past it.
		slowest = minf(slowest, game.player.speed)
	_check("a tree or rock in the land is solid", rock.z > 0.0 and not inside and slowest <= 5.0 and game.distance > rock.y and absf(aside - rock.x) > rock.z,
		"radius %.1f m, slowest %.0f km/h, inside %s, %.1f m past it, %.1f m aside" % [rock.z, slowest * 3.6, inside, game.distance - rock.y, absf(aside - rock.x)])
	game.distance = rock.y + 2000.0
	game.simulate(STEP, 1.0, 0.0, 0.0)
	rock = Vector3.ZERO
	for chunk in game.highway._chunks:
		for solid in chunk.solids:
			if solid.y > game.distance + 60.0 and (rock.z == 0.0 or solid.y < rock.y) and solid.x < 0.0 and solid.x > game.highway.route.limits_at(solid.y, 0.0).x + 5.0:
				rock = solid
	game.distance = rock.y - 6.0
	game.player.position.x = rock.x
	game.player.speed = 40.0
	game.crashes = 0
	for i in 30:
		game.player.ghost = 0.0
		game.simulate(STEP, 1.0, 0.0, game.player.steer_for(rock.x))
	_check("fast into a tree or rock is a crash", game.crashes == 1 and game.state == Game.State.DRIVING, "%d crashes" % game.crashes)


## The middle is rough land with light plants: slow and bumpy, but it never crashes you, and it is level at both roads.
func _test_rough_middle() -> void:
	var odd := []
	for info: Dictionary in Maps.all():
		var road := Route.new(info.id)
		var plants := Middle.new(road, hash([info.id, "middle"]))
		if plants.count() < 40:
			odd.append("%s is bare" % info.id)
		var high := 0.0
		var low := 0.0
		for i in road.chunks:
			var at := i * Route.CHUNK + 7.0
			var from := road.line_at(Route.Line.RIGHT, at)
			var to := road.line_at(Route.Line.OTHER_LEFT, at)
			for part: float in [0.3, 0.5, 0.7]:
				high = maxf(high, road.mid_height(at, lerpf(from, to, part)))
				low = minf(low, road.mid_height(at, lerpf(from, to, part)))
			if absf(road.mid_height(at, from + 2.0)) + absf(road.mid_height(at, to - 2.0)) + absf(road.mid_height(at, 0.0)) > 0.001:
				odd.append("%s: a step at the edge of the road" % info.id)
			for plant: Dictionary in plants.plants(i):
				var x_from := road.line_at(Route.Line.RIGHT, i * Route.CHUNK + plant.along)
				if plant.x < x_from + 2.0 or plant.x > road.line_at(Route.Line.OTHER_LEFT, i * Route.CHUNK + plant.along) - 2.0:
					odd.append("%s: a bush on the road" % info.id)
		if high - low < 3.0:
			odd.append("%s is flat, %.1f m" % [info.id, high - low])
	_check("the middle has mounds, hollows and bushes, and level edges", odd.is_empty(), str(odd.slice(0, 3)))
	game.load_map("savanna")
	# Leaving the road for the middle at speed, its hills throw the car into the air: at some places, not at all
	# of them, and never at a crawl. It comes down hard, and slower.
	var flights := {}
	for kmh: int in [50, 200]:
		var places := 0
		var flew := 0
		var lost := 0.0
		var crashes := 0
		for chunk in range(12, game.highway.route.chunks - 12, 7):
			var at := chunk * Route.CHUNK
			var way := game.highway.route
			if way.line_at(Route.Line.OTHER_LEFT, at + 150.0) - way.line_at(Route.Line.RIGHT, at + 150.0) < 18.0 or way.crossing_at(at) <= 0.0 or way.crossing_at(at + 150.0) <= 0.0 or way.crossing_at(at + 300.0) <= 0.0:
				continue
			_start(3, false)
			game.traffic.stop_spawning()
			game.distance = at
			game.player.position.x = way.line_at(Route.Line.RIGHT, at) - 3.0
			game.player.speed = kmh / 3.6
			var air := 0.0
			var longest := 0.0
			for i in 60 * 4:
				game.player.ghost = 1.0
				var middle := (way.line_at(Route.Line.RIGHT, game.distance) + way.line_at(Route.Line.OTHER_LEFT, game.distance)) / 2.0
				game.simulate(STEP, 0.6 if kmh > 100 else 0.0, 0.0, 0.55 if i < 24 else game.player.steer_for(middle))
				air = air + STEP if game.player.flying() else 0.0
				longest = maxf(longest, air)
			places += 1
			flew += int(longest > 0.45)
			lost += kmh / 3.6 - game.player.speed
			crashes += game.crashes
		flights[kmh] = [places, flew, lost / maxf(places, 1.0) * 3.6, crashes]
	_check("the hills of the middle throw a fast car into the air, at some places", flights[200][0] >= 8 and flights[200][1] >= flights[200][0] / 3 and flights[50][1] == 0 and flights[200][2] > 40.0 and flights[200][3] == 0,
		"at 200 km/h it flew at %d of %d places and lost %.0f km/h, at 50 km/h at %d" % [flights[200][1], flights[200][0], flights[200][2], flights[50][1]])
	_start(3, false)
	game.traffic.stop_spawning()
	var road := game.highway.route
	game.distance = 1200.0
	while range(12).any(func(k: int) -> bool: return game.highway.middle.wide_at(floori(game.distance / Route.CHUNK) + k) < 26.0):
		game.distance += 40.0
		if game.distance > 11000.0:
			break
	game.player.speed = 75.0
	game.crashes = 0
	var least := INF
	var most := -INF
	for i in 300:
		game.player.ghost = 1.0
		game.player.position.x = (road.line_at(Route.Line.RIGHT, game.distance) + road.line_at(Route.Line.OTHER_LEFT, game.distance)) / 2.0
		game.player.heading = 0.0
		game.simulate(STEP, 1.0, 0.0, 0.0)
		least = minf(least, game.player.height)
		most = maxf(most, game.player.height)
	_check("driving there is slow and bumpy, without a crash", game.player.speed < 40.0 and game.player.speed > 15.0 and most - least > 1.0 and game.crashes == 0, "%.0f km/h after five seconds, %.1f m up and down" % [game.player.speed * 3.6, most - least])
	game.new_round(Game.Mode.JOURNEY)
	_check("and a new drive starts on the road", game.player.height == 0.0)


## Nothing you cannot see stops the car. The ground is open right up to where a fence, a bridge rail or a tunnel
## begins, a fence stops you from both sides, and the feet of a gate are as solid as a tree.
func _test_open_ground() -> void:
	var odd := []
	var L := Route.Line
	for info: Dictionary in Maps.all():
		var road := Route.new(info.id)
		for i in range(2, road.chunks - 2):
			var flags: int = road.lanes[i][3]
			var bridge := flags & Route.BRIDGE > 0 or road.lift[i] > 0.05 or road.lift[i + 1] > 0.05
			var tunnel := flags & Route.TUNNEL > 0
			var fence_left := road.walls[i] & Route.WALL_LEFT > 0
			var fence_mid := road.walls[i] & Route.WALL_MID > 0
			for along: float in [0.5, 20.0, 39.5]:
				var at := i * Route.CHUNK + along
				var l := road.lines_at(at)
				var ours := road.room_at(at, (l[L.EDGE_LEFT] + l[L.RIGHT]) / 2.0)
				# Our road: a wall on the left and in the middle only where one is drawn.
				if (int(ours[2]) == Route.Limit.WALL) != (fence_left or bridge or tunnel):
					odd.append("%s: left of the road at %d m" % [info.id, at])
				if (ours[1] < l[L.OTHER_LEFT] - 1.0) != (fence_mid or bridge):
					odd.append("%s: the middle at %d m" % [info.id, at])
				if not (fence_left or bridge or tunnel) and ours[0] > l[L.EDGE_LEFT] - minf(road.land_at(at), 10.0) + 0.01:
					odd.append("%s: the land on the left at %d m" % [info.id, at])
				# Behind a fence the ground goes on, and the fence stops you from there as well.
				if fence_left and not (bridge or tunnel) and road.land_at(at) > 4.0:
					var behind := road.room_at(at, l[L.EDGE_LEFT] - 2.5)
					if behind[0] > behind[1] or behind[1] > l[L.EDGE_LEFT] or int(behind[3]) != Route.Limit.WALL or int(behind[2]) != Route.Limit.END:
						odd.append("%s: behind the fence at %d m" % [info.id, at])
				if fence_mid and not bridge and l[L.OTHER_LEFT] - l[L.RIGHT] > 6.0:
					var between := road.room_at(at, (l[L.RIGHT] + l[L.OTHER_LEFT]) / 2.0)
					if between[0] < l[L.RIGHT] or between[1] < l[L.EDGE_RIGHT] - 0.01 or int(between[2]) != Route.Limit.WALL:
						odd.append("%s: behind the fence in the middle at %d m" % [info.id, at])
				# Beside a bridge there is nothing, beside a tunnel the hill.
				if bridge or tunnel:
					var beside := road.room_at(at, l[L.EDGE_LEFT] - 4.0)
					if beside[0] <= beside[1] or int(beside[2]) != (Route.Limit.DROP if bridge else Route.Limit.SOLID):
						odd.append("%s: beside the road at %d m" % [info.id, at])
	_check("the ground is open up to every fence, rail and tunnel, on all maps", odd.is_empty(), "%d: %s" % [odd.size(), odd.slice(0, 4)])
	# Down the middle and over a bridge, between its rails: nothing pushes the car aside.
	game.load_map("sakura")
	_start(1, false)
	game.traffic.stop_spawning()
	var road := game.highway.route
	var first := 0
	while not road.has(Route.BRIDGE, first * Route.CHUNK + 1.0):
		first += 1
	game.distance = first * Route.CHUNK - 160.0
	game.player.speed = 20.0
	var pushed := 0.0
	var off_line := 0.0
	for i in 60 * 9:
		var middle := (road.line_at(L.RIGHT, game.distance) + road.line_at(L.OTHER_LEFT, game.distance)) / 2.0
		if i == 0:
			game.player.position.x = middle
		var before := game.player.position.x
		game.player.ghost = 1.0
		game.simulate(STEP, 0.5, 0.0, game.player.steer_for(middle))
		pushed = maxf(pushed, absf(game.player.position.x - before) - absf(game.player.side_velocity) * STEP - 0.02)
		off_line = maxf(off_line, absf(game.player.position.x - middle))
	_check("down the middle and over a bridge, nothing pushes the car aside", game.distance > first * Route.CHUNK + 30.0 and pushed < 0.05 and off_line < 1.2 and game.crashes == 0, "%.2f m pushed, %.1f m off the line, %d crashes, %d m past the start of the bridge" % [pushed, off_line, game.crashes, game.distance - first * Route.CHUNK])
	# Beside a bridge there is no land: the car is put back on the road.
	_start(1, false)
	game.traffic.stop_spawning()
	game.distance = first * Route.CHUNK - 120.0
	game.player.speed = 12.0
	var back := false
	for i in 60 * 14:
		var line := road.line_at(L.EDGE_LEFT, game.distance) - 6.0
		if i == 0:
			game.player.position.x = line
		game.player.ghost = 1.0
		game.simulate(STEP, 0.4, 0.0, game.player.steer_for(line))
		if game.distance > first * Route.CHUNK - 1.0 and game.player.position.x > game.player.paved_left and game.player.position.x < game.player.paved_right:
			back = true
			break
	_check("where the land ends at a bridge you are put back on the road", back and game.distance < first * Route.CHUNK + 15.0 and game.state == Game.State.DRIVING, "x %.1f, %d m past the start of the bridge" % [game.player.position.x, game.distance - first * Route.CHUNK])
	# Straight into the end of a fence: that is a crash.
	var fence := 0
	while not (road.walls[fence] & Route.WALL_MID > 0 and road.walls[fence - 1] & Route.WALL_MID == 0 and road.crossing[fence - 1] > 0.0 and fence > 10):
		fence += 1
	_start(1, false)
	game.traffic.stop_spawning()
	game.distance = fence * Route.CHUNK - 70.0
	game.player.speed = 40.0
	for i in 60 * 3:
		var line := road.line_at(L.RIGHT, game.distance) + 0.4
		if i == 0:
			game.player.position.x = line
		if game.crashes > 0:
			break
		game.simulate(STEP, 0.3, 0.0, game.player.steer_for(line))
	_check("straight into the end of a fence is a crash", game.crashes == 1 and absf(game.distance - fence * Route.CHUNK) < 6.0, "%d crashes, %d m from the fence" % [game.crashes, game.distance - fence * Route.CHUNK])
	# The feet of the gate over the road are solid.
	_start(1, false)
	game.traffic.stop_spawning()
	var foot: Rect2 = game.highway._feet[0]
	game.distance = foot.position.y - 60.0
	game.player.speed = 30.0
	for i in 60 * 4:
		if i == 0:
			game.player.position.x = foot.get_center().x
		if game.crashes > 0:
			break
		game.simulate(STEP, 0.3, 0.0, game.player.steer_for(foot.get_center().x))
	_check("the feet of a gate are solid", game.crashes == 1 and game.distance < foot.end.y + 3.0 and absf(game.player.position.x - foot.get_center().x) > foot.size.x / 2.0, "%d crashes, %d m from the gate" % [game.crashes, game.distance - foot.position.y])


## Walls and fences stand in some places only, each map with its own, and the dirt narrows before them.
func _test_walls() -> void:
	var odd := []
	var looks := {}
	for info: Dictionary in Maps.all():
		var road := Route.new(info.id)
		var walled := 0
		for i in road.chunks:
			walled += int(road.walls[i] > 0)
			if road.walls[i] & Route.WALL_LEFT and road.dirt[i] > 0.01:
				odd.append("%s: dirt behind the wall at piece %d" % [info.id, i])
			if road.walls[i] & Route.WALL_MID and road.crossing[i] > 0.01:
				odd.append("%s: the middle is open at a wall, piece %d" % [info.id, i])
			if absf(road.dirt[i] - road.dirt[posmod(i + 1, road.chunks)]) > Route.DIRT / 3.0 + 0.01:
				odd.append("%s: the dirt ends at once at piece %d" % [info.id, i])
		var share := walled / float(road.chunks)
		if share < 0.03 or share > 0.42:
			odd.append("%s has walls along %d%%" % [info.id, 100 * share])
		if not game.highway._walls.has("Wall_" + info.id):
			odd.append("%s has no wall of its own" % info.id)
		else:
			looks[game.highway._walls["Wall_" + info.id].get_faces().size()] = true
	_check("some places have a wall, most have none, and every map its own kind", odd.is_empty() and looks.size() >= 12, str(odd.slice(0, 4)))


## Somebody in front pulls you along for a moment.
func _test_slipstream() -> void:
	var speeds := []
	for behind: bool in [false, true]:
		_start(3, false)
		game.traffic._try_spawn(40.0, 0.0, "truck", 0)
		var car := game.traffic.vehicles[0]
		car.lane_timer = INF
		car.cruise_speed = 60.0
		car.speed = 60.0
		game.player.speed = 60.0
		for i in 120:
			car.speed = game.player.speed
			car.road_position = game.distance + (20.0 if behind else 150.0)
			game.player.position.x = car.position.x
			game.player.heading = 0.0
			game.simulate(STEP, 1.0, 0.0, 0.0)
		speeds.append(game.player.speed * 3.6)
		if behind:
			_check("the slipstream builds up behind a car", game.player.draft > 0.5, "%.2f" % game.player.draft)
			car.road_position = game.distance + 400.0
			for i in 30:
				game.simulate(STEP, 1.0, 0.0, 0.0)
			_check("and stays a moment after you pull out", game.player.draft > 0.1, "%.2f" % game.player.draft)
	_check("it makes you faster", speeds[1] > speeds[0] + 8.0, "%.0f instead of %.0f km/h" % [speeds[1], speeds[0]])


## Those who come towards you see you: lights, horn, brakes and aside. But never into each other.
func _test_oncoming_react() -> void:
	game.load_map("savanna")
	_start(3, false)
	game.traffic.stop_spawning()
	var road := game.highway.route
	game.distance = 1800.0
	var calm := game.oncoming.scared.size()
	var horns := 0
	var aside := 0
	var braked := 0
	var close := 0
	var out := 0
	for i in 1500:
		game.player.ghost = 1.0
		game.player.speed = 60.0
		if game.highway.middle.wide_at(floori(game.distance / Route.CHUNK)) <= 0.0:
			game.distance += 40.0
		game.player.position.x = road.other_lane_x(1, game.distance)
		game.player.heading = 0.0
		game.simulate(STEP, 1.0, 0.0, 0.0)
		horns += game.oncoming.horns.size()
		for fear: Dictionary in game.oncoming.scared.values():
			aside = maxi(aside, int(absf(fear.dodge) > 0.4))
			braked = maxi(braked, int(fear.late > 2.0))
		for one in game.oncoming.vehicles:
			out += int(one.position.x < road.line_at(Route.Line.OTHER_LEFT, one.road_position) - 0.2)
			for two in game.oncoming.vehicles:
				if one != two and absf(one.road_position - two.road_position) < one.half_length() + two.half_length() and absf(one.position.x - two.position.x) < one.half_width() + two.half_width() - 0.1:
					close += 1
	_check("oncoming drivers use lights, horn and brakes, and move aside", calm == 0 and horns >= 3 and aside == 1 and braked == 1, "%d horns" % horns)
	_check("without hitting each other or leaving their road", close == 0 and out == 0, "%d and %d" % [close, out])


## Each tip once, one at a time, and none when they are off.
func _test_hints() -> void:
	Hints.save(true, [])
	var hints := Hints.new()
	_check("no tip in the first seconds", hints.ask("dirt") == "")
	hints.pass_time(4.1)
	var first := hints.ask("nitro")
	_check("a tip names the key", first.contains("SHIFT") or first.contains("X"), first)
	_check("not two at once", hints.ask("dirt") == "")
	hints.pass_time(9.0)
	_check("never the same one again, also next time", hints.ask("nitro") == "" and Hints.new().seen.has("nitro"))
	Hints.save(false, [])
	hints = Hints.new()
	hints.pass_time(9.0)
	_check("and none when switched off", hints.ask("dirt") == "")
	Hints.save(true, [])


## What the weather, the road and the engine sound like.
func _test_sounds() -> void:
	var audio := game.audio
	var levels: Dictionary = audio._levels
	var hear := func(map: String, view: int, roofed: bool, speed: float) -> void:
		game.career.sky = {}
		game.load_map(map)
		game.use_car("gt")
		game.new_round(Game.Mode.JOURNEY)
		game.state = Game.State.DRIVING
		game.camera.view = view as ChaseCamera.View
		game._process(STEP)
		audio.roofed = roofed
		game.player.speed = speed
		for i in 90:
			audio.update(STEP, game.player, game.state)
	hear.call("jungle", ChaseCamera.View.SEAT, false, 70.0)
	var seat: float = levels.rain_car
	_check("in rain you hear it fall, drum on the car and hiss under the tyres", levels.rain > 0.2 and seat > 0.2 and levels.road_wet > 0.15 and levels.snow_car < 0.001 and levels.sand < 0.001,
		"rain %.2f, on the car %.2f, wet road %.2f" % [levels.rain, seat, levels.road_wet])
	hear.call("jungle", ChaseCamera.View.SEAT, false, 10.0)
	_check("the faster you go, the harder the rain hits the car", levels.rain_car < seat * 0.6, "%.2f at 36 km/h, %.2f at 250" % [levels.rain_car, seat])
	hear.call("jungle", ChaseCamera.View.CHASE, false, 70.0)
	_check("from outside the drops on the roof are further away", levels.rain_car < seat * 0.6 and levels.rain_car > 0.05)
	hear.call("jungle", ChaseCamera.View.SEAT, true, 70.0)
	var bus := AudioServer.get_bus_index("Engine")
	var echo := AudioServer.get_bus_effect(bus, 1) as AudioEffectReverb
	_check("in a tunnel nothing lands on the car and the walls answer the engine", levels.rain_car < 0.001 and levels.rain < 0.12 and echo.wet > 0.2 and AudioServer.is_bus_effect_enabled(bus, 1),
		"rain %.2f, echo %.2f" % [levels.rain, echo.wet])
	hear.call("snow", ChaseCamera.View.SEAT, false, 70.0)
	_check("snow is a hush and a ticking on the glass, and the echo is gone again", levels.snow_air > 0.1 and levels.snow_car > 0.1 and levels.rain < 0.001 and levels.rain_car < 0.001 and echo.wet == 0.0
		and not AudioServer.is_bus_effect_enabled(bus, 1), "air %.2f, glass %.2f" % [levels.snow_air, levels.snow_car])
	hear.call("canyon", ChaseCamera.View.SEAT, false, 70.0)
	_check("in the desert wind the sand hisses along the car", levels.sand > 0.1 and levels.road_wet < 0.001, "%.2f" % levels.sand)
	hear.call("lavender", ChaseCamera.View.SEAT, false, 70.0)
	var silent := true
	for sound: String in ["rain", "rain_car", "snow_air", "snow_car", "sand", "road_wet"]:
		silent = silent and levels[sound] < 0.001 and audio._loops[sound].stream_paused
	_check("under a clear sky none of that is heard, or even worked out", silent and not audio._loops.wind.stream_paused)
	# The engine: two neighbouring loops at a time, and together always as loud.
	var steady := true
	var most := 0
	for revs: float in [950.0, 1200.0, 1800.0, 2600.0, 3400.0, 4400.0, 5300.0, 6400.0, 7100.0]:
		audio.rpm = revs
		for i in 60:
			audio._play_engine(STEP, 0.2)
		var power := 0.0
		var sounding := 0
		for i in GameAudio.ENGINE.size():
			var level: float = levels[GameAudio.ENGINE[i]]
			power += level * level
			sounding += int(level > 0.002)
			var bend: float = audio._loops[GameAudio.ENGINE[i]].pitch_scale
			steady = steady and (level <= 0.002 or (bend > 0.6 and bend < 1.6))
		steady = steady and is_equal_approx(snappedf(sqrt(power), 0.001), 0.2)
		most = maxi(most, sounding)
	_check("the engine blends two loops at a time, never bent far, and always as loud", steady and most == 2, "%d loops at once" % most)
	# The wiper is heard once for each stroke, and only from the seat.
	var strokes := func() -> int:
		var count := 0
		for child in audio.get_children():
			count += int(child is AudioStreamPlayer and child.stream == audio._clips.wiper)
		return count
	hear.call("jungle", ChaseCamera.View.SEAT, false, 40.0)
	var before: int = strokes.call()
	for step: float in [-1.0, 0.1, 0.3, 0.49, 0.51, 0.8, 0.99, 0.05, 0.3]:
		audio.wiper = step
		audio.update(STEP, game.player, game.state)
	var heard: int = strokes.call() - before
	audio.inside = false
	for step: float in [-1.0, 0.1, 0.6, 0.1]:
		audio.wiper = step
		audio.update(STEP, game.player, game.state)
	_check("the wiper is heard once a stroke, from the seat only", heard == 3 and strokes.call() - before == 3, "%d strokes" % heard)
	# Lifting off at high revs: a sports exhaust crackles, a family car's does not.
	var crackles := func(car: String) -> int:
		game.use_car(car)
		var count := 0
		for child in audio.get_children():
			count -= int(child is AudioStreamPlayer and child.stream == audio._clips.pops)
		game.player.speed = 60.0
		for i in 240:
			game.player.throttle = 1.0 if i < 180 else 0.0
			game.player.rpm = 6200.0
			audio.update(STEP, game.player, game.state)
		for child in audio.get_children():
			count += int(child is AudioStreamPlayer and child.stream == audio._clips.pops)
		return count
	var sporty: int = crackles.call("gt")
	_check("a sports exhaust crackles when you lift off, a family car's does not", sporty == 1 and crackles.call("sedan") == 0, "%d" % sporty)
	var stereo := true
	for sound: String in ["wind", "wind_hiss", "road", "road_wet", "rain", "rain_car", "snow_air", "snow_car", "sand"]:
		stereo = stereo and (audio._loops[sound].stream as AudioStreamWAV).stereo
	_check("air, road and weather are in stereo", stereo)
	game.use_car("gt")
	game.career.sky = {}


## Flat out, nitro on: you must still hear the song.
func _test_wind_is_quiet() -> void:
	_start(3, false)
	game.traffic.stop_spawning()
	for i in 90:
		game.player.speed = game.player.top_speed * 1.2
		game.simulate(STEP, 1.0, 0.0, game.player.steer_for(0.0), true)
		game.audio.update(STEP, game.player, game.state) if game.audio.has_method("update") else game.audio._process(STEP)
	var levels := game.audio._levels
	var engine := 0.0
	for layer: String in GameAudio.ENGINE:
		engine += levels[layer]
	_check("the wind stays below the music", levels.wind < 0.16 and levels.wind_hiss < 0.08 and levels.road < 0.13 and engine < 0.34,
		"wind %.2f, hiss %.2f, road %.2f, engine %.2f" % [levels.wind, levels.wind_hiss, levels.road, engine])


func _test_menus() -> void:
	# Starting over in the middle of an endless run keeps the distance.
	var best := game.scores.endless_distance
	game.new_round(Game.Mode.ENDLESS)
	game.distance = best + 500.0
	game._toggle_pause()
	game._start_over()
	_check("starting over keeps an endless record", is_equal_approx(game.scores.endless_distance, best + 500.0) and game.state == Game.State.DRIVING)
	game.show_main_menu()
	var menu := game.career_menu
	game.career.times = {"sakura": 400.0}
	game._open_career(true)
	_check("campaign opens", menu.is_open and not game.menu.visible)
	menu._look_at_map("canyon")
	_check("looking at a map shows it", game.highway.map.id == "canyon" and game.highway.route.finish() > 10000.0)
	menu.close()
	_check("back returns to the main menu", game.menu.visible and not menu.is_open and game.highway.map.id == "sakura")
	game._open_career(false)
	menu._look_at_car("suv")
	_check("looking at a car shows it", is_equal_approx(game.player.model.size.y, 1.7))
	menu._pick_car("suv")
	_check("pressing it takes it", game.career.car == "suv")
	menu.close()
	game._start_map("canyon")
	_check("a map starts with your car", game.state == Game.State.DRIVING and game.highway.map.id == "canyon" and is_equal_approx(game.player.model.size.y, 1.7))
	game._toggle_pause()
	game._leave()
	_check("giving up returns to the menu", game.state == Game.State.READY and game.menu.visible)
	game.load_map("sakura")
	game.use_car("gt")


func _steer_towards(x: float) -> float:
	return game.player.steer_for(x)


## The triangles and edges of a part and all it carries, seen from the part. Buttons move, so they are left out.
func _solid(part: Node3D) -> Array:
	var faces := PackedVector3Array()
	var todo: Array[Node] = [part]
	while not todo.is_empty():
		var node: Node = todo.pop_back()
		if node is MeshInstance3D and (node as MeshInstance3D).is_visible_in_tree():
			var to_part: Transform3D = part.global_transform.affine_inverse() * (node as MeshInstance3D).global_transform
			for point in (node as MeshInstance3D).mesh.get_faces():
				faces.append(to_part * point)
		for child in node.get_children():
			if not String(child.name).ends_with("Button"):
				todo.append(child)
	var skin := TriangleMesh.new()
	skin.create_from_faces(faces)
	return [skin, faces]


## True if the line from a to b goes through the skin. The engine's own segment test misses short lines.
func _cut(skin: TriangleMesh, a: Vector3, b: Vector3) -> bool:
	var way := b - a
	var far := way.length()
	if far < 1e-7:
		return false
	var hit := skin.intersect_ray(a, way / far)
	if not hit.is_empty() and (hit.position as Vector3).distance_to(a) <= far:
		return true
	hit = skin.intersect_ray(b, -way / far)
	return not hit.is_empty() and (hit.position as Vector3).distance_to(b) <= far


## How many edges of a glove go through a part, or of the part through the glove.
func _cuts(glove: MeshInstance3D, part: Node3D, solid: Array) -> int:
	var to_part: Transform3D = part.global_transform.affine_inverse() * glove.global_transform
	var faces := Cockpit.shaped(glove)
	var box := AABB(to_part * faces[0], Vector3.ZERO)
	for i in faces.size():
		faces[i] = to_part * faces[i]
		box = box.expand(faces[i])
	var count := 0
	for i in range(0, faces.size(), 3):
		for k in 3:
			if faces[i + k] < faces[i + (k + 1) % 3] and _cut(solid[0], faces[i + k], faces[i + (k + 1) % 3]):
				count += 1
	var skin := TriangleMesh.new()
	skin.create_from_faces(faces)
	var other: PackedVector3Array = solid[1]
	for i in range(0, other.size(), 3):
		for k in 3:
			var a := other[i + k]
			var b := other[i + (k + 1) % 3]
			if a < b and (box.has_point(a) or box.has_point(b)) and _cut(skin, a, b):
				count += 1
	return count


## The gloves are shaped by their fingers and thumbs, and never pass through the wheel, a button or the gear lever:
## measured on the meshes themselves, in every car, while steering, pressing nitro, honking and changing gear.
func _test_hands() -> void:
	var through := {"steering": 0, "nitro": 0, "horn": 0, "gear": 0}
	var on_knob := 0.0
	var on_cap := 0.0
	var open_on_the_way := 1.0
	for car: String in Cars.ORDER:
		game.use_car(car)
		_start(1, false)
		game.camera.view = ChaseCamera.View.SEAT
		var c := game.player.cockpit
		c._sway = Vector3.ZERO
		var poses: Array[Dictionary] = []
		for turn: float in [-Cockpit.WHEEL_LOCK, -0.6, 0.0, 0.6, Cockpit.WHEEL_LOCK]:
			poses.append({"kind": "steering", "turn": turn})
		for i in 12:
			poses.append({"kind": "nitro", "turn": 0.4, "nitro": 0.012 * i + 0.006})
		for at: float in [0.14, 0.2, 0.30, 0.36, 0.42]:
			poses.append({"kind": "nitro", "turn": -0.4, "nitro": at})
		for i in 8:
			poses.append({"kind": "horn", "turn": 0.0, "horn": 0.95 - 0.12 * i})
		for turn: float in [0.0, 0.8, -0.8]:
			for i in 12:
				poses.append({"kind": "gear", "turn": turn, "lever": (i + 1) / 12.0})
		for stick: Vector2 in [Vector2(-1, -1), Vector2(0, 0), Vector2(1, 1), Vector2(1, -1)]:
			poses.append({"kind": "gear", "turn": 0.0, "lever": 1.0, "stick": stick})
		c._to_lever = 0.0
		c._nitro = -1.0
		c._horn = 0.0
		c._pose(0.0)
		var wheel := _solid(c._parts.SteeringWheel)
		var lever := _solid(c._parts.GearLever)
		var nitro := [null, (c._parts.NitroButton as MeshInstance3D).mesh.get_faces()]
		var horn := [null, (c._parts.HornButton as MeshInstance3D).mesh.get_faces()]
		for solid: Array in [nitro, horn]:
			solid[0] = TriangleMesh.new()
			solid[0].create_from_faces(solid[1])
		var knob_top := -INF
		for point: Vector3 in lever[1]:
			knob_top = maxf(knob_top, point.y)
		for pose in poses:
			c._nitro = pose.get("nitro", -1.0)
			c._pressed = 1.0 if c._nitro > Cockpit.NITRO_REACH else 0.0
			c._horn = pose.get("horn", 0.0)
			c._to_lever = pose.get("lever", 0.0)
			c._stick = pose.get("stick", Vector2(-1, 1))
			c._pose(pose.turn)
			var count := _cuts(c._parts.HandR, c._parts.SteeringWheel, wheel) + _cuts(c._parts.HandL, c._parts.SteeringWheel, wheel)
			if pose.kind == "nitro":
				count += _cuts(c._parts.HandR, c._parts.NitroButton, nitro)
			elif pose.kind == "horn":
				count += _cuts(c._parts.HandL, c._parts.HornButton, horn)
			elif pose.kind == "gear":
				count += _cuts(c._parts.HandL, c._parts.GearLever, lever)
				if pose.lever > 0.4 and pose.lever < 0.6:
					open_on_the_way = minf(open_on_the_way, (c._parts.HandL as MeshInstance3D).get_blend_shape_value(c._keys.HandL.Open3) + (c._parts.HandL as MeshInstance3D).get_blend_shape_value(c._keys.HandL.Open4) + (c._parts.HandL as MeshInstance3D).get_blend_shape_value(c._keys.HandL.Open5))
			through[pose.kind] += count
		# With the gear in, the palm lies on the knob. With the button in, the thumb lies on its cap.
		var palm: Vector3 = ((c._parts.HandL as Node3D).global_transform.affine_inverse() * (c._parts.GearLever as Node3D).global_transform) * Vector3(0, knob_top, 0)
		var gap := INF
		for point in Cockpit.shaped(c._parts.HandL):
			gap = minf(gap, point.distance_to(palm))
		on_knob = maxf(on_knob, gap)
		c._to_lever = 0.0
		c._nitro = Cockpit.NITRO_REACH + 0.01
		c._pose(0.0)
		var cap: Vector3 = ((c._parts.HandR as Node3D).global_transform.affine_inverse() * (c._parts.NitroButton as Node3D).global_transform) * Vector3.ZERO
		gap = INF
		for point in Cockpit.shaped(c._parts.HandR):
			gap = minf(gap, point.distance_to(cap))
		on_cap = maxf(on_cap, gap)
		c._nitro = -1.0
		c._pressed = 0.0
	game.use_car("sedan")
	_check("the gloves hold the rim without passing through the wheel, however far it turns", through.steering == 0, "%d edges through, in %d cars" % [through.steering, Cars.ORDER.size()])
	_check("the thumb reaches the nitro button and pushes it in without passing through it or the wheel", through.nitro == 0 and on_cap < 0.004, "%d edges through; glove at most %.1f mm from the cap" % [through.nitro, on_cap * 1000.0])
	_check("the left thumb does the same for the horn", through.horn == 0, "%d edges through" % through.horn)
	_check("for a gear the left hand opens, crosses over and closes round the knob without passing through the wheel or the knob", through.gear == 0 and on_knob < 0.008 and open_on_the_way > 0.9,
		"%d edges through; palm at most %.1f mm over the knob; fingers open on the way" % [through.gear, on_knob * 1000.0])
