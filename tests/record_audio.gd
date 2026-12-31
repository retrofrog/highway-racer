extends SceneTree
## Records the mixed sound of a scripted drive, without using the speakers:
##   godot_console --headless --path . --script res://tests/record_audio.gd -- <file.wav>

const PARTS := [["menu", 4.0], ["accelerate", 9.0], ["fast", 7.0], ["nitro", 3.0], ["passes", 3.0], ["scrape", 1.5], ["brake", 1.5], ["crash", 2.5], ["paused", 2.0]]


func _initialize() -> void:
	GameAudio.settings_path = "user://test_settings.cfg"
	Scores.path = "user://test_scores.cfg"
	DirAccess.remove_absolute(Scores.path)
	Career.path = "user://test_career_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Career.path)
	DirAccess.remove_absolute(GameAudio.settings_path)
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var map := args[1] if args.size() > 1 else "surabaya"
	var solo := args[2] if args.size() > 2 else ""
	var game: Game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.manual = true
	game.career.garage["gt"] = {}
	game.career.car = "gt"
	game.use_car("gt")
	game.load_map(map)
	for bus: String in ["Music", "Engine", "Effects"]:
		if solo != "" and bus != solo:
			AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), true)
	var recorder := AudioEffectRecord.new()
	AudioServer.add_bus_effect(0, recorder)
	recorder.set_recording_active(true)
	var start := Time.get_ticks_usec()
	for part: Array in PARTS:
		print("PART %s %.2f" % [part[0], (Time.get_ticks_usec() - start) / 1e6])
		if part[0] == "accelerate":
			game.new_round()
			game.player.set_process(false)
			for vehicle in game.traffic.vehicles:
				vehicle.free()
			game.traffic.vehicles.clear()
			game.traffic._next_at = INF
		if part[0] == "paused":
			game.state = Game.State.PAUSED
		if part[0] == "nitro":
			game.player.nitro = 1.0
		if part[0] == "crash":
			game.player.speed = 60.0
			game.audio.play("crash", -3.0)
			game.player.crash(40.0)
			game.state = Game.State.CRASHED
		for i in roundi(part[1] * 60):
			await physics_frame
			if part[0] == "passes" and i % 45 == 10:
				game._overtook({"vehicle": game.player, "gap": 0.3, "closing": 45.0})
			if part[0] not in ["menu", "paused"]:
				game.simulate(1.0 / 60, 0.0 if part[0] == "brake" else 1.0, 1.0 if part[0] == "brake" else 0.0,
					game.player.steer_for(13.0 if part[0] == "scrape" else 0.0), part[0] == "nitro")
	recorder.set_recording_active(false)
	recorder.get_recording().save_to_wav(OS.get_cmdline_user_args()[0])
	quit()
