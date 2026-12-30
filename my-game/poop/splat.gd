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
## A dropping on a Human: the main dollop is `BLOB_FLATNESS` as thick as it is wide and sunk by `BLOB_SINK` of its half-thickness.
const BLOB_MIN_WIDTH := 0.25
const BLOB_MAX_WIDTH := 0.35
const BLOB_FLATNESS := 0.23
const BLOB_SINK := 0.4
const BLOB_COLOR := Color(0.92, 0.92, 0.88)
const CORE_COLOR := Color(0.42, 0.4, 0.32)
const CORE_SHARE := 0.45
## The core's centre sits this many thicknesses above the main dollop's centre, i.e. on its top, so the core shows.
const CORE_RAISE := 0.5
const MIN_SATELLITES := 2
const MAX_SATELLITES := 3
const SATELLITE_DISTANCE := 0.65
const SATELLITE_MIN_SHARE := 0.3
const SATELLITE_MAX_SHARE := 0.45
## Surfaces whose normal leans less than this far up or down are sides, which get a drip.
const SIDE_NORMAL_Y := 0.5
const DRIP_WIDTH := 0.04
const DRIP_THICKNESS := 0.03
const DRIP_LENGTH := 0.2

static var _shared_mesh: CylinderMesh
static var _shared_white: SphereMesh
static var _shared_core: SphereMesh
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


## Places a bird dropping on a Human's skin, as the newest child of `parent`: a flat white dollop with a grey-brown core and two or
## three small satellites, and a drip when the surface is a side. `point` is on the surface and `normal` points out of it.
## The parts sink into the surface, so none stands more than a few centimetres proud.
static func place_blob(parent: Node3D, point: Vector3, normal: Vector3) -> Splat:
	var splat := Splat.new()
	var basis := facing(normal) * Basis(Vector3.UP, randf() * TAU)
	_add(parent, splat, Transform3D(basis, point))
	var width := randf_range(BLOB_MIN_WIDTH, BLOB_MAX_WIDTH)
	var thickness := width * BLOB_FLATNESS
	var sink := thickness / 2.0 * BLOB_SINK
	_dollop(splat, _white_mesh(), Vector3.ZERO, Vector3(width, thickness, width), -sink)
	_dollop(splat, _core_mesh(), Vector3.ZERO, Vector3(width, thickness, width) * CORE_SHARE, -sink + thickness * CORE_RAISE)
	for i in randi_range(MIN_SATELLITES, MAX_SATELLITES):
		var angle := randf() * TAU
		var offset := Vector3(cos(angle), 0.0, sin(angle)) * width * SATELLITE_DISTANCE
		var size := width * randf_range(SATELLITE_MIN_SHARE, SATELLITE_MAX_SHARE)
		_dollop(splat, _white_mesh(), offset, Vector3(size, size * BLOB_FLATNESS, size), -sink)
	if absf(normal.y) < SIDE_NORMAL_Y:
		var down := (Vector3.DOWN - normal * Vector3.DOWN.dot(normal)).normalized()
		var local_down := splat.global_basis.inverse() * down
		var drip := _dollop(splat, _white_mesh(), local_down * (DRIP_LENGTH / 2.0 + width / 4.0), Vector3(DRIP_WIDTH, DRIP_THICKNESS, DRIP_LENGTH), -sink)
		drip.name = "Drip"
		# The ellipsoid's long axis is z; turn it to run down the surface.
		drip.basis = Basis.looking_at(-local_down, Vector3.UP if absf(local_down.y) < 0.99 else Vector3.RIGHT).scaled_local(Vector3(DRIP_WIDTH, DRIP_THICKNESS, DRIP_LENGTH))
	return splat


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


static func _dollop(splat: Splat, mesh: Mesh, offset: Vector3, size: Vector3, height: float) -> MeshInstance3D:
	var dollop := MeshInstance3D.new()
	dollop.mesh = mesh
	dollop.transform = Transform3D(Basis.from_scale(size), offset + Vector3(0.0, height, 0.0))
	splat.add_child(dollop)
	return dollop


static func _white_mesh() -> SphereMesh:
	if _shared_white == null:
		_shared_white = _unit_sphere(BLOB_COLOR)
	return _shared_white


static func _core_mesh() -> SphereMesh:
	if _shared_core == null:
		_shared_core = _unit_sphere(CORE_COLOR)
	return _shared_core


## A sphere one metre wide, scaled per dollop.
static func _unit_sphere(color: Color) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	return mesh
