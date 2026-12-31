extends TestCase

const FRAMES_PER_SECOND := 60
const SOAK_FRAMES := 300
const QUIET_FRAMES := 600
## Leaves the Gull where the Run put it.
const KEEP_GULL := Vector3.INF
const GULL_SPOT := Vector3(0, 25, 0)
const HUMAN_SPOT := Vector3(0, 0, 10)
const HIGH_GULL := Vector3(0, 45, 0)
const FAR_GULL := Vector3(60, 25, 10)
const BUILDING_HUMAN := Vector3(45, 0, 35)
const BUILDING_GULL := Vector3(20, 6, 35)
const MOVING_GULL := Vector3(-20, 25, 10)
const FLY_SPEED := 14.0
const EXPIRY_SLACK := 5
const BIG_HP := 1000
const ACCURACY_SECONDS := 60
const KNOCKOUT_SOAKS := 7
const MIN_SQUIRTERS := 5
const MAX_SQUIRTERS := 30
const MIN_ROLL := 0.2
const MIN_SWAY := 0.5
const START_HEIGHT := 30.0
const RELOCATION_GULL := Vector3(400, 30, 35)
const BIG_BOUNDS := Rect2(-500, -500, 1000, 1000)
const LONG_PATH_Z := 35.0


## A Run with a still Gull in steady zero Wind and one armed Human who stands still at `human_spot`.
func _setup(spread: float, gull_spot := GULL_SPOT, human_spot := HUMAN_SPOT, map: MapData = null, difficulty := Difficulty.easy()) -> Run:
	var run := await Fixtures.start_run(self, 1, difficulty, map)
	run.wind = Wind.steady(Vector3.ZERO)
	run.gull.forward_speed = 0.0
	Fixtures.disarm_all(run)
	var human := Fixtures.keep_humans(run, 1)[0]
	human.speed = 0.0
	human.position = human_spot
	var squirter := run.humans.arm(human)
	squirter.spread_deg = spread
	squirter.rng.seed = 1
	if gull_spot != KEEP_GULL:
		run.gull.position = gull_spot
	return run


func _soaked_within(run: Run, frames: int) -> bool:
	for i in frames:
		await step(1)
		if run.gull.hp < run.gull.max_hp:
			return true
	return false


func test_squirter_soaks_the_gull() -> void:
	var run := await _setup(0.0)
	var wobbled := [false]
	run.gull.hp_changed.connect(func(_hp: int) -> void: wobbled[0] = run.gull.wobble > 0.0)
	ok(await _soaked_within(run, SOAK_FRAMES), "soaked")
	ok(run.gull.hp < 5, "hp dropped")
	ok(wobbled[0], "wobble was above 0")


func test_no_safe_height() -> void:
	var run := await _setup(0.0, KEEP_GULL)
	eq(run.gull.position.y, START_HEIGHT, "start height")
	ok(await _soaked_within(run, SOAK_FRAMES), "soaked at the start height")
	var high := await _setup(0.0, HIGH_GULL)
	ok(await _soaked_within(high, SOAK_FRAMES), "soaked at the ceiling")


func test_squirter_out_of_range() -> void:
	var run := await _setup(0.0, FAR_GULL)
	ok(not await _soaked_within(run, QUIET_FRAMES), "out of range is dry")
	eq(run.gull.hp, 5, "hp")


func test_building_blocks_water() -> void:
	var run := await _setup(0.0, BUILDING_GULL, BUILDING_HUMAN)
	var fired := false
	for i in QUIET_FRAMES:
		await step(1)
		fired = fired or run.get_tree().get_nodes_in_group(WaterShot.GROUP).size() > 0
	ok(not fired, "no shot is fired without a clear line")
	eq(run.gull.hp, 5, "hp")


func test_gull_is_knocked_out_once() -> void:
	var run := await _setup(0.0, FAR_GULL)
	var knocked := [0]
	run.gull.knocked_out.connect(func() -> void: knocked[0] += 1)
	for i in KNOCKOUT_SOAKS:
		run.gull.wobble = 0.0
		run.gull.soak()
	eq(run.gull.hp, 0, "hp")
	eq(knocked[0], 1, "knocked out once")


func test_no_damage_during_a_wobble() -> void:
	var run := await _setup(0.0, FAR_GULL)
	run.gull.soak()
	run.gull.soak()
	eq(run.gull.hp, 4, "one HP lost")
	eq(run.gull.wobble, 1.0, "wobble")


func test_wobble_runs_out() -> void:
	var run := await _setup(0.0, FAR_GULL)
	run.gull.soak()
	await step(FRAMES_PER_SECOND + 5)
	eq(run.gull.wobble, 0.0, "wobble over")
	run.gull.soak()
	eq(run.gull.hp, 3, "soaked again after the wobble")


func test_soak_shakes_and_sways_the_gull() -> void:
	var run := await _setup(0.0, FAR_GULL)
	var visual: Node3D = run.gull.get_node("Visual")
	var start_x := run.gull.position.x
	run.gull.soak()
	var roll := 0.0
	var sway := 0.0
	for i in FRAMES_PER_SECOND:
		await step(1)
		roll = maxf(roll, absf(visual.rotation.z))
		sway = maxf(sway, absf(run.gull.position.x - start_x))
	ok(roll > MIN_ROLL, "visible roll %s" % roll)
	ok(sway > MIN_SWAY, "visible sway %s" % sway)


func test_a_dry_gull_does_not_roll_or_sway() -> void:
	var run := await _setup(0.0, FAR_GULL)
	var visual: Node3D = run.gull.get_node("Visual")
	var start := run.gull.position
	await step(FRAMES_PER_SECOND)
	near(visual.rotation.z, 0.0, 0.001, "no roll")
	near(run.gull.position, start, 0.01, "no drift")


func test_hard_squirters_hit_more() -> void:
	var easy := await _hits(Difficulty.easy())
	var hard := await _hits(Difficulty.hard())
	ok(hard > easy, "Hard hits %d, Easy hits %d" % [hard, easy])
	ok(hard > 0, "Hard hits at all")


func _hits(difficulty: Difficulty) -> int:
	var run := await _setup(difficulty.squirter_spread_deg)
	run.gull.max_hp = BIG_HP
	run.gull.hp = BIG_HP
	await step(ACCURACY_SECONDS * FRAMES_PER_SECOND)
	return BIG_HP - run.gull.hp


func test_difficulty_spreads() -> void:
	eq(Difficulty.easy().squirter_spread_deg, 8.0, "Easy")
	eq(Difficulty.normal().squirter_spread_deg, 4.0, "Normal")
	eq(Difficulty.hard().squirter_spread_deg, 1.0, "Hard")


func test_some_humans_have_squirters() -> void:
	var run := await Fixtures.start_run(self)
	var armed := 0
	for human in run.humans.humans:
		if human.squirter != null:
			armed += 1
	eq(run.humans.humans.size(), 60, "crowd")
	ok(armed >= MIN_SQUIRTERS and armed <= MAX_SQUIRTERS, "armed Humans: %d" % armed)


func test_run_gives_squirters_the_difficulty_spread() -> void:
	var run := await Fixtures.start_run(self, 1, Difficulty.hard())
	for human in run.humans.humans:
		if human.squirter != null:
			eq(human.squirter.spread_deg, 1.0, "spread")
			return
	ok(false, "no squirter to look at")


func test_squirter_has_a_blaster_that_follows_the_human() -> void:
	var run := await _setup(0.0, FAR_GULL)
	var human: Human = run.humans.humans[0]
	var boxes := 0
	for node in human.squirter.find_children("*", "MeshInstance3D", true, false):
		if node.mesh is BoxMesh:
			boxes += 1
	ok(boxes >= 3, "blaster is made of boxes")
	human.position = Vector3(5, 0, 20)
	near(human.squirter.global_position, human.global_position, 0.001, "blaster moves with the Human")


func test_shots_are_bright_blue_stretched_spheres() -> void:
	var run := await _setup(0.0)
	var shot: WaterShot
	for i in SOAK_FRAMES:
		await step(1)
		for child in run.humans.humans[0].squirter.get_children():
			if child is WaterShot:
				shot = child
		if shot != null:
			break
	ok(shot != null, "a shot was fired")
	if shot == null:
		return
	var look: MeshInstance3D = shot.find_children("*", "MeshInstance3D", true, false)[0]
	ok(look.mesh is SphereMesh, "sphere")
	ok(look.scale.z > look.scale.x * 2.0, "the look is stretched along the flight")
	eq(shot.scale, Vector3.ONE, "the shot itself is not scaled")
	var material := look.mesh.material as StandardMaterial3D
	ok(material.albedo_color.b > 0.8 and material.albedo_color.r < 0.5, "bright blue")


func test_relocating_a_human_frees_its_shots() -> void:
	var map := Fixtures.small_map()
	map.bounds = BIG_BOUNDS
	map.sidewalks = [PackedVector2Array([Vector2(-300, LONG_PATH_Z), Vector2(600, LONG_PATH_Z)])]
	var run := await _setup(0.0, Vector3(0, 25, 0), HUMAN_SPOT, map)
	var squirter := run.humans.humans[0].squirter
	var in_flight := 0
	for i in SOAK_FRAMES:
		await step(1)
		in_flight = _shots_of(squirter)
		if in_flight > 0:
			break
	ok(in_flight > 0, "a shot is in flight")
	var shot: WaterShot
	for child in squirter.get_children():
		if child is WaterShot:
			shot = child
	var moved := [0]
	run.humans.relocated.connect(func(_human: Human) -> void: moved[0] += 1)
	run.gull.global_position = RELOCATION_GULL
	await step(5)
	eq(moved[0], 1, "relocated")
	ok(not is_instance_valid(shot), "the shot was freed")
	eq(_shots_of(squirter), 0, "no shots left behind")
	eq(run.get_tree().get_nodes_in_group(WaterShot.GROUP).size(), 0, "no orphan shots anywhere")


func _shots_of(squirter: Squirter) -> int:
	var count := 0
	for child in squirter.get_children():
		if child is WaterShot:
			count += 1
	return count


func test_hearts_text() -> void:
	eq(Hud.hearts_text(5, 5), "♥♥♥♥♥", "full")
	eq(Hud.hearts_text(3, 5), "♥♥♥♡♡", "three")
	eq(Hud.hearts_text(0, 5), "♡♡♡♡♡", "empty")


func test_hud_shows_hp() -> void:
	var run := await _setup(0.0, FAR_GULL)
	var label: Label = run.get_node("Hud").get_node("%Hp")
	eq(label.text, "♥♥♥♥♥", "full at the start")
	run.gull.soak()
	eq(label.text, "♥♥♥♥♡", "one lost")


func test_soak_does_not_break_wind_drift() -> void:
	var run := await _setup(0.0, FAR_GULL)
	run.wind = Wind.steady(Vector3(8, 0, 0))
	await step(FRAMES_PER_SECOND)
	near(run.gull.position.x - FAR_GULL.x, 8.0 * Gull.WIND_PUSH, 0.5, "drifts with the Wind when dry")


func test_squirters_lead_a_moving_gull() -> void:
	var run := await _setup(0.0, MOVING_GULL)
	run.gull.forward_speed = FLY_SPEED
	run.gull.rotation.y = deg_to_rad(-90.0)
	ok(await _soaked_within(run, SOAK_FRAMES), "a flying Gull is hit")


func test_a_missed_shot_expires() -> void:
	var run := await _setup(0.0, FAR_GULL)
	var shot := WaterShot.new()
	run.humans.humans[0].squirter.add_child(shot)
	shot.fire(Vector3(0, 100, 0), Vector3.UP * 5.0)
	await step(int(WaterShot.LIFETIME * FRAMES_PER_SECOND * 0.5))
	ok(is_instance_valid(shot), "still flying at half its lifetime")
	await step(int(WaterShot.LIFETIME * FRAMES_PER_SECOND * 0.5) + EXPIRY_SLACK)
	ok(not is_instance_valid(shot), "freed after its lifetime")


func test_the_panel_flashes_when_soaked() -> void:
	var run := await _setup(0.0, FAR_GULL)
	var panel: Control = run.get_node("Hud").get_node("Panel")
	eq(panel.modulate, Color.WHITE, "white at first")
	run.gull.soak()
	ok(panel.modulate != Color.WHITE, "flashing")
	await step(int(Hud.FLASH_TIME * FRAMES_PER_SECOND) + EXPIRY_SLACK)
	near(panel.modulate.g, 1.0, 0.01, "back to white")


func test_squirters_wait_for_the_run_to_start() -> void:
	var map := Fixtures.small_map()
	var spawner: HumanSpawner = add(HumanSpawner.new())
	var gull: Gull = add(load("res://gull/gull.tscn").instantiate())
	gull.set_physics_process(false)
	await spawner.begin(map, 1, gull)
	var armed: Array[Human] = []
	for human in spawner.humans:
		if human.squirter != null:
			armed.append(human)
	ok(not armed.is_empty(), "some Humans are armed")
	var fired := false
	for i in SOAK_FRAMES:
		await step(1)
		fired = fired or get_shots() > 0
	ok(not fired, "no shot before the Run has started")
	spawner.enable_squirters()
	for i in SOAK_FRAMES:
		await step(1)
		fired = fired or get_shots() > 0
	ok(fired, "shots after the Run has started")


func get_shots() -> int:
	return tree.get_nodes_in_group(WaterShot.GROUP).size()


func test_begin_gives_the_gull_full_hp() -> void:
	var run := await _setup(0.0, FAR_GULL)
	run.gull.soak()
	eq(run.gull.hp, 4, "soaked")
	await run.begin(Fixtures.small_map(), 1)
	eq(run.gull.hp, run.gull.max_hp, "full again")
	eq(run.gull.wobble, 0.0, "no wobble")


func test_hp_follows_max_hp_set_before_the_scene_is_ready() -> void:
	var gull: Gull = load("res://gull/gull.tscn").instantiate()
	gull.max_hp = 3
	add(gull)
	eq(gull.hp, 3, "hp")
