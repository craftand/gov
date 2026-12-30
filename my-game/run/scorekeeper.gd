class_name Scorekeeper
extends RefCounted
## The score of one Run: Hits build the Combo and two misses in a row end it.

## Misses in a row that reset the Combo.
const MISSES_TO_RESET := 2

var score := 0
var combo := 0
var best_combo := 0
var _misses := 0


## Counts a Hit and returns the points it earned.
func hit(zone: Human.Zone, protection: int) -> int:
	combo += 1
	best_combo = maxi(best_combo, combo)
	_misses = 0
	var earned := Scoring.points(zone, protection, combo)
	score += earned
	return earned


## Counts a Poop that touched no Human.
func miss() -> void:
	_misses += 1
	if _misses >= MISSES_TO_RESET:
		combo = 0
		_misses = 0
