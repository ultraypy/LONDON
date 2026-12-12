extends RefCounted

const Map := preload("res://scripts/world/city_map.gd")
const Geo := preload("res://scripts/world/geometry.gd")

static func create() -> Map:
	var map := Map.new()
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/riverside.json"))
	var roads := []
	for row: Array in data.roads:
		for i in range(2, row.size()):
			roads.append({"a": Vector2(row[i-1][0], row[i-1][1]),
				"b": Vector2(row[i][0], row[i][1]), "width": float(row[0])})
	var error := map.change_roads(roads)
	if not error.is_empty():
		push_error(error)
		return map
	for landmark: Array in data.landmarks:
		var pos := Vector2(landmark[1], landmark[2])
		var closest := INF
		var target := {}
		for lot: Dictionary in map.lots:
			var center := Geo.center(lot.poly)
			if center.distance_to(pos) < closest and map.occupant(lot.id).is_empty() and map.fits(lot, center, landmark[0]):
				closest = center.distance_to(pos)
				target = lot
		if not target.is_empty():
			map.place(target.id, landmark[0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 1492
	for lot: Dictionary in map.lots:
		if map.occupant(lot.id).is_empty() and rng.randf() < 0.67:
			map.place(lot.id, "house" if rng.randf() < 0.74 else "shop")
	return map
