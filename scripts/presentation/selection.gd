extends Node2D

const Editor := preload("res://scripts/ui/editor.gd")
const Camera := preload("res://scripts/presentation/map_camera.gd")
const Ground := preload("res://scripts/presentation/streets_view.gd")
const Streets := preload("res://scripts/world/streets.gd")
var editor: Editor
var scale_factor := 1.0

func _draw() -> void:
	var map := editor.game.map
	if editor.tool in ["straight","curve","move"]:
		for road: Dictionary in map.roads:
			for p: Vector2 in [road.a,road.b]:
				draw_circle(Camera.project(p), 4.5 / scale_factor, Color("204a49"),true,-1,true)
				draw_circle(Camera.project(p), 2.5 / scale_factor, Color("fff4c6"),true,-1,true)
	for lot: Dictionary in map.lots:
		var active: bool = lot.id == editor.selected
		var show := editor.tool in ["split","join","build"]
		if not active and not show:
			continue
		var poly := Ground.flatten(lot.poly)
		var free := map.occupant(lot.id).is_empty()
		if active or free:
			draw_colored_polygon(poly, Color("ffcb4d4b") if active else Color("1c8c7245"))
		poly.append(poly[0])
		draw_polyline(poly,Color("fff4ac") if active else Color("fff4d5c4"),(3.0 if active else 1.5) / scale_factor,true)
	if not editor.anchor.is_finite():
		return
	var a := Camera.project(editor.anchor)
	draw_circle(a, 6/scale_factor,Color("fff3be"),true,-1,true)
	if editor.cursor.is_finite() and editor.cursor != editor.anchor:
		var path := PackedVector2Array([a])
		for road: Dictionary in Streets.segments(editor.anchor,editor.cursor,editor.width,editor.bend):
			path.append(Camera.project(road.b))
		if editor.tool in ["curve","straight"]:
			draw_polyline(path,Color("aa672aaa"),editor.width*0.7,true)
		draw_polyline(path,Color("fff9c6"),2.4/scale_factor,true)
