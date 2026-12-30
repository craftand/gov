class_name MapData
extends RefCounted
## MapData v1: the engine-neutral description of a Map in local metres (ADR-0002).
## x is east, z is south; a Vector2 holds (x, z).

const VERSION := 1
## Every number in a baked Map is rounded to this many metres.
const PRECISION := 0.01
const KEYS: Array[String] = [
	"version", "name", "attribution", "origin", "bounds", "terrain",
	"buildings", "roads", "water", "parks", "sidewalks", "crossings",
]
## The keys that hold lists; a subset of KEYS.
const LIST_KEYS: Array[String] = ["buildings", "roads", "water", "parks", "sidewalks", "crossings"]

var name: String
var attribution: String
var bounds: Rect2
var buildings: Array[Dictionary] = []
var roads: Array[Dictionary] = []
var water: Array[PackedVector2Array] = []
var parks: Array[PackedVector2Array] = []
var sidewalks: Array[PackedVector2Array] = []
var crossings: PackedVector2Array = PackedVector2Array()


## One line per problem; empty when the dictionary is valid MapData.
static func problems(data: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for key in KEYS:
		if not data.has(key):
			out.append("missing key: %s" % key)
	if data.has("version") and data.version != VERSION:
		out.append("unsupported version: %s" % str(data.version))
	if data.has("bounds") and not _is_bounds(data.bounds):
		out.append("bounds must be 4 numbers")
	for key in LIST_KEYS:
		if data.has(key) and not data[key] is Array:
			out.append("%s must be a list" % key)
	if data.get("buildings") is Array:
		for b in data.buildings:
			if not (b is Dictionary and b.has("id") and b.has("height") and b.has("footprint")):
				out.append("building without id, height and footprint")
				continue
			if not b.footprint is Array or b.footprint.size() < 3:
				out.append("building %s: ring under 3 points" % str(b.id))
			if not (b.height is float or b.height is int) or b.height <= 0.0:
				out.append("building %s: height must be above 0" % str(b.id))
	for key in ["parks", "water"]:
		if data.get(key) is Array:
			for ring in data[key]:
				if not ring is Array or ring.size() < 3:
					out.append("%s: ring under 3 points" % key)
	return out


static func from_dict(data: Dictionary) -> MapData:
	var map := MapData.new()
	map.name = data.name
	map.attribution = data.attribution
	var b: Array = data.bounds
	map.bounds = Rect2(b[0], b[1], b[2], b[3])
	for item in data.buildings:
		map.buildings.append({"id": int(item.id), "height": float(item.height), "footprint": _points(item.footprint)})
	for item in data.roads:
		map.roads.append({"kind": String(item.kind), "width": float(item.width), "points": _points(item.points)})
	for ring in data.water:
		map.water.append(_points(ring))
	for ring in data.parks:
		map.parks.append(_points(ring))
	for line in data.sidewalks:
		map.sidewalks.append(_points(line))
	map.crossings = _points(data.crossings)
	return map


static func load_file(path: String) -> MapData:
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text)
	if not data is Dictionary:
		push_error("MapData: %s is missing or not a JSON object" % path)
		return null
	var found := problems(data)
	if not found.is_empty():
		push_error("MapData: %s is invalid: %s" % [path, "; ".join(found)])
		return null
	return from_dict(data)


static func _is_bounds(value: Variant) -> bool:
	if not value is Array or value.size() != 4:
		return false
	for n in value:
		if not (n is float or n is int):
			return false
	return true


static func _points(list: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in list:
		out.append(Vector2(p[0], p[1]))
	return out
