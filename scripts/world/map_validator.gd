extends RefCounted
## Validate an isolated snapshot before it is allowed to replace a live city.

const City := preload("res://scripts/world/city_map.gd")
const Geo := preload("res://scripts/world/geometry.gd")
const Streets := preload("res://scripts/world/streets.gd")


static func valid(data: Dictionary) -> bool:
	if not data.get("serial") is int or data.serial < 0 or data.serial == 9223372036854775807:
		return false
	for field: String in ["roads", "blocks", "lots", "buildings"]:
		if not data.get(field) is Array:
			return false
	for road: Variant in data.roads:
		if not road is Dictionary or not Streets.check(road).is_empty():
			return false
	# Derived faces are reproducible. Index order matters to the lot references.
	var faces := Geo.blocks(data.roads)
	if faces.size() != data.blocks.size():
		return false
	var groups: Array[Array] = []
	for i in faces.size():
		if not data.blocks[i] is PackedVector2Array or data.blocks[i] != faces[i]:
			return false
		groups.append([])
	var ids := {}
	var lots := {}
	for lot: Variant in data.lots:
		if not lot is Dictionary or not _reserve(lot, data.serial, ids):
			return false
		if not lot.get("block") is int or lot.block < 0 or lot.block >= faces.size():
			return false
		if not _named(lot, "owner") or not _named(lot, "rights"):
			return false
		if not lot.get("poly") is PackedVector2Array:
			return false
		lots[lot.id] = lot
		groups[lot.block].append(lot.poly)
	for index in faces.size():
		if not _partition(faces[index], groups[index]):
			return false
	var city := City.new()
	var occupied := {}
	for building: Variant in data.buildings:
		if not building is Dictionary or not _reserve(building, data.serial, ids):
			return false
		if not building.get("lot") is int or not lots.has(building.lot) or occupied.has(building.lot):
			return false
		if not _building(city, building, lots[building.lot]):
			return false
		occupied[building.lot] = true
	return true


static func _reserve(record: Dictionary, serial: int, ids: Dictionary) -> bool:
	if not record.get("id") is int or record.id < 1 or record.id > serial or ids.has(record.id):
		return false
	ids[record.id] = true
	return true


static func _named(record: Dictionary, key: String) -> bool:
	return record.get(key) is String and not record[key].strip_edges().is_empty()


static func _area(rings: Array[PackedVector2Array]) -> float:
	var total := 0.0
	for ring in rings:
		total += Geo.area(ring)
	return total


static func _partition(block: PackedVector2Array, parcels: Array) -> bool:
	var bound := Geo.bounds(block).grow(Geo.EPS)
	var total := 0.0
	var boxes: Array[Rect2] = []
	for i in parcels.size():
		var poly: PackedVector2Array = parcels[i]
		for point in poly:
			if not point.is_finite() or not bound.has_point(point):
				return false
		if not Geo.valid(poly) or Geo.area(poly) < Geo.MIN_AREA or Geo.frontage(poly, block) <= Geo.EPS:
			return false
		# A concave boundary can be crossed even when every vertex is inside.
		var size := Geo.area(poly)
		var tolerance := maxf(0.1, size * 0.00002)
		if _area(Geometry2D.clip_polygons(poly, block)) > tolerance:
			return false
		var box := Geo.bounds(poly)
		for j in i:
			if box.intersects(boxes[j]):
				if _area(Geometry2D.intersect_polygons(poly, parcels[j])) > tolerance:
					return false
		boxes.append(box)
		total += size
	return absf(total - Geo.area(block)) <= maxf(0.1, Geo.area(block) * 0.00002)


static func _building(city: City, building: Dictionary, lot: Dictionary) -> bool:
	if not _named(building, "kind") or not city.catalogue.has(building.kind):
		return false
	if not _named(building, "owner") or not _named(building, "operator"):
		return false
	if not building.get("pos") is Vector2 or not building.pos.is_finite():
		return false
	if not city.fits(lot, building.pos, building.kind):
		return false
	if not building.get("employees") is int or building.employees < 0:
		return false
	if not building.get("history") is Array or not building.get("inventory") is Dictionary:
		return false
	for item: Variant in building.inventory:
		if not item is String or item.is_empty():
			return false
		var amount: Variant = building.inventory[item]
		if not (amount is int or amount is float) or not is_finite(amount) or amount < 0:
			return false
	return true
