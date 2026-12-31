class_name Gull
extends CharacterBody3D
## The player's seagull: flies forward, steers with the fly_* actions and is pushed by Wind.
## Its collision sphere (gull.tscn, radius 0.8) is bigger than its look so Water shot hits feel fair.

const MAX_ALTITUDE := 45.0
const MIN_ALTITUDE := 4.0
## Share of the Wind speed that pushes the Gull.
const WIND_PUSH := 0.8
const MAX_BANK_DEG := 35.0
const BANK_RATE := 6.0
const FLAP_HZ := 2.0
const FLAP_AMPLITUDE_DEG := 30.0
## A soak makes the Gull wobble for this long: it rolls and sways, and cannot be soaked again.
const WOBBLE_TIME := 1.0
const ROLL_SHAKE_DEG := 40.0
const ROLL_SHAKE_CYCLES := 5.0
## Sideways metres per second at the strongest point of the sway, which swings once to each side per wobble.
const SWAY_SPEED := 3.0

## Emitted with the new HP after every soak.
signal hp_changed(hp: int)
## Emitted once, when HP reaches 0.
signal knocked_out

@export var forward_speed := 14.0
@export var turn_speed_deg := 100.0
@export var climb_speed := 10.0
@export var max_hp := 5

var hp := 0
## Seconds left of the wobble after a soak; 0 when dry.
var wobble := 0.0
var wind := Vector3.ZERO
## The x/z area the Gull may fly in.
var bounds: Rect2
var _flap_time := 0.0
var _bank := 0.0

@onready var _visual: Node3D = $Visual
@onready var _wing_left: Node3D = $Visual/WingLeft
@onready var _wing_right: Node3D = $Visual/WingRight


func _ready() -> void:
	motion_mode = MOTION_MODE_FLOATING
	reset()


## Full HP and no Wobble, as at the start of a Run.
func reset() -> void:
	hp = max_hp
	wobble = 0.0
	hp_changed.emit(hp)


## A Water squirter hit: loses 1 HP and wobbles. A Gull that is already wobbling is not hurt again.
func soak() -> void:
	if wobble > 0.0 or hp <= 0:
		return
	hp -= 1
	wobble = WOBBLE_TIME
	hp_changed.emit(hp)
	if hp == 0:
		knocked_out.emit()


func _physics_process(delta: float) -> void:
	var turn := Input.get_axis("fly_left", "fly_right")
	rotation.y -= turn * deg_to_rad(turn_speed_deg) * delta
	var climb := Input.get_axis("fly_down", "fly_up")
	velocity = -basis.z * forward_speed + Vector3.UP * climb * climb_speed + wind * WIND_PUSH
	var shake := 0.0
	if wobble > 0.0:
		var progress := 1.0 - wobble / WOBBLE_TIME
		velocity += basis.x * sin(progress * TAU) * SWAY_SPEED
		shake = deg_to_rad(ROLL_SHAKE_DEG) * sin(progress * TAU * ROLL_SHAKE_CYCLES) * wobble / WOBBLE_TIME
		wobble = maxf(wobble - delta, 0.0)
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
	_bank = lerpf(_bank, -turn * deg_to_rad(MAX_BANK_DEG), BANK_RATE * delta)
	_visual.rotation.z = _bank + shake
	_flap_time += delta
	var angle := sin(_flap_time * TAU * FLAP_HZ) * deg_to_rad(FLAP_AMPLITUDE_DEG)
	_wing_right.rotation.z = angle
	_wing_left.rotation.z = -angle
