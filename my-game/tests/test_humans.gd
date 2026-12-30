extends TestCase

const FRAMES_PER_SECOND := 60
const DROP_HEIGHT := 10.0
## Long enough for a Poop to fall `DROP_HEIGHT` and land.
const DROP_FRAMES := 90
## Long enough for a Poop to fall from the Gull's highest point.
const FALL_FRAMES := 150
## Long enough for a Poop to time out in the air.
static var expire_frames := int((Ballistics.MAX_FALL_TIME + 1.0) * FRAMES_PER_SECOND)
const POPUP_TOLERANCE := 0.1
const POPUP_RISE := 2.0
const BLOB_TRIES := 20
const MAX_BLOB_HEIGHT := 0.08
const MIN_BLOB_HEIGHT := 0.01
const MIN_HOP := 0.4
const MIN_TILT := 0.15
const RELOCATION_GULL_X := 400.0
## Where the Hit Zone tests stand a Human: off the sidewalks and away from the building.
const ZONE_SPOT := Vector3(0, 0, 60)
const WALK_SECONDS := 60
const SIDEWALK_TOLERANCE := 0.1
const SIDEWALK_HALF_LENGTH := 50.0
const MIN_MOVED := 1.0
const HUMAN_COUNT := 60
const FAR_GULL := Vector3(-800, 30, 0)
const NEAR_RANGE := 220.0
## Measured 60 of 60 at this spot: the ring pick always finds a spot when one exists, so nearly all must be near.
const MIN_NEAR := 58
const SETTLE_FRAMES := 60
const LOCK_RANGE := 25.0
const NEAR_HUMAN := 3.0
const FAR_HUMAN := 10.0
const OUT_OF_RANGE := 40.0
const WIND_LOCK_GULL := Vector3(0, 45, 0)
const WIND_LOCK_HUMAN := Vector3(0, 0, -20)
const LOCK_WIND := Vector3(8, 0, 0)
const MIN_LOCK_WIND_SHIFT := 1.0
const WALKING_GULL := Vector3(0, 30, 0)
static var walking_path := PackedVector2Array([Vector2(-100, -30), Vector2(100, -30)])
const WALKING_START := 100.0
const LEAVE_DISTANCE := 100.0
const STILL_LOCKED_DISTANCE := 50.0
const MAX_LOCK_NUDGE := 20.0
const HUGE_PIXELS := 100000.0
const FREE_PIXELS := 100.0
const NUDGE_PIXELS := 50.0
const MIN_RETICLE_SHIFT := 3.0
const MOUSE_PIXELS := 200.0
const LOCK_SETTLE_FRAMES := 2
const BIG_BOUNDS := Rect2(-500, -500, 1000, 1000)
const BUILDING_RECT := Rect2(100, 30, 10, 10)
static var through_path := PackedVector2Array([Vector2(-300, 35), Vector2(300, 35)])
static var short_path := PackedVector2Array([Vector2(0, 80), Vector2(6, 80)])
static var near_path := PackedVector2Array([Vector2(250, 0), Vector2(290, 0)])
static var far_path := PackedVector2Array([Vector2(-400, -400), Vector2(-380, -400)])
const WALKERS := 20
const INSIDE_CHECK_SECONDS := 40
const MAX_FALLBACK := 300.0
## The Gull starts at rest; this lets it pick up speed so the Reticle is ahead of it.
const FLY_FRAMES := 10


## Drops a Poop dx metres beside a still Human dressed in `protection`; returns the ray result.
func _drop_on(dx: float, protection: int) -> Dictionary:
	var run := await Fixtures.start_run(self)
	var human := Fixtures.keep_humans(run, 1)[0]
	human.dress(protection)
	human.speed = 0.0
	human.position = ZONE_SPOT
	run.wind = Wind.steady(Vector3.ZERO)
	var hits: Array[Dictionary] = []
	run.poop_landed.connect(func(hit: Dictionary) -> void: hits.append(hit))
	run.spawn_poop(ZONE_SPOT + Vector3(dx, DROP_HEIGHT, 0), Vector3.ZERO)
	await step(DROP_FRAMES)
	eq(hits.size(), 1, "the Poop landed")
	return hits[0] if hits.size() == 1 else {}


func _zone_at(dx: float, protection: int) -> int:
	var hit := await _drop_on(dx, protection)
	return Human.zone_of(hit) if Human.from_hit(hit) != null else -1


func test_zones_from_above() -> void:
	eq(await _zone_at(0.0, Human.Protection.NONE), Human.Zone.HEAD, "dx 0")
	eq(await _zone_at(0.5, Human.Protection.NONE), Human.Zone.TORSO, "dx 0.5")
	eq(await _zone_at(0.8, Human.Protection.NONE), Human.Zone.LEGS, "dx 0.8")
	eq(await _zone_at(1.2, Human.Protection.NONE), -1, "dx 1.2 misses")


func test_hat_shrinks_head() -> void:
	eq(await _zone_at(0.0, Human.Protection.HAT), Human.Zone.HEAD, "dx 0")
	eq(await _zone_at(0.33, Human.Protection.HAT), Human.Zone.TORSO, "dx 0.33 is past the hat")
	eq(await _zone_at(0.33, Human.Protection.NONE), Human.Zone.HEAD, "dx 0.33 is the bare head")


func test_coat_shrinks_torso() -> void:
	eq(await _zone_at(0.5, Human.Protection.COAT), Human.Zone.LEGS, "dx 0.5 is past the coat")
	eq(await _zone_at(0.43, Human.Protection.COAT), Human.Zone.TORSO, "dx 0.43 is the coat")


func test_hit_belongs_to_its_human() -> void:
	var hit := await _drop_on(0.0, Human.Protection.HAT)
	var run: Run = added[0]
	eq(Human.from_hit(hit), run.humans.humans[0], "from_hit finds the Human")
	eq(Human.from_hit({}), null, "an empty hit is no Human")
	eq(Human.from_hit({"collider": run}), null, "the ground is no Human")


func test_humans_walk_the_sidewalk() -> void:
	var run := await Fixtures.start_run(self)
	var humans := run.humans.humans
	eq(humans.size(), HUMAN_COUNT, "Humans spawned")
	var starts: Array[Vector3] = []
	for human in humans:
		starts.append(human.position)
	var worst_z := 0.0
	var worst_x := 0.0
	var least_moved := INF
	for second in WALK_SECONDS:
		await step(FRAMES_PER_SECOND)
		for human in humans:
			worst_z = maxf(worst_z, absf(human.position.z))
			worst_x = maxf(worst_x, absf(human.position.x))
	for i in humans.size():
		least_moved = minf(least_moved, humans[i].position.distance_to(starts[i]))
		near(humans[i].position.y, 0.0, SIDEWALK_TOLERANCE, "Human %d on the ground" % i)
	ok(worst_z <= SIDEWALK_TOLERANCE, "stays on z=0, worst %s" % worst_z)
	ok(worst_x <= SIDEWALK_HALF_LENGTH + SIDEWALK_TOLERANCE, "stays within x -50..50, worst %s" % worst_x)
	ok(least_moved > MIN_MOVED, "every Human moved, least %s" % least_moved)


func test_humans_turn_back_at_the_end() -> void:
	var human := add(Human.new()) as Human
	var path := PackedVector2Array([Vector2(0, 0), Vector2(10, 0)])
	human.walk(path, 9.0)
	human.speed = 3.0
	await step(FRAMES_PER_SECOND)
	near(human.position.x, 8.0, 0.1, "9 m in, 3 m/s for 1 s: 1 m out to the end, 2 m back")
	ok(human.velocity.x < 0.0, "now walking back")
	near(human.velocity.length(), 3.0, 0.001, "velocity is the speed")


func test_some_humans_are_protected() -> void:
	var run := await Fixtures.start_run(self)
	var hats := 0
	var coats := 0
	var bare := 0
	for human in run.humans.humans:
		hats += int(human.protection & Human.Protection.HAT != 0)
		coats += int(human.protection & Human.Protection.COAT != 0)
		bare += int(human.protection == Human.Protection.NONE)
	ok(hats > 0, "some wear a hat")
	ok(coats > 0, "some wear a coat")
	ok(bare > 0, "some wear neither")


func test_humans_stay_near_the_gull() -> void:
	var run := await Fixtures.start_run(self, 1, Difficulty.easy(), MapData.load_file("res://maps/saint_john_uptown.json"))
	run.gull.global_position = FAR_GULL
	await step(SETTLE_FRAMES)
	var close := 0
	for human in run.humans.humans:
		if human.global_position.distance_to(run.gull.global_position) <= NEAR_RANGE:
			close += 1
	ok(close >= MIN_NEAR, "%d of %d Humans within %s m" % [close, run.humans.humans.size(), NEAR_RANGE])


func test_no_sidewalk_in_reach() -> void:
	var map := Fixtures.small_map()
	map.sidewalks.clear()
	var run := await Fixtures.start_run(self, 1, Difficulty.easy(), map)
	await step(SETTLE_FRAMES)
	eq(run.humans.humans.size(), 0, "no Humans")


# --- Lock-on ---


## A Run with the Gull held still at `gull_position`, no Wind and `count` standing Humans.
func _still_run(gull_position: Vector3, count: int) -> Run:
	var run := await Fixtures.start_run(self)
	run.gull.set_physics_process(false)
	run.gull.global_position = gull_position
	run.wind = Wind.steady(Vector3.ZERO)
	for human in Fixtures.keep_humans(run, count):
		human.speed = 0.0
	await step(LOCK_SETTLE_FRAMES)
	return run


func _hold_lock() -> void:
	Input.action_press("lock_on")
	await step(LOCK_SETTLE_FRAMES)


func _release_lock() -> void:
	Input.action_release("lock_on")
	await step(LOCK_SETTLE_FRAMES)


func test_lock_picks_nearest_human() -> void:
	var run := await _still_run(WALKING_GULL, 2)
	var reticle := run.aim.reticle_point
	var humans := run.humans.humans
	humans[0].position = reticle + Vector3(FAR_HUMAN, 0, 0)
	humans[1].position = reticle + Vector3(0, 0, NEAR_HUMAN)
	await _hold_lock()
	eq(run.aim.locked, humans[1], "locked the 3 m Human")
	await _release_lock()
	eq(run.aim.locked, null, "released")


func test_lock_with_nobody_near() -> void:
	var run := await _still_run(WALKING_GULL, 1)
	run.humans.humans[0].position = run.aim.reticle_point + Vector3(OUT_OF_RANGE, 0, 0)
	await _hold_lock()
	eq(run.aim.locked, null, "nobody within %s m" % LOCK_RANGE)
	var before := run.aim.reticle_point
	run.aim.move(Vector2(MOUSE_PIXELS, 0))
	await step(LOCK_SETTLE_FRAMES)
	ok(run.aim.reticle_point.distance_to(before) > MIN_RETICLE_SHIFT, "the Reticle still follows the mouse")
	await _release_lock()


func test_locked_poop_hits_a_walking_human() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3.ZERO)
	run.gull.global_position = WALKING_GULL
	var human := Fixtures.keep_humans(run, 1)[0]
	human.walk(walking_path, WALKING_START)
	var hits: Array[Dictionary] = []
	run.poop_landed.connect(func(hit: Dictionary) -> void: hits.append(hit))
	await step(FLY_FRAMES)
	Input.action_press("lock_on")
	Input.action_press("drop_poop")
	await step(LOCK_SETTLE_FRAMES)
	Input.action_release("drop_poop")
	await step(FALL_FRAMES)
	Input.action_release("lock_on")
	eq(hits.size(), 1, "one Poop landed")
	if hits.size() == 1:
		eq(Human.from_hit(hits[0]), human, "the Poop hit the walking Human")


## The metres a steady Wind pushes a Poop thrown from the Gull down to a Human's head.
func _wind_shift() -> float:
	var fall := Ballistics.fall_time(WIND_LOCK_GULL.y - Human.HEAD_CENTER_Y)
	return 0.5 * Ballistics.WIND_PUSH * LOCK_WIND.x * fall * fall


## Holds Lock-on on a Human 20 m ahead in the Wind, nudges the aim `pixels` sideways and drops a Poop; returns what it hit.
func _locked_drop_in_wind(pixels: float) -> Human:
	var run := await _still_run(WIND_LOCK_GULL, 1)
	run.wind = Wind.steady(LOCK_WIND)
	run.humans.humans[0].position = WIND_LOCK_HUMAN
	await _hold_lock()
	eq(run.aim.locked, run.humans.humans[0], "locked")
	run.aim.move(Vector2(pixels, 0))
	await step(LOCK_SETTLE_FRAMES)
	var hits: Array[Dictionary] = []
	run.poop_landed.connect(func(hit: Dictionary) -> void: hits.append(hit))
	run.spawn_poop(run.gull.global_position, run.aim.launch_velocity)
	await step(FALL_FRAMES)
	await _release_lock()
	eq(hits.size(), 1, "the Poop landed")
	return Human.from_hit(hits[0]) if hits.size() == 1 else null


func test_locked_human_can_be_hit_in_wind() -> void:
	var nudge := -_wind_shift() / Aim.METRES_PER_PIXEL
	ok(absf(nudge) < MAX_LOCK_NUDGE / Aim.METRES_PER_PIXEL, "the Wind shift is within the nudge limit")
	ok(await _locked_drop_in_wind(nudge) != null, "hit after nudging against the Wind (%s px)" % nudge)
	eq(await _locked_drop_in_wind(0.0), null, "missed without the nudge")


func test_wind_shifts_a_locked_reticle() -> void:
	var run := await _still_run(WIND_LOCK_GULL, 1)
	run.humans.humans[0].position = WIND_LOCK_HUMAN
	await _hold_lock()
	eq(run.aim.locked, run.humans.humans[0], "locked")
	var calm_x := run.aim.landing_point.x
	run.wind = Wind.steady(LOCK_WIND)
	await step(LOCK_SETTLE_FRAMES)
	ok(run.aim.landing_point.x > calm_x + MIN_LOCK_WIND_SHIFT, "Wind moves the locked landing point, %s vs %s" % [run.aim.landing_point.x, calm_x])
	await _release_lock()


func test_lock_drops_when_target_leaves() -> void:
	var run := await _still_run(WALKING_GULL, 1)
	var human := run.humans.humans[0]
	human.position = run.aim.reticle_point
	await _hold_lock()
	eq(run.aim.locked, human, "locked")
	human.global_position = run.gull.global_position * Vector3(1, 0, 1) + Vector3(STILL_LOCKED_DISTANCE, 0, 0)
	await step(LOCK_SETTLE_FRAMES)
	eq(run.aim.locked, human, "still locked at 50 m")
	human.position += Vector3(LEAVE_DISTANCE, 0, 0)
	await step(LOCK_SETTLE_FRAMES)
	eq(run.aim.locked, null, "dropped when 150 m away")
	await _release_lock()
	human.position = run.aim.reticle_point
	await _hold_lock()
	eq(run.aim.locked, human, "locked again")
	run.humans.relocated.emit(human)
	eq(run.aim.locked, null, "dropped when relocated")
	await _release_lock()


func test_reticle_turns_red_while_locked() -> void:
	var run := await _still_run(WALKING_GULL, 1)
	var material := run.aim.reticle.mesh.material as StandardMaterial3D
	eq(material.albedo_color, Aim.RETICLE_COLOR, "free colour")
	run.humans.humans[0].position = run.aim.reticle_point + Vector3(NEAR_HUMAN, 0, 0)
	await _hold_lock()
	eq(material.albedo_color, Aim.LOCKED_COLOR, "locked colour")
	await _release_lock()
	eq(material.albedo_color, Aim.RETICLE_COLOR, "free colour again")


func test_release_restores_the_free_aim() -> void:
	var run := await _still_run(WALKING_GULL, 1)
	run.aim.move(Vector2(FREE_PIXELS, 0))
	await step(LOCK_SETTLE_FRAMES)
	var free_offset := run.aim.offset
	var free_reticle := run.aim.reticle_point
	run.humans.humans[0].position = free_reticle + Vector3(NEAR_HUMAN, 0, 0)
	await _hold_lock()
	run.aim.move(Vector2(NUDGE_PIXELS, 0))
	await step(LOCK_SETTLE_FRAMES)
	eq(run.aim.offset, free_offset, "locked mouse moves leave the free offset alone")
	await _release_lock()
	near(run.aim.reticle_point, free_reticle, 0.01, "the Reticle is back where the mouse had it")


func test_lock_nudge_is_limited() -> void:
	var run := await _still_run(WALKING_GULL, 1)
	run.humans.humans[0].position = run.aim.reticle_point + Vector3(NEAR_HUMAN, 0, 0)
	await _hold_lock()
	eq(run.aim.lock_nudge, Vector2.ZERO, "the nudge starts at zero")
	run.aim.move(Vector2(HUGE_PIXELS, 0))
	ok(run.aim.lock_nudge.length() <= MAX_LOCK_NUDGE + 0.001, "nudge at most %s m, got %s" % [MAX_LOCK_NUDGE, run.aim.lock_nudge.length()])
	ok(run.aim.lock_nudge.length() > MAX_LOCK_NUDGE - 0.001, "and reaches it")
	await _release_lock()
	await _hold_lock()
	eq(run.aim.lock_nudge, Vector2.ZERO, "a new lock starts at zero again")
	await _release_lock()


func test_freeing_the_locked_human_clears_the_lock() -> void:
	var run := await _still_run(WALKING_GULL, 1)
	var human := run.humans.humans[0]
	human.position = run.aim.reticle_point + Vector3(NEAR_HUMAN, 0, 0)
	await _hold_lock()
	eq(run.aim.locked, human, "locked")
	run.humans.humans.erase(human)
	human.free()
	await step(LOCK_SETTLE_FRAMES)
	eq(run.aim.locked, null, "the lock cleared")
	await _release_lock()


# --- Sidewalks and the crowd ---

## A Map with only the given sidewalks, over a 1 km square, with one 10 m building at (100..110, 30..40), in reach of Humans spawned 60-180 m from the Gull.
func _map_with(sidewalks: Array[PackedVector2Array]) -> MapData:
	var map := Fixtures.small_map()
	map.bounds = BIG_BOUNDS
	map.sidewalks = sidewalks
	return map


func test_humans_never_walk_through_a_building() -> void:
	var map := _map_with([Fixtures.line(Vector2(-90, 0), Vector2(90, 0)), through_path])
	map.buildings.assign([{"id": 1, "height": 12.0, "footprint": Fixtures.rect(100, 30, 110, 40)}])
	var run := await Fixtures.start_run(self, 1, Difficulty.easy(), map)
	run.gull.set_physics_process(false)
	eq(run.humans.humans.size(), HUMAN_COUNT, "Humans spawned")
	var inside := 0
	var on_the_building_street := 0
	for second in INSIDE_CHECK_SECONDS:
		await step(FRAMES_PER_SECOND)
		for human in run.humans.humans:
			if BUILDING_RECT.has_point(Vector2(human.position.x, human.position.z)):
				inside += 1
			if absf(human.position.z - through_path[0].y) < SIDEWALK_TOLERANCE:
				on_the_building_street += 1
	eq(inside, 0, "Human-seconds inside the building")
	ok(on_the_building_street > 0, "the pieces of the sidewalk beside the building are still walked")


func test_short_pieces_are_dropped() -> void:
	var run := await Fixtures.start_run(self, 1, Difficulty.easy(), _map_with([short_path]))
	eq(run.humans.humans.size(), 0, "a 6 m sidewalk is not walked")


func test_fallback_widens_the_ring_at_begin() -> void:
	var run := await Fixtures.start_run(self, 1, Difficulty.easy(), _map_with([near_path, Fixtures.line(Vector2(10, 10), Vector2(30, 10))]))
	ok(run.humans.humans.size() > 0, "sidewalk 250 m away is used")
	for human in run.humans.humans:
		var distance := Vector2(human.position.x, human.position.z).length()
		ok(distance <= MAX_FALLBACK, "within %s m, at %s" % [MAX_FALLBACK, human.position])
		ok(distance >= HumanSpawner.MIN_SPAWN_DISTANCE, "the ring is widened before its inner edge is dropped, at %s" % human.position)


func test_nobody_spawns_beyond_the_fallback() -> void:
	var run := await Fixtures.start_run(self, 1, Difficulty.easy(), _map_with([far_path]))
	eq(run.humans.humans.size(), 0, "sidewalk 560 m away is not used")


func test_relocated_is_silent_when_nothing_is_in_reach() -> void:
	var run := await Fixtures.start_run(self, 1, Difficulty.easy(), _map_with([near_path]))
	run.gull.set_physics_process(false)
	var count := [0]
	run.humans.relocated.connect(func(_human: Human) -> void: count[0] += 1)
	await step(SETTLE_FRAMES)
	eq(count[0], 0, "no Human was relocated")
	for human in run.humans.humans:
		human.position = Vector3(near_path[0].x, 0, 0)
	await step(SETTLE_FRAMES)
	eq(count[0], 0, "still none, the only sidewalk is outside the 60-180 m ring")


func test_hit_scores_on_screen() -> void:
	var hit := await _drop_on(0.0, Human.Protection.NONE)
	var run: Run = added[0]
	var human := Human.from_hit(hit)
	eq(run.scorekeeper.score, 100, "head Hit scored")
	var popups := tree.get_nodes_in_group(ScorePopup.GROUP)
	eq(popups.size(), 1, "one popup")
	if popups.size() == 1:
		eq((popups[0] as ScorePopup).text, "HEAD +100", "popup text")
		var color := (popups[0] as ScorePopup).modulate
		eq(Color(color.r, color.g, color.b), ScorePopup.HEAD_COLOR, "head popup is gold")
	eq((run.get_node("Hud/%Score") as Label).text, "100", "Score label")
	var splats := tree.get_nodes_in_group(Splat.GROUP)
	eq(splats.size(), 1, "one Splat")
	ok(splats.size() == 1 and human.is_ancestor_of(splats[0]), "the Splat is on the Human")


func test_protection_reaches_the_score() -> void:
	await _drop_on(0.0, Human.Protection.HAT)
	var run: Run = added[0]
	eq(run.scorekeeper.score, Scoring.HATTED_HEAD_POINTS, "a hatted head is worth little")


func test_ground_poop_is_a_miss() -> void:
	await _drop_on(0.0, Human.Protection.NONE)
	var run: Run = added[0]
	run.spawn_poop(Vector3(-40, DROP_HEIGHT, 0), Vector3.ZERO)
	await step(DROP_FRAMES)
	eq(run.scorekeeper.combo, 1, "one miss keeps the Combo")
	run.spawn_poop(Vector3(-45, DROP_HEIGHT, 0), Vector3.ZERO)
	await step(DROP_FRAMES)
	eq(run.scorekeeper.combo, 0, "two ground Poops end the Combo")
	eq((run.get_node("Hud/%Combo") as Label).visible, false, "Combo hidden at 0")


func test_expired_poop_is_a_miss() -> void:
	var run := await Fixtures.start_run(self)
	run.scorekeeper.hit(Human.Zone.HEAD, Human.Protection.NONE)
	for i in 2:
		run.spawn_poop(Vector3(0, 30, 0), Vector3(0, 200, 0))
	await step(expire_frames)
	eq(run.scorekeeper.combo, 0, "two expired Poops end the Combo")


func test_combo_label_and_popup_colors() -> void:
	var run := await Fixtures.start_run(self)
	run.scorekeeper.combo = 4
	run.get_node("Hud").refresh(run)
	eq((run.get_node("Hud/%Combo") as Label).text, "Combo 4  x2", "Combo text")
	eq((run.get_node("Hud/%Combo") as Label).visible, true, "Combo shown")
	var white := ScorePopup.show_points(run, Vector3.ZERO, 50, Human.Zone.TORSO)
	eq(white.modulate, ScorePopup.BODY_COLOR, "body popup is white")
	var gold := ScorePopup.show_points(run, Vector3.ZERO, 100, Human.Zone.HEAD)
	eq(gold.modulate, ScorePopup.HEAD_COLOR, "head popup is gold")


func test_popup_rises_fades_and_frees_itself() -> void:
	var parent: Node3D = add(Node3D.new())
	var popup := ScorePopup.show_points(parent, Vector3(0, 3, 0), 100, Human.Zone.HEAD)
	ok(popup.is_in_group(ScorePopup.GROUP), "in the popups group")
	eq(popup.billboard, BaseMaterial3D.BILLBOARD_ENABLED, "faces the camera")
	ok(popup.fixed_size, "same size on screen from any height")
	ok(popup.no_depth_test, "never hidden behind anything")
	eq(popup.text, "HEAD +100", "zone and points")
	await step(int(ScorePopup.LIFETIME * FRAMES_PER_SECOND / 2.0))
	near(popup.position.y, 3.0 + 0.5 * POPUP_RISE, POPUP_TOLERANCE, "half way up a 2 m rise after half its life")
	ok(popup.modulate.a < 1.0 and popup.modulate.a > 0.0, "fading, a %s" % popup.modulate.a)
	await step(int(ScorePopup.LIFETIME * FRAMES_PER_SECOND / 2.0) + SETTLE_FRAMES)
	ok(not is_instance_valid(popup), "freed after its life")


func test_splat_follows_its_human_and_clears_on_relocation() -> void:
	var hit := await _drop_on(0.0, Human.Protection.NONE)
	var run: Run = added[0]
	var human := Human.from_hit(hit)
	var splat: Splat = tree.get_nodes_in_group(Splat.GROUP)[0]
	var before := splat.global_position
	human.position += Vector3(5, 0, 0)
	near(splat.global_position, before + Vector3(5, 0, 0), 0.001, "the Splat moved with the Human")
	run.humans.relocated.emit(human)
	await step(2)
	eq(tree.get_nodes_in_group(Splat.GROUP).size(), 0, "Splat cleared on relocation")
	ok(not is_instance_valid(splat), "Splat freed")


func test_splat_cap_counts_splats_on_humans() -> void:
	var run := await Fixtures.start_run(self)
	var human := Fixtures.keep_humans(run, 1)[0]
	for i in Splat.MAX_SPLATS:
		Splat.place(human, Vector3(i, 0, 0), Vector3.UP)
	Splat.place(run, Vector3.ZERO, Vector3.UP)
	eq(tree.get_nodes_in_group(Splat.GROUP).size(), Splat.MAX_SPLATS, "still capped")
	eq(human.get_children().filter(func(child: Node) -> bool: return child is Splat).size(), Splat.MAX_SPLATS - 1, "the oldest, on the Human, went")


func test_torso_hit_gives_a_white_popup() -> void:
	await _drop_on(0.5, Human.Protection.NONE)
	var popups := tree.get_nodes_in_group(ScorePopup.GROUP)
	eq(popups.size(), 1, "one popup")
	if popups.size() == 1:
		var popup: ScorePopup = popups[0]
		eq(popup.text, "TORSO +50", "zone and points")
		eq(Color(popup.modulate.r, popup.modulate.g, popup.modulate.b), ScorePopup.BODY_COLOR, "white")


func test_surface_of_projects_onto_the_zone() -> void:
	var human := add(Human.new()) as Human
	var inside_head := human.surface_of(Human.Zone.HEAD, Vector3(0, Human.HEAD_CENTER_Y, 0.1))
	near(inside_head.position, Vector3(0, Human.HEAD_CENTER_Y, Human.HEAD_RADIUS), 0.001, "pushed out to the head sphere")
	near(inside_head.normal, Vector3.BACK, 0.001, "head normal points out")
	var inside_torso := human.surface_of(Human.Zone.TORSO, Vector3(0.5, Human.TORSO_CENTER_Y, 0.0))
	near(inside_torso.position, Vector3(Human.TORSO_SIZE.x / 2.0, Human.TORSO_CENTER_Y, 0.0), 0.001, "pushed out to the torso side")
	near(inside_torso.normal, Vector3.RIGHT, 0.001, "torso side normal")
	var on_top := human.surface_of(Human.Zone.LEGS, Vector3(0.1, Human.LEGS_CENTER_Y + Human.LEGS_SIZE.y / 2.0, 0.1))
	near(on_top.normal, Vector3.UP, 0.001, "legs top normal")
	human.dress(Human.Protection.HAT)
	near(human.surface_of(Human.Zone.HEAD, Vector3(0, Human.HEAD_CENTER_Y, 0.1)).position.z, Human.HAT_HEAD_RADIUS, 0.001, "a hat shrinks the surface")


## The lowest and highest heights (metres, along `normal`) of any part of `splat` over the surface at `point`.
func _heights(splat: Splat, point: Vector3, normal: Vector3) -> Vector2:
	var low := INF
	var high := -INF
	for node in splat.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = node.mesh.get_aabb()
		for corner in 8:
			var height: float = (node.global_transform * box.get_endpoint(corner) - point).dot(normal)
			low = minf(low, height)
			high = maxf(high, height)
	return Vector2(low, high)


func test_blob_hugs_the_surface() -> void:
	var parent: Node3D = add(Node3D.new())
	for normal in [Vector3.UP, Vector3.RIGHT, Vector3(0.6, 0.8, 0).normalized(), Vector3.DOWN]:
		for i in BLOB_TRIES:
			var point := Vector3(1, 2, 3)
			var splat := Splat.place_blob(parent, point, normal)
			var heights := _heights(splat, point, normal)
			ok(heights.y <= MAX_BLOB_HEIGHT + 0.001, "no part above %s m, got %s on %s" % [MAX_BLOB_HEIGHT, heights.y, normal])
			ok(heights.y >= MIN_BLOB_HEIGHT, "still visible, top at %s on %s" % [heights.y, normal])
			ok(heights.x < 0.0, "sunk into the surface, bottom at %s on %s" % [heights.x, normal])
			splat.free()


func test_blob_is_two_tone_with_a_drip_on_sides() -> void:
	var parent: Node3D = add(Node3D.new())
	var top := Splat.place_blob(parent, Vector3.ZERO, Vector3.UP)
	var colors := {}
	for node in top.find_children("*", "MeshInstance3D", true, false):
		colors[(node.mesh.material as StandardMaterial3D).albedo_color] = true
	ok(colors.size() >= 2, "an outer and a core colour, got %d" % colors.size())
	ok(top.get_node_or_null("Drip") == null, "no drip on a top face")
	var side := Splat.place_blob(parent, Vector3.ZERO, Vector3.RIGHT)
	var drip: MeshInstance3D = side.get_node_or_null("Drip")
	ok(drip != null, "a drip on a side face")
	if drip != null:
		var low := drip.global_transform * drip.mesh.get_aabb().get_center()
		ok(low.y < -0.03, "the drip runs down, centre y %s" % low.y)


func test_hit_leaves_a_blob_on_the_zone() -> void:
	var hit := await _drop_on(0.0, Human.Protection.NONE)
	var human := Human.from_hit(hit)
	var splat: Splat = tree.get_nodes_in_group(Splat.GROUP)[0]
	var centre := human.global_position + Vector3(0, Human.HEAD_CENTER_Y, 0)
	near(splat.global_position.distance_to(centre), Human.HEAD_RADIUS, 0.001, "on the head surface")
	ok(splat.global_basis.y.dot((splat.global_position - centre).normalized()) > 0.99, "lying along the sphere normal")


func test_hit_flinches_the_human() -> void:
	var human := add(Human.new()) as Human
	var visual: Node3D = human.get_node("Visual")
	human.react()
	var squashed := false
	var highest := 0.0
	var tilted := 0.0
	for frame in Human.REACT_FRAMES + SETTLE_FRAMES:
		await step(1)
		squashed = squashed or visual.scale.y < 0.9
		highest = maxf(highest, visual.position.y)
		tilted = maxf(tilted, absf(visual.rotation.z))
	ok(squashed, "squashed")
	ok(highest >= MIN_HOP, "hopped, highest %s" % highest)
	ok(tilted >= MIN_TILT, "shook side to side, tilt %s" % tilted)
	eq(visual.scale, Vector3.ONE, "scale back to normal")
	near(visual.position.y, 0.0, 0.001, "back on the ground")
	near(visual.rotation.z, 0.0, 0.001, "upright again")


func _walker() -> Human:
	var human := add(Human.new()) as Human
	human.walk(PackedVector2Array([Vector2(0, 0), Vector2(100, 0)]), 10.0)
	human.speed = 1.4
	return human


func test_hit_stops_the_human_for_a_while() -> void:
	var human := _walker()
	await step(2)
	ok(human.velocity.length() > 1.0, "walking")
	human.react()
	eq(human.velocity, Vector3.ZERO, "velocity reads zero at once")
	var stopped_at := human.position
	await step(int(Human.HIT_PAUSE * FRAMES_PER_SECOND) - SETTLE_FRAMES)
	eq(human.velocity, Vector3.ZERO, "still zero")
	eq(human.position, stopped_at, "has not moved")
	ok(human.is_stopped(), "stopped")
	await step(SETTLE_FRAMES * 2)
	ok(not human.is_stopped(), "walking again")
	ok(human.velocity.length() > 1.0, "velocity is back")
	ok(human.position.x > stopped_at.x, "moving on")


func test_a_second_hit_restarts_the_pause() -> void:
	var human := _walker()
	human.react()
	await step(int(Human.HIT_PAUSE * FRAMES_PER_SECOND * 0.6))
	human.react()
	await step(int(Human.HIT_PAUSE * FRAMES_PER_SECOND * 0.6))
	ok(human.is_stopped(), "still stopped 1.2 x the pause after the first hit")
	await step(int(Human.HIT_PAUSE * FRAMES_PER_SECOND * 0.6))
	ok(not human.is_stopped(), "walking after the second pause ran out")


func test_a_stopped_human_still_relocates() -> void:
	var run := await Fixtures.start_run(self, 1, Difficulty.easy(), _map_with([through_path]))
	run.gull.set_physics_process(false)
	var human := Fixtures.keep_humans(run, 1)[0]
	human.react()
	ok(human.is_stopped(), "stopped")
	var moved := [0]
	run.humans.relocated.connect(func(_human: Human) -> void: moved[0] += 1)
	run.gull.global_position = Vector3(RELOCATION_GULL_X, 30, through_path[0].y)
	await step(SETTLE_FRAMES)
	eq(moved[0], 1, "relocated while stopped")
	ok(not human.is_stopped(), "a relocated Human walks")


func test_locked_poop_hits_a_stopped_human() -> void:
	var run := await Fixtures.start_run(self)
	run.wind = Wind.steady(Vector3.ZERO)
	run.gull.global_position = WALKING_GULL
	var human := Fixtures.keep_humans(run, 1)[0]
	human.walk(walking_path, WALKING_START)
	var hits: Array[Dictionary] = []
	run.poop_landed.connect(func(hit: Dictionary) -> void: hits.append(hit))
	await step(FLY_FRAMES)
	human.react()
	Input.action_press("lock_on")
	Input.action_press("drop_poop")
	await step(LOCK_SETTLE_FRAMES)
	Input.action_release("drop_poop")
	await step(FALL_FRAMES)
	Input.action_release("lock_on")
	eq(hits.size(), 1, "one Poop landed")
	if hits.size() == 1:
		eq(Human.from_hit(hits[0]), human, "aimed at where the stopped Human stands, not ahead of it")


func test_hit_puffs_and_the_human_speaks() -> void:
	var run := await Fixtures.start_run(self)
	var human := Fixtures.keep_humans(run, 1)[0]
	human.speed = 0.0
	human.position = ZONE_SPOT
	run.wind = Wind.steady(Vector3.ZERO)
	var seen := {}
	run.poop_landed.connect(func(_hit: Dictionary) -> void:
		seen.puffs = tree.get_nodes_in_group(HitPuff.GROUP).size()
		seen.rings = tree.get_nodes_in_group(HitRing.GROUP).size()
		seen.bubbles = human.get_children().filter(func(child: Node) -> bool: return child is SpeechBubble))
	run.spawn_poop(ZONE_SPOT + Vector3(0, DROP_HEIGHT, 0), Vector3.ZERO)
	for frame in DROP_FRAMES:
		if seen.has("puffs"):
			break
		await step(1)
	await step(SETTLE_FRAMES / 20)
	ok(human.get_node("Visual").scale.y < 1.0 and human.is_stopped(), "the Human flinched and stopped when hit")
	eq(seen.get("puffs"), 1, "one puff")
	eq(seen.get("rings"), 1, "one hit ring")
	var bubbles: Array = seen.get("bubbles", [])
	eq(bubbles.size(), 1, "one speech bubble on the Human")
	if bubbles.size() == 1:
		ok(SpeechBubble.LINES.has(bubbles[0].text), "says one of its lines")
		ok(bubbles[0].fixed_size and bubbles[0].no_depth_test, "readable from the air")
	await step(int(maxf(HitPuff.LIFETIME, SpeechBubble.LIFETIME) * FRAMES_PER_SECOND) + SETTLE_FRAMES)
	eq(tree.get_nodes_in_group(HitPuff.GROUP).size(), 0, "the puff cleans itself up")
	eq(human.get_children().filter(func(child: Node) -> bool: return child is SpeechBubble).size(), 0, "the bubble too")


func test_puff_is_a_one_shot_of_cpu_particles() -> void:
	var parent: Node3D = add(Node3D.new())
	var puff := HitPuff.burst(parent, Vector3(1, 2, 3), Vector3.UP)
	ok(puff is CPUParticles3D and puff.one_shot and puff.emitting, "one-shot CPU particles, emitting")
	near(puff.global_position, Vector3(1, 2, 3), 0.001, "at the hit point")


func test_hud_pulses_when_score_and_combo_grow() -> void:
	var run := await Fixtures.start_run(self)
	var hud: Hud = run.get_node("Hud")
	var score: Label = hud.get_node("%Score")
	var combo: Label = hud.get_node("%Combo")
	run.scorekeeper.hit(Human.Zone.HEAD, Human.Protection.NONE)
	hud.refresh(run)
	await step(2)
	ok(score.scale.x > 1.0, "Score pulsed, %s" % score.scale)
	ok(combo.scale.x > 1.0, "Combo pulsed, %s" % combo.scale)
	await step(SETTLE_FRAMES)
	eq(score.scale, Vector2.ONE, "Score settled")
	hud.refresh(run)
	await step(2)
	eq(score.scale, Vector2.ONE, "no pulse when nothing grew")


func test_hit_flashes_a_ring_at_the_feet() -> void:
	var parent: Node3D = add(Node3D.new())
	var ring := HitRing.flash(parent, Vector3(4, 0, 5))
	ok(ring.is_in_group(HitRing.GROUP), "in its group")
	near(ring.global_position.x, 4.0, 0.001, "at the feet")
	ok(ring.global_position.y > 0.17, "clear of the sidewalk mesh, y %s" % ring.global_position.y)
	var material := ring.material_override as StandardMaterial3D
	eq(material.shading_mode, BaseMaterial3D.SHADING_MODE_UNSHADED, "unshaded")
	var start_scale := ring.scale.x
	await step(int(HitRing.LIFETIME * FRAMES_PER_SECOND / 2.0))
	ok(ring.scale.x > start_scale * 1.5, "expanding, %s" % ring.scale.x)
	ok(material.albedo_color.a < 1.0, "fading")
	await step(int(HitRing.LIFETIME * FRAMES_PER_SECOND / 2.0) + SETTLE_FRAMES)
	ok(not is_instance_valid(ring), "gone")
