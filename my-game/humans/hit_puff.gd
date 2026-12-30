class_name HitPuff
extends CPUParticles3D
## A one-shot puff of small white droplets where a Poop hit; frees itself.

const GROUP := "puffs"
const LIFETIME := 1.0
const DROPLETS := 28
const DROPLET_RADIUS := 0.07
const SPREAD_DEGREES := 55.0
const MIN_SPEED := 2.0
const MAX_SPEED := 5.0
const GRAVITY := Vector3(0, -6.0, 0)
const COLOR := Color(0.95, 0.95, 0.97)

static var _shared_mesh: SphereMesh


## Bursts at `point` (world space), thrown out along `normal`, as a child of `parent`, which must be in the tree.
static func burst(parent: Node3D, point: Vector3, normal: Vector3) -> HitPuff:
	var puff := HitPuff.new()
	puff.mesh = _mesh()
	puff.one_shot = true
	puff.amount = DROPLETS
	puff.lifetime = LIFETIME
	puff.explosiveness = 1.0
	puff.direction = normal
	puff.spread = SPREAD_DEGREES
	puff.initial_velocity_min = MIN_SPEED
	puff.initial_velocity_max = MAX_SPEED
	puff.gravity = GRAVITY
	puff.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	puff.add_to_group(GROUP)
	parent.add_child(puff)
	puff.global_position = point
	puff.emitting = true
	var tween := puff.create_tween()
	tween.tween_interval(LIFETIME)
	tween.tween_callback(puff.queue_free)
	return puff


static func _mesh() -> SphereMesh:
	if _shared_mesh == null:
		_shared_mesh = SphereMesh.new()
		_shared_mesh.radius = DROPLET_RADIUS
		_shared_mesh.height = 2.0 * DROPLET_RADIUS
		var material := StandardMaterial3D.new()
		material.albedo_color = COLOR
		_shared_mesh.material = material
	return _shared_mesh
