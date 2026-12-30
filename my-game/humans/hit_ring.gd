class_name HitRing
extends MeshInstance3D
## A flat ring that expands and fades at a Human's feet when it is hit: a marker that can be seen from far away.

const GROUP := "rings"
const LIFETIME := 0.5
const INNER_RADIUS := 0.8
const OUTER_RADIUS := 1.0
## Starts at this scale and grows to `END_SCALE`.
const START_SCALE := 0.5
const END_SCALE := 4.0
const FLATNESS := 0.05
## Above the roads and sidewalks, which are meshes up to 0.17 m above the ground.
const LIFT := 0.25
const COLOR := Color(1.0, 0.95, 0.7, 0.9)

static var _shared_mesh: TorusMesh


## Flashes a ring at `point` (world space) as a child of `parent`, which must be in the tree.
static func flash(parent: Node3D, point: Vector3) -> HitRing:
	var ring := HitRing.new()
	ring.mesh = _mesh()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = COLOR
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	ring.add_to_group(GROUP)
	ring.scale = Vector3(START_SCALE, FLATNESS, START_SCALE)
	parent.add_child(ring)
	ring.global_position = point + Vector3(0.0, LIFT, 0.0)
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(END_SCALE, FLATNESS, END_SCALE), LIFETIME).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", 0.0, LIFETIME)
	tween.chain().tween_callback(ring.queue_free)
	return ring


static func _mesh() -> TorusMesh:
	if _shared_mesh == null:
		_shared_mesh = TorusMesh.new()
		_shared_mesh.inner_radius = INNER_RADIUS
		_shared_mesh.outer_radius = OUTER_RADIUS
	return _shared_mesh
