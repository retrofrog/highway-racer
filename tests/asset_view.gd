extends SceneTree
## Close-up pictures of every vehicle (needs a display):
##   godot_console --path . --script res://tests/asset_view.gd -- <output folder>

func _initialize() -> void:
	GameAudio.settings_path = "user://test_settings.cfg"
	Scores.path = "user://test_scores.cfg"
	DirAccess.remove_absolute(Scores.path)
	Career.path = "user://test_career_%d.cfg" % OS.get_process_id()
	DirAccess.remove_absolute(Career.path)
	DirAccess.remove_absolute(GameAudio.settings_path)
	_run.call_deferred()


func _run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var game: Game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.manual = true
	game.traffic.visible = false
	game.player.visible = false
	game.hud.visible = false
	var colors := [Color(0.62, 0.02, 0.03), Color(0.05, 0.16, 0.42), Color(0.75, 0.76, 0.78), Color(0.72, 0.36, 0.04), Color(0.03, 0.22, 0.16)]
	var kinds := CarModel.SPECS.keys()
	for i in kinds.size():
		for back in 2:
			var car := CarModel.create(kinds[i], colors[i])
			car.position = Vector3(0, 0, 30)
			car.rotation.y = PI * back
			game.world.add_child(car)
			car.set_braking(back == 0)
			var s := car.size
			game.camera.fov = 40
			game.camera.position = car.position + Vector3(-s.x * 0.75 - 2.2, s.y * 0.45 + 0.9, s.z * 0.62 + 4.2)
			game.camera.look_at(car.position + Vector3(0.1, s.y * 0.42, 0))
			for f in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(folder.path_join("%s_%s.png" % [kinds[i], ["rear", "front"][back]]))
			car.free()
	quit()
