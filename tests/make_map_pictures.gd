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
	DirAccess.remove_absolute(Career.path)
	game.career.sky = {}
	# How far before its landmark each picture is taken, and how tall that is.
	var spots := {"surabaya": [150.0, 41.0], "malang": [120.0, 34.0], "semarang": [70.0, 38.0], "bali": [120.0, 150.0], "yogyakarta": [200.0, 62.0], "suramadu": [420.0, 0.0], "manado": [175.0, 76.0], "jakarta": [330.0, 150.0], "puncak": [70.0, 52.0]}
	var wanted := OS.get_cmdline_user_args()
	for id: String in spots:
		if not wanted.is_empty() and id not in wanted:
			continue
		game.load_map(id)
		game.use_car("gt")
		game.new_round(Game.Mode.JOURNEY)
		game.race.clear()
		game.distance = game.highway.map.landmark.at - spots[id][0]
		game.traffic.reset(game.distance)
		game.player.speed = 40.0
		for i in 50:
			game.simulate(1.0 / 60, 1, 0, game.player.steer_for(game.traffic.best_line(game.distance, game.player).x))
			await process_frame
		if spots[id][1] > 0.0:
			# Past the car, straight at it, as large as it fits.
			game.player.visible = false
			game.camera._blur.visible = false
			var mark := game.highway._landmark.position
			game.camera.position = Vector3(0, 3.2, 0)
			game.camera.h_offset = 0.0
			game.camera.v_offset = 0.0
			game.camera.basis = Basis.looking_at(mark + Vector3(0, spots[id][1] * 0.36, 0) - game.camera.position)
			game.camera.fov = clampf(rad_to_deg(2.0 * atan(spots[id][1] * 0.80 / mark.length())), 14.0, 70.0)
			await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image().get_region(Rect2i(400, 0, 560, 560))
		picture.resize(400, 400, Image.INTERPOLATE_LANCZOS)
		game.player.visible = true
		picture.save_jpg("res://ui/maps/%s.jpg" % id, 0.88)
	quit()
