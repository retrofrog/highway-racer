extends SceneTree
## Saves screenshots of the running game (needs a display):
##   godot_console --audio-driver Dummy --path . --script res://tests/capture.gd -- <output folder>

var game: Game
var folder := ""


func _initialize() -> void:
	GameAudio.settings_path = "user://capture_settings.cfg"
	Scores.path = "user://capture_scores.cfg"
	DirAccess.remove_absolute(GameAudio.settings_path)
	DirAccess.remove_absolute(Scores.path)
	Career.path = "user://test_career_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Career.path)
	_run.call_deferred()


func _run() -> void:
	folder = OS.get_cmdline_user_args()[0]
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.manual = true
	game.career.garage["gt"] = {}
	game.career.car = "gt"
	game.use_car("gt")
	for i in 60:
		game._cruise(1.0 / 60)
	await _save("1_menu")
	var route := game.highway.route
	var sharp := 0
	for i in range(20, 200):
		if absf(route.turn_of(i) + route.turn_of(i + 1)) > absf(route.turn_of(sharp) + route.turn_of(sharp + 1)):
			sharp = i
	await _drive("2_warning", sharp * 40.0 - 135.0, 62.0, 0.0)
	await _drive("3_in_bend", sharp * 40.0 - 10.0, 33.0, signf(route.turn_of(sharp)) * 0.6)
	await _drive("4_offroad_seat", 2300.0, 38.0, 0.0, false, 0.0, -9.3)
	game.camera.view = ChaseCamera.View.CHASE
	await _drive("5_behind", sharp * 40.0 - 30.0, 33.0, signf(route.turn_of(sharp)) * 0.6)
	await _drive("6_offroad", 2300.0, 38.0, 0.35, false, 0.0, 8.6)
	game.camera.view = ChaseCamera.View.SEAT
	await _drive("7_finish", 13250.0, 40.0, 0.0)
	game.distance = game.highway.route.finish() - 2.0
	for i in 200:
		game.simulate(1.0 / 60, 0, 0, 0)
	await _save("7_result")
	game.new_round(Game.Mode.JOURNEY)
	game._toggle_pause()
	await _save("8_pause")
	quit()


func _drive(label: String, at: float, speed: float, steer: float, nitro := false, brake := 0.0, across := 0.0) -> void:
	game.new_round(Game.Mode.JOURNEY)
	game.traffic.road_seed = 5
	game.checkpoint = game.highway.route.checkpoint_before(at)
	game.distance = at
	game.traffic.reset(at)
	# Put three cars close ahead, so they are seen on the bend.
	for i in 3:
		var car := game.traffic.vehicles[i]
		car.lane = [2, 0, 1][i]
		car.from_lane = car.lane
		car.offset = 0.0
		car.position.x = Highway.lane_x(car.lane)
		car.road_position = at + [48.0, 62.0, 85.0][i]
	game.player.speed = speed
	game.player.position.x = across
	game.player.nitro = 1.0
	for i in 36:
		game.simulate(1.0 / 60, 1.0 - brake, brake, steer, nitro)
	game.hud.show_popup("", Color.WHITE, 0.0)
	print("%s: state %s at %.0f m" % [label, Game.State.keys()[game.state], game.distance])
	await _save(label)


func _save(label: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
