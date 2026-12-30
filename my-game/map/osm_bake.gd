class_name OsmBake
extends RefCounted
## Bake: turns an Overpass JSON response into a MapData dictionary (ADR-0002).
## Expects node elements alongside ways and relations (`out body; >; out skel;`).

const CREDIT := "Map data © OpenStreetMap contributors, available under the ODbL — openstreetmap.org/copyright"
const M_PER_LAT := 110540.0
const M_PER_LON_AT_EQUATOR := 111320.0
const METRES_PER_LEVEL := 3.2


static func bake(overpass: Dictionary, area: Dictionary) -> Dictionary:
	var origin: Dictionary = area.origin
	var nodes := {}
	var ways := {}
	for e in overpass.elements:
		if e.type == "node":
			nodes[int(e.id)] = project(e.lat, e.lon, origin)
		elif e.type == "way":
			ways[int(e.id)] = e
	var nw := project(area.north, area.west, origin)
	var se := project(area.south, area.east, origin)
	var bounds := Rect2(nw, se - nw)

	var buildings: Array = []
	for e in overpass.elements:
		if not e.get("tags", {}).has("building"):
			continue
		var rings: Array[PackedVector2Array] = []
		if e.type == "way":
			rings.append(_open_ring(_way_points(e, nodes)))
		elif e.type == "relation":
			var outers: Array[PackedVector2Array] = []
			for m in e.get("members", []):
				if m.type == "way" and m.role == "outer" and ways.has(int(m.ref)):
					outers.append(_way_points(ways[int(m.ref)], nodes))
			for ring in stitch(outers, true):
				if ring.size() > 1 and ring[0] == ring[ring.size() - 1]:
					rings.append(_open_ring(ring))
		for ring in rings:
			if ring.size() < 3 or not bounds.has_point(_centre(ring)):
				continue
			buildings.append({"id": int(e.id), "height": _height(e, ring), "footprint": _to_json(ring)})

	return {
		"version": MapData.VERSION,
		"name": area.name,
		"attribution": CREDIT,
		"origin": {"lat": origin.lat, "lon": origin.lon},
		"bounds": [bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y],
		"terrain": null,
		"buildings": buildings,
		"roads": [],
		"water": [],
		"parks": [],
		"sidewalks": [],
		"crossings": [],
	}


## Local metres from the origin: x east, z south, rounded to 0.01.
static func project(lat: float, lon: float, origin: Dictionary) -> Vector2:
	var x: float = (lon - origin.lon) * M_PER_LON_AT_EQUATOR * cos(deg_to_rad(origin.lat))
	var z: float = -(lat - origin.lat) * M_PER_LAT
	return Vector2(snappedf(x, 0.01), snappedf(z, 0.01))


## Joins lines that share end points into chains or closed rings (first == last).
## With may_reverse, lines may be flipped to fit.
static func stitch(lines: Array[PackedVector2Array], may_reverse: bool) -> Array[PackedVector2Array]:
	var pending: Array[PackedVector2Array] = lines.duplicate()
	var out: Array[PackedVector2Array] = []
	while not pending.is_empty():
		var chain: PackedVector2Array = pending.pop_front()
		var grew := true
		while grew and chain[0] != chain[chain.size() - 1]:
			grew = false
			for i in pending.size():
				var line := pending[i]
				var joined := _join(chain, line, may_reverse)
				if not joined.is_empty():
					chain = joined
					pending.remove_at(i)
					grew = true
					break
		out.append(chain)
	return out


## chain + line when they share an end point, else an empty array.
static func _join(chain: PackedVector2Array, line: PackedVector2Array, may_reverse: bool) -> PackedVector2Array:
	var rev := PackedVector2Array(line)
	rev.reverse()
	var tail := chain[chain.size() - 1]
	var head := chain[0]
	if line[0] == tail:
		return chain + line.slice(1)
	if line[line.size() - 1] == head:
		return line.slice(0, line.size() - 1) + chain
	if may_reverse:
		if line[line.size() - 1] == tail:
			return chain + rev.slice(1)
		if line[0] == head:
			return rev.slice(0, rev.size() - 1) + chain
	return PackedVector2Array()


static func _way_points(way: Dictionary, nodes: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for id in way.nodes:
		if nodes.has(int(id)):
			out.append(nodes[int(id)])
	return out


static func _open_ring(points: PackedVector2Array) -> PackedVector2Array:
	var ring := PackedVector2Array(points)
	if ring.size() > 1 and ring[0] == ring[ring.size() - 1]:
		ring.remove_at(ring.size() - 1)
	return ring


static func _to_json(points: PackedVector2Array) -> Array:
	var out := []
	for p in points:
		out.append([p.x, p.y])
	return out


static func _centre(ring: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for p in ring:
		sum += p
	return sum / ring.size()


static func _area(ring: PackedVector2Array) -> float:
	var twice := 0.0
	for i in ring.size():
		var a := ring[i]
		var b := ring[(i + 1) % ring.size()]
		twice += a.x * b.y - b.x * a.y
	return absf(twice) / 2.0


## `height` tag, then `building:levels`, then rules keyed on the id so every Bake is identical.
static func _height(element: Dictionary, ring: PackedVector2Array) -> float:
	var tags: Dictionary = element.tags
	if tags.has("height") and String(tags.height).to_float() > 0.0:
		return String(tags.height).to_float()
	if tags.has("building:levels") and String(tags["building:levels"]).to_float() > 0.0:
		return String(tags["building:levels"]).to_float() * METRES_PER_LEVEL
	var t := (int(element.id) % 1000) / 1000.0
	match tags.building:
		"garage", "shed", "roof":
			return 3.0
		"church":
			return 18.0
	var area := _area(ring)
	if area < 80.0:
		return 4.0 + 2.0 * t
	if area < 250.0:
		return 7.0 + 4.0 * t
	if area < 800.0:
		return 9.0 + 6.0 * t
	return 12.0 + 10.0 * t
