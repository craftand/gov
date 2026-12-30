class_name Splat
extends MeshInstance3D
## A white mark where a Poop landed. The oldest goes when there are more than `MAX_SPLATS`.

const GROUP := "splats"
const MAX_SPLATS := 60
const RADIUS := 0.6
const THICKNESS := 0.02
## Lift along the surface normal. Roads and sidewalks are meshes up to 0.17 m above the only collider, so it must clear that.
const LIFT := 0.2
const COLOR := Color(0.96, 0.96, 0.96)


## `normal` may be zero (areas report none); the Splat then lies flat.
static func place(parent: Node3D, point: Vector3, normal: Vector3) -> Splat:
	var up := normal.normalized() if not normal.is_zero_approx() else Vector3.UP
	var splat := Splat.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = RADIUS
	mesh.bottom_radius = RADIUS
	mesh.height = THICKNESS
	var material := StandardMaterial3D.new()
	material.albedo_color = COLOR
	mesh.material = material
	splat.mesh = mesh
	splat.add_to_group(GROUP)
	splat.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), point + up * LIFT)
	parent.add_child(splat)
	var splats := parent.get_children().filter(func(child: Node) -> bool: return child is Splat)
	if splats.size() > MAX_SPLATS:
		parent.remove_child(splats[0])
		splats[0].queue_free()
	return splat
