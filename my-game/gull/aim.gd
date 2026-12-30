class_name Aim
extends Node3D
## Aims Poop: the mouse moves a point on the ground, and the Reticle shows where a Poop would land there.

## Ground metres the aim point moves per pixel of mouse motion.
const METRES_PER_PIXEL := 0.05
const MAX_OFFSET := 25.0
## Extra seconds the landing scan looks past a flat-ground fall, for throws that land lower than the Gull's start height allows.
const SCAN_MARGIN := 0.5
## How fast, in radians per second, each axis of the Reticle error drifts.
const MIN_ERROR_RATE := 1.0
const MAX_ERROR_RATE := 2.0
## The Reticle floats above the surface; roads and sidewalks are meshes up to 0.17 m above the only collider.
const RETICLE_LIFT := 0.3
const RING_INNER_RADIUS := 0.8
const RING_OUTER_RADIUS := 1.0
## The ring grows by this fraction of its width for each metre of Reticle error.
const RING_GROWTH_PER_METRE := 1.0
const RETICLE_COLOR := Color(1.0, 0.9, 0.1)
const LOCKED_COLOR := Color(1.0, 0.1, 0.1)
## Lock-on takes the Human nearest the Reticle if it is within this many ground metres.
const LOCK_RANGE := 25.0
## Lock-on lets go of a Human farther than this from the Gull, horizontally.
const LOCK_BREAK_DISTANCE := 60.0
## How far the mouse can move the Reticle from a locked Human's predicted position.
const MAX_NUDGE := 20.0

var gull: Gull
var wind := Vector3.ZERO
var difficulty := Difficulty.normal()
## The velocity a Poop dropped now is thrown with.
var launch_velocity := Vector3.ZERO
## Where a Poop dropped now would really land.
var landing_point := Vector3.ZERO
## Where the Reticle is shown: the landing point plus the difficulty's error.
var reticle_point := Vector3.ZERO
## The mouse offset of the aim point in the Gull's frame: x to its right, y ahead.
var offset := Vector2.ZERO
## The Humans Lock-on can pick from; the Aim lets go of a Human that is relocated.
var humans: HumanSpawner:
	set(value):
		humans = value
		if humans != null and not humans.relocated.is_connected(_on_relocated):
			humans.relocated.connect(_on_relocated)
## The Human Lock-on follows, or null while the aim is free. A lock that is dropped (target too far, relocated or freed)
## stays dropped until `lock_on` is released and pressed again. Distances here are horizontal.
var locked: Human
## While locked, the mouse offset from the Human's predicted position in the Gull's frame; starts at zero for each lock.
var lock_nudge := Vector2.ZERO

## The ring mesh.
var reticle := MeshInstance3D.new()

var _material := StandardMaterial3D.new()
var _lock_held := false
var _error_rates := Vector2.ONE
var _error_phases := Vector2.ZERO
var _time := 0.0


func _init() -> void:
	reseed(0)


func _ready() -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = RING_INNER_RADIUS
	mesh.outer_radius = RING_OUTER_RADIUS
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = RETICLE_COLOR
	mesh.material = _material
	reticle.mesh = mesh
	add_child(reticle)
	visible = false


## Picks how the Reticle error drifts for this seed.
func reseed(error_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = error_seed
	_error_rates = Vector2(rng.randf_range(MIN_ERROR_RATE, MAX_ERROR_RATE), rng.randf_range(MIN_ERROR_RATE, MAX_ERROR_RATE))
	_error_phases = Vector2(rng.randf_range(0.0, TAU), rng.randf_range(0.0, TAU))


## Moves the aim point; while locked it moves the nudge from the Human instead and leaves the free-aim `offset` as it was.
func move(mouse_pixels: Vector2) -> void:
	var metres := Vector2(mouse_pixels.x, -mouse_pixels.y) * METRES_PER_PIXEL
	if locked != null:
		lock_nudge = (lock_nudge + metres).limit_length(MAX_NUDGE)
	else:
		offset = (offset + metres).limit_length(reach())


## How far from the no-throw landing point a throw from the Gull's height can reach, at most `MAX_OFFSET`.
func reach() -> float:
	return minf(MAX_OFFSET, Ballistics.MAX_THROW * Ballistics.fall_time(gull.global_position.y))


## Recomputes everything from the Gull and Wind as they are now; call once per physics frame.
func refresh(delta: float) -> void:
	_time += delta
	_update_lock()
	offset = offset.limit_length(reach())
	var start := gull.global_position
	var level_velocity := Vector3(gull.velocity.x, 0.0, gull.velocity.z)
	var ahead := Vector3(-gull.global_basis.z.x, 0.0, -gull.global_basis.z.z).normalized()
	var right := ahead.cross(Vector3.UP)
	var target := _locked_target(start, ahead, right) if locked != null else Ballistics.landing_point(start, level_velocity, Vector3.ZERO) + right * offset.x + ahead * offset.y
	launch_velocity = Ballistics.launch_velocity(start, target, gull.velocity)
	var scan_time := Ballistics.fall_time(start.y) + SCAN_MARGIN
	var hit := Ballistics.first_hit(get_world_3d().direct_space_state, start, launch_velocity, wind, Poop.HIT_MASK, scan_time)
	landing_point = hit.position if not hit.is_empty() else Ballistics.landing_point(start, launch_velocity, wind)
	var normal: Vector3 = hit.get("normal", Vector3.ZERO)
	var error := Vector3(sin(_time * _error_rates.x + _error_phases.x), 0.0, sin(_time * _error_rates.y + _error_phases.y)).limit_length(1.0)
	reticle_point = landing_point + error * difficulty.reticle_error
	_material.albedo_color = LOCKED_COLOR if locked != null else RETICLE_COLOR
	var ring_scale := 1.0 + difficulty.reticle_error * RING_GROWTH_PER_METRE
	var ring_basis := Splat.facing(normal)
	reticle.global_transform = Transform3D(ring_basis.scaled_local(Vector3(ring_scale, 1.0, ring_scale)), reticle_point + ring_basis.y * RETICLE_LIFT)
	if not visible:
		visible = true
		reticle.reset_physics_interpolation()


## The locked Human's head plus where it walks while a Poop falls, moved by the nudge. The Wind is left out on
## purpose: the player corrects it with the mouse.
func _locked_target(start: Vector3, ahead: Vector3, right: Vector3) -> Vector3:
	var head := locked.global_position + Vector3.UP * Human.HEAD_CENTER_Y
	return head + locked.velocity * Ballistics.fall_time(start.y - head.y) + right * lock_nudge.x + ahead * lock_nudge.y


## Locks the Human nearest the Reticle when `lock_on` is pressed, and lets go on release or when it is too far from the Gull.
func _update_lock() -> void:
	var held := Input.is_action_pressed("lock_on")
	if held and not _lock_held:
		_lock(humans.nearest(reticle_point, LOCK_RANGE) if humans != null else null)
	elif not held:
		_lock(null)
	_lock_held = held
	if locked != null and not (is_instance_valid(locked) and _is_in_reach(locked)):
		_lock(null)


func _is_in_reach(human: Human) -> bool:
	var apart := human.global_position - gull.global_position
	return Vector2(apart.x, apart.z).length() <= LOCK_BREAK_DISTANCE


func _lock(human: Human) -> void:
	locked = human
	lock_nudge = Vector2.ZERO


func _on_relocated(human: Human) -> void:
	if human == locked:
		_lock(null)
