extends RefCounted
## Queries and edits operate on ground coordinates, before the camera projection.
## A polygon is a single open ring (the first vertex is not repeated).

const RoadGraph := preload("res://scripts/world/road_graph.gd")
const EPS := 0.01
const MIN_AREA := 1100.0
const TARGET_AREA := 10500.0


static func bounds(poly: PackedVector2Array) -> Rect2:
	if poly.is_empty():
		return Rect2()
	var box := Rect2(poly[0], Vector2.ZERO)
	for point in poly:
		box = box.expand(point)
	return box


static func _signed_area(poly: PackedVector2Array) -> float:
	# Work about a local origin to retain precision away from the map origin.
	var twice_area := 0.0
	for i in range(2, poly.size()):
		twice_area += (poly[i - 1] - poly[0]).cross(poly[i] - poly[0])
	return twice_area * 0.5


static func area(poly: PackedVector2Array) -> float:
	return absf(_signed_area(poly))


static func center(poly: PackedVector2Array) -> Vector2:
	if poly.size() < 3:
		return bounds(poly).get_center()
	var weighted := Vector2.ZERO
	var weight := 0.0
	for i in range(2, poly.size()):
		var u := poly[i - 1] - poly[0]
		var v := poly[i] - poly[0]
		var cross := u.cross(v)
		weighted += (u + v) * cross
		weight += cross
	if absf(weight) > EPS:
		var centroid := poly[0] + weighted / (weight * 3.0)
		if Geometry2D.is_point_in_polygon(centroid, poly):
			return centroid
	# The centroid of a concave ring can be outside it.
	var triangles := Geometry2D.triangulate_polygon(poly)
	var largest := 0.0
	var interior := poly[0]
	for i in range(0, triangles.size(), 3):
		var a := poly[triangles[i]]
		var b := poly[triangles[i + 1]]
		var c := poly[triangles[i + 2]]
		var size := absf((b - a).cross(c - a))
		if size > largest:
			largest = size
			interior = (a + b + c) / 3.0
	return interior


static func _on_segment(point: Vector2, a: Vector2, b: Vector2) -> bool:
	return point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)) < EPS


static func distance_to_edge(point: Vector2, poly: PackedVector2Array) -> float:
	if not point.is_finite() or poly.size() < 3:
		return 0.0
	var nearest := INF
	for i in poly.size():
		if not poly[i].is_finite():
			return 0.0
		var hit := Geometry2D.get_closest_point_to_segment(point, poly[i - 1], poly[i])
		nearest = minf(nearest, point.distance_to(hit))
	return nearest


static func valid(poly: PackedVector2Array) -> bool:
	var count := poly.size()
	if count < 3 or area(poly) < EPS:
		return false
	for i in count:
		var a := poly[i]
		var b := poly[(i + 1) % count]
		if not a.is_finite() or a.distance_to(b) < EPS:
			return false
		for j in count:
			if j == i or j == (i + 1) % count:
				continue
			# Also catches a collinear edge doubling back or a nonadjacent touch.
			if _on_segment(poly[j], a, b):
				return false
			if j > i + 1 and not (i == 0 and j == count - 1):
				if Geometry2D.segment_intersects_segment(a, b, poly[j], poly[(j + 1) % count]) != null:
					return false
	return true


static func _clean(poly: PackedVector2Array) -> PackedVector2Array:
	var ring := poly.duplicate()
	for i in range(ring.size() - 1, -1, -1):
		if ring.size() < 3:
			return PackedVector2Array()
		if _on_segment(ring[i], ring[i - 1], ring[(i + 1) % ring.size()]):
			ring.remove_at(i)
	if _signed_area(ring) < 0:
		ring.reverse()
	var first := 0
	for i in ring.size():
		if ring[i] < ring[first]:
			first = i
	return ring.slice(first) + ring.slice(0, first)


## Length of boundary shared with the road-facing perimeter, including partial edges.
static func frontage(parcel: PackedVector2Array, block: PackedVector2Array) -> float:
	var total := 0.0
	for i in block.size():
		var origin := block[i - 1]
		var edge := block[i] - origin
		var length := edge.length()
		if length < EPS:
			continue
		var axis := edge / length
		for j in parcel.size():
			var a := parcel[j - 1] - origin
			var b := parcel[j] - origin
			if absf(axis.cross(a)) > EPS or absf(axis.cross(b)) > EPS:
				continue
			var start := clampf(axis.dot(a), 0.0, length)
			var end := clampf(axis.dot(b), 0.0, length)
			total += absf(end - start)
	return total


static func _conserves(before: float, after: float) -> bool:
	return absf(before - after) <= maxf(0.05, 0.00001 * before)


## A through line can cut a concave ring into more than two pieces. Reject such
## cuts atomically instead of connecting separated pieces across empty land.
static func split(poly: PackedVector2Array, a: Vector2, b: Vector2) -> Array[PackedVector2Array]:
	if not a.is_finite() or not b.is_finite() or a.distance_to(b) < EPS or not valid(poly):
		return []
	var axis := a.direction_to(b)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in poly.size():
		var start := poly[i - 1]
		var end := poly[i]
		var from := axis.cross(start - a)
		var to := axis.cross(end - a)
		if (from > EPS and to < -EPS) or (from < -EPS and to > EPS):
			var hit := start.lerp(end, from / (from - to))
			left.append(hit)
			right.append(hit)
		if to >= -EPS:
			left.append(end)
		if to <= EPS:
			right.append(end)
	left = _clean(left)
	right = _clean(right)
	if area(left) < MIN_AREA or area(right) < MIN_AREA or not valid(left) or not valid(right):
		return []
	if not _conserves(area(poly), area(left) + area(right)):
		return []
	return [left, right]


## A sloping partial seam may be microscopically off its parent line after
## quantization. Give the boolean operation the same endpoints on both rings.
static func _insert_seam(poly: PackedVector2Array, other: PackedVector2Array) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for i in poly.size():
		var a := poly[i - 1]
		var b := poly[i]
		var cuts: Array[Vector2] = []
		for point in other:
			if point.distance_to(a) < EPS:
				a = point
			elif point.distance_to(b) >= EPS and _on_segment(point, a, b):
				cuts.append(point)
		cuts.sort_custom(func(u: Vector2, v: Vector2) -> bool:
			return a.distance_squared_to(u) < a.distance_squared_to(v))
		ring.append(a)
		ring.append_array(PackedVector2Array(cuts))
	return ring


static func merge(p: PackedVector2Array, q: PackedVector2Array) -> PackedVector2Array:
	if not valid(p) or not valid(q) or frontage(p, q) < EPS:
		return PackedVector2Array()
	var first := _insert_seam(p, q)
	var second := _insert_seam(q, first)
	var union := Geometry2D.merge_polygons(first, second)
	if union.size() != 1:
		return PackedVector2Array()
	var result := _clean(union[0])
	if not valid(result) or not _conserves(area(p) + area(q), area(result)):
		return PackedVector2Array()
	return result


## Try cuts in the frame of the longest side, then across it. Each child must
## retain road access to the original block, not just to its immediate parent.
static func _divide(parcel: PackedVector2Array, block: PackedVector2Array) -> Array[PackedVector2Array]:
	var longest := Vector2.ZERO
	for i in parcel.size():
		var edge := parcel[i] - parcel[i - 1]
		if edge.length_squared() > longest.length_squared():
			longest = edge
	var axis := longest.normalized()
	var goal := maxi(2, roundi(area(parcel) / TARGET_AREA))
	var fraction := floorf(goal * 0.5) / goal
	for direction: Vector2 in [axis, axis.orthogonal()]:
		var low := INF
		var high := -INF
		for vertex in parcel:
			low = minf(low, direction.dot(vertex))
			high = maxf(high, direction.dot(vertex))
		for ratio: float in [fraction, 1.0 - fraction, 0.5, 0.4, 0.6]:
			var origin := direction * lerpf(low, high, ratio)
			var pair := split(parcel, origin, origin + direction.orthogonal() * 100.0)
			if pair.size() == 2 and frontage(pair[0], block) > EPS and frontage(pair[1], block) > EPS:
				return pair
	return []


static func subdivide(poly: PackedVector2Array) -> Array[PackedVector2Array]:
	if not valid(poly) or area(poly) < MIN_AREA:
		return []
	var pending: Array[PackedVector2Array] = [_clean(poly)]
	var parcels: Array[PackedVector2Array] = []
	while not pending.is_empty():
		var parcel: PackedVector2Array = pending.pop_back()
		if area(parcel) >= 1.5 * TARGET_AREA:
			var pair := _divide(parcel, poly)
			if not pair.is_empty():
				pending.append_array(pair)
				continue
		parcels.append(parcel)
	return parcels


static func network(roads: Array) -> Dictionary:
	return RoadGraph.build(roads)


## A polygonal round cap covers bends and dead ends without extending a wide
## street's full width through the opposite side of an intersection.
static func _corridor(a: Vector2, b: Vector2, width: float) -> PackedVector2Array:
	var normal := a.direction_to(b).orthogonal() * (width * 0.5)
	var ring := PackedVector2Array()
	for i in 5:
		ring.append(b + normal.rotated(i * PI * 0.25))
	for i in 5:
		ring.append(a - normal.rotated(i * PI * 0.25))
	return ring


static func _land(face: PackedVector2Array, corridors: Array[Dictionary]) -> Array[PackedVector2Array]:
	var pieces: Array[PackedVector2Array] = [face]
	var box := bounds(face)
	var pending: Array[PackedVector2Array] = []
	for road in corridors:
		if box.intersects(road.box, true):
			pending.append(road.poly)
	while not pending.is_empty() and not pieces.is_empty():
		var deferred: Array[PackedVector2Array] = []
		for strip in pending:
			var cut: Array[PackedVector2Array] = []
			var hole := false
			for piece in pieces:
				for ring in Geometry2D.clip_polygons(piece, strip):
					if Geometry2D.is_polygon_clockwise(ring):
						hole = true
						break
					if area(ring) >= MIN_AREA:
						cut.append(ring)
				if hole:
					break
			# Start with roads connected to the boundary. Interior segments of
			# a cul-de-sac may have been drawn before its mouth.
			if hole:
				deferred.append(strip)
			else:
				pieces = cut
		if deferred.size() == pending.size():
			# A detached road still creates a hole. Do not treat that road or
			# any land enclosed by it as part of a second, overlapping block.
			for strip in deferred:
				for i in range(pieces.size() - 1, -1, -1):
					if Geometry2D.is_point_in_polygon(strip[0], pieces[i]):
						pieces.remove_at(i)
			break
		pending = deferred
	return pieces


static func blocks(roads: Array) -> Array[PackedVector2Array]:
	var faces := RoadGraph.faces(network(roads))
	var sizes: Array[float] = []
	var boxes: Array[Rect2] = []
	for face in faces:
		sizes.append(area(face))
		boxes.append(bounds(face))
	var corridors: Array[Dictionary] = []
	for road: Dictionary in roads:
		var a: Vector2 = road.a
		var b: Vector2 = road.b
		var width: float = road.width
		if not a.is_finite() or not b.is_finite() or a.distance_to(b) < EPS:
			continue
		if not is_finite(width) or width <= 0.0:
			return []
		var strip := _corridor(a, b, width)
		corridors.append({"poly": strip, "box": bounds(strip)})
	var result: Array[PackedVector2Array] = []
	for i in faces.size():
		var face := faces[i]
		if sizes[i] < MIN_AREA or not valid(face):
			continue
		for raw in _land(face, corridors):
			var piece := _clean(raw)
			if area(piece) < MIN_AREA or not valid(piece):
				continue
			# A connected bridge to a nested loop can detach its interior.
			# Keep it only when processing the inner loop's own face.
			var point := center(piece)
			var nested := false
			for j in faces.size():
				if sizes[j] >= sizes[i] or not boxes[j].has_point(point):
					continue
				if Geometry2D.is_point_in_polygon(point, faces[j]):
					nested = true
					break
			if not nested:
				result.append(piece)
	return result
