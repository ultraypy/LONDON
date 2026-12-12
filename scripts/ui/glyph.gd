extends Control

const INK := Color.WHITE
const STROKE := 1.8
var action: String

func _init(key: String) -> void:
	action = key
	custom_minimum_size = Vector2(24, 24)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _path(coords: PackedFloat32Array, weight := STROKE) -> void:
	var points := PackedVector2Array()
	for i in range(0, coords.size(), 2):
		points.append(Vector2(coords[i], coords[i + 1]))
	draw_polyline(points, INK, weight, true)

func _ring(x: float, y: float, radius: float) -> void:
	draw_circle(Vector2(x, y), radius, INK, false, STROKE, true)

func _draw() -> void:
	var center := size * 0.5
	draw_set_transform(center - Vector2(12, 12))
	match action:
		"inspect":
			_path([4,3, 20,11, 13.5,13, 11,20, 4,3])
			_path([13.5,13, 20,20])
		"straight":
			_path([3,21, 8,3])
			_path([21,21, 16,3])
			for y in [3, 9, 16]:
				_path([12,y, 12,y+3.5])
		"curve":
			var points := PackedVector2Array()
			for i in 21:
				points.append(Vector2(4,18).bezier_interpolate(
					Vector2(14,18), Vector2(10,6), Vector2(20,6), i / 20.0))
			draw_polyline(points, INK, STROKE, true)
			_path([4,18, 4,6, 20,6], 1.1)
			for point in [Vector2(4,18), Vector2(4,6), Vector2(20,6)]:
				draw_rect(Rect2(point - Vector2(2,2), Vector2(4,4)), INK)
		"move":
			_path([12,2, 12,22])
			_path([2,12, 22,12])
			_path([8,6, 12,2, 16,6])
			_path([8,18, 12,22, 16,18])
			_path([6,8, 2,12, 6,16])
			_path([18,8, 22,12, 18,16])
		"split":
			_ring(6,6,3)
			_ring(6,18,3)
			_path([8,8, 20.5,20])
			_path([8,16, 20.5,4])
		"join":
			_path([8,4, 3,4, 3,20, 8,20])
			_path([16,4, 21,4, 21,20, 16,20])
			_path([5,12, 10,12])
			_path([7,9, 10.5,12, 7,15])
			_path([19,12, 14,12])
			_path([17,9, 13.5,12, 17,15])
		"build":
			_path([7,6, 11,2.5, 15,4, 21,10, 17,14, 11,8, 7,6])
			_path([12,9, 3,18, 6,21, 15,12])
		"erase":
			_path([8,20, 2.5,14.5, 14.5,2.5, 21,9, 10,20, 8,20])
			_path([7.5,9.5, 14,16])
			_path([9,20, 22,20])
		"undo", "redo":
			if action == "redo":
				draw_set_transform(center + Vector2(12,-12), 0.0, Vector2(-1,1))
			_path([9,4, 3.5,9, 9,14])
			_path([4,9, 14,9])
			draw_arc(Vector2(14,15), 6, -PI/2, 0, 12, INK, STROKE, true)
			_path([20,15, 20,19])
		"save":
			_path([3.5,3.5, 16.5,3.5, 20.5,7.5, 20.5,20.5, 3.5,20.5, 3.5,3.5])
			_path([8,4, 8,9, 15,9, 15,4])
			_path([7.5,20.5, 7.5,13, 16.5,13, 16.5,20.5])
		"load":
			_path([2.5,19, 2.5,5, 9.5,5, 12,8, 20,8, 20,11])
			_path([2.5,19, 5.5,11, 22,11, 19,19, 2.5,19])
		"home":
			_ring(12,12,7.5)
			draw_circle(Vector2(12,12), 2.4, INK, true, -1, true)
			_path([12,1, 12,7])
			_path([12,17, 12,23])
			_path([1,12, 7,12])
			_path([17,12, 23,12])
		"plus", "minus":
			_path([4,12, 20,12], 2.2)
			if action == "plus":
				_path([12,4, 12,20], 2.2)
		"menu":
			for y in [6, 12, 18]:
				_path([3,y, 21,y], 2.1)
		"layers":
			_path([2,8, 12,3, 22,8, 12,13, 2,8])
			_path([2,12, 12,17, 22,12])
			_path([2,16, 12,21, 22,16])
		"land":
			_path([2.5,6, 9,3, 15,6, 21.5,3, 21.5,18, 15,21, 9,18, 2.5,21, 2.5,6])
			_path([9,3, 9,18])
			_path([15,6, 15,21])
		"economy":
			_ring(9,9,6)
			_path([9,6, 9,12])
			draw_arc(Vector2(15,15), 6, -1.5, 3.08, 22, INK, STROKE, true)
			_path([15,13, 15,18])
		"politics":
			_path([2,8, 12,2.5, 22,8, 2,8])
			for x in [5, 10, 14, 19]:
				_path([x,10, x,18])
			_path([3,18, 21,18])
			_path([1.5,21, 22.5,21])
		"military":
			_path([12,2.5, 20,5.5, 20,11, 19,15, 16,19, 12,21.5, 8,19, 5,15, 4,11, 4,5.5, 12,2.5])
			_path([12,3, 12,21])
		"diplomacy":
			_path([4,22, 4,3])
			_path([4,5, 8,3, 11,3, 15,5, 18,5, 21,4, 21,14, 18,15, 15,15, 11,13, 8,13, 4,15])
		"history":
			draw_arc(Vector2(12,12), 9, -2.72, 2.49, 28, INK, STROKE, true)
			_path([3,3, 3.5,9, 9,8])
			_path([12,6.5, 12,12, 16,15])
		"people":
			_ring(9,7.5,3.8)
			draw_arc(Vector2(9,20), 6.5, PI, TAU, 20, INK, STROKE, true)
			draw_arc(Vector2(15,7.5), 3.8, -1.28, 1.28, 14, INK, STROKE, true)
			draw_arc(Vector2(15,20), 6.5, -1.3, 0, 12, INK, STROKE, true)
		"clock":
			_ring(12,12,9)
			_path([12,6, 12,12, 16,15])
		"pause":
			_path([8,4, 8,20], 4)
			_path([16,4, 16,20], 4)
		"play":
			draw_colored_polygon(PackedVector2Array([Vector2(6,3), Vector2(21,12), Vector2(6,21)]), INK)
		"close":
			_path([5,5, 19,19], 2.0)
			_path([5,19, 19,5], 2.0)
		"crest":
			for x in [3, 16]:
				_path([x,20, x,7, x+5,7, x+5,20])
				_path([x-1,7, x+2.5,2, x+6,7], 1.6)
				_path([x+2.5,10, x+2.5,13], 1.3)
			_path([8,10, 16,10])
			draw_arc(Vector2(12,17), 3.6, PI, TAU, 14, INK, STROKE, true)
			_path([1,20, 9,20])
			_path([15,20, 23,20])
