extends RefCounted

const Geo := preload("res://scripts/world/geometry.gd")
const Streets := preload("res://scripts/world/streets.gd")
var catalogue: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/buildings.json"))
var roads: Array = []
var blocks: Array = []
var lots: Array = []
var buildings: Array = []
var serial := 0

func snapshot() -> Dictionary:
	return {"roads": roads, "blocks": blocks, "lots": lots, "buildings": buildings, "serial": serial}.duplicate(true)

func restore(data: Dictionary) -> void:
	roads = data.roads
	blocks = data.blocks
	lots = data.lots
	buildings = data.buildings
	serial = data.serial

func lot_at(pos: Vector2) -> Dictionary:
	for lot: Dictionary in lots:
		if Geometry2D.is_point_in_polygon(pos, lot.poly):
			return lot
	return {}

func find_lot(id: int) -> Dictionary:
	for lot: Dictionary in lots:
		if lot.id == id:
			return lot
	return {}

func occupant(id: int) -> Dictionary:
	for b: Dictionary in buildings:
		if b.lot == id:
			return b
	return {}

func _new_lot(poly: PackedVector2Array, index: int, source: Dictionary = {}) -> Dictionary:
	serial += 1
	return {"id": serial, "poly": poly, "block": index, "owner": source.get("owner", "commons"),
		"rights": source.get("rights", "commons")}

func frontage(lot: Dictionary) -> float:
	return Geo.frontage(lot.poly, blocks[lot.block])

func fits(lot: Dictionary, pos: Vector2, kind: String) -> bool:
	return Geometry2D.is_point_in_polygon(pos, lot.poly) and Geo.distance_to_edge(pos, lot.poly) >= catalogue[kind].radius

func place(id: int, kind: String, point := Vector2.INF) -> String:
	var lot := find_lot(id)
	if lot.is_empty() or not catalogue.has(kind):
		return "请选择有效宅地"
	if not occupant(id).is_empty():
		return "已有建筑"
	if frontage(lot) < 4.0:
		return "缺少临街通道"
	if point == Vector2.INF or not fits(lot, point, kind):
		point = Geo.center(lot.poly)
	if not fits(lot, point, kind):
		return "空间不足，可合并邻地或调整落点"
	serial += 1
	buildings.append({"id": serial, "kind": kind, "lot": id, "pos": point,
		"owner": lot.owner, "operator": lot.rights, "employees": 0, "inventory": {}, "history": []})
	return ""

func split_lot(id: int, a: Vector2, b: Vector2) -> String:
	var lot := find_lot(id)
	if lot.is_empty() or a.distance_to(b) < 3.0:
		return "请在宅地内选定切线"
	var pair := Geo.split(lot.poly, a, b)
	if pair.size() != 2:
		return "切线须穿过宅地，并为两侧留足面积"
	for poly in pair:
		if Geo.frontage(poly, blocks[lot.block]) < 4.0:
			return "分割后两侧均须临街"
	var building := occupant(id)
	if not building.is_empty():
		if not fits({"poly":pair[0]}, building.pos, building.kind):
			pair.reverse()
		if not fits({"poly":pair[0]}, building.pos, building.kind):
			return "分界线穿过建筑"
	lot.poly = pair[0]
	lots.append(_new_lot(pair[1], lot.block, lot))
	return ""

func join(first: int, second: int) -> String:
	var a := find_lot(first)
	var b := find_lot(second)
	if a.is_empty() or b.is_empty() or first == second or a.block != b.block:
		return "请选择同一街区内相邻的两块地"
	if a.owner != b.owner or a.rights != b.rights:
		return "土地权属或使用权不一致"
	var current := occupant(second)
	if not current.is_empty() and not occupant(first).is_empty():
		return "合并后最多保留一座建筑"
	var union := Geo.merge(a.poly, b.poly)
	if union.is_empty():
		return "宅地须有共同边界"
	a.poly = union
	if not current.is_empty():
		current.lot = first
	lots.erase(b)
	return ""

func change_roads(proposal: Array) -> String:
	for road: Dictionary in proposal:
		var reason := Streets.check(road)
		if not reason.is_empty():
			return reason
	var faces := Geo.blocks(proposal)
	if proposal.size() > roads.size() and faces.size() < blocks.size():
		return "该路段将使街区失效，请从街边起笔"
	var result: Array = []
	var previous := serial
	for i in faces.size():
		var face := faces[i]
		var old := blocks.find(face)
		if old >= 0:
			for lot: Dictionary in lots:
				if lot.block == old:
					var kept := lot.duplicate()
					kept.block = i
					result.append(kept)
		else:
			for poly in Geo.subdivide(face):
				result.append(_new_lot(poly, i, lot_at(Geo.center(poly))))
	var links: Dictionary = {}
	for building: Dictionary in buildings:
		var assigned := false
		for lot: Dictionary in result:
			if fits(lot, building.pos, building.kind) and not links.has(lot.id):
				var source := find_lot(building.lot)
				lot.owner = source.owner
				lot.rights = source.rights
				links[lot.id] = building
				assigned = true
				break
		if not assigned:
			serial = previous
			return "改道会占用建筑或使其失去宅地"
	if not _retains_titles(result):
		serial = previous
		return "改道会改变已登记的产权或使用权"
	for id: int in links:
		links[id].lot = id
	roads = proposal
	blocks = faces
	lots = result
	return ""

# Replotting may remove a road strip, but cannot reassign another owner's land.
func _retains_titles(proposed: Array) -> bool:
	var ids := {}
	for lot: Dictionary in proposed:
		ids[lot.id] = true
	for old: Dictionary in lots:
		if ids.has(old.id) or (old.owner == "commons" and old.rights == "commons"):
			continue
		var kept := false
		var box := Geo.bounds(old.poly)
		for next: Dictionary in proposed:
			if not box.intersects(Geo.bounds(next.poly)):
				continue
			for ring in Geometry2D.intersect_polygons(old.poly, next.poly):
				if Geo.area(ring) < 0.1:
					continue
				if old.owner != next.owner or old.rights != next.rights:
					return false
				kept = true
		if not kept:
			return false
	return true
