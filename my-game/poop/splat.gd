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
## A blob on a Human: a sphere of this width range, flattened to `BLOB_SQUASH` of its height.
const BLOB_MIN_WIDTH := 0.2
const BLOB_MAX_WIDTH := 0.35
const BLOB_SQUASH := 0.6
const BLOB_COLOR := Color(0.9, 0.9, 0.92)

static var _shared_mesh: CylinderMesh
static var _shared_blob: SphereMesh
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
	var basis := facing(normal)
	return _add(parent, splat, Transform3D(basis, point + basis.y * LIFT))


## Places a small squashed blob of a Splat on a Human's skin, sitting on `point` with its flat side along `normal`, of a random size and turn.
static func place_blob(parent: Node3D, point: Vector3, normal: Vector3) -> Splat:
	var splat := Splat.new()
	splat.mesh = _blob_mesh()
	var width := randf_range(BLOB_MIN_WIDTH, BLOB_MAX_WIDTH)
	var basis := facing(normal) * Basis(Vector3.UP, randf() * TAU)
	basis = basis.scaled_local(Vector3(width, width * BLOB_SQUASH, width))
	return _add(parent, splat, Transform3D(basis, point))


static func _add(parent: Node3D, splat: Splat, global_xform: Transform3D) -> Splat:
	splat.add_to_group(GROUP)
	_placed += 1
	splat.set_meta(SERIAL_META, _placed)
	parent.add_child(splat)
	splat.global_transform = global_xform
	splat.reset_physics_interpolation()
	var splats := parent.get_tree().get_nodes_in_group(GROUP)
	if splats.size() > MAX_SPLATS:
		var oldest: Node = splats[0]
		for other in splats:
			if other.get_meta(SERIAL_META, 0) < oldest.get_meta(SERIAL_META, 0):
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


## A unit-wide sphere, scaled per blob.
static func _blob_mesh() -> SphereMesh:
	if _shared_blob == null:
		_shared_blob = SphereMesh.new()
		_shared_blob.radius = 0.5
		_shared_blob.height = 1.0
		var material := StandardMaterial3D.new()
		material.albedo_color = BLOB_COLOR
		_shared_blob.material = material
	return _shared_blob
