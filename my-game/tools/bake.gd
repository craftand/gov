extends SceneTree
## Bake command line: mise run bake. Rewrites maps/saint_john_uptown.json from the saved Overpass response.

const SOURCE := "res://maps/source/saint_john_uptown.osm.json.gz"
const TARGET := "res://maps/saint_john_uptown.json"


func _init() -> void:
	var map := OsmBake.bake(OsmBake.read_overpass(SOURCE), OsmBake.UPTOWN)
	var found := MapData.problems(map)
	if not found.is_empty():
		for line in found:
			printerr(line)
		quit(1)
		return
	for key in ["buildings", "roads", "water", "parks", "sidewalks", "crossings"]:
		print("%s %d" % [key, map[key].size()])
	var file := FileAccess.open(TARGET, FileAccess.WRITE)
	if file == null:
		printerr("cannot write %s" % TARGET)
		quit(1)
		return
	file.store_string(OsmBake.to_text(map))
	file.close()
	quit(0)
