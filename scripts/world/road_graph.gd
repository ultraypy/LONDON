extends RefCounted
## Planar arrangement of straight road segments. A crossing is a junction even
## when it was drawn through an existing road in a single stroke.

const EPS := 0.01


static func _junction(point: Vector2, bins: Dictionary) -> Vector2:
	var cell := Vector2i((point / EPS).floor())
	for x in range(-1, 2):
		for y in range(-1, 2):
			var nearby := cell + Vector2i(x, y)
			if bins.has(nearby):
				for existing: Vector2 in bins[nearby]:
					if point.distance_to(existing) < EPS:
						return existing
	if not bins.has(cell):
		bins[cell] = []
	bins[cell].append(point)
	return point


static func _cuts(first: Array, second: Array, bins: Dictionary) -> void:
	var a: Vector2 = first[0]
	var b: Vector2 = first[1]
	var c: Vector2 = second[0]
	var d: Vector2 = second[1]
	# Include collinear overlaps and endpoint-on-edge T junctions.
	for point: Vector2 in [c, d]:
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b)) < EPS:
			first.append(point)
	for point: Vector2 in [a, b]:
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point, c, d)) < EPS:
			second.append(point)
	var hit: Variant = Geometry2D.segment_intersects_segment(a, b, c, d)
	if hit is Vector2:
		var point := _junction(hit, bins)
		first.append(point)
		second.append(point)


static func build(roads: Array) -> Dictionary:
	var bins := {}
	var cuts: Array[Array] = []
	var boxes: Array[Rect2] = []
	for road: Dictionary in roads:
		var a: Vector2 = road.a
		var b: Vector2 = road.b
		if not a.is_finite() or not b.is_finite() or a.distance_to(b) < EPS:
			continue
		a = _junction(a, bins)
		b = _junction(b, bins)
		if a == b:
			continue
		cuts.append([a, b])
		boxes.append(Rect2(a, b - a).abs())
	# Sweep the x extents, retaining the original road order for face walks.
	var order := range(cuts.size())
	order.sort_custom(func(i: int, j: int) -> bool:
		return boxes[i].position.x < boxes[j].position.x)
	for i in order.size():
		var current: int = order[i]
		var box := boxes[current].grow(EPS)
		for j in range(i + 1, order.size()):
			var other: int = order[j]
			if boxes[other].position.x > box.end.x:
				break
			if box.intersects(boxes[other], true):
				_cuts(cuts[current], cuts[other], bins)
	var graph := {}
	for points in cuts:
		var start: Vector2 = points[0]
		points.sort_custom(func(a: Vector2, b: Vector2) -> bool:
			return start.distance_squared_to(a) < start.distance_squared_to(b))
		var previous := start
		for point: Vector2 in points:
			if point == previous:
				continue
			if not graph.has(previous):
				graph[previous] = []
			if not graph.has(point):
				graph[point] = []
			if not graph[previous].has(point):
				graph[previous].append(point)
				graph[point].append(previous)
			previous = point
	for vertex: Vector2 in graph:
		graph[vertex].sort_custom(func(a: Vector2, b: Vector2) -> bool:
			return (a - vertex).angle() < (b - vertex).angle())
	return graph


## Walk each directed edge exactly once, turning to the previous edge in angular
## order. Repeated vertices split off excursions down dead ends or over bridges.
static func faces(graph: Dictionary) -> Array[PackedVector2Array]:
	var result: Array[PackedVector2Array] = []
	var visited := {}
	for start: Vector2 in graph:
		visited[start] = []
	for start: Vector2 in graph:
		for next: Vector2 in graph[start]:
			if visited[start].has(next):
				continue
			var a := start
			var b := next
			var trail := PackedVector2Array([start])
			var positions := {start: 0}
			while not visited[a].has(b):
				visited[a].append(b)
				if positions.has(b):
					var index: int = positions[b]
					var ring := trail.slice(index)
					if ring.size() >= 3 and not Geometry2D.is_polygon_clockwise(ring):
						result.append(ring)
					for i in range(index + 1, trail.size()):
						positions.erase(trail[i])
					trail.resize(index + 1)
				else:
					positions[b] = trail.size()
					trail.append(b)
				var outgoing: Array = graph[b]
				var following: Vector2 = outgoing[outgoing.find(a) - 1]
				a = b
				b = following
	return result
