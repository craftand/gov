extends TestCase

const ORIGIN := {"lat": 45.2737, "lon": -66.0582}
const M_PER_LAT := 110540.0
const CREDIT := "Map data © OpenStreetMap contributors, available under the ODbL — openstreetmap.org/copyright"

func _area() -> Dictionary:
	var a := _latlon(500.0, 500.0)
	var b := _latlon(-500.0, -500.0)
	return {"name": "test", "origin": ORIGIN, "south": b.x, "west": b.y, "north": a.x, "east": a.y}


# Metre offsets (east, north) from the origin to (lat, lon) as a Vector2(lat, lon).
func _latlon(east: float, north: float) -> Vector2:
	var m_per_lon := 111320.0 * cos(deg_to_rad(ORIGIN.lat))
	return Vector2(ORIGIN.lat + north / M_PER_LAT, ORIGIN.lon + east / m_per_lon)


# Overpass `out geom` geometry: [{lat, lon}, ...] for (east, north) offsets.
func _geometry(offsets: Array) -> Array:
	var out := []
	for o in offsets:
		var ll := _latlon(o[0], o[1])
		out.append({"lat": ll.x, "lon": ll.y})
	return out


func _square(cx: float, cy: float, size: float) -> Array:
	var h := size / 2.0
	return [[cx - h, cy - h], [cx + h, cy - h], [cx + h, cy + h], [cx - h, cy + h]]


func _closed(offsets: Array) -> Array:
	return offsets + [offsets[0]]


func _building_way(id: int, offsets: Array, tags: Dictionary) -> Dictionary:
	return {"type": "way", "id": id, "geometry": _geometry(_closed(offsets)), "tags": tags}


func _baked(elements: Array) -> Dictionary:
	return OsmBake.bake({"elements": elements}, _area())


func _height_of(tags: Dictionary, id: int = 500) -> float:
	var data := _baked([_building_way(id, _square(0, 0, 10), tags)])
	return data.buildings[0].height


func test_axes() -> void:
	near(OsmBake.project(45.2747, -66.0582, ORIGIN), Vector2(0, -110.54), 0.05, "north is -z")
	near(OsmBake.project(45.2737, -66.0572, ORIGIN), Vector2(78.34, 0), 0.05, "east is +x")


func test_height_from_tags() -> void:
	near(_height_of({"building": "yes", "height": "50"}), 50.0, 0.001, "height number")
	near(_height_of({"building": "yes", "height": "6 m"}), 6.0, 0.001, "height with unit")
	near(_height_of({"building": "yes", "building:levels": "4"}), 12.8, 0.001, "levels")
	near(_height_of({"building": "yes", "height": "20", "building:levels": "4"}), 20.0, 0.001, "height wins")


func test_height_from_rules() -> void:
	near(_height_of({"building": "yes"}), 9.0, 0.001, "100 m2, id 500")
	near(_height_of({"building": "garage"}), 3.0, 0.001, "garage")
	near(_height_of({"building": "church"}), 18.0, 0.001, "church")


func test_footprint_is_open_ring() -> void:
	var data := _baked([_building_way(500, _square(0, 0, 10), {"building": "yes"})])
	eq(data.buildings.size(), 1, "one building")
	eq(data.buildings[0].footprint.size(), 4, "open ring has 4 points")
	eq(data.buildings[0].id, 500, "id")


func test_building_relation() -> void:
	var o := [[-10, -10], [10, -10], [10, 10], [-10, 10]]
	var elements := [
		{"type": "relation", "id": 9, "tags": {"building": "yes", "type": "multipolygon"}, "members": [
			{"type": "way", "ref": 1, "role": "outer", "geometry": _geometry([o[0], o[1], o[2]])},
			{"type": "way", "ref": 2, "role": "outer", "geometry": _geometry([o[0], o[3], o[2]])},
			{"type": "way", "ref": 3, "role": "inner", "geometry": _geometry(_closed(_square(0, 0, 4)))},
		]},
	]
	var data := _baked(elements)
	eq(data.buildings.size(), 1, "one building")
	eq(data.buildings[0].footprint.size(), 4, "outer ring only")


func test_problems_reports_bad_buildings() -> void:
	var data := _baked([_building_way(500, _square(0, 0, 10), {"building": "yes"})])
	var flat := data.duplicate(true)
	flat.buildings[0].height = 0.0
	eq(MapData.problems(flat).size(), 1, "height 0")
	var thin := data.duplicate(true)
	thin.buildings[0].footprint = [[0, 0], [1, 1]]
	eq(MapData.problems(thin).size(), 1, "ring under 3 points")
	var bare := data.duplicate(true)
	bare.buildings = [{"id": 1}]
	ok(MapData.problems(bare).size() >= 1, "building missing keys is a problem, not a crash")


func test_building_outside_area_is_dropped() -> void:
	var data := _baked([_building_way(500, _square(800, 0, 10), {"building": "yes"})])
	eq(data.buildings.size(), 0, "outside bounds")


func test_problems() -> void:
	var data := _baked([_building_way(500, _square(0, 0, 10), {"building": "yes"})])
	eq(data.attribution, CREDIT, "credit text")
	eq(MapData.problems(data), PackedStringArray(), "baked result is valid")
	var wrong_version := data.duplicate(true)
	wrong_version.version = 2
	eq(MapData.problems(wrong_version).size(), 1, "version 2")
	var no_roads := data.duplicate(true)
	no_roads.erase("roads")
	eq(MapData.problems(no_roads).size(), 1, "missing roads")
