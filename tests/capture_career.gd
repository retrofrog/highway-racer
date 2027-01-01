extends SceneTree
## Pictures of every map, the campaign screens and the cars (needs a display):
##   godot_console --audio-driver Dummy --path . --script res://tests/capture_career.gd -- <folder>

var game: Game
var folder := ""


func _initialize() -> void:
	GameAudio.settings_path = "user://capture_settings.cfg"
	Scores.path = "user://capture_scores.cfg"
	Career.path = "user://capture_career.cfg"
	for path: String in [GameAudio.settings_path, Scores.path, Career.path]:
		DirAccess.remove_absolute(path)
	_run.call_deferred()


func _run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.manual = true
	await create_timer(0.7).timeout
	await _save("menu")
	game.sound_menu.open()
	await _save("sound")
	game.sound_menu.close()
	game.career.times = {"surabaya": 400.0, "malang": 330.0, "bali": 372.0}
	game.career.money = 61500000
	game.career.garage = {"sedan": {"engine": 1}, "angkot": {}, "suv": {"tyres": 2}}
	game.career.car = "suv"
	game._open_career(true)
	game.career_menu._looking = ""
	game.career_menu._looking = "makassar"
	game.career_menu._draw_maps()
	game.load_map("makassar")
	await create_timer(0.6).timeout
	await _save("campaign")
	game.career_menu.close()
	game._open_career(false)
	game._cruise(0.016)
	game.career_menu._draw_garage("engine")
	await create_timer(0.4).timeout
	await _save("garage")
	game.career_menu._looking = "x"
	game.career_menu._look_at_car("hyper")
	game._cruise(0.016)
	await _save("garage_hyper")
	game.career_menu.close()
	game.load_map("surabaya")
	game.new_round(Game.Mode.JOURNEY)
	game.distance = 9000.0
	game.checkpoint = 3
	game.traffic.reset(9000.0)
	for i in 40:
		game.simulate(1.0 / 60, 1, 0, 0)
	game._smash(null, 1.0, 30.0, true)
	for i in 25:
		game.simulate(1.0 / 60, 0, 0, 0)
		await process_frame
	await _save("crash")
	for i in 90:
		game.simulate(1.0 / 60, 0, 0, 0)
	await create_timer(0.6).timeout
	await _save("crash_menu")
	game._toggle_pause()
	await create_timer(0.5).timeout
	await _save("pause")
	game._toggle_pause()
	game.distance = game.highway.route.finish() - 3.0
	game.time = 385.4
	game.crashes = 0
	game.near_misses = 14
	game.traffic.stop_spawning()
	for i in 200:
		game.simulate(1.0 / 60, 0, 0, 0)
	await create_timer(1.4).timeout
	await _save("result")
	var spots := {"surabaya": 700.0, "malang": 6000.0, "semarang": 5200.0, "yogyakarta": 6000.0, "manado": 7000.0, "bali": 3000.0, "makassar": 2300.0, "jakarta": 5200.0, "bandung": 5000.0}
	for id: String in spots:
		var car: String = {"surabaya": "sedan", "malang": "angkot", "semarang": "hachi", "yogyakarta": "sport", "manado": "gt", "bali": "suv", "makassar": "sport", "jakarta": "gt", "bandung": "hyper"}[id]
		game.load_map(id)
		game.use_car(car)
		for seat in [false, true]:
			game.camera.view = ChaseCamera.View.SEAT if seat else ChaseCamera.View.CHASE
			game.new_round(Game.Mode.JOURNEY)
			game.checkpoint = 3
			game.distance = spots[id]
			game.traffic.reset(game.distance)
			game.player.speed = 45.0
			for i in 45:
				game.simulate(1.0 / 60, 1, 0, game.player.steer_for(game.traffic.best_line(game.distance, game.player).x))
				await process_frame
			await _save("%s_%s" % [id, "seat" if seat else "out"])
	quit()


func _save(label: String) -> void:
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
