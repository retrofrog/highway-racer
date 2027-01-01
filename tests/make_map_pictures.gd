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
	# Where each picture is taken, and how tall the landmark (or the mountain, if there is none) fills it. 0: just the road.
	var spots := {"surabaya": [5950.0, 92.0], "malang": [9000.0, 0.0], "semarang": [14000.0, 0.0], "bali": [3000.0, 0.0], "yogyakarta": [9000.0, 0.0], "makassar": [12700.0, 92.0], "manado": [9000.0, 0.0], "jakarta": [3000.0, 40.0], "bandung": [14000.0, 90.0]}
	for info: Dictionary in Maps.of_set("highway"):
		spots[info.id] = [info.landmark.at - (135.0 if absf(info.landmark.x) < 40.0 else 210.0), -1.0]                # The road with its gate or building ahead.
	var wanted := OS.get_cmdline_user_args()
	for id: String in spots:
		if not wanted.is_empty() and id not in wanted:
			continue
		game.load_map(id)
		game.use_car("gt")
		game.new_round(Game.Mode.JOURNEY)
		game.race.clear()
		game.distance = spots[id][0]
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
		elif spots[id][1] < 0.0:
			game.player.visible = false
			game.camera._blur.visible = false
			game.camera.h_offset = 0.0
			game.camera.v_offset = 0.0
			game.camera.position = Vector3(1.0, 5.5, 0.0)
			var mark := game.highway._landmark.position
			game.camera.basis = Basis.looking_at(Vector3(mark.x * (0.72 if absf(game.highway.map.landmark.x) > 40.0 else 1.0), 8.0, mark.z) - game.camera.position)
			game.camera.fov = 44.0
			await process_frame
		elif not game.highway._peaks.is_empty():
			var top := game.highway._peaks[0]
			game.camera.h_offset = 0.0
			game.camera.v_offset = 0.0
			game.camera.position = Vector3(2.0, 6.5, 4.0)
			game.camera.basis = Basis.looking_at((top.position + Vector3(0, 250, 0)).normalized() + Vector3(0, -0.06, -0.25))
			game.camera.fov = 48.0
			await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image().get_region(Rect2i(400, 0, 560, 560))
		picture.resize(400, 400, Image.INTERPOLATE_LANCZOS)
		game.player.visible = true
		picture.save_jpg("res://ui/maps/%s.jpg" % id, 0.88)
	quit()
