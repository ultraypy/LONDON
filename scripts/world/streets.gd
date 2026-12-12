extends RefCounted

const River := preload("res://scripts/world/river.gd")

static func snap(point: Vector2, roads: Array, radius: float, grid: bool) -> Vector2:
	var target := point.snapped(Vector2(20, 20)) if grid else point
	var nearest := radius
	for road: Dictionary in roads:
		for node: Vector2 in [road.a, road.b]:
			if node.distance_to(point) < nearest:
				target = node
				nearest = node.distance_to(point)
	if nearest < radius:
		return target
	for road: Dictionary in roads:
		var hit := Geometry2D.get_closest_point_to_segment(point, road.a, road.b)
		if hit.distance_to(point) < nearest:
			target = hit
			nearest = hit.distance_to(point)
	return target

static func segments(a: Vector2, b: Vector2, width: float, bend: Vector2 = Vector2.INF) -> Array:
	var steps := 1 if bend == Vector2.INF else clampi(ceili(a.distance_to(b) / 28), 4, 32)
	var roads: Array = []
	var last := a
	for i in range(1, steps + 1):
		var t := float(i) / steps
		var p := b if steps == 1 else a.lerp(bend, t).lerp(bend.lerp(b, t), t)
		roads.append({"a": last, "b": p, "width": width})
		last = p
	return roads

static func check(road: Dictionary) -> String:
	if not road.get("a") is Vector2 or not road.get("b") is Vector2 or not road.get("width") is float:
		return "路段数据不完整"
	var a: Vector2 = road.a
	var b: Vector2 = road.b
	if not a.is_finite() or not b.is_finite() or not is_finite(road.width) or road.width < 8 or road.width > 60:
		return "无效路段"
	if maxf(absf(a.x), absf(b.x)) > 2150 or maxf(absf(a.y), absf(b.y)) > 2000:
		return "超出测绘范围"
	if a.distance_to(b) < 2.0:
		return "道路太短"
	var steps := ceili(a.distance_to(b) / 4.0)
	for i in range(steps + 1):
		var point := a.lerp(b, float(i) / steps)
		var margin := Vector2(0, road.width * 0.5 + 1.0)
		if River.wet(point + margin) or River.wet(point - margin):
			return "路面超出河岸"
	return ""

static func nearest(point: Vector2, roads: Array, radius: float) -> int:
	var best := -1
	for i in roads.size():
		var road: Dictionary = roads[i]
		var d := point.distance_to(Geometry2D.get_closest_point_to_segment(point, road.a, road.b))
		if d < radius:
			radius = d
			best = i
	return best
