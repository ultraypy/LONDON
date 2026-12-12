extends Node2D

const Map := preload("res://scripts/world/city_map.gd")
const Camera := preload("res://scripts/presentation/map_camera.gd")
const Geo := preload("res://scripts/world/geometry.gd")
const Terrain := preload("res://scripts/presentation/terrain.gd")

# Retain the projected strokes for a parcel while its polygon is unchanged.
class ParcelPaint:
	var source: PackedVector2Array
	var poly: PackedVector2Array
	var borders := PackedVector2Array()
	var posts := PackedVector2Array()
	var rails := PackedVector2Array()
	var earth := PackedVector2Array()

class RoadPaint:
	var grit := PackedVector2Array()
	var sand := PackedVector2Array()
	var ruts := PackedVector2Array()

var map: Map
var view: Rect2
var end_cap := Terrain.radial_brush(0.93)
var road_snapshot: Array = []
var road_marks: Array[RoadPaint] = []
var parcel_cache: Dictionary[int, ParcelPaint] = {}

static func flatten(poly: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in poly:
		result.append(Camera.project(p))
	return result

func _draw() -> void:
	if not map:
		return
	var seen: Dictionary[int, ParcelPaint] = {}
	var borders := PackedVector2Array()
	var posts := PackedVector2Array()
	var rails := PackedVector2Array()
	var earth := PackedVector2Array()
	var colors := ["ad9158", "e9c688", "9d884c", "758343", "cfbf7b"]
	for lot: Dictionary in map.lots:
		if not Geo.bounds(lot.poly).intersects(view):
			continue
		var parcel: ParcelPaint = parcel_cache.get(lot.id)
		if parcel == null or parcel.source != lot.poly:
			parcel = _paint_parcel(lot)
		seen[lot.id] = parcel
		draw_colored_polygon(parcel.poly, Color(colors[lot.id % colors.size()], 0.36))
		borders.append_array(parcel.borders)
		posts.append_array(parcel.posts)
		rails.append_array(parcel.rails)
		if map.occupant(lot.id).get("kind") == "farm":
			_field(lot.poly)
		else:
			earth.append_array(parcel.earth)
	parcel_cache = seen
	if not earth.is_empty():
		draw_multiline(earth, Color("90704826"), 4.2)
	if not borders.is_empty():
		draw_multiline(borders, Color("67573876"), 1.5, true)
		draw_multiline(borders, Color("ede3bb70"), 0.6, true)
	if not posts.is_empty():
		draw_multiline(rails, Color("75512f77"), 0.95, true)
		draw_multiline(posts, Color("69522f88"), 1.6)
	_roads()

func _paint_parcel(lot: Dictionary) -> ParcelPaint:
	var parcel := ParcelPaint.new()
	parcel.source = lot.poly.duplicate()
	parcel.poly = flatten(lot.poly)
	for i in parcel.poly.size():
		var a := parcel.poly[i - 1]
		var b := parcel.poly[i]
		parcel.borders.append(a)
		parcel.borders.append(b)
		if a.distance_to(b) < 20:
			continue
		var steps := ceili(a.distance_to(b) / 9.0)
		for j in steps:
			var p := a.lerp(b, float(j) / steps)
			parcel.posts.append(p)
			parcel.posts.append(p - Vector2(0, 3.2))
		parcel.rails.append(a - Vector2(0, 2.0))
		parcel.rails.append(b - Vector2(0, 2.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = lot.id * 277
	var center := Geo.center(lot.poly)
	for j in 40:
		var p := center + Vector2(rng.randf_range(-34,34), rng.randf_range(-32,32))
		if Geometry2D.is_point_in_polygon(p, lot.poly):
			var offset := Vector2(rng.randf_range(2,11), 0)
			parcel.earth.append(Camera.project(p) - offset)
			parcel.earth.append(Camera.project(p) + offset)
	return parcel

func _roads() -> void:
	# Reuse deterministic brush strokes when only the camera's cache changes.
	if road_snapshot != map.roads:
		road_snapshot = map.roads.duplicate(true)
		road_marks.clear()
		road_marks.resize(map.roads.size())
	var paths: Dictionary[float, PackedVector2Array] = {}
	var grit := PackedVector2Array()
	var sand := PackedVector2Array()
	var ruts := PackedVector2Array()
	for i in map.roads.size():
		var road: Dictionary = map.roads[i]
		var width: float = road.width
		if not Rect2(road.a, road.b - road.a).abs().grow(width * 0.5 + 4).intersects(view):
			continue
		if not paths.has(width):
			paths[width] = PackedVector2Array()
		paths[width].append(road.a)
		paths[width].append(road.b)
		if road_marks[i] == null:
			road_marks[i] = _paint_road(road.a, road.b, width)
		grit.append_array(road_marks[i].grit)
		sand.append_array(road_marks[i].sand)
		ruts.append_array(road_marks[i].ruts)
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, Camera.SLOPE))
	for style: Array in [[6,"6d633951"],[1.5,"967748"],[0,"ba9865"],[-3,"cfb17a"],[-6,"dbbc86"]]:
		var color := Color(style[1])
		for width: float in paths:
			var size: Vector2 = Vector2.ONE * (width + style[0])
			draw_multiline(paths[width], color, size.x, true)
			for endpoint: Vector2 in paths[width]:
				draw_texture_rect(end_cap, Rect2(endpoint - size * 0.5, size), false, color)
	if not ruts.is_empty():
		draw_multiline(ruts, Color("76532735"), 1.7, true)
	if not grit.is_empty():
		draw_multiline(grit, Color("79532746"), 1.5)
	if not sand.is_empty():
		draw_multiline(sand, Color("fff1c65a"), 1.5)
	draw_set_transform(Vector2.ZERO)

func _paint_road(a: Vector2, b: Vector2, width: float) -> RoadPaint:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(a)
	var edge := a.direction_to(b).orthogonal()
	var paint := RoadPaint.new()
	for side: float in [-0.26, 0.26]:
		var offset := edge * width * side
		paint.ruts.append(a + offset)
		paint.ruts.append(b + offset)
	for i in int(a.distance_to(b) * 0.85):
		var p := a.lerp(b, rng.randf()) + edge * width * rng.randf_range(-0.55, 0.55)
		var strokes := paint.grit if i % 2 else paint.sand
		strokes.append(p)
		strokes.append(p + Vector2(rng.randf_range(1, 4), -0.6))
	return paint

func _field(poly: PackedVector2Array) -> void:
	draw_colored_polygon(flatten(poly), Color("c7a348ab"))
	var rect := Geo.bounds(poly)
	for y in range(int(rect.position.y), int(rect.end.y), 6):
		var start := Vector2(rect.position.x, y)
		var end := start + Vector2(rect.size.x, 0)
		for row in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([start, end]), poly):
			draw_polyline(flatten(row), Color("83622c99"), 1.8, true)
