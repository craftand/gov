extends TestCase


func test_main_scene_boots() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	eq(path, "res://main/main.tscn", "main scene")
	add(load(path).instantiate())
	await step(5)


func test_main_starts_uptown() -> void:
	var main: Main = add(load("res://main/main.tscn").instantiate())
	var frames := 0
	while (main.run == null or not main.run.playing) and frames < 600:
		await step(1)
		frames += 1
	ok(main.run != null and main.run.playing, "run playing within 600 frames")
	if main.run != null:
		eq(main.run.map.name, "Saint John uptown", "uptown map")
	ok(not main.get_node("Loading").visible, "Loading label hidden once the run plays")


func test_missing_map_shows_error_and_starts_no_run() -> void:
	ok(Main.load_problem(null) != "", "null map is a problem")
	eq(Main.load_problem(MapData.new()), "", "a map is fine")
	var main: Main = add(load("res://main/main.tscn").instantiate())
	await step(1)
	main.start_with(null)
	ok(main.run == null, "no run without a map")
	var label: Label = main.get_node("Loading")
	ok(label.visible, "error label shown")
	eq(label.text, Main.load_problem(null), "error text")


func _start_main() -> Main:
	var main: Main = add(load("res://main/main.tscn").instantiate())
	await _wait_playing(main)
	ok(main.run != null and main.run.playing, "run playing within 600 frames")
	return main


func _wait_playing(main: Main) -> void:
	var frames := 0
	while (main.run == null or not main.run.playing) and frames < 600:
		await step(1)
		frames += 1


func _press_pause() -> void:
	var event := InputEventAction.new()
	event.action = "pause"
	event.pressed = true
	Input.parse_input_event(event)


func test_pause_action_toggles() -> void:
	var main := await _start_main()
	_press_pause()
	await step(2)
	ok(tree.paused, "paused after the first press")
	ok(main.get_node("Paused").visible, "Paused label shown")
	_press_pause()
	await step(2)
	ok(not tree.paused, "resumed after the second press")
	ok(not main.get_node("Paused").visible, "Paused label hidden")
	tree.paused = false


func test_pause_freezes_gull() -> void:
	var main := await _start_main()
	main.set_paused(true)
	var frozen_at := main.run.gull.position
	await step(30)
	eq(main.run.gull.position, frozen_at, "Gull does not move while paused")
	main.set_paused(false)
	tree.paused = false


func test_pause_action_ignored_while_loading() -> void:
	var main: Main = add(load("res://main/main.tscn").instantiate())
	await step(1)
	ok(main.run != null and not main.run.playing, "still loading")
	var event := InputEventAction.new()
	event.action = "pause"
	event.pressed = true
	main._input(event)
	ok(not tree.paused, "Esc does nothing while loading")
	await _wait_playing(main)
	ok(main.run.playing, "run playing within 600 frames")


func test_losing_focus_pauses() -> void:
	var main := await _start_main()
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(tree.paused, "paused on focus out")
	main.set_paused(false)
	ok(not tree.paused, "set_paused(false) resumes")
	tree.paused = false


func test_focus_lost_while_loading_pauses_once_playing() -> void:
	var main: Main = add(load("res://main/main.tscn").instantiate())
	await step(1)
	ok(main.run != null and not main.run.playing, "still loading")
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(not tree.paused, "not paused while loading")
	await _wait_playing(main)
	ok(main.run.playing, "run playing within 600 frames")
	ok(tree.paused, "paused as soon as the Run starts")
	main.set_paused(false)
	tree.paused = false


func _mouse_motion(pixels: Vector2) -> InputEventMouseMotion:
	var event := InputEventMouseMotion.new()
	event.relative = pixels
	return event


func test_mouse_motion_aims_only_while_playing() -> void:
	var main: Main = add(load("res://main/main.tscn").instantiate())
	await step(1)
	main._input(_mouse_motion(Vector2(100, 0)))
	ok(main.run != null and not main.run.playing, "still loading")
	eq(main.run.aim.offset, Vector2.ZERO, "mouse ignored while loading")
	await _wait_playing(main)
	main._input(_mouse_motion(Vector2(100, 0)))
	ok(main.run.aim.offset.x > 0.0, "mouse aims while playing")
	var aimed := main.run.aim.offset
	main.set_paused(true)
	main._input(_mouse_motion(Vector2(100, 0)))
	eq(main.run.aim.offset, aimed, "mouse ignored while paused")
	main.set_paused(false)
	tree.paused = false
