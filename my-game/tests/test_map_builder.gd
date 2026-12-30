extends TestCase

const UPTOWN := "res://maps/saint_john_uptown.json"


func _build(map: MapData) -> Array:
	var builder := MapBuilder.new()
	add(builder)
	var counts: Dictionary = await builder.build(map)
	await step(2)
	return [builder, counts]


func _ray_down(x: float, z: float) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, 50, z), Vector3(x, -10, z), 1)
	return (tree.root.world_3d.direct_space_state as PhysicsDirectSpaceState3D).intersect_ray(query)


func test_counts() -> void:
	var counts: Dictionary = (await _build(Fixtures.small_map()))[1]
	eq(counts, {"buildings": 1, "roads": 1, "water": 1, "parks": 1, "triangulation_failures": 0}, "counts")


func test_roof_height() -> void:
	await _build(Fixtures.small_map())
	var hit := _ray_down(35, 35)
	ok(not hit.is_empty(), "ray hits the roof")
	if not hit.is_empty():
		near(hit.position.y, 12.0, 0.01, "roof y")


func test_ground() -> void:
	await _build(Fixtures.small_map())
	var hit := _ray_down(0, 0)
	ok(not hit.is_empty(), "ray hits the ground")
	if not hit.is_empty():
		near(hit.position.y, 0.0, 0.01, "ground y")


## Godot front faces are clockwise, so a face points outward when cross . normal < 0.
func _check_outward(builder: MapBuilder, label: String) -> void:
	var triangles := 0
	for chunk in builder.get_node("Buildings").get_children():
		var arrays: Array = (chunk as MeshInstance3D).mesh.surface_get_arrays(0)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in range(0, v.size(), 3):
			triangles += 1
			var cross := (v[i + 1] - v[i]).cross(v[i + 2] - v[i])
			ok(cross.dot(n[i]) < 0.0, "%s: triangle %d is clockwise about its normal" % [label, i / 3])
			if absf(n[i].y) < 0.5:
				var centre := (v[i] + v[i + 1] + v[i + 2]) / 3.0
				var away := Vector3(centre.x - 35.0, 0, centre.z - 35.0)
				ok(away.dot(n[i]) > 0.0, "%s: wall normal %d points away from the centre" % [label, i / 3])
	eq(triangles, 10, "%s: 2 roof + 8 wall triangles" % label)


func test_faces_point_outward() -> void:
	_check_outward((await _build(Fixtures.small_map()))[0], "forward")


func test_reversed_footprint() -> void:
	var map := Fixtures.small_map()
	var ring := PackedVector2Array(map.buildings[0].footprint)
	ring.reverse()
	map.buildings[0].footprint = ring
	_check_outward((await _build(map))[0], "reversed")


func test_uptown_builds() -> void:
	var map := MapData.load_file(UPTOWN)
	ok(map != null, "uptown loads")
	if map == null:
		return
	var counts: Dictionary = (await _build(map))[1]
	eq(counts.buildings, 4630, "buildings")
	eq(counts.triangulation_failures, 0, "triangulation failures")


func _triangles(parent: Node) -> int:
	var total := 0
	for chunk in parent.get_children():
		total += (chunk as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX].size() / 3
	return total


func test_sidewalk_kind_roads_are_drawn_once() -> void:
	var map := Fixtures.small_map()
	map.roads.append({"kind": "footway", "width": 2.5, "points": PackedVector2Array([Vector2(-50, 0), Vector2(50, 0)])})
	var result := await _build(map)
	eq(result[1].roads, 1, "footway road is not a road")
	eq(_triangles(result[0].get_node("Surfaces")), 8, "park, water, road and sidewalk quads only")


func test_build_yields_while_emitting() -> void:
	var builder := MapBuilder.new()
	add(builder)
	builder.frame_budget_usec = 0
	await builder.build(Fixtures.small_map())
	var chunks := builder.get_node("Buildings").get_child_count() + builder.get_node("Surfaces").get_child_count()
	# 5 items in the loops, then one yield per emitted chunk.
	eq(builder.yields, 5 + chunks, "yields")


func test_second_build_replaces_the_first() -> void:
	var builder := MapBuilder.new()
	add(builder)
	await builder.build(Fixtures.small_map())
	await builder.build(Fixtures.small_map())
	eq(builder.get_child_count(), 3, "Ground, Buildings, Surfaces only")
	ok(builder.has_node("Buildings") and builder.has_node("Surfaces"), "names are not auto-renamed")
