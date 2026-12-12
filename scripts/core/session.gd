extends RefCounted

const Map := preload("res://scripts/world/city_map.gd")
const Settlement := preload("res://scripts/world/settlement.gd")
const Streets := preload("res://scripts/world/streets.gd")
const Save := preload("res://scripts/core/save_manager.gd")
const Validator := preload("res://scripts/world/map_validator.gd")
const Geo := preload("res://scripts/world/geometry.gd")
const LIMIT := 32

var map := Settlement.create()
var undo_log: Array[Dictionary] = []
var redo_log: Array[Dictionary] = []
var revision := 0

func snapshot() -> Dictionary:
	return {"map":map.snapshot()}

func restore(data: Dictionary) -> void:
	map.restore(data.map)
	revision += 1

func load_game(path := Save.DEFAULT_PATH) -> String:
	var data := Save.load_state(path)
	if not data.get("map") is Dictionary or not Validator.valid(data.map):
		return "未找到有效存档"
	_record(snapshot())
	restore(data)
	return ""

func _record(before: Dictionary) -> void:
	undo_log.append(before)
	if undo_log.size() > LIMIT:
		undo_log.pop_front()
	redo_log.clear()
	revision += 1

func travel(redo: bool) -> String:
	var source := redo_log if redo else undo_log
	var dest := undo_log if redo else redo_log
	if source.is_empty():
		return "已到记录边界"
	dest.append(snapshot())
	restore(source.pop_back())
	return ""

func edit(op: String, args: Dictionary) -> String:
	var before := snapshot()
	var error := ""
	match op:
		"straight", "curve":
			var segments := Streets.segments(args.a, args.b, args.width, args.get("bend", Vector2.INF))
			for segment: Dictionary in segments:
				for road: Dictionary in map.roads:
					if _overlap(road, segment):
						return "不能重复铺设同一路段"
			error = map.change_roads(map.roads + segments)
		"move":
			var roads := map.roads.duplicate(true)
			for road: Dictionary in roads:
				for key: String in ["a", "b"]:
					if road[key].is_equal_approx(args.a):
						road[key] = args.b
			if roads == map.roads:
				return "请选择道路端点"
			error = map.change_roads(roads)
		"erase":
			var roads := map.roads.duplicate()
			var index := Streets.nearest(args.point, roads, 20)
			if index < 0:
				return "请点选要拆除的路段"
			roads.remove_at(index)
			error = map.change_roads(roads)
		"build":
			error = map.place(args.id, args.kind, args.point)
		"demolish":
			var building := map.occupant(args.id)
			if building.is_empty():
				return "这块地没有建筑"
			map.buildings.erase(building)
		"split":
			error = map.split_lot(args.id, args.a, args.b)
		"join":
			error = map.join(args.id, args.second)
		"empty":
			map.restore(Map.new().snapshot())
		"sample":
			map.restore(Settlement.create().snapshot())
		_:
			return "未知操作"
	if error.is_empty():
		_record(before)
	return error

static func _overlap(road: Dictionary, other: Dictionary) -> bool:
	var axis: Vector2 = road.a.direction_to(road.b)
	if absf(axis.cross(other.a - road.a)) > 0.01 or absf(axis.cross(other.b - road.a)) > 0.01:
		return false
	var first := axis.dot(other.a - road.a)
	var last := axis.dot(other.b - road.a)
	return minf(maxf(first,last),road.a.distance_to(road.b)) - maxf(minf(first,last),0) > 0.01
