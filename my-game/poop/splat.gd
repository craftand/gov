class_name Splat
extends MeshInstance3D
## A white mark where a Poop landed, on the ground or on a Human. The oldest goes when there are more than `MAX_SPLATS`.

const GROUP := "splats"
const SERIAL_META := &"serial"
const MAX_SPLATS := 60
const RADIUS := 0.6
const THICKNESS := 0.02
## Lift along the surface normal. Roads and sidewalks are meshes up to 0.17 m above the only collider, so it must clear that.
const LIFT := 0.2
const COLOR := Color(0.96, 0.96, 0.96)

static var _shared_mesh: CylinderMesh
## How many Splats have been placed, so the oldest can be told whatever it hangs from.
static var _placed := 0


## A basis whose up is `normal`; a zero normal (areas report none) gives a flat one.
static func facing(normal: Vector3) -> Basis:
	if normal.is_zero_approx():
		return Basis.IDENTITY
	var up := normal.normalized()
	if up.is_equal_approx(Vector3.DOWN):
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, up))


## Places a Splat as the newest child of `parent` (a Human's Splat moves with it), dropping the oldest Splat anywhere when there are too many.
static func place(parent: Node3D, point: Vector3, normal: Vector3) -> Splat:
	var splat := Splat.new()
	splat.mesh = _mesh()
	splat.add_to_group(GROUP)
	_placed += 1
	splat.set_meta(SERIAL_META, _placed)
	parent.add_child(splat)
	var basis := facing(normal)
	splat.global_transform = Transform3D(basis, point + basis.y * LIFT)
	splat.reset_physics_interpolation()
	var splats := parent.get_tree().get_nodes_in_group(GROUP)
	if splats.size() > MAX_SPLATS:
		var oldest: Node = splats[0]
		for other in splats:
			if other.get_meta(SERIAL_META) < oldest.get_meta(SERIAL_META):
				oldest = other
		oldest.get_parent().remove_child(oldest)
		oldest.queue_free()
	return splat


static func _mesh() -> CylinderMesh:
	if _shared_mesh == null:
		_shared_mesh = CylinderMesh.new()
		_shared_mesh.top_radius = RADIUS
		_shared_mesh.bottom_radius = RADIUS
		_shared_mesh.height = THICKNESS
		var material := StandardMaterial3D.new()
		material.albedo_color = COLOR
		_shared_mesh.material = material
	return _shared_mesh
