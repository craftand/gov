class_name Wind
extends RefCounted
## A random horizontal force that drifts between targets. Uses its own random generator.

const MAX_STRENGTH := 8.0
## Metres per second the current moves toward the target, per second.
const ACCELERATION := 2.0
const MIN_RETARGET_SECONDS := 6.0
const MAX_RETARGET_SECONDS := 12.0

var current := Vector3.ZERO

var _rng := RandomNumberGenerator.new()
var _target := Vector3.ZERO
var _seconds_left := 0.0
var _steady := false


func _init(wind_seed: int) -> void:
	_rng.seed = wind_seed
	_pick_target()


## A Wind that never changes.
static func steady(value: Vector3) -> Wind:
	var wind := Wind.new(0)
	wind.current = value
	wind._steady = true
	return wind


func advance(delta: float) -> void:
	if _steady:
		return
	_seconds_left -= delta
	if _seconds_left <= 0.0:
		_pick_target()
	current = current.move_toward(_target, ACCELERATION * delta)


func _pick_target() -> void:
	var angle := _rng.randf_range(0.0, TAU)
	_target = Vector3(cos(angle), 0.0, sin(angle)) * _rng.randf_range(0.0, MAX_STRENGTH)
	_seconds_left = _rng.randf_range(MIN_RETARGET_SECONDS, MAX_RETARGET_SECONDS)
