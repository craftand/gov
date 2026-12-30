extends TestCase

const FRAMES_PER_SECOND := 60
const DROP_HEIGHT := 10.0
## Long enough for a Poop to fall `DROP_HEIGHT` and land.
const DROP_FRAMES := 90
## Long enough for a Poop to fall from the Gull's highest point.
const FALL_FRAMES := 150
## Long enough for a Poop to time out in the air.
const EXPIRE_FRAMES := 660
const POPUP_TOLERANCE := 0.1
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
		eq((popups[0] as ScorePopup).text, "+100", "popup text")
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
	await step(EXPIRE_FRAMES)
	eq(run.scorekeeper.combo, 0, "two expired Poops end the Combo")


func test_combo_label_and_popup_colors() -> void:
	var run := await Fixtures.start_run(self)
	run.scorekeeper.combo = 4
	run.get_node("Hud").refresh(run)
	eq((run.get_node("Hud/%Combo") as Label).text, "Combo 4  x2", "Combo text")
	eq((run.get_node("Hud/%Combo") as Label).visible, true, "Combo shown")
	var white := ScorePopup.show_points(run, Vector3.ZERO, 50)
	eq(white.modulate, ScorePopup.BODY_COLOR, "body popup is white")
	var gold := ScorePopup.show_points(run, Vector3.ZERO, 100, true)
	eq(gold.modulate, ScorePopup.HEAD_COLOR, "head popup is gold")


func test_popup_rises_fades_and_frees_itself() -> void:
	var parent: Node3D = add(Node3D.new())
	var popup := ScorePopup.show_points(parent, Vector3(0, 3, 0), 100)
	ok(popup.is_in_group(ScorePopup.GROUP), "in the popups group")
	eq(popup.billboard, BaseMaterial3D.BILLBOARD_ENABLED, "faces the camera")
	await step(FRAMES_PER_SECOND / 2)
	near(popup.position.y, 3.0 + 0.5 * 2.0, POPUP_TOLERANCE, "half way up a 2 m rise after half a second")
	ok(popup.modulate.a < 1.0 and popup.modulate.a > 0.0, "fading, a %s" % popup.modulate.a)
	await step(FRAMES_PER_SECOND)
	ok(not is_instance_valid(popup), "freed after its second")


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
