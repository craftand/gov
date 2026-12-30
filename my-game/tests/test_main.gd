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
