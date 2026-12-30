extends TestCase

const TOLERANCE := 0.01
const HIT_TOLERANCE := 0.2
const START := Vector3(0, 50, 0)
const ROOF_HEIGHT := 37.5
const GROUND_SIZE := Vector3(400, 1, 400)
const MASK := 1


func test_falls_faster_than_real_gravity() -> void:
	near(Ballistics.fall_time(50.0), 2.0, TOLERANCE, "50 m takes 2 s")
	ok(Ballistics.fall_time(50.0) < sqrt(2.0 * 50.0 / 9.81), "quicker than real gravity")


func test_landing_without_wind() -> void:
	near(Ballistics.landing_point(START, Vector3(0, 0, -10), Vector3.ZERO), Vector3(0, 0, -20), TOLERANCE, "landing")


func test_wind_bends_landing() -> void:
	near(Ballistics.landing_point(START, Vector3(0, 0, -10), Vector3(5, 0, 0)), Vector3(6, 0, -20), TOLERANCE, "landing with wind")


func test_landing_on_a_roof() -> void:
	near(Ballistics.landing_point(START, Vector3(0, 0, -10), Vector3.ZERO, ROOF_HEIGHT), Vector3(0, ROOF_HEIGHT, -10), TOLERANCE, "roof landing")


func test_launch_reaches_target() -> void:
	near(Ballistics.launch_velocity(START, Vector3(10, 0, -20), Vector3(0, 0, -10)), Vector3(5, 0, -10), TOLERANCE, "launch velocity")


func test_launch_is_limited() -> void:
	near(Ballistics.launch_velocity(START, Vector3(100, 0, -20), Vector3(0, 0, -10)), Vector3(15, 0, -10), TOLERANCE, "limited launch")


func test_launch_at_or_below_target_height() -> void:
	var velocity := Ballistics.launch_velocity(Vector3.ZERO, Vector3(0, 2, 0), Vector3.ZERO)
	ok(is_finite(velocity.x) and is_finite(velocity.y) and is_finite(velocity.z), "finite, got %s" % velocity)


func test_first_hit_matches_landing() -> void:
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = GROUND_SIZE
	ground.add_child(shape)
	ground.position.y = -GROUND_SIZE.y / 2.0
	add(ground)
	await step(2)
	var space := tree.root.world_3d.direct_space_state
	var wind := Vector3(5, 0, 0)
	var velocity := Vector3(0, 0, -10)
	var hit := Ballistics.first_hit(space, START, velocity, wind, MASK)
	ok(not hit.is_empty(), "hit the ground")
	if not hit.is_empty():
		near(hit.position, Ballistics.landing_point(START, velocity, wind), HIT_TOLERANCE, "hit matches landing")
	ok(Ballistics.first_hit(space, START + Vector3(0, 0, 1000), velocity, wind, MASK).is_empty(), "no hit off the ground")
