extends TestCase

const ORIGIN := {"lat": 45.2737, "lon": -66.0582}
const M_PER_LAT := 110540.0
const CREDIT := "Map data © OpenStreetMap contributors, available under the ODbL — openstreetmap.org/copyright"


func _area() -> Dictionary:
	var a := _latlon(500.0, 500.0)
	var b := _latlon(-500.0, -500.0)
	return {"name": "test", "origin": ORIGIN, "south": b[0], "west": b[1], "north": a[0], "east": a[1]}


## Metre offsets (east, north) from the origin to [lat, lon]. An Array keeps float64;
## a Vector2 is float32 and loses about 0.4 m at these coordinates.
func _latlon(east: float, north: float) -> Array:
	var m_per_lon := 111320.0 * cos(deg_to_rad(ORIGIN.lat))
	return [ORIGIN.lat + north / M_PER_LAT, ORIGIN.lon + east / m_per_lon]


## Overpass `out geom` geometry: [{lat, lon}, ...] for (east, north) offsets.
func _geometry(offsets: Array) -> Array:
	var out := []
	for o in offsets:
		var ll := _latlon(o[0], o[1])
		out.append({"lat": ll[0], "lon": ll[1]})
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


func test_problems_reports_bad_parks_and_water() -> void:
	var data := _baked([_building_way(500, _square(0, 0, 10), {"building": "yes"})])
	var park := data.duplicate(true)
	park.parks = [[[0, 0], [1, 1]]]
	eq(MapData.problems(park).size(), 1, "park ring under 3 points")
	var lake := data.duplicate(true)
	lake.water = [[[0, 0]]]
	eq(MapData.problems(lake).size(), 1, "water ring under 3 points")
	var fine := data.duplicate(true)
	fine.parks = [[[0, 0], [1, 0], [1, 1]]]
	fine.water = [[[0, 0], [1, 0], [1, 1]]]
	eq(MapData.problems(fine), PackedStringArray(), "3-point rings are valid")


func test_problems_reports_wrong_types() -> void:
	var data := _baked([_building_way(500, _square(0, 0, 10), {"building": "yes"})])
	var short_bounds := data.duplicate(true)
	short_bounds.bounds = [0, 0, 1]
	eq(MapData.problems(short_bounds).size(), 1, "bounds with 3 numbers")
	var text_bounds := data.duplicate(true)
	text_bounds.bounds = [0, 0, 1, "x"]
	eq(MapData.problems(text_bounds).size(), 1, "bounds with a string")
	for key in ["buildings", "roads", "water", "parks", "sidewalks", "crossings"]:
		var bad := data.duplicate(true)
		bad[key] = "x"
		eq(MapData.problems(bad).size(), 1, "%s is not a list" % key)
	var no_list := data.duplicate(true)
	no_list.roads = null
	eq(MapData.problems(no_list).size(), 1, "roads is null")


func test_unusable_source_and_result_are_reported() -> void:
	ok(OsmBake.source_problem({"elements": []}) != "", "no elements")
	ok(OsmBake.source_problem({}) != "", "no elements key")
	eq(OsmBake.source_problem({"elements": [{"type": "node"}]}), "", "one element is enough")
	var empty := _baked([])
	ok(OsmBake.result_problem(empty) != "", "empty bake")
	var data := _baked([_building_way(500, _square(0, 0, 10), {"building": "yes"}), _way(1, [[-100, 0], [100, 0]], {"highway": "primary"})])
	eq(OsmBake.result_problem(data), "", "buildings and roads present")


func test_loads_committed_map() -> void:
	var map := MapData.load_file("res://maps/saint_john_uptown.json")
	ok(map != null, "loads")
	if map == null:
		return
	eq(map.buildings.size(), 4630, "buildings")
	eq(map.roads.size(), 3335, "roads")
	eq(map.sidewalks.size(), 1023, "sidewalks: 1048 less 22 traffic islands and 3 living streets")
	eq(map.parks.size(), 433, "parks")
	eq(map.crossings.size(), 277, "crossings")
	near(map.bounds.position, Vector2(-2099.46, -1249.1), 0.01, "bounds origin")
	near(map.bounds.size, Vector2(3916.91, 3316.2), 0.01, "bounds size")
	eq(map.buildings[0].id, 34970056, "first building id")
	near(map.buildings[0].footprint[0], Vector2(-514.81, -298.69), 0.01, "x is east, z is south")
	near(map.crossings[0], Vector2(-243.92, -466.79), 0.01, "first crossing")


func _way(id: int, offsets: Array, tags: Dictionary) -> Dictionary:
	return {"type": "way", "id": id, "geometry": _geometry(offsets), "tags": tags}


func _road_widths(kinds: Array) -> Dictionary:
	var elements := []
	for i in kinds.size():
		elements.append(_way(i + 1, [[-100, i * 10], [100, i * 10]], {"highway": kinds[i]}))
	var out := {}
	for r in _baked(elements).roads:
		out[r.kind] = r.width
	return out


func test_road_kinds_and_widths() -> void:
	var w := _road_widths(["primary", "secondary", "tertiary", "residential", "primary_link", "service", "footway", "proposed"])
	eq(w.get("primary"), 12.0, "primary")
	eq(w.get("secondary"), 10.0, "secondary")
	eq(w.get("tertiary"), 9.0, "tertiary")
	eq(w.get("residential"), 7.0, "residential")
	eq(w.get("primary_link"), 6.0, "primary_link")
	eq(w.get("service"), 4.0, "service")
	eq(w.get("footway"), 2.5, "footway")
	ok(not w.has("proposed"), "proposed is dropped")


func test_road_is_clipped_to_bounds() -> void:
	var data := _baked([_way(1, [[0, 0], [900, 0]], {"highway": "primary"})])
	eq(data.roads.size(), 1, "one road")
	var pts: Array = data.roads[0].points
	near(Vector2(pts[pts.size() - 1][0], pts[pts.size() - 1][1]), Vector2(500, 0), 0.1, "ends at east edge")


func test_sidewalks() -> void:
	var line := [[-100, 0], [100, 0]]
	var data := _baked([
		_way(1, line, {"highway": "footway"}),
		_way(2, line, {"highway": "path"}),
		_way(3, line, {"highway": "pedestrian"}),
		_way(4, line, {"highway": "living_street"}),
		_way(5, line, {"highway": "footway", "footway": "crossing"}),
		_way(6, line, {"highway": "footway", "indoor": "yes"}),
		_way(7, line, {"highway": "steps"}),
		_way(8, line, {"highway": "footway", "footway": "traffic_island"}),
		_way(9, line, {"highway": "footway", "footway": "sidewalk"}),
	])
	eq(data.sidewalks.size(), 4, "footway, path, pedestrian and a footway=sidewalk only")
	eq(data.roads.size(), 8, "the street, the crossing and the island stay in roads")


func test_crossings() -> void:
	var ll := _latlon(10.0, -20.0)
	var data := _baked([{"type": "node", "id": 1, "lat": ll[0], "lon": ll[1], "tags": {"highway": "crossing"}}])
	eq(data.crossings.size(), 1, "one crossing")
	near(Vector2(data.crossings[0][0], data.crossings[0][1]), Vector2(10, 20), 0.1, "x=10, z=20")


func test_parks() -> void:
	var data := _baked([
		_building_way(1, _square(0, 0, 50), {"leisure": "park"}),
		_building_way(2, _square(100, 100, 50), {"landuse": "grass"}),
		_building_way(3, _square(-100, -100, 50), {"natural": "wood"}),
		_building_way(4, _square(480, 0, 100), {"leisure": "park"}),
		_building_way(5, _square(200, 200, 50), {"landuse": "farmland"}),
	])
	eq(data.parks.size(), 4, "three kinds plus one clipped, farmland ignored")
	var xs := []
	for ring in data.parks:
		for p in ring:
			xs.append(p[0])
	ok(xs.max() <= 500.01, "clipped to bounds")


func test_uptown_matches_committed_map() -> void:
	var map := OsmBake.bake(OsmBake.read_overpass("res://maps/source/saint_john_uptown.osm.json.gz"), OsmBake.UPTOWN)
	eq(MapData.problems(map), PackedStringArray(), "problems")
	eq(map.buildings.size(), 4630, "buildings")
	ok(map.sidewalks.size() >= 900, "sidewalks %d" % map.sidewalks.size())
	ok(map.crossings.size() > 200, "crossings %d" % map.crossings.size())
	eq(OsmBake.to_text(map), FileAccess.get_file_as_string("res://maps/saint_john_uptown.json"), "committed file is the Bake of the saved response")


func _coast(id: int, offsets: Array) -> Dictionary:
	return _way(id, offsets, {"natural": "coastline"})


## True when map point (x east, z south) is inside any baked water polygon.
func _wet(data: Dictionary, x: float, z: float) -> bool:
	for ring in data.water:
		if Geometry2D.is_point_in_polygon(Vector2(x, z), _ring_points(ring)):
			return true
	return false


func _ring_points(ring: Array) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for p in ring:
		pts.append(Vector2(p[0], p[1]))
	return pts


func test_coastline_makes_sea_on_its_right() -> void:
	# Heading east, the right hand is south, which is +z.
	var data := _baked([_coast(1, [[-600, 0], [600, 0]])])
	ok(_wet(data, 0, 200), "south of the line is water")
	ok(not _wet(data, 0, -200), "north of the line is land")


func test_reversed_coastline_flips_the_sea() -> void:
	var data := _baked([_coast(1, [[600, 0], [-600, 0]])])
	ok(_wet(data, 0, -200), "north is water")
	ok(not _wet(data, 0, 200), "south is land")


func test_two_coastlines_make_a_channel() -> void:
	# East-bound at z=200 has sea to its south; west-bound at z=-200 has sea to its north.
	var data := _baked([_coast(1, [[-600, -200], [600, -200]]), _coast(2, [[600, 200], [-600, 200]])])
	ok(_wet(data, 0, 300), "south of the east-bound line")
	ok(not _wet(data, 0, 0), "between is land")
	ok(_wet(data, 0, -300), "north of the west-bound line")


func test_split_coastline_is_joined() -> void:
	var data := _baked([_coast(1, [[-600, 0], [0, 0]]), _coast(2, [[0, 0], [600, 0]])])
	eq(data.water.size(), 1, "one polygon")
	ok(_wet(data, 0, 200), "south is water")


func test_water_relation() -> void:
	var ring := _closed(_square(0, 0, 100))
	var half_a := _geometry(ring.slice(0, 3))
	var half_b := _geometry(ring.slice(2, 5))
	var data := _baked([{"type": "relation", "id": 9, "tags": {"natural": "water"}, "members": [
		{"type": "way", "role": "outer", "geometry": half_a},
		{"type": "way", "role": "outer", "geometry": half_b}]}])
	eq(data.water.size(), 1, "one polygon")
	ok(_wet(data, 0, 0), "inside the lake")
	ok(not _wet(data, 200, 0), "outside the lake")


func test_water_way_is_a_polygon() -> void:
	var data := _baked([_building_way(1, _square(0, 0, 100), {"natural": "water"})])
	eq(data.water.size(), 1, "one polygon")
	eq(MapData.problems(data), PackedStringArray(), "valid")


func test_uptown_water() -> void:
	var source := OsmBake.read_overpass("res://maps/source/saint_john_uptown.osm.json.gz")
	var map := OsmBake.bake(source, OsmBake.UPTOWN)
	var at := func(lat: float, lon: float) -> bool:
		var p := OsmBake.project(lat, lon, OsmBake.UPTOWN.origin)
		return _wet(map, p.x, p.y)
	ok(at.call(45.2690, -66.0690), "harbour is water")
	ok(at.call(45.2700, -66.0455), "Courtenay Bay is water")
	ok(not at.call(45.2737, -66.0582), "King Square is land")
	ok(not at.call(45.2771, -66.0718), "Fort Howe is land")
	var wet_buildings := 0
	for b in map.buildings:
		var sum := Vector2.ZERO
		for p in b.footprint:
			sum += Vector2(p[0], p[1])
		sum /= b.footprint.size()
		if _wet(map, sum.x, sum.y):
			wet_buildings += 1
	eq(wet_buildings, 0, "no building in water")
	for ring in map.water:
		ok(not Geometry2D.triangulate_polygon(_ring_points(ring)).is_empty(), "water polygon triangulates")
	eq(OsmBake.coast_problem(source, OsmBake.UPTOWN), "", "every coastline reaches the bounds edge")


func test_water_is_clipped_to_bounds() -> void:
	var data := _baked([_building_way(1, _square(480, 0, 100), {"natural": "water"})])
	eq(data.water.size(), 1, "one polygon")
	var xs := []
	for p in data.water[0]:
		xs.append(p[0])
	ok(xs.max() <= 500.01, "clipped to bounds, max x %s" % str(xs.max()))
	ok(xs.min() >= 429.99, "inside part kept, min x %s" % str(xs.min()))


func test_duplicate_water_area_is_baked_once() -> void:
	var ring := _closed(_square(0, 0, 100))
	var data := _baked([
		_building_way(1, _square(0, 0, 100), {"natural": "water"}),
		{"type": "relation", "id": 9, "tags": {"natural": "water"}, "members": [
			{"type": "way", "role": "outer", "geometry": _geometry(ring)}]},
		_building_way(3, _square(200, 0, 100), {"natural": "water"})])
	eq(data.water.size(), 2, "the repeated lake once, plus the other lake")


func test_coast_problem_flags_a_coastline_that_ends_inside() -> void:
	var area := _area()
	var through := {"elements": [_coast(1, [[-600, 0], [600, 0]])]}
	eq(OsmBake.coast_problem(through, area), "", "crosses the whole area")
	var split := {"elements": [_coast(1, [[-600, 0], [0, 0]]), _coast(2, [[0, 0], [600, 0]])]}
	eq(OsmBake.coast_problem(split, area), "", "joined pieces cross the area")
	var outside := {"elements": [_coast(1, [[-900, 700], [-800, 700]])]}
	eq(OsmBake.coast_problem(outside, area), "", "a coastline outside the area is irrelevant")
	var dangling := {"elements": [_coast(1, [[-600, 0], [0, 0]])]}
	ok(OsmBake.coast_problem(dangling, area) != "", "ends inside the area")
	var gap := {"elements": [_coast(1, [[-600, 0], [-10, 0]]), _coast(2, [[10, 0], [600, 0]])]}
	ok(OsmBake.coast_problem(gap, area) != "", "a missing way leaves two open ends")
	var island := {"elements": [{"type": "way", "id": 3, "geometry": _geometry(_closed(_square(0, 0, 100))), "tags": {"natural": "coastline"}}]}
	ok(OsmBake.coast_problem(island, area) != "", "closed coastline inside the area is not handled")
