extends SceneTree
## Plays every level with its stored solution, through the same calls the player's input uses.
## godot --headless --path game --fixed-fps 60 -s tests/solve.gd [-- shots=DIR only=N]

var _shots := ""
var _only := 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("shots="):
			_shots = arg.trim_prefix("shots=")
		elif arg.begins_with("only="):
			_only = int(arg.trim_prefix("only="))
	_run()


func _run() -> void:
	var main: Node3D = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _wait(2.2)
	await _shot("title")
	main._begin()
	var failures := 0
	for i: int in Levels.ALL.size():
		if _only and i != _only - 1:
			continue
		main.load_level(i)
		main.playing = true
		main._busy = true  # keep the game flow from changing level by itself
		main.player.active = true
		for link: Dictionary in main.level.finished.get_connections():
			main.level.finished.disconnect(link.callable)
		await _wait(0.4)
		var level: Level = main.level
		for action: Array in level.data.solution:
			if action[0] == "split":
				await _shot("%d-before-split" % (i + 1))
				if not level.split():
					printerr("  split refused")
				await _wait(0.3)
				continue
			main.player.walk_to(Vector3(action[1], action[2], action[3]))
			var time := 0.0
			while main.player.is_walking() and time < 20.0 and not level.done:
				await physics_frame
				time += 1.0 / 60.0
			await _wait(action[4])
			if action == level.data.solution[-2]:
				await _shot("%d-middle" % (i + 1))
		await _wait(0.5)
		await _shot("%d-end" % (i + 1))
		print("%s %s at %s, tick %d" % ["PASS" if level.done else "FAIL", level.data.name, main.player.position, level.tick])
		if not level.done:
			for echo: Echo in level.echoes:
				print("  echo at %s, alive %s, recorded end %s" % [echo.position, echo.alive, echo.track[-1]])
			for mover: Mover in level.movers:
				print("  mover at %s of %s, open %s" % [mover.at, mover.target, mover.open])
		failures += 0 if level.done else 1
	quit(failures)


func _wait(seconds: float) -> void:
	for i: int in int(seconds * 60.0):
		await physics_frame


func _shot(shot_name: String) -> void:
	if _shots == "":
		return
	RenderingServer.render_loop_enabled = true
	for i: int in 5:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_shots, shot_name])
	RenderingServer.render_loop_enabled = false  # needs --fixed-fps; drawing every frame is slow without a GPU
