extends SceneTree
## Are all cars equally quick? One careful and bold driver takes every car over the same maps in the same traffic.
##   godot_console --headless --path . --script res://tests/balance.gd -- <map>[,<map>...] <seed>[,<seed>...] [car ...]
## Prints the time of every car as a share of the average of all.

func _initialize() -> void:
	var mine := "user://balance_%d_" % OS.get_process_id()
	GameAudio.settings_path = mine + "settings.cfg"
	Scores.path = mine + "scores.cfg"
	Career.path = mine + "career.cfg"
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var cars := Array(args.slice(2)) if args.size() > 2 else Array(Cars.ORDER)
	var game: Game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.manual = true
	for map in args[0].split(","):
		for luck in args[1].split(","):
			var times := {}
			for car: String in cars:
				game.load_map(map)
				game.use_car(car)
				game.career.car = car
				game.traffic.road_seed = int(luck)
				game.new_round(Game.Mode.JOURNEY)
				while game.state != Game.State.FINISHED and game.time < 600.0:
					var plan := game.traffic.best_line(game.distance, game.player, 1.35)
					var brake := 1.0 if game.player.speed > plan.y else 0.0
					game.simulate(1.0 / 60, 1.0 - brake, brake, game.player.steer_for(plan.x), brake == 0.0 and plan.y > game.player.speed + 6.0 and game.player.nitro > 0.12)
				times[car] = [game.time, game.crashes, game.near_misses]
			for car: String in cars:
				print("BALANCE %s %s %s %.1f %d %d" % [map, luck, car, times[car][0], times[car][1], times[car][2]])
	for file in [GameAudio.settings_path, Scores.path, Career.path, Career.path.get_basename() + "_achievements.cfg"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	var ghosts := Career.path.get_basename() + "_ghosts"
	if DirAccess.dir_exists_absolute(ghosts):
		for file in DirAccess.get_files_at(ghosts):
			DirAccess.remove_absolute(ghosts.path_join(file))
		DirAccess.remove_absolute(ghosts)
	quit()
