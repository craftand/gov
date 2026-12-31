extends TestCase


func test_main_scene_boots() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	eq(path, "res://main/main.tscn", "main scene")
	add(load(path).instantiate())
	await step(5)


const CREDIT := "Map data © OpenStreetMap contributors, available under the ODbL — openstreetmap.org/copyright"
const HINT := "WASD fly · mouse aim · left-click poop · hold right-click lock on · Esc pause"
const FRESH_TIME := 119.0
const GOOD_HP := 5


## Adds Main and presses the Normal button; the Run is loading afterwards.
func _boot() -> Main:
	var main: Main = add(load("res://main/main.tscn").instantiate())
	await step(1)
	(main.menu.get_node("%Normal") as Button).pressed.emit()
	return main


## Waits out the Results' input guard.
func _wait_guard() -> void:
	await step(ceili(Results.INPUT_GUARD * 60.0) + 10)


func _knock_out(main: Main) -> void:
	main.run.gull.hp = 1
	main.run.gull.soak()


func test_main_starts_uptown() -> void:
	var main := await _boot()
	await _wait_playing(main)
	ok(main.run != null and main.run.playing, "run playing within 600 frames")
	if main.run != null:
		eq(main.run.map.name, "Saint John uptown", "uptown map")
	ok(not main.get_node("Loading").visible, "Loading label hidden once the run plays")
	ok(not main.menu.visible, "menu hidden while flying")


func test_opens_on_menu() -> void:
	var main: Main = add(load("res://main/main.tscn").instantiate())
	await step(2)
	ok(main.menu.visible, "menu visible on boot")
	ok(main.run == null, "no Run on boot")
	ok(not main.results.visible, "no results on boot")
	eq((main.menu.get_node("%Credit") as Label).text, CREDIT, "credit text")
	eq((main.menu.get_node("%Title") as Label).text, "Gulls of Vengeance", "title")
	eq((main.menu.get_node("%Hint") as Label).text, HINT, "controls hint")
	ok(main.menu.get_node("%Normal").has_focus(), "Normal has the focus")
	ok(not main.is_flying(), "mouse is free on the menu")


func test_difficulty_buttons() -> void:
	for name in ["Easy", "Normal", "Hard"]:
		var main: Main = add(load("res://main/main.tscn").instantiate())
		await step(1)
		(main.menu.get_node("%" + name) as Button).pressed.emit()
		ok(main.run != null, "%s starts a Run" % name)
		if main.run != null:
			eq(main.run.aim.difficulty.label, name, "%s reaches the Aim" % name)
		await _wait_playing(main)
		main.queue_free()
		await step(1)


func test_results_and_restart() -> void:
	var main: Main = add(load("res://main/main.tscn").instantiate())
	await step(1)
	(main.menu.get_node("%Hard") as Button).pressed.emit()
	await _wait_playing(main)
	main.run.scorekeeper.hit(Human.Zone.HEAD, Human.Protection.NONE)
	var old := main.run
	var map := main.run.map
	_knock_out(main)
	ok(main.results.visible, "results visible after the knock-out")
	eq((main.results.get_node("%Score") as Label).text, "100", "score shown")
	eq((main.results.get_node("%Title") as Label).text, "Too soggy to fly!", "title")
	ok(not main.is_flying(), "mouse is free on the results")
	await _wait_guard()
	(main.results.get_node("%Restart") as Button).pressed.emit()
	await step(1)
	ok(not is_instance_valid(old), "the old Run is freed")
	await _wait_playing(main)
	ok(main.run != old and main.run.playing, "a new Run plays")
	ok(not main.results.visible, "results hidden")
	eq(main.run.scorekeeper.score, 0, "score reset")
	eq(main.run.scorekeeper.combo, 0, "combo reset")
	eq(main.run.gull.hp, GOOD_HP, "hp reset")
	ok(main.run.time_left > FRESH_TIME, "time reset")
	eq(main.run.aim.difficulty.label, "Hard", "same difficulty")
	ok(main.run.map == map, "the Map is loaded once and reused")


func test_time_up_shows_results() -> void:
	var main := await _boot()
	await _wait_playing(main)
	main.run.time_left = 0.05
	await step(10)
	ok(main.results.visible, "results shown when the time is up")
	eq((main.results.get_node("%Title") as Label).text, "Time's up!", "title")


func test_back_to_menu() -> void:
	var main := await _boot()
	await _wait_playing(main)
	var old := main.run
	_knock_out(main)
	await _wait_guard()
	(main.results.get_node("%Menu") as Button).pressed.emit()
	await step(1)
	ok(main.menu.visible, "menu shown")
	ok(not main.results.visible, "results hidden")
	ok(main.run == null, "no Run")
	ok(not is_instance_valid(old), "the old Run is freed")
	ok(main.menu.get_node("%Normal").has_focus(), "Normal focused again")
	ok(not main.is_flying(), "mouse is free")


func test_a_paused_run_frees_the_mouse() -> void:
	var main := await _start_main()
	ok(main.is_flying(), "flying while playing")
	main.set_paused(true)
	ok(not main.is_flying(), "not flying while paused")
	main.set_paused(false)
	ok(main.is_flying(), "flying again once resumed")
	tree.paused = false


func test_no_pause_on_menu() -> void:
	var main: Main = add(load("res://main/main.tscn").instantiate())
	await step(2)
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(not tree.paused, "the menu does not pause the tree")


func test_no_pause_on_results() -> void:
	var main := await _boot()
	await _wait_playing(main)
	_knock_out(main)
	main.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(not tree.paused, "the results do not pause the tree")
	_press_pause()
	await step(2)
	ok(not tree.paused, "Esc does nothing on the results")


func test_quit_button_asks_to_quit() -> void:
	# On its own: inside Main the request would really quit the test runner.
	var menu: Menu = add(load("res://main/menu.tscn").instantiate())
	await step(1)
	var asked := [0]
	menu.quit_requested.connect(func() -> void: asked[0] += 1)
	(menu.get_node("%Quit") as Button).pressed.emit()
	eq(asked[0], 1, "Quit asks to quit")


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


func test_a_good_map_after_a_bad_one_clears_the_error() -> void:
	var main: Main = add(load("res://main/main.tscn").instantiate())
	await step(1)
	main.start_with(null)
	main.start_with(Fixtures.small_map())
	var label: Label = main.get_node("Loading")
	eq(label.text, "Loading…", "the error text is replaced while loading")
	ok(main.run != null, "a Run starts")
	await _wait_playing(main)
	ok(main.run.playing, "run playing within 600 frames")
	ok(not label.visible, "label hidden once playing")


func _start_main() -> Main:
	var main := await _boot()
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
	var main := await _boot()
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
	var main := await _boot()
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
	var main := await _boot()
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
