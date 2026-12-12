extends SceneTree

const Geo := preload("res://scripts/world/geometry.gd")

var failures := 0
var checks := 0


func _init() -> void:
	_test_queries()
	_test_edits()
	_test_roads()
	_test_layouts()
	_benchmark()
	print("Geometry: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)


func _rectangle(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)
	])


func _street(a: Vector2, b: Vector2, width: float = 20.0) -> Dictionary:
	return {"a": a, "b": b, "width": width}


func _loop(ring: PackedVector2Array) -> Array:
	var roads := []
	for i in ring.size():
		roads.append(_street(ring[i - 1], ring[i]))
	return roads


func _sum_area(polys: Array[PackedVector2Array]) -> float:
	var total := 0.0
	for poly in polys:
		total += Geo.area(poly)
	return total


func _test_queries() -> void:
	var ring := _rectangle(10000, -30000, 120, 60)
	_check(Geo.valid(ring), "translated rectangle")
	_check(Geo.area(ring) == 7200, "translated area")
	_check(Geo.center(ring) == Vector2(10060, -29970), "translated centroid")
	ring.reverse()
	_check(Geo.area(ring) == 7200, "winding independent area")
	_check(Geo.bounds(ring) == Rect2(10000, -30000, 120, 60), "bounds")
	_check(Geo.distance_to_edge(Vector2(10060, -29970), ring) == 30, "interior clearance")
	_check(Geo.distance_to_edge(Vector2(10000, -29970), ring) == 0, "on boundary")
	_check(Geo.distance_to_edge(Vector2(9997, -30004), ring) == 5, "distance to corner")
	_check(Geo.distance_to_edge(Vector2.ZERO, PackedVector2Array()) == 0, "empty clearance")
	var repeated := ring.duplicate()
	repeated.append(repeated[0])
	_check(not Geo.valid(repeated), "repeated vertex")
	_check(not Geo.valid(PackedVector2Array()), "empty polygon")
	_check(not Geo.valid(PackedVector2Array([Vector2.ZERO, Vector2.ONE, Vector2.ONE * 2])), "flat triangle")
	var triangle := PackedVector2Array([Vector2.ZERO, Vector2(100, 0), Vector2(60, 40)])
	_check(Geo.valid(triangle) and Geo.area(triangle) == 2000, "positive triangle")
	triangle.reverse()
	_check(Geo.valid(triangle) and Geo.area(triangle) == 2000, "negative triangle")
	triangle[1] = Vector2(INF, NAN)
	_check(not Geo.valid(triangle), "nonfinite geometry")
	var crossed := PackedVector2Array([Vector2.ZERO, Vector2(50, 60), Vector2(0, 100), Vector2(70, 0)])
	_check(Geo.area(crossed) > 0 and not Geo.valid(crossed), "crossed with nonzero signed area")
	var reflex := _rectangle(0, 0, 200, 200)
	reflex.insert(2, Vector2(50, 0))
	_check(not Geo.valid(reflex), "backtracking boundary")
	var u := _rectangle(0, 0, 300, 300)
	u.insert(3, Vector2(240, 300))
	u.insert(4, Vector2(240, 60))
	u.insert(5, Vector2(60, 60))
	u.insert(6, Vector2(60, 300))
	_check(Geo.valid(u) and Geometry2D.is_point_in_polygon(Geo.center(u), u), "concave interior")
	_check(Geo.split(u, Vector2(0, 130), Vector2(100, 130)).is_empty(), "disconnected cut")
	_check(Geo.split(u, Vector2(150, 0), Vector2(150, 200)).size() == 2, "concave through cut")


func _test_edits() -> void:
	var square := _rectangle(0, 0, 200, 200)
	_check(Geo.split(square, Vector2.ZERO, Vector2.ZERO).is_empty(), "zero line")
	_check(Geo.split(square, Vector2.ZERO, Vector2.RIGHT).is_empty(), "coincident line")
	_check(Geo.split(square, Vector2(5, 0), Vector2(5, 200)).is_empty(), "tiny land")
	var diagonal := Geo.split(square, Vector2.ZERO, Vector2.ONE)
	_check(diagonal.size() == 2 and _sum_area(diagonal) == 40000, "diagonal through vertices")
	if diagonal.size() == 2:
		_check(Geo.area(Geo.merge(diagonal[0], diagonal[1])) == 40000, "diagonal round trip")
	var left := _rectangle(0, 0, 100, 200)
	var top_right := _rectangle(100, 0, 100, 100)
	_check(Geo.frontage(left, square) == 400, "three sides on perimeter")
	_check(Geo.frontage(top_right, left) == 100, "partially shared edge")
	_check(Geo.area(Geo.merge(left, top_right)) == 30000, "L shaped union")
	_check(Geo.merge(left, _rectangle(100, 200, 90, 90)).is_empty(), "point contact")
	_check(Geo.merge(left, _rectangle(110, 0, 100, 200)).is_empty(), "gap")
	_check(Geo.merge(left, _rectangle(90, 0, 100, 100)).is_empty(), "overlap")
	_check(Geo.merge(left, left).is_empty(), "identical parcels")


func _test_roads() -> void:
	var ring := _rectangle(0, 0, 300, 200)
	var roads := _loop(ring)
	var box := Geo.blocks(roads)
	_check(box.size() == 1 and _sum_area(box) == 280 * 180, "inset by half width")
	_check(Geo.blocks(roads.slice(1)).is_empty(), "open street")
	var near := roads.duplicate(true)
	near[0].b = Vector2(0.004, 0.002)
	_check(Geo.blocks(near).size() == 1, "near endpoints connect")
	near[0].b = Vector2(0.04, 0.02)
	_check(Geo.blocks(near).is_empty(), "open beyond tolerance")
	_check(Geo.blocks(_loop(_rectangle(0, 0, 21, 220))).is_empty(), "sliver after road inset")
	_check(Geo.blocks(_loop(_rectangle(0, 0, 12, 220))).is_empty(), "road takes full width")
	var knots := _loop(ring) + _loop(_rectangle(300, 200, 300, 200))
	_check(Geo.blocks(knots).size() == 2, "two blocks sharing a vertex")
	roads[0].width = 14.0
	roads[2].width = 26.0
	roads[3].width = 16.0
	_check(_sum_area(Geo.blocks(roads)) == 280 * 182, "individual road widths")
	roads = _loop(ring)
	roads.append(_street(Vector2(150, 0), Vector2(150, 200)))
	_check(Geo.blocks(roads).size() == 2, "T junctions")
	roads.append(_street(Vector2(-10, 100), Vector2(310, 100)))
	var grid := Geo.blocks(roads)
	_check(grid.size() == 4 and _sum_area(grid) == 4 * 130 * 80, "through crossings")
	var graph := Geo.network(roads)
	_check(graph[Vector2(150, 100)].size() == 4, "four exits")
	_check(graph[Vector2(150, 0)].size() == 3, "three exits")
	roads.append(_street(Vector2(300, 0), Vector2(100, 0)))
	roads.append(_street(Vector2.ZERO, Vector2.ZERO))
	_check(_sum_area(Geo.blocks(roads)) == _sum_area(grid), "overlapping and degenerate roads")
	var loops := _loop(ring) + _loop(_rectangle(500, 0, 300, 200))
	_check(Geo.blocks(loops).size() == 2, "two components")
	loops.append(_street(Vector2(300, 100), Vector2(500, 100)))
	_check(Geo.blocks(loops).size() == 2, "bridge edge")
	var spur := [_street(Vector2(150, 50), Vector2(150, 120)), _street(Vector2(150, 0), Vector2(150, 50))]
	var notched := Geo.blocks(spur + _loop(ring))
	_check(notched.size() == 1 and _sum_area(notched) < _sum_area(box), "reversed cul-de-sac")
	if notched.size() == 1:
		_check(not Geometry2D.is_point_in_polygon(Vector2(150, 80), notched[0]), "street exclusion")
	var nested := _loop(_rectangle(75, 50, 150, 100)) + _loop(ring)
	_check(_sum_area(Geo.blocks(nested)) == 130 * 80, "disconnected hole not counted twice")
	nested.append(_street(Vector2(0, 100), Vector2(75, 100)))
	var joined := Geo.blocks(nested)
	_check(joined.size() == 2, "nested loop with one bridge")
	_check(_sum_area(joined) < 280 * 180 - 9500, "connected loops without double counting")
	var concave := _rectangle(0, 0, 300, 240)
	concave.insert(2, Vector2(170, 120))
	var block := Geo.blocks(_loop(concave))
	_check(block.size() == 1 and _sum_area(block) < Geo.area(concave), "concave city block")


func _test_layouts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 372
	var start := Time.get_ticks_usec()
	for trial in 32:
		var ring := _rectangle(-180, -120, rng.randf_range(260, 360), rng.randf_range(200, 240))
		ring[1] += Vector2(-20, 40)
		ring[3] += Vector2(20, -10)
		ring = Transform2D(rng.randf_range(-PI, PI), Vector2(720, -370)) * ring
		var blocks := Geo.blocks(_loop(ring))
		_check(blocks.size() == 1, "rotated block %d" % trial)
		if blocks.size() != 1:
			continue
		var block := blocks[0]
		var parcels := Geo.subdivide(block)
		_check(parcels.size() >= 2, "automatic division %d" % trial)
		_check(absf(_sum_area(parcels) - Geo.area(block)) < 1, "area conservation %d" % trial)
		var frontage := 0.0
		for i in parcels.size():
			var parcel := parcels[i]
			var street := Geo.frontage(parcel, block)
			_check(Geo.valid(parcel) and Geo.area(parcel) >= Geo.MIN_AREA, "valid lot %d" % trial)
			_check(street > 0, "road access %d" % trial)
			frontage += street
			for j in i:
				var other := parcels[j]
				var overlap := _sum_area(Geometry2D.intersect_polygons(other, parcel))
				_check(overlap < 0.1, "no shared area %d" % trial)
				if Geo.frontage(other, parcel) > 1:
					var union := Geo.merge(other, parcel)
					_check(not union.is_empty(), "partial seam merge %d (%d,%d)" % [trial, j, i])
		_check(absf(frontage - Geo.frontage(block, block)) < 0.1, "perimeter conservation %d" % trial)
	print("32 rotated irregular layouts: %.2f ms" % ((Time.get_ticks_usec() - start) / 1000.0))


func _benchmark() -> void:
	var roads := []
	var strokes := []
	for i in 11:
		roads.append(_street(Vector2(i * 220, 0), Vector2(i * 220, 2200)))
		roads.append(_street(Vector2(0, i * 220), Vector2(2200, i * 220)))
		for j in 10:
			var origin := Vector2(i, j) * 220
			strokes.append(_street(origin, origin + Vector2(0, 220)))
			var other := Vector2(j, i) * 220
			strokes.append(_street(other, other + Vector2(220, 0)))
	for layout: Array in [roads, strokes]:
		var timings: Array[float] = []
		var lot_timings: Array[float] = []
		for run in 21:
			var start := Time.get_ticks_usec()
			var blocks := Geo.blocks(layout)
			var split_start := Time.get_ticks_usec()
			var parcels := 0
			for block in blocks:
				parcels += Geo.subdivide(block).size()
			var end := Time.get_ticks_usec()
			_check(blocks.size() == 100 and parcels == 400, "100-block benchmark")
			if run > 0:
				timings.append((split_start - start) / 1000.0)
				lot_timings.append((end - split_start) / 1000.0)
		timings.sort()
		lot_timings.sort()
		print("%d segments / 100 blocks / 400 lots, p50/p95 (ms): blocks %.2f/%.2f, lots %.2f/%.2f" % [
			layout.size(), timings[9], timings[18], lot_timings[9], lot_timings[18]])
