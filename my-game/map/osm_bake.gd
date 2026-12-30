class_name OsmBake
extends RefCounted
## Bake: turns an Overpass JSON response into a MapData dictionary (ADR-0002).
## Reads the `out geom;` shape: ways and relation members carry inline `geometry` [{lat, lon}].

const CREDIT := "Map data © OpenStreetMap contributors, available under the ODbL — openstreetmap.org/copyright"
const M_PER_LAT := 110540.0
const M_PER_LON_AT_EQUATOR := 111320.0
const METRES_PER_LEVEL := 3.2
const UPTOWN := {
	"name": "Saint John uptown",
	"origin": {"lat": 45.2737, "lon": -66.0582},
	"south": 45.255, "west": -66.085, "north": 45.285, "east": -66.035,
}
const ROAD_WIDTHS := {
	"motorway": 12.0, "trunk": 12.0, "primary": 12.0, "secondary": 10.0, "tertiary": 9.0,
	"residential": 7.0, "unclassified": 7.0, "living_street": 7.0, "service": 4.0, "track": 4.0,
	"footway": 2.5, "cycleway": 2.5, "path": 2.5, "pedestrian": 2.5, "steps": 2.5,
}
## Highway kinds a Human can walk on; a living_street is a road with cars, so it is not one.
const SIDEWALK_KINDS: Array[String] = ["footway", "path", "pedestrian"]
## `footway=` values that are not somewhere to walk along: crossings have their own list and islands are kerbs in the road.
const NON_SIDEWALK_FOOTWAYS: Array[String] = ["crossing", "traffic_island"]


static func bake(overpass: Dictionary, area: Dictionary) -> Dictionary:
	var origin: Dictionary = area.origin
	var bounds := _bounds(area)
	var box := _box(bounds)
	var roads := _roads(overpass, origin, box)
	return {
		"version": MapData.VERSION,
		"name": area.name,
		"attribution": CREDIT,
		"origin": {"lat": origin.lat, "lon": origin.lon},
		"bounds": _numbers([bounds.position.x, bounds.position.y, bounds.size.x, bounds.size.y]),
		"terrain": null,
		"buildings": _buildings(overpass, origin, bounds),
		"roads": roads.roads,
		"water": _water(overpass, origin, bounds, box),
		"parks": _parks(overpass, origin, box),
		"sidewalks": roads.sidewalks,
		"crossings": _crossings(overpass, origin, bounds),
	}


## Why a source cannot be baked, or "" when it can. An unreadable source arrives as no elements.
static func source_problem(overpass: Dictionary) -> String:
	if not overpass.get("elements") is Array or overpass.elements.is_empty():
		return "Overpass response has no elements"
	return ""


## Why a baked map must not replace the committed one, or "" when it can.
static func result_problem(map: Dictionary) -> String:
	if map.buildings.is_empty() or map.roads.is_empty():
		return "baked map has %d buildings and %d roads" % [map.buildings.size(), map.roads.size()]
	return ""


## Why the sea cannot be built from the coastlines, or "" when it can. A coastline that ends inside
## the area would otherwise be dropped silently and flood the Map.
static func coast_problem(overpass: Dictionary, area: Dictionary) -> String:
	var bounds := _bounds(area)
	var found := OsmWater.problems(stitch(_coastlines(overpass, area.origin), false), bounds, _box(bounds))
	return "; ".join(found)


## Reads a gzipped Overpass JSON response (`out geom;`).
static func read_overpass(path: String) -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(path)
	var text := bytes.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP).get_string_from_utf8()
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		push_error("OsmBake: %s is missing or not a gzipped Overpass JSON object" % path)
		return {"elements": []}
	return data


## Compact JSON plus a newline: the committed MapData file format.
static func to_text(map: Dictionary) -> String:
	return JSON.stringify(map) + "\n"


static func _buildings(overpass: Dictionary, origin: Dictionary, bounds: Rect2) -> Array:
	var out: Array = []
	for e in overpass.elements:
		if not e.get("tags", {}).has("building"):
			continue
		for ring in _outer_rings(e, origin):
			if ring.size() < 3 or not bounds.has_point(_centre(ring)):
				continue
			out.append({"id": int(e.id), "height": _height(e, ring), "footprint": _to_json(ring)})
	return out


## {roads, sidewalks}: highways clipped to the box; the walkable kinds are copied to sidewalks.
static func _roads(overpass: Dictionary, origin: Dictionary, box: PackedVector2Array) -> Dictionary:
	var roads: Array = []
	var sidewalks: Array = []
	for e in overpass.elements:
		var tags: Dictionary = e.get("tags", {})
		if e.type != "way" or not tags.has("highway") or tags.get("indoor") == "yes":
			continue
		var kind := _road_kind(tags.highway)
		if kind.is_empty():
			continue
		for piece in _clip_line(_geometry_points(e, origin), box):
			roads.append({"kind": kind, "width": _road_width(kind), "points": _to_json(piece)})
			if kind in SIDEWALK_KINDS and tags.get("footway", "") not in NON_SIDEWALK_FOOTWAYS:
				sidewalks.append(_to_json(piece))
	return {"roads": roads, "sidewalks": sidewalks}


## Sea from natural=coastline ways (direction kept), plus natural=water ways and relations.
static func _water(overpass: Dictionary, origin: Dictionary, bounds: Rect2, box: PackedVector2Array) -> Array:
	var areas: Array[PackedVector2Array] = []
	for e in overpass.elements:
		if e.get("tags", {}).get("natural") == "water":
			if e.type == "way":
				var pts := _geometry_points(e, origin)
				if pts.size() > 3 and pts[0] == pts[pts.size() - 1]:
					areas.append(_open_ring(pts))
			else:
				areas.append_array(_outer_rings(e, origin))
	var out: Array = []
	for ring in OsmWater.polygons(stitch(_coastlines(overpass, origin), false), areas, bounds, box):
		out.append(_to_json(ring))
	return out


static func _coastlines(overpass: Dictionary, origin: Dictionary) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for e in overpass.elements:
		if e.type == "way" and e.get("tags", {}).get("natural") == "coastline":
			out.append(_geometry_points(e, origin))
	return out


static func _bounds(area: Dictionary) -> Rect2:
	var nw := project(area.north, area.west, area.origin)
	var se := project(area.south, area.east, area.origin)
	return Rect2(nw, Vector2(snappedf(se.x - nw.x, MapData.PRECISION), snappedf(se.y - nw.y, MapData.PRECISION)))


## The four corners of the bounds, clockwise from the top-left (z grows south).
static func _box(bounds: Rect2) -> PackedVector2Array:
	return PackedVector2Array([
		bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)])


static func _crossings(overpass: Dictionary, origin: Dictionary, bounds: Rect2) -> Array:
	var out: Array = []
	for e in overpass.elements:
		if e.type == "node" and e.get("tags", {}).get("highway") == "crossing":
			var p := project(e.lat, e.lon, origin)
			if bounds.has_point(p):
				out.append(_numbers([p.x, p.y]))
	return out


static func _parks(overpass: Dictionary, origin: Dictionary, box: PackedVector2Array) -> Array:
	var out: Array = []
	for e in overpass.elements:
		var tags: Dictionary = e.get("tags", {})
		var is_road: bool = e.type == "way" and tags.has("highway") and tags.get("indoor") != "yes"
		if is_road or not _is_park(tags):
			continue
		for ring in _outer_rings(e, origin):
			if ring.size() < 3:
				continue
			for piece in Geometry2D.intersect_polygons(ring, box):
				if not Geometry2D.is_polygon_clockwise(piece):
					out.append(_to_json(piece))
	return out


## Open rings of a way, or of a relation's outer members stitched together; inner rings are ignored.
static func _outer_rings(element: Dictionary, origin: Dictionary) -> Array[PackedVector2Array]:
	var rings: Array[PackedVector2Array] = []
	if element.type == "way":
		rings.append(_open_ring(_geometry_points(element, origin)))
	elif element.type == "relation":
		var outers: Array[PackedVector2Array] = []
		for m in element.get("members", []):
			if m.type == "way" and m.role == "outer":
				outers.append(_geometry_points(m, origin))
		for ring in stitch(outers, true):
			if ring.size() > 1 and ring[0] == ring[ring.size() - 1]:
				rings.append(_open_ring(ring))
	return rings


static func _road_kind(highway: String) -> String:
	if ROAD_WIDTHS.has(highway) or highway.ends_with("_link"):
		return highway
	return ""


static func _road_width(kind: String) -> float:
	return ROAD_WIDTHS.get(kind, 6.0)


static func _is_park(tags: Dictionary) -> bool:
	return tags.get("leisure") == "park" or tags.get("landuse") == "grass" or tags.get("natural") == "wood"


## The points rounded to MapData.PRECISION.
static func snap(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(Vector2(snappedf(p.x, MapData.PRECISION), snappedf(p.y, MapData.PRECISION)))
	return out


static func _clip_line(line: PackedVector2Array, box: PackedVector2Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if line.size() < 2:
		return out
	for piece in Geometry2D.intersect_polyline_with_polygon(line, box):
		if piece.size() >= 2:
			out.append(snap(piece))
	return out


## Local metres from the origin: x east, z south, rounded to 0.01.
static func project(lat: float, lon: float, origin: Dictionary) -> Vector2:
	var x: float = (lon - origin.lon) * M_PER_LON_AT_EQUATOR * cos(deg_to_rad(origin.lat))
	var z: float = -(lat - origin.lat) * M_PER_LAT
	return Vector2(snappedf(x, MapData.PRECISION), snappedf(z, MapData.PRECISION))


## Joins lines that share end points into chains or closed rings (first == last).
## With may_reverse, lines may be flipped to fit.
static func stitch(lines: Array[PackedVector2Array], may_reverse: bool) -> Array[PackedVector2Array]:
	var pending: Array[PackedVector2Array] = lines.duplicate()
	var out: Array[PackedVector2Array] = []
	while not pending.is_empty():
		var chain: PackedVector2Array = pending.pop_front()
		if chain.is_empty():
			continue
		var grew := true
		while grew and chain[0] != chain[chain.size() - 1]:
			grew = false
			for i in pending.size():
				var line := pending[i]
				if line.is_empty():
					continue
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


static func _geometry_points(element: Dictionary, origin: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	for g in element.get("geometry", []):
		out.append(project(g.lat, g.lon, origin))
	return out


static func _open_ring(points: PackedVector2Array) -> PackedVector2Array:
	var ring := PackedVector2Array(points)
	if ring.size() > 1 and ring[0] == ring[ring.size() - 1]:
		ring.remove_at(ring.size() - 1)
	return ring


## Rounds float32-widened values back to 0.01 so the JSON shows no float32 noise.
static func _numbers(values: Array) -> Array:
	var out := []
	for v in values:
		out.append(snappedf(v, MapData.PRECISION))
	return out


static func _to_json(points: PackedVector2Array) -> Array:
	var out := []
	for p in points:
		out.append(_numbers([p.x, p.y])) # rounded in float64: a Vector2 would bring the float32 noise back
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
