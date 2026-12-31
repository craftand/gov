class_name Human
extends Node3D
## A pedestrian: walks back and forth along a sidewalk and has three Hit Zones, smaller where it wears Protection.
## Built in code from primitives, so it needs no scene.

enum Zone { HEAD, TORSO, LEGS }
## Flags: a Human may wear a hat, a coat, both or neither.
enum Protection { NONE = 0, HAT = 1, COAT = 2 }

## Physics layer 3 (value 4) holds the Hit Zones; `Poop.HIT_MASK` includes it.
const ZONE_LAYER := 4
const ZONE_META := &"zone"
const NO_ZONE := -1

## A Hit stops the Human for `HIT_PAUSE` seconds. In that time it hops (up `HOP_HEIGHT`, with squash and stretch)
## and then shakes its fist, tilting side to side `WOBBLE_CYCLES` times over `WOBBLE_TIME`.
const HIT_PAUSE := 1.5
const HOP_HEIGHT := 0.5
const SQUASH := Vector3(1.3, 0.7, 1.3)
const STRETCH := Vector3(0.85, 1.25, 0.85)
const CROUCH_TIME := 0.1
const RISE_TIME := 0.2
const FALL_TIME := 0.18
const LAND_TIME := 0.1
const WOBBLE_TIME := 0.8
const WOBBLE_CYCLES := 3.0
const WOBBLE_ANGLE := 0.4
## Physics frames from a Hit until the animation is over, with a little to spare.
const REACT_FRAMES := 80

const HEAD_CENTER_Y := 2.2
const HEAD_RADIUS := 0.4
const HAT_HEAD_RADIUS := 0.28
const TORSO_CENTER_Y := 1.4
const TORSO_SIZE := Vector3(1.2, 1.0, 1.2)
const COAT_TORSO_SIZE := Vector3(0.9, 1.0, 0.9)
const LEGS_CENTER_Y := 0.45
const LEGS_SIZE := Vector3(1.8, 0.9, 1.8)

const LEGS_LOOK_SIZE := Vector3(0.45, 0.9, 0.3)
const TORSO_LOOK_SIZE := Vector3(0.6, 0.9, 0.35)
const TORSO_LOOK_Y := 1.35
const COAT_LOOK_SIZE := Vector3(0.8, 1.5, 0.5)
const COAT_LOOK_Y := 1.15
const HEAD_LOOK_RADIUS := 0.22
const HEAD_LOOK_Y := 2.05
const BRIM_RADIUS := 0.45
const BRIM_HEIGHT := 0.04
const BRIM_Y := 2.25
const CROWN_RADIUS := 0.2
const CROWN_HEIGHT := 0.22
const CROWN_Y := 2.38
const SKIN_COLOR := Color(0.85, 0.65, 0.5)
const DEFAULT_SHIRT := Color(0.6, 0.25, 0.2)
const DEFAULT_TROUSERS := Color(0.2, 0.22, 0.3)

## Metres per second along the sidewalk; a Human with no speed stands still wherever it is put.
var speed := 1.4
## A `Protection` flag set.
var protection := 0
## The horizontal velocity, for Lock-on to lead the target.
var velocity := Vector3.ZERO
## The Water squirter this Human carries, or null.
var squirter: Squirter

var _path := PackedVector2Array()
## Distance along the path to the start of each point.
var _cumulative := PackedFloat32Array()
var _along := 0.0
## 1 walks toward the end of the path, -1 toward the start.
var _heading := 1.0

var _visual := Node3D.new()
var _reaction: Tween
## Seconds left of the pause after a Hit.
var _stopped_for := 0.0
var _shirt := StandardMaterial3D.new()
var _trousers := StandardMaterial3D.new()
var _torso_look: MeshInstance3D
var _coat_look: MeshInstance3D
var _hat_looks: Array[MeshInstance3D] = []
var _head_shape := SphereShape3D.new()
var _torso_shape := BoxShape3D.new()


func _init() -> void:
	_visual.name = "Visual"
	add_child(_visual)
	var skin := StandardMaterial3D.new()
	skin.albedo_color = SKIN_COLOR
	_add_look(_box(LEGS_LOOK_SIZE), _trousers, LEGS_CENTER_Y)
	_torso_look = _add_look(_box(TORSO_LOOK_SIZE), _shirt, TORSO_LOOK_Y)
	_coat_look = _add_look(_box(COAT_LOOK_SIZE), _shirt, COAT_LOOK_Y)
	_add_look(_sphere(HEAD_LOOK_RADIUS), skin, HEAD_LOOK_Y)
	_hat_looks.append(_add_look(_cylinder(BRIM_RADIUS, BRIM_HEIGHT), _trousers, BRIM_Y))
	_hat_looks.append(_add_look(_cylinder(CROWN_RADIUS, CROWN_HEIGHT), _trousers, CROWN_Y))
	_head_shape.radius = HEAD_RADIUS
	_torso_shape.size = TORSO_SIZE
	var legs_shape := BoxShape3D.new()
	legs_shape.size = LEGS_SIZE
	_add_zone(Zone.HEAD, _head_shape, HEAD_CENTER_Y)
	_add_zone(Zone.TORSO, _torso_shape, TORSO_CENTER_Y)
	_add_zone(Zone.LEGS, legs_shape, LEGS_CENTER_Y)
	dress(Protection.NONE)


func _physics_process(delta: float) -> void:
	if _stopped_for > 0.0:
		_stopped_for -= delta
		return
	var total := _length()
	if speed == 0.0 or total == 0.0:
		velocity = Vector3.ZERO
		return
	_along += _heading * speed * delta
	if _along > total:
		_along = maxf(2.0 * total - _along, 0.0)
		_heading = -1.0
	elif _along < 0.0:
		_along = minf(-_along, total)
		_heading = 1.0
	_place()


## Starts `distance` metres along `path` (at least two points; clamped to it), heading for its end, and turns back at each end.
func walk(path: PackedVector2Array, distance: float) -> void:
	_path = path
	_cumulative = PackedFloat32Array([0.0])
	for i in range(1, path.size()):
		_cumulative.append(_cumulative[i - 1] + path[i - 1].distance_to(path[i]))
	_along = clampf(distance, 0.0, _length())
	_heading = 1.0
	_stopped_for = 0.0
	_place()
	reset_physics_interpolation()


## Puts on `value` (a `Protection` flag set): sets `protection`, which clothes show and how big the Hit Zones are.
func dress(value: int, shirt := DEFAULT_SHIRT, trousers := DEFAULT_TROUSERS) -> void:
	protection = value
	_shirt.albedo_color = shirt
	_trousers.albedo_color = trousers
	var hat := value & Protection.HAT != 0
	var coat := value & Protection.COAT != 0
	_head_shape.radius = HAT_HEAD_RADIUS if hat else HEAD_RADIUS
	_torso_shape.size = COAT_TORSO_SIZE if coat else TORSO_SIZE
	for look in _hat_looks:
		look.visible = hat
	_coat_look.visible = coat
	_torso_look.visible = not coat


## Reacts to a Hit: stops walking for `HIT_PAUSE` seconds (again from now if already stopped) and plays the hop and the fist-shake
## on the look. The Hit Zones do not move. Runs on physics frames, so it is smoothed with the walk.
func react() -> void:
	_stopped_for = HIT_PAUSE
	velocity = Vector3.ZERO
	if _reaction != null:
		_reaction.kill()
	_visual.scale = Vector3.ONE
	_visual.position = Vector3.ZERO
	_visual.rotation.z = 0.0
	_reaction = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_reaction.tween_property(_visual, "scale", SQUASH, CROUCH_TIME)
	_reaction.tween_property(_visual, "scale", STRETCH, RISE_TIME).set_ease(Tween.EASE_OUT)
	_reaction.parallel().tween_property(_visual, "position:y", HOP_HEIGHT, RISE_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_reaction.tween_property(_visual, "position:y", 0.0, FALL_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	_reaction.parallel().tween_property(_visual, "scale", Vector3.ONE, FALL_TIME)
	_reaction.tween_property(_visual, "scale", SQUASH, LAND_TIME)
	_reaction.tween_property(_visual, "scale", Vector3.ONE, LAND_TIME)
	_reaction.tween_method(_wobble, 0.0, 1.0, WOBBLE_TIME)


## Whether a Hit has stopped this Human and it has not yet started walking again.
func is_stopped() -> bool:
	return _stopped_for > 0.0


## Tilts the look side to side; `progress` runs 0 to 1 and the shake dies down as it goes.
func _wobble(progress: float) -> void:
	_visual.rotation.z = WOBBLE_ANGLE * sin(progress * TAU * WOBBLE_CYCLES) * (1.0 - progress)


## Where a Poop that hit `zone` at world `point` should leave its mark: `{position, normal}` in world space,
## on the surface of the Zone's shape (the head sphere, or the torso or legs box), pushed out from wherever inside it `point` is.
func surface_of(zone: Zone, point: Vector3) -> Dictionary:
	var local := to_local(point)
	var center := Vector3.ZERO
	var normal := Vector3.UP
	var surface := Vector3.ZERO
	if zone == Zone.HEAD:
		center = Vector3(0.0, HEAD_CENTER_Y, 0.0)
		var offset := local - center
		normal = offset.normalized() if not offset.is_zero_approx() else Vector3.UP
		surface = center + normal * _head_shape.radius
	else:
		var half := (_torso_shape.size if zone == Zone.TORSO else LEGS_SIZE) / 2.0
		center = Vector3(0.0, TORSO_CENTER_Y if zone == Zone.TORSO else LEGS_CENTER_Y, 0.0)
		var offset := local - center
		# Leave through the face the point is closest to, measured in half-sizes.
		var ratios := Vector3(absf(offset.x) / half.x, absf(offset.y) / half.y, absf(offset.z) / half.z)
		var axis := ratios.max_axis_index()
		normal = Vector3.ZERO
		normal[axis] = signf(offset[axis]) if offset[axis] != 0.0 else 1.0
		surface = offset.clamp(-half, half)
		surface[axis] = normal[axis] * half[axis]
		surface += center
	return {"position": to_global(surface), "normal": global_basis * normal}


## Frees the Splats on this Human.
func clear_splats() -> void:
	for child in get_children():
		if child is Splat:
			remove_child(child)
			child.queue_free()


## The Human a Poop ray result touched, or null.
static func from_hit(hit: Dictionary) -> Human:
	var zone := _zone_area(hit)
	return zone.get_parent() as Human if zone != null else null


## Which `Zone` a ray result touched, or `NO_ZONE` when it is not a Human.
static func zone_of(hit: Dictionary) -> int:
	var zone := _zone_area(hit)
	return zone.get_meta(ZONE_META) if zone != null else NO_ZONE


## The Hit Zone area a ray result touched, or null.
static func _zone_area(hit: Dictionary) -> Area3D:
	var zone: Object = hit.get("collider")
	return zone if zone is Area3D and zone.has_meta(ZONE_META) else null


func _length() -> float:
	return _cumulative[_cumulative.size() - 1] if not _cumulative.is_empty() else 0.0


## Moves to `_along` on the path and turns to face the way it is walking.
func _place() -> void:
	var segment := 0
	while segment < _path.size() - 2 and _along > _cumulative[segment + 1]:
		segment += 1
	var from := _path[segment]
	var direction := (_path[segment + 1] - from).normalized()
	var point := from.move_toward(_path[segment + 1], _along - _cumulative[segment])
	position = Vector3(point.x, 0.0, point.y)
	var heading := direction * _heading
	velocity = Vector3(heading.x, 0.0, heading.y) * speed
	if not heading.is_zero_approx():
		_visual.rotation.y = atan2(-heading.x, -heading.y)


func _add_zone(zone: Zone, shape: Shape3D, center_y: float) -> void:
	var area := Area3D.new()
	area.collision_layer = ZONE_LAYER
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta(ZONE_META, zone)
	area.position.y = center_y
	var collision := CollisionShape3D.new()
	collision.shape = shape
	area.add_child(collision)
	add_child(area)


func _add_look(mesh: Mesh, material: Material, center_y: float) -> MeshInstance3D:
	var look := MeshInstance3D.new()
	look.mesh = mesh
	look.material_override = material
	look.position.y = center_y
	_visual.add_child(look)
	return look


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func _sphere(radius: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = 2.0 * radius
	return mesh


static func _cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	return mesh
