class_name HumanSpawner
extends Node3D
## Keeps a crowd of Humans walking the sidewalks around the Gull. Uses its own random generator.

## A Human has moved to a new sidewalk because the Gull left it behind.
signal relocated(human: Human)

## Metres between the spots a Human can be put at along a sidewalk.
const POINT_SPACING := 10.0
## A Human farther than this from the Gull is moved.
const RELOCATE_DISTANCE := 220.0
const MIN_SPAWN_DISTANCE := 60.0
const MAX_SPAWN_DISTANCE := 180.0
const RELOCATE_TRIES := 20
const HAT_CHANCE := 0.25
const COAT_CHANCE := 0.25
const MIN_SHIRT_SATURATION := 0.3
const MAX_SHIRT_SATURATION := 0.8
const MIN_SHIRT_VALUE := 0.35
const MAX_SHIRT_VALUE := 0.75
const TROUSERS_SATURATION := 0.3
const TROUSERS_VALUE := 0.3

var humans: Array[Human] = []

var _gull: Gull
var _rng := RandomNumberGenerator.new()
var _paths: Array[PackedVector2Array] = []
## For each spot: its path, how far along it, and where that is on the ground.
var _spot_paths := PackedInt32Array()
var _spot_distances := PackedFloat32Array()
var _spot_points := PackedVector2Array()


## Replaces any crowd with `count` Humans near the Gull; none when the Map has no sidewalk.
func begin(map: MapData, spawn_seed: int, gull: Gull, count := 60) -> void:
	for human in humans:
		human.free()
	humans.clear()
	_gull = gull
	_rng.seed = spawn_seed
	_list_spots(map)
	if _spot_points.is_empty():
		return
	for i in count:
		var human := Human.new()
		var protection := Human.Protection.NONE
		if _rng.randf() < HAT_CHANCE:
			protection |= Human.Protection.HAT
		if _rng.randf() < COAT_CHANCE:
			protection |= Human.Protection.COAT
		var shirt := Color.from_hsv(_rng.randf(), _rng.randf_range(MIN_SHIRT_SATURATION, MAX_SHIRT_SATURATION), _rng.randf_range(MIN_SHIRT_VALUE, MAX_SHIRT_VALUE))
		var trousers := Color.from_hsv(_rng.randf(), TROUSERS_SATURATION, TROUSERS_VALUE)
		human.dress(protection, shirt, trousers)
		add_child(human)
		humans.append(human)
		var spot := _pick_spot()
		_put(human, spot if spot >= 0 else _rng.randi_range(0, _spot_points.size() - 1))


## The Human nearest to `point` on the ground and within `max_distance` of it, or null.
func nearest(point: Vector3, max_distance: float) -> Human:
	var best: Human = null
	var best_distance := max_distance
	var ground := Vector2(point.x, point.z)
	for human in humans:
		var distance := ground.distance_to(Vector2(human.global_position.x, human.global_position.z))
		if distance <= best_distance:
			best = human
			best_distance = distance
	return best


func _physics_process(_delta: float) -> void:
	for human in humans:
		if human.global_position.distance_to(_gull.global_position) > RELOCATE_DISTANCE:
			var spot := _pick_spot()
			if spot >= 0:
				_put(human, spot)
				relocated.emit(human)


## Lists a spot every `POINT_SPACING` metres along every sidewalk, once.
func _list_spots(map: MapData) -> void:
	_paths.clear()
	_spot_paths.clear()
	_spot_distances.clear()
	_spot_points.clear()
	for path in map.sidewalks:
		var segment_start := 0.0
		var next_spot := 0.0
		var listed := false
		for i in range(1, path.size()):
			var segment_end := segment_start + path[i - 1].distance_to(path[i])
			while next_spot < segment_end:
				if not listed:
					_paths.append(path)
					listed = true
				_spot_paths.append(_paths.size() - 1)
				_spot_distances.append(next_spot)
				_spot_points.append(path[i - 1].move_toward(path[i], next_spot - segment_start))
				next_spot += POINT_SPACING
			segment_start = segment_end


## A random spot between `MIN_SPAWN_DISTANCE` and `MAX_SPAWN_DISTANCE` from the Gull, or -1 when `RELOCATE_TRIES` tries find none.
func _pick_spot() -> int:
	for attempt in RELOCATE_TRIES:
		var spot := _rng.randi_range(0, _spot_points.size() - 1)
		var point := Vector3(_spot_points[spot].x, 0.0, _spot_points[spot].y)
		var distance := point.distance_to(_gull.global_position)
		if distance >= MIN_SPAWN_DISTANCE and distance <= MAX_SPAWN_DISTANCE:
			return spot
	return -1


func _put(human: Human, spot: int) -> void:
	human.walk(_paths[_spot_paths[spot]], _spot_distances[spot])

