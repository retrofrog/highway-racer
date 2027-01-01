extends SceneTree
## Takes the pictures for the campaign tiles (needs a display):
##   godot_console --audio-driver Dummy --path . --script res://tests/make_map_pictures.gd [-- <map id> ...]

func _initialize() -> void:
	GameAudio.settings_path = "user://capture_settings.cfg"
	Scores.path = "user://capture_scores.cfg"
	Career.path = "user://capture_career.cfg"
	_run.call_deferred()


func _run() -> void:
	var game: Game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.manual = true
	game.set_process(false)
	game.hud.visible = false
	game.camera.view = ChaseCamera.View.CHASE
	# How far before its landmark each picture is taken.
	var spots := {"surabaya": 125.0, "malang": 120.0, "semarang": 260.0, "yogyakarta": 250.0, "manado": 260.0, "bali": 270.0, "suramadu": 420.0, "jakarta": 260.0, "puncak": 140.0}
	var wanted := OS.get_cmdline_user_args()
	for id: String in spots:
		if not wanted.is_empty() and id not in wanted:
			continue
		game.load_map(id)
		game.use_car("gt")
		game.new_round(Game.Mode.JOURNEY)
		game.race.clear()
		game.distance = game.highway.map.landmark.at - spots[id]
		game.traffic.reset(game.distance)
		game.player.speed = 40.0
		for i in 50:
			game.simulate(1.0 / 60, 1, 0, game.player.steer_for(game.traffic.best_line(game.distance, game.player).x))
			await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image().get_region(Rect2i(400, 0, 560, 560))
		picture.resize(400, 400, Image.INTERPOLATE_LANCZOS)
		picture.save_jpg("res://ui/maps/%s.jpg" % id, 0.88)
	quit()
