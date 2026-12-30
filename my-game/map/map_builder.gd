class_name MapBuilder
extends Node3D
## Turns MapData into chunked meshes and collision (ADR-0002). Flat shaded with vertex colours.

const CHUNK := 250.0
const PARK_Y := 0.05
const WATER_Y := 0.10
const ROAD_Y := 0.15
const SIDEWALK_Y := 0.17
const SIDEWALK_WIDTH := 2.5
const ROAD_OVERLAP := 0.3
const GROUND_MARGIN := 200.0
## Thickness of the ground collider; its top face sits at y 0.
const GROUND_THICKNESS := 2.0
## World colours are 10% darker than the first pass (user play-test of S3).
const PALETTE: Array[Color] = [
	Color("974c39"), Color("af7051"), Color("c3a67c"), Color("d1b0b0"), Color("a3bac3"), Color("bac397"),
]
const PARK_COLOR := Color("649758")
const WATER_COLOR := Color("39729e")
const ROAD_COLOR := Color("434348")
const SIDEWALK_COLOR := Color("a6a297")
const GROUND_COLOR := Color("7e8b6e")

var _material: StandardMaterial3D
## Yield to the next frame when this many microseconds passed since the last yield.
var frame_budget_usec := 8000
## How many times build() has yielded; tests read it.
var yields := 0
var _last_yield := 0


## A coroutine. Returns {buildings, roads, water, parks, triangulation_failures}.
func build(map: MapData) -> Dictionary:
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.vertex_color_is_srgb = true
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	yields = 0
	for old in get_children():
		remove_child(old)
		old.queue_free()
	_add_ground(map.bounds)
	var buildings := Node3D.new()
	buildings.name = "Buildings"
	add_child(buildings)
	var surfaces := Node3D.new()
	surfaces.name = "Surfaces"
	add_child(surfaces)

	var counts := {"buildings": 0, "roads": 0, "water": 0, "parks": 0, "triangulation_failures": 0}
	_last_yield = Time.get_ticks_usec()
	var solid := {}
	for b in map.buildings:
		if _add_building(solid, b):
			counts.buildings += 1
		else:
			counts.triangulation_failures += 1
		await _maybe_yield()
	var flat := {}
	for ring in map.parks:
		if _add_ring(flat, ring, PARK_Y, PARK_COLOR):
			counts.parks += 1
		else:
			counts.triangulation_failures += 1
		await _maybe_yield()
	for ring in map.water:
		if _add_ring(flat, ring, WATER_Y, WATER_COLOR):
			counts.water += 1
		else:
			counts.triangulation_failures += 1
		await _maybe_yield()
	for road in map.roads:
		if road.kind in OsmBake.SIDEWALK_KINDS:  # drawn from `sidewalks` instead
			continue
		_add_line(flat, road.points, road.width, ROAD_Y, ROAD_COLOR)
		counts.roads += 1
		await _maybe_yield()
	for line in map.sidewalks:
		_add_line(flat, line, SIDEWALK_WIDTH, SIDEWALK_Y, SIDEWALK_COLOR)
		await _maybe_yield()
	await _emit(buildings, solid, true)
	await _emit(surfaces, flat, false)
	return counts


func _maybe_yield() -> void:
	if Time.get_ticks_usec() - _last_yield >= frame_budget_usec:
		yields += 1
		await get_tree().process_frame
		_last_yield = Time.get_ticks_usec()


func _add_ground(bounds: Rect2) -> void:
	var area := bounds.grow(GROUND_MARGIN)
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	ground.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(area.size.x, GROUND_THICKNESS, area.size.y)
	shape.shape = box
	shape.position = Vector3(area.get_center().x, -GROUND_THICKNESS / 2.0, area.get_center().y)
	ground.add_child(shape)
	var plane := PlaneMesh.new()
	plane.size = area.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = GROUND_COLOR
	plane.material = mat
	var mesh := MeshInstance3D.new()
	mesh.mesh = plane
	mesh.position = Vector3(area.get_center().x, 0.0, area.get_center().y)
	ground.add_child(mesh)
	add_child(ground)


func _chunk(store: Dictionary, p: Vector2) -> Dictionary:
	var key := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
	if not store.has(key):
		store[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray()}
	return store[key]


## Appends a triangle wound clockwise about `normal`, whatever order a, b, c arrive in.
func _tri(chunk: Dictionary, a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color) -> void:
	if (b - a).cross(c - a).dot(normal) > 0.0:
		var t := b
		b = c
		c = t
	chunk.v.append_array([a, b, c])
	chunk.n.append_array([normal, normal, normal])
	chunk.c.append_array([color, color, color])


## Drops repeated points, including a closing point equal to the first.
func _clean(ring: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in ring:
		if out.is_empty() or not out[out.size() - 1].is_equal_approx(p):
			out.append(p)
	while out.size() > 1 and out[0].is_equal_approx(out[out.size() - 1]):
		out.remove_at(out.size() - 1)
	return out


func _centre(ring: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for p in ring:
		sum += p
	return sum / ring.size()


## Buildings take their colour from the palette by id, so a Map always looks the same.
func _palette_color(id: int) -> Color:
	return PALETTE[id % PALETTE.size()]


## Roof and walls. Returns false when the footprint cannot be triangulated.
func _add_building(store: Dictionary, b: Dictionary) -> bool:
	var ring := _clean(b.footprint)
	if ring.size() < 3:
		return false
	var tris := Geometry2D.triangulate_polygon(ring)
	if tris.is_empty():
		return false
	if not Geometry2D.is_polygon_clockwise(ring):
		ring.reverse()
	var chunk := _chunk(store, _centre(ring))
	var color := _palette_color(int(b.id))
	var h: float = b.height
	# `ring` may have been reversed after triangulating, so index through the original order.
	var original := _clean(b.footprint)
	for i in range(0, tris.size(), 3):
		var a := original[tris[i]]
		var bb := original[tris[i + 1]]
		var c := original[tris[i + 2]]
		_tri(chunk, Vector3(a.x, h, a.y), Vector3(bb.x, h, bb.y), Vector3(c.x, h, c.y), Vector3.UP, color)
	# Geometry2D "clockwise" is A < 0 in (x, z): the outward side of edge d is (-d.y, d.x).
	for i in ring.size():
		var p := ring[i]
		var q := ring[(i + 1) % ring.size()]
		var d := q - p
		var n := Vector3(-d.y, 0.0, d.x).normalized()
		var p0 := Vector3(p.x, 0.0, p.y)
		var q0 := Vector3(q.x, 0.0, q.y)
		var p1 := Vector3(p.x, h, p.y)
		var q1 := Vector3(q.x, h, q.y)
		_tri(chunk, p0, q0, q1, n, color)
		_tri(chunk, p0, q1, p1, n, color)
	return true


func _add_ring(store: Dictionary, ring_in: PackedVector2Array, y: float, color: Color) -> bool:
	var ring := _clean(ring_in)
	if ring.size() < 3:
		return false
	var tris := Geometry2D.triangulate_polygon(ring)
	if tris.is_empty():
		return false
	var chunk := _chunk(store, _centre(ring))
	for i in range(0, tris.size(), 3):
		var a := ring[tris[i]]
		var b := ring[tris[i + 1]]
		var c := ring[tris[i + 2]]
		_tri(chunk, Vector3(a.x, y, a.y), Vector3(b.x, y, b.y), Vector3(c.x, y, c.y), Vector3.UP, color)
	return true


## One quad per segment, each end lengthened by ROAD_OVERLAP x width to hide gaps.
func _add_line(store: Dictionary, points: PackedVector2Array, width: float, y: float, color: Color) -> void:
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		if a.is_equal_approx(b):
			continue
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x) * width * 0.5
		var a2 := a - dir * width * ROAD_OVERLAP
		var b2 := b + dir * width * ROAD_OVERLAP
		var chunk := _chunk(store, (a + b) * 0.5)
		var v0 := Vector3(a2.x + side.x, y, a2.y + side.y)
		var v1 := Vector3(b2.x + side.x, y, b2.y + side.y)
		var v2 := Vector3(b2.x - side.x, y, b2.y - side.y)
		var v3 := Vector3(a2.x - side.x, y, a2.y - side.y)
		_tri(chunk, v0, v1, v2, Vector3.UP, color)
		_tri(chunk, v0, v2, v3, Vector3.UP, color)


## A coroutine: mesh and collision creation is the costly part, so it yields per chunk.
func _emit(parent: Node3D, store: Dictionary, collide: bool) -> void:
	for key in store:
		var chunk: Dictionary = store[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = chunk.v
		arrays[Mesh.ARRAY_NORMAL] = chunk.n
		arrays[Mesh.ARRAY_COLOR] = chunk.c
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, _material)
		var instance := MeshInstance3D.new()
		instance.name = "Chunk_%d_%d" % [key.x, key.y]
		instance.mesh = mesh
		parent.add_child(instance)
		if collide:
			var body := StaticBody3D.new()
			body.collision_layer = 1
			var shape := CollisionShape3D.new()
			var concave := ConcavePolygonShape3D.new()
			concave.set_faces(chunk.v)
			shape.shape = concave
			body.add_child(shape)
			instance.add_child(body)
		await _maybe_yield()
