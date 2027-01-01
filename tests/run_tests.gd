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
	game.career.garage["gt"] = {}
	game.career.car = "gt"
	game.use_car("gt")
	var groups := OS.get_cmdline_user_args()
	if groups.is_empty():
		groups = PackedStringArray(["basics", "career", "traffic", "bot"])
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
		_test_menus()
	for group in groups:
		if group.begins_with("drive-"):
			_test_map(group.get_slice("-", 1), group.get_slice("-", 2), group.get_slice("-", 3))
	if "traffic" in groups:
		_test_ghost()
		_test_friends()
		_test_combo()
		_test_sky()
		_test_replay()
		_test_hills()
		_test_traffic_behaves()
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
		for i in range(-2, 17):
			var joint := (floorf(distance / 40.0) + i) * 40.0
			var before := game.highway.frame_at(joint - 0.001)
			var after := game.highway.frame_at(joint + 0.001)
			worst = maxf(worst, maxf(before.origin.distance_to(after.origin), before.basis.z.distance_to(after.basis.z)))
	game.highway.scroll_to(game.distance)
	_check("road joins up everywhere", worst < 0.01, "worst gap %.4f m" % worst)


func _test_route() -> void:
	var route := game.highway.route
	_check("route is the real length", absf(route.length - 13240.0) < 150.0, "%.2f km" % (route.length / 1000.0))
	# Straight-line offset between the real start and end, from their coordinates.
	var real := Vector2((112.72870 - 112.737988) * 111320.0 * cos(deg_to_rad(7.31)), (7.34500 - 7.247097) * 110574.0)
	_check("Waru is where it should be", route.shape[-1].distance_to(real) < 200.0,
		"%.0f m off, %.1f km west, %.1f km south" % [route.shape[-1].distance_to(real), -route.shape[-1].x / 1000.0, route.shape[-1].y / 1000.0])
	var steepest := 0.0
	for metres in range(0, int(route.length), 5):
		steepest = maxf(steepest, absf(route.bend_at(metres + 5.0) - route.bend_at(metres)))
	_check("bends tighten gradually", steepest < 0.0016, "%.5f per 5 m" % steepest)
	_check("all road strips exist", game.highway._strips.size() == 11 and game.highway._strips.all(func(m: ArrayMesh) -> bool: return m.get_surface_count() > 0))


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
	var chunk := game.highway._chunks[posmod(floori((at + 300.0) / 40.0), Highway.CHUNK_COUNT)]
	_check("cars and road follow the bend", sideways > 20.0 and seen.distance_to(chunk.root.position) < 45.0, "%.0f m sideways at 300 m" % sideways)


## The surroundings come from the map, so they must exist and stay off the road.
func _test_city() -> void:
	for info: Dictionary in Maps.all():
		game.load_map(info.id)
		var mark: Dictionary = info.landmark
		if mark.model == "":
			continue
		var clear := INF
		game.highway.scroll_to(mark.at - 300.0)
		var spot := game.highway._landmark.position
		for metres in range(-60, 660, 20):
			var frame := game.highway.frame_at(mark.at - 300.0 + metres)
			clear = minf(clear, Vector2(frame.origin.x - spot.x, frame.origin.z - spot.z).length())
		_check("%s stands beside the road, not on it" % mark.name, game.highway._landmark.visible and clear > 60.0 and absf(clear - absf(mark.x)) < 12.0, "%.0f m from it" % clear)
	game.load_map("surabaya")
	var highway := game.highway
	var buildings := 0
	for number in highway._density:
		buildings += int(number)
	_check("real buildings are loaded", highway._city.size() > 250 and buildings > 5500, "%d buildings in %d pieces" % [buildings, highway._city.size()])
	var blocked := 0
	for chunk: int in highway._city:
		var mesh: ArrayMesh = highway._city[chunk]
		for surface in mesh.get_surface_count():
			if mesh.surface_get_material(surface) in [highway._city_look.Shop, highway._city_look.House, highway._city_look.Upper, highway._city_look.MetalWall]:
				for point: Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
					if point.z < 0.0 and point.z > -40.0 and point.y < 6.0:
						var x := (Route.arc(highway.route.curve_of(chunk), -point.z).affine_inverse() * point).x
						blocked += int(x > Highway.WALL_LEFT - 1.0 and x < Highway.OTHER_SIDE + Highway.EDGE + 1.0)
	_check("no building stands on the road", blocked == 0, "%d corners" % blocked)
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
	var good := _take_bend(game.player.top_speed, true)
	var good_end := _bend_end
	var hands_off := _take_bend(game.player.top_speed, false)
	_check("the sharpest bend can be held at top speed without braking", good < 2.5 and good_end == Game.State.DRIVING
		and game.player.hold_speed(tightest) > game.player.top_speed, "radius %.0f m, %.1f m off the middle, limit %.0f km/h" % [1.0 / tightest, good, game.player.hold_speed(tightest) * 3.6])
	_check("but you do have to steer", hands_off > good + 6.0, "%.1f m off without steering" % hands_off)
	var bends := 0
	var turns := []
	for i in game.highway.route.bends.size():
		turns.append(game.highway.route.turn_of(i))
	for i in range(1, turns.size()):
		bends += int(absf(turns[i]) > 7.0 and absf(turns[i - 1]) <= 7.0)
	_check("the route has plenty of bends", bends >= turns.size() * 0.04 * 1.5, "%d in %.1f km" % [bends, turns.size() * 0.04])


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


func _test_views() -> void:
	_start(1, false)
	game.camera.view = ChaseCamera.View.SEAT
	game.simulate(STEP, 1, 0, 0)
	var eye := game.camera.position - game.player.position
	_check("driver sits on the right", game.player.cockpit.visible and eye.x > 0.2 and eye.y > 0.9 and eye.y < 1.3)
	var seen := {}
	var body := game.player.model.find_child("Body", true, false) as MeshInstance3D
	for i in 5:
		var view := game.camera.view
		var where := game.camera.position - game.player.position
		var solid := body.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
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
	for i in range(5, route.bends.size() - 10):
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
	_check("and you get going again", game.crashes == 1 and game.player.speed > after + 8.0 and game.player.stun == 0.0 and wreck.parked, "%.0f km/h four seconds later" % (game.player.speed * 3.6))
	_drive_into("truck", 25.0)
	_check("a truck stops you more than a car", game.player.speed < after - 1.0, "%.0f km/h left" % (game.player.speed * 3.6))
	_drive_into("sedan", 5.0)
	_check("a soft touch does not", game.state == Game.State.DRIVING and game.traffic.find_hit(game.player) == null)
	for angle: float in [0.35, 0.05]:
		_start(1, false)
		game.player.speed = 45.0
		game.player.position.x = -9.0
		game.player.heading = -angle
		for i in 200:
			game.player.speed = maxf(game.player.speed, 35.0)
			game.simulate(STEP, 0.5, 0, 0)
			if game.player.scraping:
				break
		if angle > 0.2:
			_check("hitting the kerb hard costs speed and pushes you back", game.state == Game.State.DRIVING and game.crashes == 1 and game.player.speed < 30.0 and game.player.side_velocity > 0.0)
		else:
			_check("brushing the kerb does not", game.state == Game.State.DRIVING and game.player.scraping)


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
	_check("the end finishes the journey", game.state == Game.State.FINISHED and game.menu.visible and game.career.times.surabaya == game.time and game._paid.total > 0)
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
		game.simulate(STEP, 0.5, 0, _steer_towards(from + Highway.LANE_WIDTH))
		if needed == 0.0 and game.player.position.x > from + Highway.LANE_WIDTH - 0.4:
			needed = i * STEP
		furthest = maxf(furthest, game.player.position.x - from - Highway.LANE_WIDTH)
	_check("a lane change takes a moment", needed > 0.5 and needed < 2.2 and furthest < 0.5, "%.2f s, %.2f m too far" % [needed, furthest])
	_start(1, false)
	game.player.speed = 30.0
	game.player.position.x = 8.5
	for i in 300:
		game.distance = minf(game.distance, 200.0)
		game.simulate(STEP, 0.3, 0, _steer_towards(11.0))
	var limit := Highway.WALL_RIGHT - game.player.model.size.x / 2.0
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
	_start(1, false)
	game.distance = 3900.0
	var yaw := game.camera.global_rotation.y
	var rate := 0.0
	var worst := 0.0
	for i in 700:
		game.player.speed = 40.0
		game.simulate(STEP, 0.3, 0, _steer_towards(0.0))
		var now := angle_difference(yaw, game.camera.global_rotation.y) / STEP
		yaw = game.camera.global_rotation.y
		if i > 90:
			worst = maxf(worst, absf(now - rate) / STEP)
		rate = now
	_check("the view turns smoothly through bends", worst < 1.0, "%.2f rad/s2" % worst)


func _test_off_road() -> void:
	for side: float in [-1.0, 1.0]:
		_start(1, false)
		game.player.position.x = side * 8.3
		game.player.speed = 65.0
		game.player.gear = 5
		for i in 240:
			game.distance = minf(game.distance, 250.0)
			game.simulate(STEP, 1, 0, _steer_towards(side * 8.3))
		var slow := game.player.speed * 3.6
		_check("you can drive off the road on the %s, but slower" % ("left" if side < 0.0 else "right"), game.state == Game.State.DRIVING
			and game.player.rough > 0.9 and not game.player.scraping and slow > 90.0 and slow < 210.0, "%.0f km/h" % slow)
		for i in 150:
			game.distance = minf(game.distance, 250.0)
			game.simulate(STEP, 1, 0, _steer_towards(side * 3.6))
		_check("and come back", game.state == Game.State.DRIVING and game.player.rough < 0.1)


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
	_pass_car(0.4)
	_check("near miss fills nitro once", game.near_misses == 1 and game.state == Game.State.DRIVING and game.player.nitro > 0.2,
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
	game.load_map("surabaya")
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
	wreck.position.x = -7.1
	wreck.road_position = 700.0 + (wreck.model.size.z + game.player.model.size.z) / 2.0 + 0.2
	wreck.parked = true
	game.traffic._next_at = INF                      # Nobody else joins.
	game.traffic._behind_timer = INF
	game.traffic.place(game.distance)
	game.player.position.x = -7.1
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
	game.load_map("surabaya")
	var finish := game.highway.route.finish()
	game.new_round(Game.Mode.JOURNEY)
	_check("the first drive has no ghost and no opponents", game.race.racers.is_empty() and game.race.ghost == null and game.hud._goal.get_child(0).text == "NO GHOST YET")
	# A short drive: the middle of the road is skipped.
	var seen: Array[Vector3] = []
	_drive_short(finish, 50.0, seen)
	_check("finishing keeps the drive", game.state == Game.State.FINISHED and Ghost.load_for("surabaya", finish) != null and game._paid.ghost == 0)
	var first := Ghost.load_for("surabaya", finish)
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
	_check("a slower drive keeps the old ghost", game._paid.ghost == 0 and game._paid.behind > 0.5 and is_equal_approx(Ghost.load_for("surabaya", finish).time, first.time), "%.1f s behind" % game._paid.behind)
	game.new_round(Game.Mode.JOURNEY)
	_drive_short(finish, 62.0, [] as Array[Vector3])
	_check("a faster drive beats it and becomes the ghost", game._paid.ghost == roundi(game.highway.map.reward * Maps.GHOST_PAY) and game._paid.behind < 0.0 and Ghost.load_for("surabaya", finish).time < first.time, "%.1f s" % game._paid.behind)
	game.new_round(Game.Mode.ENDLESS)
	_check("endless has no ghost", game.race.racers.is_empty())
	# A road that has changed since makes a ghost useless, and a broken file is no reason to crash.
	_check("a ghost of another road is not used", Ghost.load_for("surabaya", finish + 40.0) == null)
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
	game.load_map("surabaya")
	var finish := game.highway.route.finish()
	game.rival = null
	game.new_round(Game.Mode.JOURNEY)
	_drive_short(finish, 50.0, [] as Array[Vector3])
	var mine := Ghost.load_for("surabaya", finish)
	_check("there is nobody else at first", Ghost.friends("surabaya", finish).is_empty())
	var path := mine.share("Budi!! _x")
	_check("a ghost to send is a small file with a name", FileAccess.file_exists(path) and path.get_file().begins_with("BUDI") and FileAccess.open(path, FileAccess.READ).get_length() < 100000, path.get_file())
	DirAccess.copy_absolute(path, folder.path_join("from_budi.ghost"))
	var friends := Ghost.friends("surabaya", finish)
	_check("a friend puts it in the folder and sees it", friends.size() == 1 and friends[0].who == "BUDI X" and is_equal_approx(friends[0].time, mine.time), friends[0].who if friends else "")
	_check("it only shows on its own map", Ghost.friends("bali", Maps.length_of("bali")).is_empty())
	# Files come from other people: none of these may get in, or stop the game.
	var bad := 0
	var good := {"version": 1, "map": "surabaya", "car": "gt", "time": mine.time, "length": mine.length, "samples": mine.samples, "who": "X"}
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
	_check("broken files are left out", Ghost.friends("surabaya", finish).size() == 1, "%d bad files" % (bad + 1))
	# Racing against a friend.
	game.rival = friends[0]
	game.new_round(Game.Mode.JOURNEY)
	_check("the friend and your own ghost drive along", game.race.racers.size() == 2 and game.race.ghost == friends[0] and game.race.racers[0].who == "BUDI X" and game.race.racers[1].who == "GHOST")
	_drive_short(finish, 60.0, [] as Array[Vector3])
	_check("beating a friend shows in the result", game._paid.behind < 0.0 and game.state == Game.State.FINISHED)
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
	_check("near misses in a row multiply", levels == ([1, 1, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 4, 5] as Array[int]) and game.near_points == levels.reduce(func(a: int, b: int) -> int: return a + b) and game.near_misses == 15, str(levels))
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
	game.load_map("bali")
	var seen := {}
	for i in Scenery.THEMES.size():
		game.career.choose_sky("bali", Scenery.next_theme(game.career.sky_of("bali")))
		game.load_map("bali")
		seen[game.career.sky_of("bali")] = true
		if not CareerMenu.WEATHER.has(game.career.sky_of("bali")) or game.audio.raining != Scenery.THEMES[game.career.sky_of("bali")].get("rain", false):
			seen.clear()
	_check("every map can have every time and weather", seen.size() == Scenery.THEMES.size() and game.career.sky_of("bali") == "siang")
	game.career.sky = {"bali": "nonsense"}
	_check("an unknown one falls back to that of the map", game.career.sky_of("bali") == "siang")
	game.career.sky = {}
	var missing := []
	for info: Dictionary in Maps.all():
		for thing: String in info.street + info.trees:
			if thing != "" and not game.highway._props.has(thing):
				missing.append(thing)
	_check("every city has its own things beside the road", missing.is_empty(), str(missing))


func _test_replay() -> void:
	game.load_map("surabaya")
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
	game._paid = {"medal": 0, "reward": 0, "behind": 0.0, "ghost": 0, "clean": 0, "near": 0, "opened": ""}
	game.career.times["surabaya"] = 300.0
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
	_check("with the same traffic", most > 8 and most <= cars + 25, "%d vehicles" % most)
	_check("and ends at the result", game.state == Game.State.FINISHED and game.distance == end and game._replay._twins.is_empty())
	game.new_round(Game.Mode.JOURNEY)
	var closest := INF
	for i in OncomingTraffic.COUNT:
		for j in i:
			if game.oncoming._x[i] == game.oncoming._x[j]:
				closest = minf(closest, absf(game.oncoming._at[i] - game.oncoming._at[j]))
	_check("oncoming cars do not stand in each other after a restart", closest > 9.0, "%.0f m apart" % closest)
	_check("then you can drive again", game.state == Game.State.DRIVING and game.traffic.vehicles.size() > 5)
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
	_check("lanes fill up at times, but there is mostly a gap", walls < samples * 0.45, "%d of %d samples closed" % [walls, samples])


## True if somewhere ahead no opening is wide enough for the car, looking at real widths.
func _is_walled(cars: Array[TrafficVehicle]) -> bool:
	for car in cars:
		var blocks: Array[Vector2] = []
		for other in cars:
			if absf(other.road_position - car.road_position) < 3.0 + other.half_length():
				blocks.append(Vector2(other.position.x - other.model.size.x / 2.0, other.position.x + other.model.size.x / 2.0))
		blocks.sort()
		var free := -Highway.EDGE
		var widest := 0.0
		for block in blocks:
			widest = maxf(widest, block.x - free)
			free = maxf(free, block.y)
		if maxf(widest, Highway.EDGE - free) < 2.1:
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
## Run as "drive-<map>-<car>", e.g. drive-bali-suv, or with "-attentive" or "-ordinary" behind it. Cars are tested without upgrades.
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
	_check("a new career has one car and one map", c.garage.size() == 1 and c.is_open("surabaya") and not c.is_open("malang"))
	_check("you cannot buy what you cannot pay", not c.buy_car("hyper") and c.money == Career.START_MONEY)
	var length := Maps.length_of("surabaya")
	var pay := c.finish("surabaya", length / 44.0, 0, 10)
	_check("finishing pays and opens the next map", c.is_open("malang") and not c.is_open("bali") and pay.medal == 2 and pay.opened == "MALANG - BATU"
		and c.money == Career.START_MONEY + pay.total and pay.near == 600000 and pay.clean > 0, "%s for silver" % Cars.money(pay.total))
	var slower := c.finish("surabaya", length / 25.0, 3, 0)
	_check("a worse run pays less and keeps the record", slower.total < pay.total and not slower.record and is_equal_approx(c.times.surabaya, length / 44.0))
	_check("a better medal pays more, and so does beating the ghost", Maps.MEDAL_PAY[3] > Maps.MEDAL_PAY[2] and Maps.MEDAL_PAY[2] > Maps.MEDAL_PAY[1] and Maps.MEDAL_PAY[1] > Maps.MEDAL_PAY[0]
		and c.finish("surabaya", length / 25.0, 3, 0, true).total == slower.total + roundi(Maps.find("surabaya").reward * Maps.GHOST_PAY))
	c.money = 60000000
	_check("cars can be bought", c.buy_car("angkot") and c.car == "angkot" and c.money == 51000000)
	var before: Dictionary = c.stats("angkot")
	var bought := 0
	while c.buy_upgrade("angkot", "engine"):
		bought += 1
	_check("upgrades work and have a limit", bought == Cars.MOST_LEVELS and c.stats("angkot").power > before.power * 1.2 and c.stats("angkot").top > before.top)
	var loaded := Career.new()
	_check("the career is saved", loaded.money == c.money and loaded.car == "angkot" and loaded.level("angkot", "engine") == 3 and loaded.is_open("malang"))
	c.times = {"surabaya": 300.0, "malang": 300.0, "bali": 300.0}
	_check("a new map in between does not lock what was open", c.is_open("bali") and c.is_open("semarang") and c.is_open("yogyakarta") and not c.is_open("jakarta"))
	_check("giving up pays a little", loaded.give_up("surabaya", 0.5) == 1050000 and loaded.give_up("surabaya", 0.0) == 0)
	for id: String in Cars.ORDER:
		game.use_car(id)
		var steepest := INF
		for info: Dictionary in Maps.all():
			if not ResourceLoader.exists("res://models/city_%s.glb" % info.id):
				continue
			var route := Route.new(info.id)
			for metres in range(0, int(route.length), 20):
				steepest = minf(steepest, game.player.hold_speed(route.bend_at(metres)))
		_check("%s can hold every bend flat out" % id, steepest > game.player.top_speed, "top %.0f, limit %.0f km/h" % [game.player.top_speed * 3.6, steepest * 3.6])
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
		covered = covered and info.id in Music.SONGS
	_check("every map has its own song", covered)
	game.show_main_menu()
	_check("the menu has its song", music.song == "menu")
	game.load_map("bali")
	game.new_round(Game.Mode.JOURNEY)
	_check("a drive plays the song of the map", music.song == "bali")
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
		if not (game.audio._loops["engine_low"].stream is AudioStreamWAV and ResourceLoader.exists("res://sounds/engine_%s_high.wav" % id)):
			_check("%s has an engine sound" % id, false)
	game.load_map("puncak")
	_check("it rains in Puncak only", game.audio.raining)
	game.load_map("surabaya")
	_check("and stays dry elsewhere", not game.audio.raining)
	game.use_car("gt")


func _test_menus() -> void:
	game.show_main_menu()
	var menu := game.career_menu
	game.career.times = {"surabaya": 400.0}
	game.career.money = 100000000
	game._open_career(true)
	_check("campaign opens", menu.is_open and not game.menu.visible)
	menu._look_at_map("malang")
	_check("looking at a map shows it", game.highway.map.id == "malang" and game.highway.route.finish() > 10000.0)
	menu.close()
	_check("back returns to the main menu", game.menu.visible and not menu.is_open and game.highway.map.id == "surabaya")
	game._open_career(false)
	menu._look_at_car("suv")
	_check("looking at a car shows it", is_equal_approx(game.player.model.size.y, 1.7) and not game.career.owns("suv"))
	menu._pick_car("suv")
	_check("pressing it buys it", game.career.owns("suv") and game.career.car == "suv" and game.career.money == 76000000)
	menu._upgrade("tyres")
	_check("an upgrade changes the car", game.career.level("suv", "tyres") == 1 and game.player.car.grip > Cars.LIST.suv.grip)
	menu.close()
	game._start_map("malang")
	_check("a map starts with your car", game.state == Game.State.DRIVING and game.highway.map.id == "malang" and is_equal_approx(game.player.model.size.y, 1.7))
	game._toggle_pause()
	game._leave()
	_check("giving up returns to the menu", game.state == Game.State.READY and game.menu.visible)
	game.load_map("surabaya")
	game.use_car("gt")


func _steer_towards(x: float) -> float:
	return game.player.steer_for(x)
