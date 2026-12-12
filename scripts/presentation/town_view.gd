extends Node2D

const Map := preload("res://scripts/world/city_map.gd")
const Geo := preload("res://scripts/world/geometry.gd")
const Camera := preload("res://scripts/presentation/map_camera.gd")
const Streets := preload("res://scripts/world/streets.gd")
const River := preload("res://scripts/world/river.gd")
const Terrain := preload("res://scripts/presentation/terrain.gd")

var textures: Dictionary[String, Texture2D] = {}
var silhouettes: Dictionary[String, BitMap] = {}
var items: Array[Dictionary] = []
var picked_rects: Array[Dictionary] = []
var view: Rect2
var faded := false
var shadow := Terrain.radial_brush(0.46)

func rebuild(map: Map) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	items.clear()
	for b: Dictionary in map.buildings:
		_sprite(b.pos, b.kind, map.catalogue[b.kind].size, 0.80, "buildings", b.lot)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8458
	for lot: Dictionary in map.lots:
		var c := Geo.center(lot.poly)
		var open := map.occupant(lot.id).is_empty()
		if open and lot.id % 3 != 0:
			_sprite(c, "elm", 48, 0.92)
		for p: Vector2 in lot.poly:
			if rng.randf() < 0.48:
				var spot := p.lerp(c, 0.18)
				_sprite(spot, "hedge" if rng.randf() < 0.35 else "bush", rng.randf_range(14,29), 0.75)
	for i in 325:
		var origin := Vector2(rng.randf_range(-2160,2160), rng.randf_range(-2000,2000))
		for j in rng.randi_range(3, 12):
			var p := origin + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(10, 120)
			if River.wet(p) or Streets.nearest(p, map.roads, 38) >= 0 or not map.lot_at(p).is_empty():
				continue
			var tree: String = ["elm", "oak", "bush", "oak", "hedge"][rng.randi_range(0,4)]
			var large := tree == "elm" or tree == "oak"
			_sprite(p, tree, rng.randf_range(42, 86) if large else rng.randf_range(22, 42), 0.92 if large else 0.75)
	for i in range(-2120, 2120, 46):
		var x := i + rng.randf_range(-10, 10)
		var p := Vector2(x, River.bank(x) - 18)
		if Streets.nearest(p, map.roads, 55) < 0 and rng.randf() < 0.68:
			if rng.randf() < 0.32:
				_sprite(p,"willow",rng.randf_range(52,78),0.92)
			else:
				_sprite(p,"bush",rng.randf_range(22,40),0.75)
	for x: float in [-1220, -396, -120, 206, 540, 1080]:
		var tall := x == -396 or x == 206 or x == 1080
		_sprite(Vector2(x, River.bank(x) + (140 if tall else 71)),
			"barge" if tall else "skiff", 103 if tall else 63, 0.8, "decorations")
	items.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.p.y < b.p.y)
	queue_redraw()

func _sprite(pos: Vector2, kind: String, width: float, pivot: float, folder := "vegetation", lot := -1) -> void:
	if not textures.has(kind):
		textures[kind] = load("res://assets/%s/%s.png" % [folder,kind])
		if lot >= 0:
			var mask := BitMap.new()
			var picture := textures[kind].get_image()
			if picture:
				mask.create_from_image_alpha(picture,0.25)
				silhouettes[kind] = mask
	var size := textures[kind].get_size()
	size *= width / size.x
	var point := Camera.project(pos)
	items.append({"p":pos, "box": Rect2(point - size * Vector2(0.5,pivot), size),
		"kind":kind, "lot":lot, "boat": folder == "decorations"})

func hit(pos: Vector2) -> int:
	var screen := Camera.project(pos)
	for i in range(picked_rects.size() - 1, -1, -1):
		var item := picked_rects[i]
		var box: Rect2 = item.box
		if box.has_point(screen) and silhouettes.has(item.kind):
			var mask := silhouettes[item.kind]
			var uv := (screen - box.position) / box.size
			var pixel := Vector2i(uv * Vector2(mask.get_size())).min(mask.get_size() - Vector2i.ONE)
			if mask.get_bitv(pixel):
				return item.lot
	return -1

func _draw() -> void:
	picked_rects.clear()
	var visible_items: Array[Dictionary] = []
	for item in items:
		if not view.has_point(item.p):
			continue
		visible_items.append(item)
		var width: float = item.box.size.x
		var opacity := 0.38 if faded and item.lot >= 0 else 1.0
		if item.lot >= 0:
			picked_rects.append(item)
		var center := Camera.project(item.p) + Vector2(width * 0.14, width * 0.04)
		var radius := Vector2(0.60, 0.234) * width
		draw_texture_rect(shadow, Rect2(center - radius, radius * 2.0), false,
			Color(0.14, 0.145, 0.075, 0.34 * opacity))
	# Ground shadows share one texture pass. Above-ground subjects keep their Y order.
	for item in visible_items:
		var box: Rect2 = item.box
		var opacity := 0.38 if faded and item.lot >= 0 else 1.0
		if item.boat:
			var anchor := Camera.project(item.p)
			var width := box.size.x
			for i in 3:
				draw_arc(anchor + Vector2(width * 0.35, 2*i), width * 0.18, 0.34, 1.8, 18, Color("e4eddda3"), 1.3, true)
		draw_texture_rect(textures[item.kind], box, false, Color(1,1,1,opacity))
