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
const LAND_FRAMES := 150
const AIM_SETTLE_FRAMES := 10
const RETICLE_TOLERANCE := 0.1
const RETICLE_EPSILON := 0.001
const MOUSE_PIXELS := 200.0
const MIN_RETICLE_SHIFT := 3.0
const AIM_WIND := Vector3(8, 0, 0)
const HOLD_FRAMES := 1200
## One Poop at most every `Run.POOP_INTERVAL`, the first on the first frame.
const MAX_LANDED := ceili(HOLD_FRAMES * FRAME / Run.POOP_INTERVAL)
const GULL_HEIGHT := 30.0
const MID_FLIGHT_WIND := Vector3(-8, 0, 0)
const DROP_WIND := Vector3(5, 0, 0)
const WIND_FLIGHT_START := Vector3(-60, 30, -60)
const FLIGHT_FRAMES_BEFORE_GUST := 10
const HUGE_PIXELS := 100000.0
const ROOF_START := Vector3(35, 30, 35)
const ROOF_HEIGHT := 12.0
const ROAD_START := Vector3(0, 30, -20)
## Roads and sidewalks are meshes this far above the only collider.
const MAX_SURFACE_HEIGHT := 0.17
const BLUR_FRAMES := 300
const HARD_MIN_BLUR := 0.75
const EXPIRE_FRAMES := 660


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


## Collects the `hit` of every Poop that lands or expires.
func _record_landings(run: Run) -> Array[Dictionary]:
	var hits: Array[Dictionary] = []
	run.poop_landed.connect(func(hit: Dictionary) -> void: hits.append(hit))
	return hits


func test_poop_lands_on_reticle() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(DROP_WIND)
	var hits := _record_landings(run)
	var reticles: Array[Vector3] = []
	# The Aim is refreshed just before the Poop is added, so this is the Reticle the player dropped it on.
	run.child_entered_tree.connect(func(node: Node) -> void:
		if node is Poop:
			reticles.append(run.aim.reticle_point))
	Input.action_press("drop_poop")
	await step(2)
	Input.action_release("drop_poop")
	await step(LAND_FRAMES)
	eq(reticles.size(), 1, "one Poop dropped")
	eq(hits.size(), 1, "one Poop landed")
	if reticles.size() == 1 and hits.size() == 1 and not hits[0].is_empty():
		near(hits[0].position, reticles[0], RETICLE_TOLERANCE, "landed on the Reticle")
	else:
		ok(false, "the Poop hit something")


func test_mouse_moves_the_reticle() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3.ZERO)
	# The Gull's velocity is zero until its first physics frame, which moves the Reticle a long way.
	await step(AIM_SETTLE_FRAMES)
	var gull := run.gull
	var rest := run.aim.reticle_point - gull.global_position
	run.aim.move(Vector2(MOUSE_PIXELS, 0))
	await step(2)
	var shifted := run.aim.reticle_point - gull.global_position
	ok((shifted - rest).dot(gull.global_basis.x) > MIN_RETICLE_SHIFT, "mouse right moves the Reticle right")
	run.aim.move(Vector2(0, -MOUSE_PIXELS))
	await step(2)
	var ahead := run.aim.reticle_point - gull.global_position
	ok((ahead - rest).dot(-gull.global_basis.z) > MIN_RETICLE_SHIFT, "mouse up moves the Reticle forward")


func test_wind_moves_the_reticle() -> void:
	var run := await Fixtures.start_run(self)
	await step(2)
	run.aim.wind = Vector3.ZERO
	run.aim.refresh(0.0)
	var calm_x := run.aim.landing_point.x
	run.aim.wind = AIM_WIND
	run.aim.refresh(0.0)
	ok(run.aim.landing_point.x > calm_x + 1.0, "Wind moves the landing point, %s vs %s" % [run.aim.landing_point.x, calm_x])
	run.wind = Wind.steady(AIM_WIND)
	await step(2)
	eq(run.aim.wind, AIM_WIND, "the Run gives the Aim its Wind")


func test_unlimited_poop() -> void:
	var run := await Fixtures.start_run(self)
	var hits := _record_landings(run)
	Input.action_press("drop_poop")
	await step(HOLD_FRAMES)
	Input.action_release("drop_poop")
	var still_falling := ceili(Ballistics.fall_time(GULL_HEIGHT) / Run.POOP_INTERVAL) + 1
	ok(hits.size() >= MAX_LANDED - still_falling, "at least %d landed, got %d" % [MAX_LANDED - still_falling, hits.size()])
	ok(hits.size() <= MAX_LANDED, "at most %d landed, got %d" % [MAX_LANDED, hits.size()])
	eq(tree.get_nodes_in_group(Splat.GROUP).size(), Splat.MAX_SPLATS, "Splats capped")


func test_poop_lands_on_roof() -> void:
	var run := await Fixtures.start_run(self)
	var hits := _record_landings(run)
	run.spawn_poop(ROOF_START, Vector3.ZERO)
	await step(LAND_FRAMES)
	eq(hits.size(), 1, "landed")
	if not hits.is_empty():
		near(hits[0].get("position", Vector3.ZERO).y, ROOF_HEIGHT, ALTITUDE_TOLERANCE, "landed on the roof")


func test_poop_on_a_road_leaves_a_visible_splat() -> void:
	var run := await Fixtures.start_run(self)
	run.spawn_poop(ROAD_START, Vector3.ZERO)
	await step(LAND_FRAMES)
	var splats := tree.get_nodes_in_group(Splat.GROUP)
	eq(splats.size(), 1, "one Splat")
	if not splats.is_empty():
		var splat: Splat = splats[0]
		ok(splat.global_position.y > MAX_SURFACE_HEIGHT, "Splat above the road mesh, y %s" % splat.global_position.y)
		ok(splat.is_visible_in_tree(), "Splat visible")


func test_reticle_floats_above_the_ground() -> void:
	var run := await Fixtures.start_run(self)
	await step(2)
	var ring: Node3D = run.aim.reticle
	ok(ring.global_position.y > MAX_SURFACE_HEIGHT, "Reticle above the road mesh, y %s" % ring.global_position.y)
	ok(run.aim.visible, "Reticle shown")


func test_poop_that_never_lands_expires() -> void:
	var run := await Fixtures.start_run(self)
	var hits := _record_landings(run)
	var poop := run.spawn_poop(Vector3(0, 30, 0), Vector3(0, 200, 0))
	await step(EXPIRE_FRAMES)
	eq(hits.size(), 1, "reported once")
	ok(not hits.is_empty() and hits[0].is_empty(), "with an empty hit")
	ok(not is_instance_valid(poop), "Poop freed")
	eq(tree.get_nodes_in_group(Splat.GROUP).size(), 0, "no Splat")


func _largest_blur(difficulty: Difficulty) -> float:
	var run := await Fixtures.start_run(self, 1, difficulty)
	var largest := 0.0
	for i in BLUR_FRAMES:
		await step(1)
		largest = maxf(largest, run.aim.reticle_point.distance_to(run.aim.landing_point))
	return largest


func test_easy_reticle_is_exact() -> void:
	eq(await _largest_blur(Difficulty.easy()), 0.0, "Easy Reticle is exact")


func test_hard_reticle_is_blurred() -> void:
	var largest := await _largest_blur(Difficulty.hard())
	ok(largest > HARD_MIN_BLUR, "Hard Reticle strays over %s m, got %s" % [HARD_MIN_BLUR, largest])
	ok(largest <= Difficulty.hard().reticle_error + RETICLE_EPSILON, "Hard Reticle stays within %s m, got %s" % [Difficulty.hard().reticle_error, largest])


func test_poop_keeps_the_wind_it_was_dropped_in() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(DROP_WIND)
	var hits := _record_landings(run)
	run.spawn_poop(WIND_FLIGHT_START, Vector3.ZERO)
	await step(FLIGHT_FRAMES_BEFORE_GUST)
	run.wind = Wind.steady(MID_FLIGHT_WIND)
	await step(LAND_FRAMES)
	eq(hits.size(), 1, "landed")
	if hits.size() == 1 and not hits[0].is_empty():
		near(hits[0].position, Ballistics.landing_point(WIND_FLIGHT_START, Vector3.ZERO, DROP_WIND), RETICLE_TOLERANCE, "landed where the drop Wind sent it")


func test_short_click_still_drops_a_poop() -> void:
	var run := await Fixtures.start_run(self)
	var hits := _record_landings(run)
	var press := InputEventAction.new()
	press.action = "drop_poop"
	press.pressed = true
	run._input(press)
	await step(LAND_FRAMES)
	eq(hits.size(), 1, "one click, one Poop")


func test_mouse_cannot_wind_past_the_reach() -> void:
	var run := await Fixtures.start_run(self)
	run.aim.move(Vector2(HUGE_PIXELS, 0))
	await step(2)
	ok(run.aim.offset.length() <= run.aim.reach() + RETICLE_EPSILON, "offset within reach, got %s" % run.aim.offset.length())
	ok(run.aim.reach() <= Aim.MAX_OFFSET, "reach at most %s m" % Aim.MAX_OFFSET)
	near(run.aim.reach(), minf(Aim.MAX_OFFSET, Ballistics.MAX_THROW * Ballistics.fall_time(run.gull.global_position.y)), RETICLE_EPSILON, "reach from the throw and the height")
	run.aim.move(Vector2(-HUGE_PIXELS, 0))
	ok(run.aim.offset.x < 0.0, "moving back is immediate, not wound up")


func test_splats_drop_the_oldest() -> void:
	var parent: Node3D = add(Node3D.new())
	var placed: Array[Splat] = []
	for i in Splat.MAX_SPLATS + 1:
		placed.append(Splat.place(parent, Vector3(i, 0, 0), Vector3.UP))
	ok(not placed[0].is_inside_tree(), "the first Splat is gone")
	ok(placed[1].is_inside_tree(), "the second Splat stays")
	ok(placed[-1].is_inside_tree(), "the newest Splat stays")
	eq(tree.get_nodes_in_group(Splat.GROUP).size(), Splat.MAX_SPLATS, "capped")
	near(placed[-1].position.x, Splat.MAX_SPLATS, RETICLE_EPSILON, "the returned Splat is at its point")
	var upside_down := Splat.place(parent, Vector3.ZERO, Vector3.DOWN)
	ok(upside_down.global_basis.y.is_finite() and upside_down.global_basis.y.y < 0.0, "a ceiling Splat faces down")


## The Run lasts `Run.duration` seconds, then ends for good.
const RUN_FRAMES := 7200
const FRAMES_BEFORE_END := 7100
const FRAMES_AFTER_END := 7300
const HUD_START_TIME := "2:00"
const HUD_END_FRAMES := 60
const LOW_DROP := Vector3(0, 6, 0)
const AFTER_END_FRAMES := 120
const GUARD_MARGIN := 10


func _watch_finished(run: Run) -> Array:
	var results := []
	run.finished.connect(func(result: Dictionary) -> void: results.append(result))
	return results


func test_run_lasts_two_minutes() -> void:
	var run := await Fixtures.start_run(self)
	Fixtures.disarm_all(run)
	run.gull.process_mode = Node.PROCESS_MODE_DISABLED
	var results := _watch_finished(run)
	eq(run.duration, 120.0, "default duration")
	await step(FRAMES_BEFORE_END)
	eq(results.size(), 0, "not finished after 7100 frames")
	ok(run.playing, "still playing")
	await step(FRAMES_AFTER_END - FRAMES_BEFORE_END)
	eq(results.size(), 1, "finished once after 7300 frames")
	if results.size() == 1:
		eq(results[0].knocked_out, false, "ended on time")
	ok(not run.playing, "not playing after the end")
	await step(HUD_END_FRAMES)
	eq(results.size(), 1, "finishes only once")


func test_knock_out_ends_run() -> void:
	var run := await Fixtures.start_run(self)
	Fixtures.disarm_all(run)
	var results := _watch_finished(run)
	run.scorekeeper.hit(Human.Zone.HEAD, Human.Protection.NONE)
	run.gull.hp = 1
	run.gull.soak()
	eq(results.size(), 1, "finished once")
	if results.size() == 1:
		eq(results[0].knocked_out, true, "knocked out")
		eq(results[0].score, 100, "score reported")
		eq(results[0].best_combo, 1, "best Combo reported")
	ok(not run.playing, "not playing")
	run.gull.wobble = 0.0
	run.gull.soak()
	eq(results.size(), 1, "a second soak does not finish again")
	run.finish(false)
	eq(results.size(), 1, "finish after the end reports nothing")


func test_end_freezes_the_gull_and_humans() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3.ZERO)
	await step(2)
	run.finish(false)
	var gull_at := run.gull.position
	var human_at := run.humans.humans[0].global_position
	await step(AFTER_END_FRAMES)
	eq(run.gull.position, gull_at, "Gull stopped")
	eq(run.humans.humans[0].global_position, human_at, "Humans stopped")


func test_end_stops_squirters_and_their_shots() -> void:
	var run := await Fixtures.start_run(self)
	var human: Human = run.humans.humans[0]
	var squirter := run.humans.arm(human)
	var shot := WaterShot.new()
	squirter.add_child(shot)
	shot.fire(Vector3(0, 30, 0), Vector3(0, 0, 40))
	run.finish(true)
	var shot_at := shot.global_position
	await step(10)
	eq(shot.global_position, shot_at, "the shot in the air stopped")
	ok(not squirter.can_process(), "squirter stopped")


func test_no_scoring_after_the_end() -> void:
	var run := await Fixtures.start_run(self)
	run.scorekeeper.hit(Human.Zone.HEAD, Human.Protection.NONE)
	for i in 2:
		run.spawn_poop(LOW_DROP + Vector3(i * 5, 0, 0), Vector3.ZERO)
	run.finish(false)
	var splats := tree.get_nodes_in_group(Splat.GROUP).size()
	await step(AFTER_END_FRAMES)
	eq(run.scorekeeper.score, 100, "score unchanged")
	eq(run.scorekeeper.combo, 1, "two misses after the end do not reset the Combo")
	eq(tree.get_nodes_in_group(Splat.GROUP).size(), splats, "no new Splat")


func test_time_shows_in_the_hud() -> void:
	var run := await Fixtures.start_run(self)
	var label: Label = run.get_node("Hud/%Time")
	eq(Hud.time_text(119.2), "2:00", "119.2 s rounds up")
	eq(Hud.time_text(59.0), "0:59", "seconds are padded")
	eq(Hud.time_text(0.0), "0:00", "zero")
	eq(Hud.time_text(-1.0), "0:00", "never negative")
	await step(2)
	eq(label.text, HUD_START_TIME, "full time at the start")
	run.time_left = 9.5
	await step(2)
	eq(label.text, "0:10", "shows 0:10")
	eq(label.get_theme_color("font_color"), Hud.LOW_TIME_COLOR, "red under 10 s")
	run.time_left = 30.0
	await step(2)
	eq(label.get_theme_color("font_color"), HudStyle.FONT_COLOR, "white again above 10 s")


func test_results_show_score() -> void:
	var results: Results = add(load("res://main/results.tscn").instantiate())
	await step(1)
	results.show_result({score = 1250, best_combo = 7, knocked_out = false})
	ok((results.get_node("%Restart") as Button).has_focus(), "Restart has the focus")
	eq((results.get_node("%Score") as Label).text, "1250", "score")
	eq((results.get_node("%BestCombo") as Label).text, "7", "best Combo")
	eq((results.get_node("%Title") as Label).text, "Time's up!", "title on time")
	results.show_result({score = 5, best_combo = 0, knocked_out = true})
	eq((results.get_node("%Title") as Label).text, "Too soggy to fly!", "title when knocked out")
	var restarted := [0]
	var menu := [0]
	results.restart.connect(func() -> void: restarted[0] += 1)
	results.menu.connect(func() -> void: menu[0] += 1)
	(results.get_node("%Restart") as Button).pressed.emit()
	(results.get_node("%Menu") as Button).pressed.emit()
	eq(restarted[0], 0, "a press inside the guard does nothing")
	eq(menu[0], 0, "a press inside the guard does nothing on Menu")
	await step(ceili(Results.INPUT_GUARD * FRAMES_PER_SECOND) + GUARD_MARGIN)
	(results.get_node("%Restart") as Button).pressed.emit()
	(results.get_node("%Menu") as Button).pressed.emit()
	eq(restarted[0], 1, "restart signal after the guard")
	eq(menu[0], 1, "menu signal after the guard")


func test_begin_again_wakes_the_humans() -> void:
	var run := await Fixtures.start_run(self)
	run.finish(false)
	ok(not run.humans.can_process(), "Humans stopped at the end")
	await run.begin(Fixtures.small_map(), 2, Difficulty.easy())
	ok(run.humans.can_process(), "Humans walk again after a new begin")
