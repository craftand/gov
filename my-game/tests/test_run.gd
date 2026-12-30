extends TestCase


func test_run_begins() -> void:
	var run := await Fixtures.start_run(self)
	ok(run.playing, "playing after begin")
	eq(run.map.name, "small", "map kept")
	ok(run.get_node("MapBuilder").get_node("Buildings").get_child_count() > 0, "city built")


const FRAME := 1.0 / 60.0
const MIN_DIRECTION_GAP_DEG := 30.0
const MIN_COUNTED_WIND := 0.5


func test_gull_flies_forward() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3.ZERO)
	var start := run.gull.position
	await step(60)
	near(start.z - run.gull.position.z, 14.0, 0.5, "metres flown toward -z")


func test_gull_steers() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3.ZERO)
	var start := run.gull.position
	Input.action_press("fly_right")
	await step(30)
	Input.action_release("fly_right")
	ok(run.gull.position.x > start.x, "right moves +x")
	var left_run := await Fixtures.start_run(self)
	left_run.wind = Wind.steady(Vector3.ZERO)
	start = left_run.gull.position
	Input.action_press("fly_left")
	await step(30)
	Input.action_release("fly_left")
	ok(left_run.gull.position.x < start.x, "left moves -x")
	start = run.gull.position
	Input.action_press("fly_up")
	await step(30)
	Input.action_release("fly_up")
	ok(run.gull.position.y > start.y, "up raises")
	start = run.gull.position
	Input.action_press("fly_down")
	await step(30)
	Input.action_release("fly_down")
	ok(run.gull.position.y < start.y, "down lowers")


func test_wind_pushes_gull() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3(8, 0, 0))
	var start_x := run.gull.position.x
	await step(60)
	near(run.gull.position.x - start_x, 3.2, 0.3, "wind drift")


func test_wind_changes() -> void:
	var wind := Wind.new(3)
	var directions: Array[Vector3] = []
	for i in 60 * 60:
		wind.advance(FRAME)
		eq(wind.current.y, 0.0, "wind stays level")
		ok(wind.current.length() <= 8.0 + 0.001, "wind at most 8 m/s")
		if wind.current.length() < MIN_COUNTED_WIND:
			continue
		var is_new := true
		for d in directions:
			if rad_to_deg(d.angle_to(wind.current)) <= MIN_DIRECTION_GAP_DEG:
				is_new = false
		if is_new:
			directions.append(wind.current)
	ok(directions.size() >= 3, "at least 3 directions, got %d" % directions.size())


func test_wind_repeats_for_a_seed() -> void:
	var currents: Array[Vector3] = []
	for i in 2:
		var run := await Fixtures.start_run(self, 7)
		await step(600)
		currents.append(run.wind.current)
	eq(currents[0], currents[1], "same wind for the same seed")


func test_gull_stays_in_bounds() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3.ZERO)
	await step(60 * 60)
	ok(run.map.bounds.has_point(Vector2(run.gull.position.x, run.gull.position.z)), "inside bounds")
	Input.action_press("fly_up")
	await step(600)
	Input.action_release("fly_up")
	near(run.gull.position.y, 45.0, 0.1, "ceiling")
	Input.action_press("fly_down")
	await step(600)
	Input.action_release("fly_down")
	near(run.gull.position.y, 4.0, 0.1, "floor")


func test_gull_does_not_enter_buildings() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3.ZERO)
	run.gull.position = Vector3(35, 6, 60)
	for i in 180:
		await step(1)
		var p := run.gull.position
		ok(not (p.x > 30.0 and p.x < 40.0 and p.z > 30.0 and p.z < 40.0 and p.y < 12.0), "inside the building at frame %d" % i)
