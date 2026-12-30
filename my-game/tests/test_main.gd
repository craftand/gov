extends TestCase


func test_main_scene_boots() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	eq(path, "res://main/main.tscn", "main scene")
	add(load(path).instantiate())
	await step(5)

