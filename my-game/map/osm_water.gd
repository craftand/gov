class_name OsmWater
extends RefCounted
## Bake step: water polygons from OSM coastlines (sea on the right of the line) and water areas.

const EDGE_TOLERANCE := 0.1
## Distance below which a corner counts as already reached on the perimeter walk.
const CORNER_EPSILON := MapData.PRECISION


## Water polygons clipped to bounds (`box` is its four corners). `coast` are stitched coastline
## chains in OSM direction; `areas` are open water rings. An area already in the output is kept once.
static func polygons(coast: Array[PackedVector2Array], areas: Array[PackedVector2Array], bounds: Rect2, box: PackedVector2Array) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = _sea(coast, bounds, box)
	for ring in areas:
		if ring.size() < 3:
			continue
		for piece in Geometry2D.intersect_polygons(ring, box):
			if Geometry2D.is_polygon_clockwise(piece) or piece.size() < 3:
				continue
			var rounded := OsmBake.snap(piece)
			if not out.has(rounded):
				out.append(rounded)
	return out


## One line per coastline the sea cannot be built from: an open chain with an end inside the bounds
## (a missing way) or a closed one (an island) that touches them. Empty when the sea can be built.
static func problems(coast: Array[PackedVector2Array], bounds: Rect2, box: PackedVector2Array) -> PackedStringArray:
	var out := PackedStringArray()
	for chain in coast:
		if chain.size() < 2:
			continue
		var closed := chain[0] == chain[chain.size() - 1]
		for piece in Geometry2D.intersect_polyline_with_polygon(chain, box):
			if closed:
				out.append("closed coastline inside the bounds near %s is not handled" % str(piece[0]))
				break
			for end in [piece[0], piece[piece.size() - 1]]:
				if not _on_edge(end, bounds):
					out.append("coastline ends inside the bounds at %s: a way is missing" % str(end))
	return out


static func _sea(coast: Array[PackedVector2Array], bounds: Rect2, box: PackedVector2Array) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = []
	for chain in coast:
		if chain.size() < 2 or chain[0] == chain[chain.size() - 1]:
			continue # closed coastlines (islands) are not handled
		for piece in Geometry2D.intersect_polyline_with_polygon(chain, box):
			if piece.size() >= 2 and _on_edge(piece[0], bounds) and _on_edge(piece[piece.size() - 1], bounds):
				pieces.append(OsmBake.snap(piece))
	var corners := [bounds.size.x, bounds.size.x + bounds.size.y, 2.0 * bounds.size.x + bounds.size.y]
	var length := 2.0 * (bounds.size.x + bounds.size.y)
	var out: Array[PackedVector2Array] = []
	while not pieces.is_empty():
		var first: PackedVector2Array = pieces.pop_back()
		var ring := PackedVector2Array(first)
		while true:
			var at := _perimeter(ring[ring.size() - 1], bounds)
			var best := fposmod(_perimeter(first[0], bounds) - at, length)
			var next := -1
			for i in pieces.size():
				var d := fposmod(_perimeter(pieces[i][0], bounds) - at, length)
				if d < best:
					best = d
					next = i
			var passed := []
			for k in 3:
				var d := fposmod(corners[k] - at, length)
				if d > CORNER_EPSILON and d < best:
					passed.append([d, box[k + 1]])
			var d0 := fposmod(length - at, length) # the top-left corner
			if d0 > CORNER_EPSILON and d0 < best:
				passed.append([d0, box[0]])
			passed.sort_custom(func(a, b): return a[0] < b[0])
			for c in passed:
				ring.append(c[1])
			if next < 0:
				break
			ring.append_array(pieces[next])
			pieces.remove_at(next)
		if ring.size() >= 3:
			out.append(ring)
	return out


static func _on_edge(p: Vector2, r: Rect2) -> bool:
	return minf(minf(absf(p.x - r.position.x), absf(p.x - r.end.x)), minf(absf(p.y - r.position.y), absf(p.y - r.end.y))) <= EDGE_TOLERANCE


## Distance along the edge from the top-left corner: along the top, down the right, back along the bottom, up the left.
static func _perimeter(p: Vector2, r: Rect2) -> float:
	var top := absf(p.y - r.position.y)
	var right := absf(p.x - r.end.x)
	var bottom := absf(p.y - r.end.y)
	var left := absf(p.x - r.position.x)
	var nearest := minf(minf(top, right), minf(bottom, left))
	if nearest == top:
		return clampf(p.x - r.position.x, 0.0, r.size.x)
	if nearest == right:
		return r.size.x + clampf(p.y - r.position.y, 0.0, r.size.y)
	if nearest == bottom:
		return r.size.x + r.size.y + clampf(r.end.x - p.x, 0.0, r.size.x)
	return 2.0 * r.size.x + r.size.y + clampf(r.end.y - p.y, 0.0, r.size.y)

