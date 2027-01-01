extends SceneTree
## Pictures and frame rates of the two-player screens (needs a display):
##   godot_console --audio-driver Dummy --path . --script res://tests/capture_split.gd -- <folder>

const STEP := 1.0 / 60.0
var split: SplitScreen
var folder := ""


func _initialize() -> void:
	GameAudio.settings_path = "user://capture_settings.cfg"
	Scores.path = "user://capture_scores.cfg"
	Career.path = "user://capture_career.cfg"
	DirAccess.remove_absolute(GameAudio.settings_path)
	_run.call_deferred()


func _run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920, 1080)
	split = load("res://scenes/split.tscn").instantiate()
	split.manual = true
	root.add_child(split)
	split.map_id = "yogyakarta"
	split.join(0, Seat.KEYBOARD)
	split.open_pick()
	await _save("pick_one")
	split.join(1, 0)
	split.cars.assign(["gt", "hachi"])
	split._show_car(0)
	split._show_car(1)
	split.ready_[0] = true
	split._draw_pick()
	await _save("pick_two")
	split.start()
	await _drive(330)
	await _save("race_near")
	split.games[0].camera.view = ChaseCamera.View.SEAT
	split.games[1].camera.view = ChaseCamera.View.FAR
	await _drive(200)
	await _save("race_views")
	split.pause()
	await create_timer(0.5).timeout
	await _save("pause")
	split.resume()
	for game in split.games:
		game.camera.view = ChaseCamera.View.CHASE
		game.distance = game.highway.route.finish() - 200.0 + 30.0 * game.number
		game.checkpoint = game.highway.route.checkpoints.size() - 2
		game.time = 281.3
	while split.phase == SplitScreen.Phase.RACE:
		await _drive(10)
	await create_timer(0.9).timeout
	await _save("result")
	for map: String in ["semarang", "yogyakarta", "surabaya", "bandung"]:
		split.open_pick()
		split.map_id = map
		split.start()
		await _drive(200)
		var from := Time.get_ticks_usec()
		await _drive(200)
		print("FPS %s: %.0f" % [map, 200.0e6 / (Time.get_ticks_usec() - from)])
	quit()


func _drive(steps: int) -> void:
	for i in steps:
		var inputs := []
		for game in split.games:
			var plan := game.traffic.best_line(game.distance, game.player)
			var brake := 1.0 if game.player.speed > plan.y else 0.0
			inputs.append([1.0 - brake, brake, game.player.steer_for(plan.x), i % 200 > 150])
		split.simulate(STEP, inputs[0], inputs[1])
		await process_frame


func _save(label: String) -> void:
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
