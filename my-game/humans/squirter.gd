class_name Squirter
extends Node3D
## A toy water blaster a Human carries. While the Gull is within `RANGE` with a clear line it fires a WaterShot every `INTERVAL`
## seconds, aimed where the Gull will be and turned by a random angle up to `spread_deg`. A child of the Human, so it walks with it,
## but not of its hopping look. Distances are measured from the shot start, `SHOT_HEIGHT` above the Human's feet.

## Degrees of spread when the Squirter's owner gives none.
const DEFAULT_SPREAD_DEG := 4.0
const RANGE := 45.0
const INTERVAL := 2.5
const MIN_FIRST_DELAY := 0.5
const MAX_FIRST_DELAY := 2.5
const SHOT_HEIGHT := 1.8
const SHOT_SPEED := 40.0
## Physics layer 1 holds the ground and buildings: anything there blocks the water.
const BLOCK_MASK := 1

const BODY_SIZE := Vector3(0.18, 0.2, 0.7)
const BODY_Z := -0.45
const BARREL_SIZE := Vector3(0.08, 0.08, 0.5)
const BARREL_Z := -0.95
const GRIP_SIZE := Vector3(0.1, 0.25, 0.12)
const GRIP_POSITION := Vector3(0, -0.2, -0.25)
const TANK_SIZE := Vector3(0.22, 0.22, 0.3)
const TANK_POSITION := Vector3(0, 0.2, -0.4)
const BODY_COLOR := Color(1.0, 0.45, 0.0)
const BARREL_COLOR := Color(1.0, 0.9, 0.1)
const TANK_COLOR := Color(0.1, 0.8, 1.0)

static var _shared_meshes := {}

var gull: Gull
## Largest angle in degrees a shot is turned from a true aim.
var spread_deg := DEFAULT_SPREAD_DEG
var rng := RandomNumberGenerator.new()

var _cooldown := 0.0
var _pivot := Node3D.new()


func _init() -> void:
	_pivot.position.y = SHOT_HEIGHT
	add_child(_pivot)
	_add_box(BODY_SIZE, BODY_COLOR, Vector3(0, 0, BODY_Z))
	_add_box(BARREL_SIZE, BARREL_COLOR, Vector3(0, 0, BARREL_Z))
	_add_box(GRIP_SIZE, BODY_COLOR, GRIP_POSITION)
	_add_box(TANK_SIZE, TANK_COLOR, TANK_POSITION)


func _ready() -> void:
	_cooldown = rng.randf_range(MIN_FIRST_DELAY, MAX_FIRST_DELAY)


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if gull == null:
		return
	var start := global_position + Vector3.UP * SHOT_HEIGHT
	var offset := gull.global_position - start
	if offset.length() > RANGE:
		return
	_aim(offset)
	if _cooldown <= 0.0 and _clear_line(start, gull.global_position):
		_fire(start, offset.length())
		_cooldown = INTERVAL


## Frees every shot still in the air and waits for a fresh first delay; for a Human that has been moved elsewhere.
func reset() -> void:
	for child in get_children():
		if child is WaterShot:
			remove_child(child)
			child.queue_free()
	_cooldown = rng.randf_range(MIN_FIRST_DELAY, MAX_FIRST_DELAY)


## Points the blaster along `offset`.
func _aim(offset: Vector3) -> void:
	var level := Vector2(offset.x, offset.z).length()
	_pivot.rotation = Vector3(atan2(offset.y, level), atan2(-offset.x, -offset.z), 0.0)


func _fire(start: Vector3, distance: float) -> void:
	var predicted := gull.global_position + gull.velocity * distance / SHOT_SPEED
	var direction := (predicted - start).normalized()
	var across := direction.cross(Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT).normalized()
	across = across.rotated(direction, rng.randf() * TAU)
	direction = direction.rotated(across, deg_to_rad(spread_deg) * rng.randf())
	var shot := WaterShot.new()
	add_child(shot)
	shot.fire(start, direction * SHOT_SPEED)


func _clear_line(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, BLOCK_MASK)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _add_box(size: Vector3, color: Color, at: Vector3) -> void:
	var look := MeshInstance3D.new()
	look.mesh = _box(size, color)
	look.position = at
	_pivot.add_child(look)


static func _box(size: Vector3, color: Color) -> BoxMesh:
	var key := [size, color]
	if not _shared_meshes.has(key):
		var mesh := BoxMesh.new()
		mesh.size = size
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		mesh.material = material
		_shared_meshes[key] = mesh
	return _shared_meshes[key]
