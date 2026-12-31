extends SceneTree
## Average FPS without vsync, with parts switched off to see what they cost:
##   godot_console --audio-driver Dummy --path . --script res://tests/measure_fps.gd

func _initialize() -> void:
	GameAudio.settings_path = "user://fps_settings.cfg"
	Scores.path = "user://fps_scores.cfg"
	DirAccess.remove_absolute(Scores.path)
	Career.path = "user://test_career_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Career.path)
	DirAccess.remove_absolute(GameAudio.settings_path)
	_run.call_deferred()


func _run() -> void:
	var game: Game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.manual = true
	game.career.garage["gt"] = {}
	game.career.car = "gt"
	game.use_car("gt")
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var env: Environment = game.get_node("Environment").environment
	for i in 60:
		await process_frame
	for pass_number in 2:
		await _measure(game, "driving", false)
		await _measure(game, "nitro", true)
		game.set_process(false)
		await _measure(game, "no audio update", false)
		game.set_process(true)
		env.ssr_enabled = false
		await _measure(game, "no reflections", false)
		env.ssr_enabled = true
	quit()


func _measure(game: Game, label: String, nitro: bool) -> void:
	game.traffic.road_seed = 5
	game.new_round()
	game.player.speed = 40.0
	var worst := 0
	var start := Time.get_ticks_usec()
	var last := start
	for i in 400:
		game.player.position.x = 0.0
		game.player.nitro = 1.0
		game.simulate(1.0 / 240, 0.3, 0, 0, nitro)
		if game.state == Game.State.CRASHED:
			game.new_round()
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
	print("FPS %-16s %4d   slowest frame %.1f ms" % [label, roundi(400.0 / ((last - start) / 1e6)), worst / 1000.0])
