extends RefCounted

const Map := preload("res://scripts/world/city_map.gd")
const Settlement := preload("res://scripts/world/settlement.gd")
const Streets := preload("res://scripts/world/streets.gd")
const Save := preload("res://scripts/core/save_manager.gd")
const Validator := preload("res://scripts/world/map_validator.gd")
const Clock := preload("res://scripts/core/simulation_clock.gd")
const Foundation := preload("res://scripts/simulation/foundation.gd")
const LandMarket := preload("res://scripts/simulation/land_market.gd")
const Market := preload("res://scripts/simulation/market.gd")
const Council := preload("res://scripts/simulation/council.gd")
const Watch := preload("res://scripts/simulation/watch.gd")
const History := preload("res://scripts/simulation/history.gd")
const LIMIT := 32

var map := Settlement.create()
var state := Foundation.start(map)
var clock := Clock.new()
var rate := 1
var undo_log: Array[Dictionary] = []
var redo_log: Array[Dictionary] = []
var revision := 0

func _init() -> void:
	Market.initialize(map,state)
	Council.initialize(state)
	History.initialize(state)
	Watch.initialize(map,state)

func snapshot() -> Dictionary:
	return {"map":map.snapshot(),"state":state.duplicate(true),"clock":clock.snapshot()}

func restore(data: Dictionary) -> void:
	map.restore(data.map)
	state = data.state
	clock.restore(data.clock)
	revision += 1

func load_game(path := Save.DEFAULT_PATH) -> String:
	var data := Save.load_state(path)
	if not data.get("map") is Dictionary or not Validator.valid(data.map):
		return "未找到有效存档"
	var incoming := Map.new()
	incoming.restore(data.map)
	if not data.has("state") and not data.has("clock"):
		data.state = Foundation.start(incoming)
		data.clock = Clock.new().snapshot()
		data.map = incoming.snapshot()
	if not data.get("clock") is Dictionary or not Clock.valid(data.clock):
		return "存档时间异常"
	if not data.get("state") is Dictionary or not Foundation.valid(incoming,data.state):
		return "存档中的城市记录异常"
	if not data.state.has("market"):
		Market.initialize(incoming,data.state)
		data.map = incoming.snapshot()
	if not Market.valid(incoming,data.state):
		return "商品存量或运量记录异常"
	if not data.state.has("council"):
		Council.initialize(data.state)
	if not Council.valid(data.state):
		return "议会记录异常"
	if not data.state.has("history"):
		History.initialize(data.state)
	if not History.valid(data.state):
		return "情境记录异常"
	if not data.state.has("watch"):
		Watch.initialize(incoming,data.state)
		data.map = incoming.snapshot()
	if not Watch.valid(incoming,data.state):
		return "值役记录异常"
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
	if not state.council.office and op not in ["empty","sample","sandbox","campaign","choice","petition","negotiate"]:
		return "当前在野，可在议会争取复职"
	var before := snapshot()
	var error := ""
	var cost := 0.0
	match op:
		"watch":
			error = Watch.command(map,state,args.key)
		"choice":
			error = History.decide(state,args.public)
			if error.is_empty():
				Watch.prepare(map,state)
		"negotiate":
			error = Council.negotiate(state,args.key)
		"raise_tax","cut_tax","relief","charter","petition":
			error = Council.propose(state,op)
		"transfer":
			error = LandMarket.transfer(map,state,map.find_lot(args.id))
		"straight", "curve":
			var segments := Streets.segments(args.a, args.b, args.width, args.get("bend", Vector2.INF))
			for segment: Dictionary in segments:
				cost += segment.a.distance_to(segment.b) * segment.width / 850.0
				for road: Dictionary in map.roads:
					if _overlap(road, segment):
						return "不能重复铺设同一路段"
			if state.treasury < cost:
				return "市库不足，铺路需要 %.1f" % cost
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
			cost = map.catalogue[args.kind].cost
			if state.treasury < cost:
				return "市库不足，建造需要 %.1f" % cost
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
		"sample","campaign","sandbox":
			map.restore(Settlement.create().snapshot())
		_:
			return "未知操作"
	if error.is_empty():
		if op in ["empty","sample","campaign","sandbox"]:
			state = Foundation.start(map)
			Market.initialize(map,state)
			Council.initialize(state)
			History.initialize(state,op == "campaign")
			if op == "sandbox":
				state.council.charter = args.charter
				state.external_trade = 0.52 if args.scarce else 1.0
				state.treasury = 180.0 if args.scarce else 600.0
			Watch.initialize(map,state)
			clock = Clock.new()
		elif op in ["straight","curve","move","erase","build","demolish","split","join"]:
			state.treasury -= cost
			Foundation.reconcile(map,state,before.map)
			Market.reconcile(map,state)
			Watch.reconcile(map,state)
		_record(before)
	return error

func advance(seconds: float) -> int:
	if History.pending(state):
		clock.speed = 0
		return 0
	var days := clock.advance(seconds)
	for i in days:
		next_day()
		if History.pending(state):
			return i + 1
	return days

func next_day() -> void:
	if History.pending(state):
		clock.speed = 0
		return
	Council.prepare(state)
	Watch.prepare(map,state)
	var shortage := Market.step(map,state)
	Foundation.step(map,state,shortage)
	Watch.step(map,state)
	Council.step(map,state)
	var previous_trade: float = state.external_trade
	History.step(state)
	if previous_trade != state.external_trade:
		Watch.prepare(map,state)
	if History.pending(state):
		clock.speed = 0
	redo_log.clear()

static func _overlap(road: Dictionary, other: Dictionary) -> bool:
	var axis: Vector2 = road.a.direction_to(road.b)
	if absf(axis.cross(other.a - road.a)) > 0.01 or absf(axis.cross(other.b - road.a)) > 0.01:
		return false
	var first := axis.dot(other.a - road.a)
	var last := axis.dot(other.b - road.a)
	return minf(maxf(first,last),road.a.distance_to(road.b)) - maxf(minf(first,last),0) > 0.01
