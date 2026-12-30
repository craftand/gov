class_name Poop
extends Node3D
## One falling Poop. Keeps the Wind from the moment it was dropped and reports where it landed.

## The ray result, or empty when the Poop expired without touching anything.
signal landed(hit: Dictionary)

## Physics layers a Poop lands on: 1 is the ground and buildings, 4 is areas.
const HIT_MASK := 1 | 4
const RADIUS := 0.12
const COLOR := Color(0.4, 0.24, 0.1)

var _start := Vector3.ZERO
var _velocity := Vector3.ZERO
var _wind := Vector3.ZERO
var _time := 0.0


func _ready() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = RADIUS
	mesh.height = 2.0 * RADIUS
	var material := StandardMaterial3D.new()
	material.albedo_color = COLOR
	mesh.material = material
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	add_child(visual)


## Call once the Poop is in the tree.
func launch(start: Vector3, velocity: Vector3, wind: Vector3) -> void:
	_start = start
	_velocity = velocity
	_wind = wind
	global_position = start
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	var next_time := _time + delta
	var hit := Ballistics.segment_hit(get_world_3d().direct_space_state, _start, _velocity, _wind, _time, next_time, HIT_MASK)
	if not hit.is_empty():
		_finish(hit)
	elif next_time >= Ballistics.MAX_FALL_TIME:
		_finish({})
	else:
		_time = next_time
		global_position = Ballistics.position_at(_start, _velocity, _wind, _time)


func _finish(hit: Dictionary) -> void:
	set_physics_process(false)
	landed.emit(hit)
	queue_free()
