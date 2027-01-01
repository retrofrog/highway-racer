extends SceneTree
## Frame times as you feel them: the average, the slow ones, and what the scripts cost (needs a display).
##   godot_console --audio-driver Dummy --disable-vsync --path . --script res://tests/bench.gd -- <map> <view 0-4> [folder for pictures]

var game: Game


func _initialize() -> void:
	GameAudio.settings_path = "user://bench_settings.cfg"
	Scores.path = "user://bench_scores.cfg"
	Career.path = "user://bench_career.cfg"
	DirAccess.remove_absolute(Career.path)
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	root.size = Vector2i(1920, 1080)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.manual = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	game.career.garage["hachi"] = {}
	game.career.car = "hachi"
	game.load_map(args[0])
	game.use_car("hachi")
	game.camera.view = int(args[1]) as ChaseCamera.View
	game.new_round(Game.Mode.JOURNEY)
	var times: Array[float] = []
	var scripts := 0.0
	var draws := 0
	var last := Time.get_ticks_usec()
	for i in 2400:
		var delta := 1.0 / 60
		var before := Time.get_ticks_usec()
		var plan := game.traffic.best_line(game.distance, game.player)
		var brake := 1.0 if game.player.speed > plan.y else 0.0
		var driver := Time.get_ticks_usec()
		game.simulate(delta, 1.0 - brake, brake, game.player.steer_for(plan.x))
		scripts += (Time.get_ticks_usec() - driver) / 1000.0
		await process_frame
		var now := Time.get_ticks_usec()
		if i > 120:
			times.append((now - last - (driver - before)) / 1000.0)
			draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		last = now
		if args.size() > 2 and i in [700, 1500]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/%s_%s_%d.png" % [args[2], args[0], args[1], i])
			last = Time.get_ticks_usec()
	var sum := 0.0
	for time in times:
		sum += time
	times.sort()
	print("BENCH %-10s view %s: %3.0f FPS, 1%% low %3.0f FPS, worst %.0f ms, over 20 ms: %d | scripts %.1f ms | %d draws, %d MB video" % [args[0], args[1], 1000.0 * times.size() / sum, 1000.0 / times[int(times.size() * 0.99)], times[-1],
		times.filter(func(t: float) -> bool: return t > 20.0).size(), scripts / 2400.0, draws, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
	quit()
