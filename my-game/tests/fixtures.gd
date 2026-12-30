class_name Fixtures
extends RefCounted
## Small hand-made MapData for tests.


## One of each kind in a 200 m square; see the numbers in each line.
static func small_map() -> MapData:
	var map := MapData.new()
	map.name = "small"
	map.attribution = "test"
	map.bounds = Rect2(-100, -100, 200, 200)
	map.buildings.append({"id": 1, "height": 12.0, "footprint": rect(30, 30, 40, 40)})
	map.roads.append({"kind": "residential", "width": 7.0, "points": PackedVector2Array([Vector2(-90, -20), Vector2(90, -20)])})
	map.parks.append(rect(-40, 20, -20, 40))
	map.water.append(rect(60, -90, 90, -60))
	map.sidewalks.append(PackedVector2Array([Vector2(-50, 0), Vector2(50, 0)]))
	map.crossings = PackedVector2Array([Vector2(0, -20)])
	return map


static func rect(x0: float, z0: float, x1: float, z1: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)])
