extends SceneTree
## Bake command line: mise run bake. Rewrites maps/saint_john_uptown.json from the saved Overpass response.

const SOURCE := "res://maps/source/saint_john_uptown.osm.json.gz"
const TARGET := "res://maps/saint_john_uptown.json"


func _init() -> void:
	var source := OsmBake.read_overpass(SOURCE)
	var reason := OsmBake.source_problem(source)
	if not reason.is_empty():
		_fail(["cannot bake %s: %s" % [SOURCE, reason]])
		return
	var found := PackedStringArray()
	reason = OsmBake.coast_problem(source, OsmBake.UPTOWN)
	if not reason.is_empty():
		found.append(reason)
	var map := OsmBake.bake(source, OsmBake.UPTOWN)
	reason = OsmBake.result_problem(map)
	if not reason.is_empty():
		found.append(reason)
	found.append_array(MapData.problems(map))
	if not found.is_empty():
		_fail(found)
		return
	for key in MapData.LIST_KEYS:
		print("%s %d" % [key, map[key].size()])
	var file := FileAccess.open(TARGET, FileAccess.WRITE)
	if file == null:
		_fail(["cannot write %s" % TARGET])
		return
	file.store_string(OsmBake.to_text(map))
	file.close()
	quit(0)


## Prints every line to stderr and quits 1. Nothing has been written when this runs.
func _fail(lines: Array) -> void:
	for line in lines:
		printerr(line)
	quit(1)
