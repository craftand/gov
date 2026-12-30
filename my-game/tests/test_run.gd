extends TestCase

const FRAME := 1.0 / 60.0
const MIN_DIRECTION_GAP_DEG := 30.0
const MIN_COUNTED_WIND := 0.5
const WIND_EPSILON := 0.001
const WIND_SEEDS := [1, 2, 3, 4, 5]
const MIN_WIND_DIRECTIONS := 3
const EDGE_TOLERANCE := 0.01


func test_run_begins() -> void:
	var run := await Fixtures.start_run(self)
	ok(run.playing, "playing after begin")
	eq(run.map.name, "small", "map kept")
	ok(run.get_node("MapBuilder").get_node("Buildings").get_child_count() > 0, "city built")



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
	# A second Run: turning left in the first Run would only undo its right turn.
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
	for wind_seed: int in WIND_SEEDS:
		var wind := Wind.new(wind_seed)
		var directions: Array[Vector3] = []
		for i in 60 * 60:
			wind.advance(FRAME)
			eq(wind.current.y, 0.0, "seed %d: wind stays level" % wind_seed)
			ok(wind.current.length() <= Wind.MAX_STRENGTH + WIND_EPSILON, "seed %d: wind at most max" % wind_seed)
			if wind.current.length() < MIN_COUNTED_WIND:
				continue
			var is_new := true
			for d in directions:
				if rad_to_deg(d.angle_to(wind.current)) <= MIN_DIRECTION_GAP_DEG:
					is_new = false
			if is_new:
				directions.append(wind.current)
		ok(directions.size() >= MIN_WIND_DIRECTIONS, "seed %d: directions, got %d" % [wind_seed, directions.size()])


func test_wind_repeats_for_a_seed() -> void:
	var currents: Array[Vector3] = []
	for i in 2:
		var run := await Fixtures.start_run(self, 7)
		await step(600)
		currents.append(run.wind.current)
	eq(currents[0], currents[1], "same wind for the same seed")


func test_wind_differs_for_another_seed() -> void:
	var currents: Array[Vector3] = []
	for run_seed in [7, 8]:
		var run := await Fixtures.start_run(self, run_seed)
		await step(600)
		currents.append(run.wind.current)
	ok(currents[0] != currents[1], "different seeds give different wind")


func test_gull_stays_in_bounds() -> void:
	# Heading yaw: 0 flies -z, 180 flies +z, -90 flies +x, 90 flies -x.
	for yaw_deg in [0.0, 180.0, -90.0, 90.0]:
		var edge_run := await Fixtures.start_run(self)
		edge_run.wind = Wind.steady(Vector3.ZERO)
		edge_run.gull.rotation_degrees.y = yaw_deg
		await step(60 * 20)
		var at := Vector2(edge_run.gull.position.x, edge_run.gull.position.z)
		var bounds := edge_run.map.bounds
		ok(at.x >= bounds.position.x - EDGE_TOLERANCE and at.x <= bounds.end.x + EDGE_TOLERANCE, "x inside bounds at yaw %s" % yaw_deg)
		ok(at.y >= bounds.position.y - EDGE_TOLERANCE and at.y <= bounds.end.y + EDGE_TOLERANCE, "z inside bounds at yaw %s" % yaw_deg)
		ok(at.distance_to(at.clamp(bounds.position, bounds.end)) < EDGE_TOLERANCE and (absf(at.x - bounds.position.x) < EDGE_TOLERANCE or absf(at.x - bounds.end.x) < EDGE_TOLERANCE or absf(at.y - bounds.position.y) < EDGE_TOLERANCE or absf(at.y - bounds.end.y) < EDGE_TOLERANCE), "reached an edge at yaw %s" % yaw_deg)
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3.ZERO)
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


func test_camera_follows_gull() -> void:
	var run := await Fixtures.start_run(self)
	await step(120)
	var camera: ChaseCamera = run.get_node("Camera")
	var offset := camera.global_position - run.gull.global_position
	ok(offset.length() >= 6.0 and offset.length() <= 16.0, "camera 6-16 m from the Gull, got %s" % offset.length())
	ok(offset.dot(-run.gull.global_basis.z) < 0.0, "camera is behind the Gull")
