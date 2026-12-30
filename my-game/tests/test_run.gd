extends TestCase


func test_run_begins() -> void:
	var run := await Fixtures.start_run(self)
	ok(run.playing, "playing after begin")
	eq(run.map.name, "small", "map kept")
	ok(run.get_node("MapBuilder").get_node("Buildings").get_child_count() > 0, "city built")
