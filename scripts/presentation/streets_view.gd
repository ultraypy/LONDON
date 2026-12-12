extends Node2D

const Map := preload("res://scripts/world/city_map.gd")
const Camera := preload("res://scripts/presentation/map_camera.gd")
const Geo := preload("res://scripts/world/geometry.gd")
var map: Map
var view: Rect2

static func flatten(poly: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in poly:
		result.append(Camera.project(p))
	return result

func _draw() -> void:
	if not map:
		return
	var rng := RandomNumberGenerator.new()
	for lot: Dictionary in map.lots:
		if not Geo.bounds(lot.poly).intersects(view):
			continue
		rng.seed = lot.id * 277
		var poly := flatten(lot.poly)
		var colors := ["ad9158", "e9c688", "9d884c", "758343", "cfbf7b"]
		var color := Color(colors[lot.id % colors.size()], 0.36)
		draw_colored_polygon(poly, color)
		poly.append(poly[0])
		draw_polyline(poly, Color("67573876"), 1.5, true)
		draw_polyline(poly, Color("ede3bb70"), 0.6, true)
		for i in range(1, poly.size()):
			var a := poly[i - 1]
			var b := poly[i]
			if a.distance_to(b) < 20:
				continue
			var steps := ceili(a.distance_to(b) / 9.0)
			for j in steps:
				var p := a.lerp(b, float(j) / steps)
				draw_line(p, p - Vector2(0, 3.2), Color("69522f88"), 1.6, true)
			draw_line(a - Vector2(0, 2.0), b - Vector2(0, 2.0), Color("75512f77"), 0.95, true)
		var building := map.occupant(lot.id)
		if building.get("kind") == "farm":
			_field(lot.poly)
		else:
			for j in 40:
				var p := Geo.center(lot.poly) + Vector2(rng.randf_range(-34,34),rng.randf_range(-32,32))
				if Geometry2D.is_point_in_polygon(p, lot.poly):
					_oval(p, rng.randf_range(2,11), Color("90704826"))
	var visible: Array = []
	for road: Dictionary in map.roads:
		if Rect2(road.a, road.b - road.a).abs().grow(32).intersects(view):
			visible.append(road)
	draw_set_transform(Vector2.ZERO, 0, Vector2(1, Camera.SLOPE))
	for style: Array in [[6,"6d633951"],[1.5,"967748"],[0,"ba9865"],[-3,"cfb17a"],[-6,"dbbc86"]]:
		for road: Dictionary in visible:
			var width: float = road.width + style[0]
			draw_line(road.a, road.b, Color(style[1]), width, true)
			draw_circle(road.a, width * 0.5, Color(style[1]), true, -1, true)
			draw_circle(road.b, width * 0.5, Color(style[1]), true, -1, true)
	for road: Dictionary in visible:
		rng.seed = hash(road.a)
		var a: Vector2 = road.a
		var b: Vector2 = road.b
		var edge := a.direction_to(b).orthogonal()
		for side: float in [-0.26, 0.26]:
			var offset: Vector2 = edge * road.width * side
			draw_line(a+offset,b+offset,Color("76532735"), 1.7, true)
		for i in int(a.distance_to(b) * 0.85):
			var p: Vector2 = a.lerp(b, rng.randf()) + edge * road.width * rng.randf_range(-0.55, 0.55)
			draw_line(p, p + Vector2(rng.randf_range(1, 4), -0.6), Color("79532746") if i % 2 else Color("fff1c65a"), rng.randf_range(0.7, 2.3), true)
	draw_set_transform(Vector2.ZERO)

func _oval(pos: Vector2, r: float, color: Color) -> void:
	var center := Camera.project(pos)
	draw_line(center - Vector2(r,0), center + Vector2(r,0), color, r * 0.65, true)

func _field(poly: PackedVector2Array) -> void:
	draw_colored_polygon(flatten(poly), Color("c7a348ab"))
	var rect := Geo.bounds(poly)
	for y in range(int(rect.position.y), int(rect.end.y), 6):
		var start := Vector2(rect.position.x, y)
		var end := start + Vector2(rect.size.x, 0)
		for row in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([start, end]), poly):
			draw_polyline(flatten(row), Color("83622c99"), 1.8, true)
