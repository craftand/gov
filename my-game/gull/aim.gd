class_name Aim
extends Node3D
## Aims Poop: the mouse moves a point on the ground, and the Reticle shows where a Poop would land there.

## Ground metres the aim point moves per pixel of mouse motion.
const METRES_PER_PIXEL := 0.05
const MAX_OFFSET := 25.0
## How fast, in radians per second, each axis of the Reticle error drifts.
const MIN_ERROR_RATE := 1.0
const MAX_ERROR_RATE := 2.0
## The Reticle floats above the surface; roads and sidewalks are meshes up to 0.17 m above the only collider.
const RETICLE_LIFT := 0.3
const RING_INNER_RADIUS := 0.8
const RING_OUTER_RADIUS := 1.0
const RETICLE_COLOR := Color(1.0, 0.9, 0.1)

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

var _rng := RandomNumberGenerator.new()
var _error_rates := Vector2.ONE
var _error_phases := Vector2.ZERO
var _time := 0.0
var _reticle := MeshInstance3D.new()


func _init() -> void:
	reseed(0)


func _ready() -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = RING_INNER_RADIUS
	mesh.outer_radius = RING_OUTER_RADIUS
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = RETICLE_COLOR
	mesh.material = material
	_reticle.mesh = mesh
	add_child(_reticle)
	visible = false


## Picks how the Reticle error drifts for this seed.
func reseed(error_seed: int) -> void:
	_rng.seed = error_seed
	_error_rates = Vector2(_rng.randf_range(MIN_ERROR_RATE, MAX_ERROR_RATE), _rng.randf_range(MIN_ERROR_RATE, MAX_ERROR_RATE))
	_error_phases = Vector2(_rng.randf_range(0.0, TAU), _rng.randf_range(0.0, TAU))


func move(mouse_pixels: Vector2) -> void:
	offset = (offset + Vector2(mouse_pixels.x, -mouse_pixels.y) * METRES_PER_PIXEL).limit_length(MAX_OFFSET)


## Recomputes everything from the Gull and Wind as they are now; call once per physics frame.
func refresh(delta: float) -> void:
	_time += delta
	var start := gull.global_position
	var level_velocity := Vector3(gull.velocity.x, 0.0, gull.velocity.z)
	var ahead := Vector3(-gull.global_basis.z.x, 0.0, -gull.global_basis.z.z).normalized()
	var right := ahead.cross(Vector3.UP)
	var target := Ballistics.landing_point(start, level_velocity, Vector3.ZERO) + right * offset.x + ahead * offset.y
	launch_velocity = Ballistics.launch_velocity(start, target, gull.velocity)
	var hit := Ballistics.first_hit(get_world_3d().direct_space_state, start, launch_velocity, wind, Poop.HIT_MASK)
	landing_point = hit.position if not hit.is_empty() else Ballistics.landing_point(start, launch_velocity, wind)
	var error := Vector3(sin(_time * _error_rates.x + _error_phases.x), 0.0, sin(_time * _error_rates.y + _error_phases.y)).limit_length(1.0)
	reticle_point = landing_point + error * difficulty.reticle_error
	_reticle.global_position = reticle_point + Vector3.UP * RETICLE_LIFT
	_reticle.scale = Vector3(1.0 + difficulty.reticle_error, 1.0, 1.0 + difficulty.reticle_error)
	if not visible:
		visible = true
		_reticle.reset_physics_interpolation()
