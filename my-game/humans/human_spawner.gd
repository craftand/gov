class_name HumanSpawner
extends Node3D
## Keeps a crowd of Humans walking the sidewalks around the Gull. Uses its own random generator.
## All distances here and in `Aim` are horizontal: the Gull's height does not count.
##
## Sidewalks are cut into walkable pieces once, at `begin`: a piece ends where a point sampled every
## `SAMPLE_STEP` metres falls inside a building footprint, and pieces shorter than `MIN_PIECE_LENGTH` are dropped.

## A Human has moved to a new sidewalk because the Gull left it behind.
signal relocated(human: Human)

## Metres between the spots a Human can be put at along a sidewalk.
const POINT_SPACING := 10.0
## A Human farther than this from the Gull is moved.
const RELOCATE_DISTANCE := 220.0
const MIN_SPAWN_DISTANCE := 60.0
const MAX_SPAWN_DISTANCE := 180.0
## At `begin` the ring around the Gull widens by this much, up to `MAX_FALLBACK_DISTANCE`, until it holds a spot.
const RING_STEP := 60.0
const MAX_FALLBACK_DISTANCE := 300.0
## Metres between the points of a sidewalk that are checked against the buildings.
const SAMPLE_STEP := 2.0
## Walkable pieces shorter than this are dropped, so no Human shuffles over a few centimetres.
const MIN_PIECE_LENGTH := 10.0
## Side of a square cell of the lookup grids, in metres.
const CELL_SIZE := 64.0
## Seconds of listing work per frame while `begin` is cutting up the sidewalks.
const SLICE_SECONDS := 0.008
## Share of Humans that carry a Squirter.
const SQUIRTER_CHANCE := 0.25
## Mixed into the Run seed so the squirters use their own random numbers and leave the crowd as it was.
const SQUIRTER_SEED_MASK := 0x5155
## Humans in a crowd unless `begin` is told otherwise.
const DEFAULT_COUNT := 60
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
var _squirter_rng := RandomNumberGenerator.new()
var _spread_deg := Squirter.DEFAULT_SPREAD_DEG
## Whether Squirters may fire; off while a Run is still being set up.
var _squirters_on := false
var _paths: Array[PackedVector2Array] = []
## For each spot: its path, how far along it, and where that is on the ground.
var _spot_paths := PackedInt32Array()
var _spot_distances := PackedFloat32Array()
var _spot_points := PackedVector2Array()
## Spot indices by grid cell, so a ring around the Gull is found without looking at every spot.
var _spot_cells := {}
## Building footprints by grid cell, as footprint lists with their bounds.
var _building_cells := {}
var _slice_start := 0


## A coroutine: replaces any crowd with up to `count` Humans near the Gull; none when the Map has no sidewalk in reach.
## A quarter of them get a Squirter whose shots are off by up to `spread_deg` degrees.
func begin(map: MapData, spawn_seed: int, gull: Gull, count := DEFAULT_COUNT, spread_deg := Squirter.DEFAULT_SPREAD_DEG) -> void:
	for human in humans:
		human.free()
	humans.clear()
	_gull = gull
	_rng.seed = spawn_seed
	_squirter_rng.seed = spawn_seed ^ SQUIRTER_SEED_MASK
	_spread_deg = spread_deg
	_squirters_on = false
	await _list_spots(map)
	for i in count:
		var spot := _pick_spot(true)
		if spot < 0:
			break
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
		_put(human, spot)
		if _squirter_rng.randf() < SQUIRTER_CHANCE:
			arm(human)


## Gives `human` (which must be in the tree) a Squirter aimed at the Gull, replacing any it has.
func arm(human: Human) -> Squirter:
	if human.squirter != null:
		human.squirter.free()
	var squirter := Squirter.new()
	squirter.gull = _gull
	squirter.spread_deg = _spread_deg
	squirter.rng.seed = _squirter_rng.randi()
	human.squirter = squirter
	human.add_child(squirter)
	# After add_child, which switches physics on for any script that has a _physics_process.
	squirter.set_physics_process(_squirters_on)
	return squirter


## Lets every Squirter, now and later, fire.
func enable_squirters() -> void:
	_squirters_on = true
	for human in humans:
		if human.squirter != null:
			human.squirter.set_physics_process(true)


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
		if _distance_to_gull(human.global_position) > RELOCATE_DISTANCE:
			var spot := _pick_spot(false)
			if spot >= 0:
				_put(human, spot)
				if human.squirter != null:
					human.squirter.reset()
				relocated.emit(human)


## Cuts every sidewalk into pieces clear of buildings and lists a spot every `POINT_SPACING` metres along each, once.
func _list_spots(map: MapData) -> void:
	_paths.clear()
	_spot_paths.clear()
	_spot_distances.clear()
	_spot_points.clear()
	_spot_cells.clear()
	_index_buildings(map)
	_slice_start = Time.get_ticks_usec()
	for sidewalk in map.sidewalks:
		for piece in _walkable_pieces(sidewalk):
			var piece_length := _length(piece)
			if piece_length < MIN_PIECE_LENGTH:
				continue
			_paths.append(piece)
			var along := 0.0
			var segment := 0
			var segment_start := 0.0
			while along < piece_length:
				while segment_start + piece[segment].distance_to(piece[segment + 1]) < along:
					segment_start += piece[segment].distance_to(piece[segment + 1])
					segment += 1
				var point := piece[segment].move_toward(piece[segment + 1], along - segment_start)
				_spot_paths.append(_paths.size() - 1)
				_spot_distances.append(along)
				_spot_points.append(point)
				var cell := _cell_of(point)
				_spot_cells[cell] = _spot_cells.get(cell, PackedInt32Array()) + PackedInt32Array([_spot_points.size() - 1])
				along += POINT_SPACING
		if Time.get_ticks_usec() - _slice_start >= int(SLICE_SECONDS * 1.0e6):
			await get_tree().process_frame
			_slice_start = Time.get_ticks_usec()


## The runs of `sidewalk` whose sampled points are all outside every building footprint.
func _walkable_pieces(sidewalk: PackedVector2Array) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = []
	var run := PackedVector2Array()
	for i in range(1, sidewalk.size()):
		var length := sidewalk[i - 1].distance_to(sidewalk[i])
		var steps := maxi(ceili(length / SAMPLE_STEP), 1)
		for step in steps + 1:
			if step == 0 and i > 1:
				continue  # the end of the last segment is this one's start
			var point := sidewalk[i - 1].lerp(sidewalk[i], float(step) / steps)
			if _in_building(point):
				if run.size() > 1:
					pieces.append(run)
				run = PackedVector2Array()
			else:
				run.append(point)
	if run.size() > 1:
		pieces.append(run)
	return pieces


func _index_buildings(map: MapData) -> void:
	_building_cells.clear()
	for building in map.buildings:
		var footprint: PackedVector2Array = building.footprint
		var bounds := Rect2(footprint[0], Vector2.ZERO)
		for point in footprint:
			bounds = bounds.expand(point)
		var low := _cell_of(bounds.position)
		var high := _cell_of(bounds.end)
		for x in range(low.x, high.x + 1):
			for y in range(low.y, high.y + 1):
				var cell := Vector2i(x, y)
				if not _building_cells.has(cell):
					_building_cells[cell] = []
				_building_cells[cell].append([bounds, footprint])


func _in_building(point: Vector2) -> bool:
	for entry: Array in _building_cells.get(_cell_of(point), []):
		if entry[0].has_point(point) and Geometry2D.is_point_in_polygon(point, entry[1]):
			return true
	return false


## A random spot between `MIN_SPAWN_DISTANCE` and `MAX_SPAWN_DISTANCE` from the Gull, or -1 when there is none.
## With `widen` the ring grows by `RING_STEP` up to `MAX_FALLBACK_DISTANCE`, and last of all loses its inner edge.
func _pick_spot(widen: bool) -> int:
	var outer := MAX_SPAWN_DISTANCE
	var spot := _spot_in_ring(MIN_SPAWN_DISTANCE, outer)
	while spot < 0 and widen and outer < MAX_FALLBACK_DISTANCE:
		outer = minf(outer + RING_STEP, MAX_FALLBACK_DISTANCE)
		spot = _spot_in_ring(MIN_SPAWN_DISTANCE, outer)
	if spot < 0 and widen:
		spot = _spot_in_ring(0.0, MAX_FALLBACK_DISTANCE)
	return spot


func _spot_in_ring(inner: float, outer: float) -> int:
	var centre := Vector2(_gull.global_position.x, _gull.global_position.z)
	var low := _cell_of(centre - Vector2(outer, outer))
	var high := _cell_of(centre + Vector2(outer, outer))
	var found := PackedInt32Array()
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			for spot in _spot_cells.get(Vector2i(x, y), PackedInt32Array()):
				var distance := centre.distance_to(_spot_points[spot])
				if distance >= inner and distance <= outer:
					found.append(spot)
	return found[_rng.randi_range(0, found.size() - 1)] if not found.is_empty() else -1


func _distance_to_gull(point: Vector3) -> float:
	return Vector2(point.x - _gull.global_position.x, point.z - _gull.global_position.z).length()


func _put(human: Human, spot: int) -> void:
	human.walk(_paths[_spot_paths[spot]], _spot_distances[spot])


static func _cell_of(point: Vector2) -> Vector2i:
	return Vector2i((point / CELL_SIZE).floor())


static func _length(path: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(1, path.size()):
		total += path[i - 1].distance_to(path[i])
	return total
