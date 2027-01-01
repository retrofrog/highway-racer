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
	# Where each picture is taken: with the gate or the building of the map ahead.
	var spots := {}
	for info: Dictionary in Maps.all():
		spots[info.id] = info.landmark.at - (135.0 if absf(info.landmark.x) < 40.0 else 210.0)
	spots.night -= 130.0                                     # The bridge is tall.
	var wanted := OS.get_cmdline_user_args()
	for id: String in spots:
		if not wanted.is_empty() and id not in wanted:
			continue
		game.load_map(id)
		game.use_car("gt")
		game.new_round(Game.Mode.JOURNEY)
		game.race.clear()
		game.distance = spots[id]
		game.traffic.reset(game.distance)
		game.player.speed = 40.0
		for i in 50:
			game.simulate(1.0 / 60, 1, 0, game.player.steer_for(game.traffic.best_line(game.distance, game.player).x))
			await process_frame
		game.player.visible = false
		game.camera._blur.visible = false
		game.camera.h_offset = 0.0
		game.camera.v_offset = 0.0
		game.camera.position = Vector3(1.0, 5.5, 0.0)
		var mark := game.highway._landmark.position
		game.camera.basis = Basis.looking_at(Vector3(mark.x * (0.72 if absf(game.highway.map.landmark.x) > 40.0 else 1.0), 8.0, mark.z) - game.camera.position)
		game.camera.fov = 44.0
		await process_frame
		await RenderingServer.frame_post_draw
		var picture := root.get_texture().get_image().get_region(Rect2i(400, 0, 560, 560))
		picture.resize(400, 400, Image.INTERPOLATE_LANCZOS)
		game.player.visible = true
		picture.save_jpg("res://ui/maps/%s.jpg" % id, 0.88)
	quit()
