extends TestCase

const FRAME := 1.0 / 60.0
const FRAMES_PER_SECOND := 60
const STEER_FRAMES := 30
const SETTLE_FRAMES := 600
const MIN_DIRECTION_GAP_DEG := 30.0
## Samples this short have a meaningless direction (the Wind is still easing from rest), so they are not counted.
const MIN_COUNTED_WIND := 0.5
const WIND_EPSILON := 0.001
const WIND_SEEDS := [1, 2, 3, 4, 5]
const MIN_WIND_DIRECTIONS := 3
const WIND_SIM_SECONDS := 60
const EDGE_TOLERANCE := 0.01
const DISTANCE_TOLERANCE := 0.5
const DRIFT_TOLERANCE := 0.3
const ALTITUDE_TOLERANCE := 0.1
const ANGLE_TOLERANCE := 0.001
const ALPHA_TOLERANCE := 0.001
## Long enough to cross the 200 m test Map at any heading (14 m/s) and sit on the edge.
const EDGE_FLIGHT_SECONDS := 20
## Yaw that sends the Gull toward -z, +z, +x and -x.
const EDGE_YAWS_DEG := [0.0, 180.0, -90.0, 90.0]
const BUILDING_FRAMES := 180
const BUILDING_START := Vector3(35, 6, 60)
const BUILDING_MIN := Vector2(30, 30)
const BUILDING_MAX := Vector2(40, 40)
const BUILDING_HEIGHT := 12.0
const CAMERA_MIN_DISTANCE := 6.0
const CAMERA_MAX_DISTANCE := 16.0
const CAMERA_FRAMES := 120


func test_run_begins() -> void:
	var run := await Fixtures.start_run(self)
	ok(run.playing, "playing after begin")
	eq(run.map.name, "small", "map kept")
	ok(run.get_node("MapBuilder").get_node("Buildings").get_child_count() > 0, "city built")


func test_gull_flies_forward() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3.ZERO)
	var start := run.gull.position
	await step(FRAMES_PER_SECOND)
	near(start.z - run.gull.position.z, run.gull.forward_speed, DISTANCE_TOLERANCE, "metres flown toward -z")


func test_gull_steers() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3.ZERO)
	var start := run.gull.position
	Input.action_press("fly_right")
	await step(STEER_FRAMES)
	Input.action_release("fly_right")
	ok(run.gull.position.x > start.x, "right moves +x")
	# A second Run: turning left in the first Run would only undo its right turn.
	var left_run := await Fixtures.start_run(self)
	left_run.wind = Wind.steady(Vector3.ZERO)
	start = left_run.gull.position
	Input.action_press("fly_left")
	await step(STEER_FRAMES)
	Input.action_release("fly_left")
	ok(left_run.gull.position.x < start.x, "left moves -x")
	start = run.gull.position
	Input.action_press("fly_up")
	await step(STEER_FRAMES)
	Input.action_release("fly_up")
	ok(run.gull.position.y > start.y, "up raises")
	start = run.gull.position
	Input.action_press("fly_down")
	await step(STEER_FRAMES)
	Input.action_release("fly_down")
	ok(run.gull.position.y < start.y, "down lowers")


func test_wind_pushes_gull() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3(Wind.MAX_STRENGTH, 0, 0))
	var start_x := run.gull.position.x
	await step(FRAMES_PER_SECOND)
	near(run.gull.position.x - start_x, Wind.MAX_STRENGTH * Gull.WIND_PUSH, DRIFT_TOLERANCE, "wind drift")


func test_wind_changes() -> void:
	for wind_seed: int in WIND_SEEDS:
		var wind := Wind.new(wind_seed)
		var directions: Array[Vector3] = []
		for i in WIND_SIM_SECONDS * FRAMES_PER_SECOND:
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
		await step(SETTLE_FRAMES)
		currents.append(run.wind.current)
	eq(currents[0], currents[1], "same wind for the same seed")


func test_wind_differs_for_another_seed() -> void:
	var currents: Array[Vector3] = []
	for run_seed in [7, 8]:
		var run := await Fixtures.start_run(self, run_seed)
		await step(SETTLE_FRAMES)
		currents.append(run.wind.current)
	ok(currents[0] != currents[1], "different seeds give different wind")


func test_gull_stays_in_bounds() -> void:
	for yaw_deg: float in EDGE_YAWS_DEG:
		var edge_run := await Fixtures.start_run(self)
		edge_run.wind = Wind.steady(Vector3.ZERO)
		edge_run.gull.rotation_degrees.y = yaw_deg
		await step(EDGE_FLIGHT_SECONDS * FRAMES_PER_SECOND)
		var at := Vector2(edge_run.gull.position.x, edge_run.gull.position.z)
		var bounds := edge_run.map.bounds
		ok(bounds.grow(EDGE_TOLERANCE).has_point(at), "inside bounds at yaw %s" % yaw_deg)
		ok(_at_edge(at, bounds), "reached an edge at yaw %s" % yaw_deg)
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3.ZERO)
	Input.action_press("fly_up")
	await step(SETTLE_FRAMES)
	Input.action_release("fly_up")
	near(run.gull.position.y, Gull.MAX_ALTITUDE, ALTITUDE_TOLERANCE, "ceiling")
	Input.action_press("fly_down")
	await step(SETTLE_FRAMES)
	Input.action_release("fly_down")
	near(run.gull.position.y, Gull.MIN_ALTITUDE, ALTITUDE_TOLERANCE, "floor")


func _at_edge(at: Vector2, bounds: Rect2) -> bool:
	return (
		absf(at.x - bounds.position.x) < EDGE_TOLERANCE or absf(at.x - bounds.end.x) < EDGE_TOLERANCE
		or absf(at.y - bounds.position.y) < EDGE_TOLERANCE or absf(at.y - bounds.end.y) < EDGE_TOLERANCE
	)


func test_gull_does_not_enter_buildings() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3.ZERO)
	run.gull.position = BUILDING_START
	for i in BUILDING_FRAMES:
		await step(1)
		var p := run.gull.position
		var inside := Rect2(BUILDING_MIN, BUILDING_MAX - BUILDING_MIN).has_point(Vector2(p.x, p.z)) and p.y < BUILDING_HEIGHT
		ok(not inside, "inside the building at frame %d" % i)


func test_camera_follows_gull() -> void:
	var run := await Fixtures.start_run(self)
	await step(CAMERA_FRAMES)
	var camera: ChaseCamera = run.get_node("Camera")
	var offset := camera.global_position - run.gull.global_position
	ok(offset.length() >= CAMERA_MIN_DISTANCE and offset.length() <= CAMERA_MAX_DISTANCE, "camera 6-16 m from the Gull, got %s" % offset.length())
	ok(offset.dot(-run.gull.global_basis.z) < 0.0, "camera is behind the Gull")


func test_wind_hud_text() -> void:
	eq(WindHud.label_text(5.24), "Wind 5.2 m/s", "label rounds to one decimal")
	eq(WindHud.label_text(0.0), "Wind 0.0 m/s", "label at calm")


func test_wind_hud_angle_is_relative_to_heading() -> void:
	near(angle_difference(WindHud.relative_angle(Vector3(1, 0, 0), 0.0), PI / 2.0), 0.0, ANGLE_TOLERANCE, "+x wind, facing -z: right")
	near(angle_difference(WindHud.relative_angle(Vector3(0, 0, -1), 0.0), 0.0), 0.0, ANGLE_TOLERANCE, "-z wind, facing -z: tailwind")
	near(angle_difference(WindHud.relative_angle(Vector3(0, 0, 1), 0.0), PI), 0.0, ANGLE_TOLERANCE, "+z wind, facing -z: headwind")
	near(angle_difference(WindHud.relative_angle(Vector3(1, 0, 0), PI / 2.0), PI), 0.0, ANGLE_TOLERANCE, "+x wind, facing -x: headwind")
	near(angle_difference(WindHud.relative_angle(Vector3(1, 0, 0), -PI / 2.0), 0.0), 0.0, ANGLE_TOLERANCE, "+x wind, facing +x: tailwind")


func test_wind_hud_follows_run_and_dims_when_calm() -> void:
	var run := await Fixtures.start_run(self)
	var hud: WindHud = run.get_node("WindHud")
	run.wind = Wind.steady(Vector3(4, 0, 0))
	await step(2)
	eq(hud._label.text, "Wind 4.0 m/s", "hud shows wind speed")
	near(hud._arrow.rotation, PI / 2.0, ANGLE_TOLERANCE, "hud arrow points right")
	near(hud._root.modulate.a, 1.0, ALPHA_TOLERANCE, "hud opaque in wind")
	run.wind = Wind.steady(Vector3.ZERO)
	await step(2)
	near(hud._root.modulate.a, WindHud.CALM_ALPHA, ALPHA_TOLERANCE, "hud dimmed when calm")
