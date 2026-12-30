extends TestCase

const FRAMES_PER_SECOND := 60
const DROP_HEIGHT := 10.0
## Long enough for a Poop to fall `DROP_HEIGHT` and land.
const DROP_FRAMES := 90
## Where the Hit Zone tests stand a Human: off the sidewalks and away from the building.
const ZONE_SPOT := Vector3(0, 0, 60)
const WALK_SECONDS := 60
const SIDEWALK_TOLERANCE := 0.1
const SIDEWALK_HALF_LENGTH := 50.0
const MIN_MOVED := 1.0
const HUMAN_COUNT := 60
const FAR_GULL := Vector3(-800, 30, 0)
const NEAR_RANGE := 220.0
const MIN_NEAR := 30
const SETTLE_FRAMES := 60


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
