extends SceneTree

const Map := preload("res://scripts/world/city_map.gd")
const Settlement := preload("res://scripts/world/settlement.gd")
const Streets := preload("res://scripts/world/streets.gd")
const Geo := preload("res://scripts/world/geometry.gd")

var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func _init() -> void:
	var map := Settlement.create()
	print("Start: ", map.roads.size(), " roads, ", map.blocks.size(), " blocks, ", map.lots.size(), " parcels, ", map.buildings.size(), " buildings")
	check(map.blocks.size() == 12, "initial block count")
	for kind: String in map.catalogue:
		check(map.buildings.any(func(b: Dictionary) -> bool: return b.kind == kind), kind)
	for building: Dictionary in map.buildings:
		check(map.fits(map.find_lot(building.lot), building.pos, building.kind), "footprint")
	var before := map.snapshot()
	check(not map.change_roads([]).is_empty() and before == map.snapshot(), "rollback occupied")
	map = Map.new()
	var corners := [Vector2.ZERO,Vector2(122,0),Vector2(112,111),Vector2(0,103)]
	for i in corners.size():
		check(map.change_roads(map.roads + Streets.segments(corners[i-1], corners[i], 14)).is_empty(), "road")
	check(map.blocks.size() == 1 and map.lots.size() == 1, "face")
	if map.lots.is_empty():
		quit(1)
		return
	var lot: Dictionary = map.lots[0]
	var original := map.snapshot()
	var detached := Streets.segments(Vector2(29,45),Vector2(82,45),14)
	check(not map.change_roads(map.roads + detached).is_empty() and map.snapshot()==original,"no silent hole")
	lot.owner = "traders"
	check(not map.change_roads([]).is_empty(),"no loss of registered title")
	lot.owner = "commons"
	var area := Geo.area(lot.poly)
	check(map.split_lot(lot.id, Vector2(56,55), Vector2(56,110)).is_empty(), "split")
	check(map.place(lot.id, "house").is_empty(), "build")
	check(not map.place(lot.id, "market").is_empty(), "occupied")
	check(map.join(lot.id, map.lots.back().id).is_empty(), "merge")
	check(absf(Geo.area(lot.poly) - area) < 0.5, "area")
	check(map.buildings[0].lot == lot.id, "binding")
	check(not map.split_lot(lot.id, map.buildings[0].pos, Vector2(80,75)).is_empty(), "building protected")
	check(map.change_roads(map.roads + Streets.segments(Vector2(-20,-30),Vector2(-40,-38),16)).is_empty(), "extension")
	check(map.lots[0].id == lot.id, "stable id")
	check(not Streets.check({"a":Vector2.ZERO,"b":Vector2(14,720),"width":20.0}).is_empty(),"water")
	check(Streets.segments(Vector2.ZERO,Vector2(100,0),20,Vector2(50,30)).size() == 4,"curve")
	check(Streets.snap(Vector2(54,4),map.roads,9,false).distance_to(Vector2(54,0))<0.1,"snap")
	check(Streets.snap(Vector2(-45,-44),map.roads,3,true) == Vector2(-40,-40),"grid")
	print("Map: ", checks, " checks, ", failures, " failed")
	quit(failures)
