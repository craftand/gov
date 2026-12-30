class_name ChaseCamera
extends Camera3D
## Follows a node from behind and above, smoothed, looking ahead and down so the street stays in view.

const BEHIND := 9.0
const ABOVE := 5.0
const LOOK_AHEAD := 12.0
const LOOK_BELOW := 8.0
## Higher follows tighter; the share of the gap closed per second is 1 - exp(-FOLLOW_RATE).
const FOLLOW_RATE := 8.0

var target: Node3D:
	set(value):
		target = value
		_follow(1.0)
		reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_follow(1.0 - exp(-FOLLOW_RATE * delta))


func _follow(weight: float) -> void:
	if target == null:
		return
	var forward := -target.global_basis.z
	var wanted := target.global_position - forward * BEHIND + Vector3.UP * ABOVE
	global_position = global_position.lerp(wanted, weight)
	look_at(target.global_position + forward * LOOK_AHEAD + Vector3.DOWN * LOOK_BELOW)
