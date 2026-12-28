extends SceneTree
## Plays levels 1 and 2 with real pointer events on the screen: tap to walk, the split button, the wipe.
## xvfb-run godot --path game --fixed-fps 60 -s tests/flow.gd [-- shots=DIR]

var main: Node3D
var _shots := ""


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_shots = arg.trim_prefix("shots=")
	_run()


func _run() -> void:
	RenderingServer.render_loop_enabled = false  # needs --fixed-fps; only screenshots draw
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _wait(0.2)
	main.load_level(0)
	await _wait(2.0)
	await _click(root.get_visible_rect().size * 0.5)
	assert(main.playing)
	for which: int in 2:
		if main.index != which:
			printerr("FAIL: expected level %d, on %d" % [which + 1, main.index + 1])
			quit(1)
			return
		for action: Array in main.level.data.solution:
			if action[0] == "split":
				var button: Button = main.hud._split
				await _click(button.get_global_rect().get_center())
				if main.level.echoes.size() != 1:
					printerr("FAIL: the split button did nothing")
			else:
				await _wait(1.0)
				await _click(main._camera.unproject_position(Vector3(action[1], action[2], action[3])))
				var time := 0.0
				while main.player.is_walking() and time < 15.0:
					await physics_frame
					time += 1.0 / 60.0
				await _wait(minf(action[4], 6.0))
		if not main.level.done and main.index == which:
			printerr("FAIL: level %d not finished, player at %s" % [which + 1, main.player.position])
			quit(1)
			return
		await _wait(1.55)
		await _shot("wipe-%d" % which)
		await _wait(4.0)
	print("PASS flow, now on level %d, busy %s" % [main.index + 1, main._busy])
	quit(0 if main.index == 2 and not main._busy else 1)


func _click(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = root.get_final_transform() * at
		event.global_position = event.position
		Input.parse_input_event(event)
		await _wait(0.1)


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
	RenderingServer.render_loop_enabled = false  # needs --fixed-fps
