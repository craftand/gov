class_name Scoring
extends RefCounted
## The score table: points per Hit Zone, reduced by Protection, times the Combo multiplier.

const HEAD_POINTS := 100
const TORSO_POINTS := 50
const LEGS_POINTS := 25
## What a hat leaves of a head Hit and a coat of a torso Hit.
const HATTED_HEAD_POINTS := 20
const COATED_TORSO_POINTS := 10
## The multiplier rises by 1 every this many Hits, up to `MAX_MULTIPLIER`.
const HITS_PER_STEP := 3
const MAX_MULTIPLIER := 5


## The score multiplier at `combo` consecutive Hits.
@warning_ignore("integer_division")
static func multiplier(combo: int) -> int:
	return clampi(1 + maxi(combo - 1, 0) / HITS_PER_STEP, 1, MAX_MULTIPLIER)


## Points for a Hit on `zone` of a Human wearing `protection`; `combo` counts this Hit.
static func points(zone: Human.Zone, protection: int, combo: int) -> int:
	var base := LEGS_POINTS
	match zone:
		Human.Zone.HEAD:
			base = HATTED_HEAD_POINTS if protection & Human.Protection.HAT != 0 else HEAD_POINTS
		Human.Zone.TORSO:
			base = COATED_TORSO_POINTS if protection & Human.Protection.COAT != 0 else TORSO_POINTS
	return base * multiplier(combo)
