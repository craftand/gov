class_name WaterShot
extends Node3D
## One squirt of water: a bright blue stretched sphere that flies straight, soaks the Gull it touches and stops at a building or the
## ground. Expires after `LIFETIME` seconds. Moves in world space whatever its parent does, and is freed with its parent.

const GROUP := "water_shots"
const LIFETIME := 2.0
## Physics layers a shot hits: 1 is the ground and buildings, 2 is the Gull.
const HIT_MASK := 1 | 2
const RADIUS := 0.18
## The sphere is stretched along the way it flies.
const STRETCH := Vector3(1.0, 1.0, 3.5)
const COLOR := Color(0.1, 0.55, 1.0)
const GLOW := 1.5

static var _shared_mesh: SphereMesh

var _velocity := Vector3.ZERO
var _age := 0.0


func _init() -> void:
	top_level = true
	add_to_group(GROUP)
	var look := MeshInstance3D.new()
	look.mesh = _mesh()
	look.scale = STRETCH
	add_child(look)


## Call once the shot is in the tree: sets off from `start` (world space) with `velocity`.
func fire(start: Vector3, velocity: Vector3) -> void:
	_velocity = velocity
	global_position = start
	if not velocity.is_zero_approx():
		var up := Vector3.RIGHT if absf(velocity.normalized().y) > 0.99 else Vector3.UP
		look_at(start + velocity, up)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_age += delta
	var from := global_position
	var query := PhysicsRayQueryParameters3D.create(from, from + _velocity * delta, HIT_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var gull := hit.collider as Gull
		if gull != null:
			gull.soak()
		queue_free()
		set_physics_process(false)
	elif _age >= LIFETIME:
		queue_free()
		set_physics_process(false)
	else:
		global_position = from + _velocity * delta


static func _mesh() -> SphereMesh:
	if _shared_mesh == null:
		_shared_mesh = SphereMesh.new()
		_shared_mesh.radius = RADIUS
		_shared_mesh.height = 2.0 * RADIUS
		var material := StandardMaterial3D.new()
		material.albedo_color = COLOR
		material.emission_enabled = true
		material.emission = COLOR
		material.emission_energy_multiplier = GLOW
		_shared_mesh.material = material
	return _shared_mesh
