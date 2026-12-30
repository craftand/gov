extends TestCase

const NONE := Human.Protection.NONE
const HAT := Human.Protection.HAT
const COAT := Human.Protection.COAT


func _points(zone: Human.Zone, protection: int, combo := 1) -> int:
	return Scoring.points(zone, protection, combo)


func test_zone_points() -> void:
	eq(_points(Human.Zone.HEAD, NONE), 100, "head")
	eq(_points(Human.Zone.TORSO, NONE), 50, "torso")
	eq(_points(Human.Zone.LEGS, NONE), 25, "legs")


func test_protection_points() -> void:
	eq(_points(Human.Zone.HEAD, HAT), 20, "hat head")
	eq(_points(Human.Zone.TORSO, HAT), 50, "hat torso")
	eq(_points(Human.Zone.TORSO, COAT), 10, "coat torso")
	eq(_points(Human.Zone.HEAD, COAT), 100, "coat head")
	eq(_points(Human.Zone.LEGS, COAT), 25, "coat legs")
	eq(_points(Human.Zone.HEAD, HAT | COAT), 20, "both head")
	eq(_points(Human.Zone.TORSO, HAT | COAT), 10, "both torso")


func test_multiplier() -> void:
	eq(Scoring.multiplier(1), 1, "combo 1")
	eq(Scoring.multiplier(3), 1, "combo 3")
	eq(Scoring.multiplier(4), 2, "combo 4")
	eq(Scoring.multiplier(7), 3, "combo 7")
	eq(Scoring.multiplier(13), 5, "combo 13")
	eq(Scoring.multiplier(100), 5, "combo 100")


func test_combo_points() -> void:
	eq(_points(Human.Zone.HEAD, NONE, 4), 200, "head at combo 4")


func test_combo_builds() -> void:
	var keeper := Scorekeeper.new()
	for i in 4:
		keeper.hit(Human.Zone.HEAD, NONE)
	eq(keeper.score, 500, "score")
	eq(keeper.combo, 4, "combo")
	eq(keeper.best_combo, 4, "best combo")


func test_hit_returns_points_earned() -> void:
	var keeper := Scorekeeper.new()
	eq(keeper.hit(Human.Zone.TORSO, NONE), 50, "first")
	eq(keeper.hit(Human.Zone.LEGS, COAT), 25, "second")


func test_one_miss_keeps_combo() -> void:
	var keeper := Scorekeeper.new()
	keeper.hit(Human.Zone.HEAD, NONE)
	keeper.miss()
	keeper.hit(Human.Zone.HEAD, NONE)
	eq(keeper.combo, 2, "combo")


func test_two_misses_reset_combo() -> void:
	var keeper := Scorekeeper.new()
	for i in 3:
		keeper.hit(Human.Zone.HEAD, NONE)
	keeper.miss()
	keeper.miss()
	eq(keeper.combo, 0, "combo")
	eq(keeper.best_combo, 3, "best combo")
	eq(keeper.score, 300, "score unchanged")


func test_hit_ends_a_miss_streak() -> void:
	var keeper := Scorekeeper.new()
	keeper.hit(Human.Zone.HEAD, NONE)
	keeper.miss()
	keeper.hit(Human.Zone.HEAD, NONE)
	keeper.miss()
	eq(keeper.combo, 2, "combo")
