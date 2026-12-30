class_name Gull
extends CharacterBody3D
## The player's seagull: flies forward, steers with the fly_* actions and is pushed by Wind.

const MAX_ALTITUDE := 45.0
const MIN_ALTITUDE := 4.0
## Share of the Wind speed that pushes the Gull.
const WIND_PUSH := 0.4
const MAX_BANK_DEG := 35.0
const BANK_RATE := 6.0
const FLAP_HZ := 2.0
const FLAP_AMPLITUDE_DEG := 30.0

@export var forward_speed := 14.0
@export var turn_speed_deg := 100.0
@export var climb_speed := 10.0

var wind := Vector3.ZERO
## The x/z area the Gull may fly in.
var bounds: Rect2
var _flap_time := 0.0

@onready var _visual: Node3D = $Visual
@onready var _wing_left: Node3D = $Visual/WingLeft
@onready var _wing_right: Node3D = $Visual/WingRight


func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING


func _physics_process(delta: float) -> void:
	var turn := Input.get_axis("fly_left", "fly_right")
	rotation.y -= turn * deg_to_rad(turn_speed_deg) * delta
	var climb := Input.get_axis("fly_down", "fly_up")
	velocity = -basis.z * forward_speed + Vector3.UP * climb * climb_speed + wind * WIND_PUSH
	move_and_slide()
	var clamped := Vector3(
		clampf(position.x, bounds.position.x, bounds.end.x),
		clampf(position.y, MIN_ALTITUDE, MAX_ALTITUDE),
		clampf(position.z, bounds.position.y, bounds.end.y),
	)
	# Zero the clamped axes so `velocity` stays the real velocity; consumers read it after move_and_slide.
	for axis in 3:
		if clamped[axis] != position[axis]:
			velocity[axis] = 0.0
	position = clamped
	_visual.rotation.z = lerpf(_visual.rotation.z, -turn * deg_to_rad(MAX_BANK_DEG), BANK_RATE * delta)
	_flap_time += delta
	var angle := sin(_flap_time * TAU * FLAP_HZ) * deg_to_rad(FLAP_AMPLITUDE_DEG)
	_wing_right.rotation.z = angle
	_wing_left.rotation.z = -angle
