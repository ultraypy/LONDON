extends SceneTree

const Settlement := preload("res://scripts/world/settlement.gd")
const City := preload("res://scripts/world/city_map.gd")
const Foundation := preload("res://scripts/simulation/foundation.gd")
const Market := preload("res://scripts/simulation/market.gd")
const Routes := preload("res://scripts/simulation/freight_routes.gd")
const Save := preload("res://scripts/core/save_manager.gd")
const Streets := preload("res://scripts/world/streets.gd")

var checks := 0
var failures := 0


func _init() -> void:
	_test_routes()
	_test_chain()
	_test_access()
	_test_replay()
	_test_continuity()
	print("Market: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func _step(city: City, state: Dictionary) -> void:
	var needs := Market.step(city, state)
	Foundation.step(city, state, needs)


func _test_routes() -> void:
	var map := City.new()
	map.roads = Streets.segments(Vector2.ZERO, Vector2(100, 0), 20)
	map.roads.append_array(Streets.segments(Vector2(50, -10), Vector2(50, 100), 20))
	map.roads.append_array(Streets.segments(Vector2(90, 90), Vector2(120, 90), 14))
	map.buildings = [{"pos":Vector2(20, 5)}, {"pos":Vector2(60, 80)}, {"pos":Vector2(90, 88)}]
	var routes := Routes.new(map)
	var via := routes.route(0, 1)
	_check(via.segments == [0, 1], "entrance to junction to destination")
	_check(is_equal_approx(via.distance, 125.0), "distance includes both last miles")
	_check(routes.route(0, 2).is_empty(), "disconnected")
	map.roads[0].width = 10.0
	_check(not routes.matches(map), "road width invalidates route cache")
	_check(Routes.new(map).route(0, 1).distance > via.distance, "narrow street raises cost")
	map.roads.append_array(Streets.segments(Vector2(50, 90), Vector2(90, 90), 20))
	_check(not Routes.new(map).route(0, 2).is_empty(), "bridge connects components")


func _wealth(state: Dictionary) -> float:
	return state.groups.workers.wealth + state.groups.traders.wealth + state.groups.clergy.wealth


func _test_chain() -> void:
	var map := Settlement.create()
	var state := Foundation.start(map)
	Market.initialize(map, state)
	var market: Dictionary = state.market
	for day in 10:
		var wealth := _wealth(state)
		var stock: Dictionary = market.stock.duplicate()
		var unmet := Market.step(map, state)
		var revenue := 0.0
		for b: Dictionary in map.buildings:
			revenue += b.revenue
		var cost: float = revenue + market.import_cost + market.freight
		_check(is_equal_approx(wealth - _wealth(state), cost), "trade spending settled once")
		var grain: float = stock.grain + market.production.grain + market.imports - market.production.flour
		var flour: float = stock.flour + market.production.flour - market.production.bread
		var bread: float = stock.bread + market.production.bread - market.sold
		_check(absf(market.stock.grain - grain) < 0.00001, "grain mass")
		_check(absf(market.stock.flour - flour) < 0.00001, "flour mass")
		_check(absf(market.stock.bread - bread) < 0.00001, "bread mass")
		Foundation.step(map, state, unmet)
	_check(market.traffic.max() > 0 and market.freight > 0, "shipments and cost")
	_check(market.production.grain > 0 and market.imports > 0, "farm and imported grain")
	_check(market.sold > 0 and market.turnover > 0, "retail sales")
	var tampered := state.duplicate(true)
	tampered.market.prices.bread = 0
	_check(not Market.valid(map, tampered), "invalid zero price")
	tampered = state.duplicate(true)
	tampered.market.traffic.pop_back()
	_check(not Market.valid(map, tampered), "missing traffic record")
	tampered = state.duplicate(true)
	tampered.market.stock.flour += 2
	_check(not Market.valid(map, tampered), "inventory mismatch")


func _test_access() -> void:
	var map := Settlement.create()
	var state := Foundation.start(map)
	Market.initialize(map, state)
	state.groups.workers.wealth = 0.0
	var needs := Market.step(map, state)
	_check(needs.workers == 1.0 and needs.traders < 1.0, "purchasing power")
	map = Settlement.create()
	state = Foundation.start(map)
	Market.initialize(map, state)
	for b: Dictionary in map.buildings:
		if b.kind == "mill":
			b.employees = 0
	Market.step(map, state)
	_check(state.market.production.grain > 0 and state.market.production.flour == 0, "labour bottleneck")
	_check(state.market.production.bread == 0 and state.market.sold == 0, "no downstream production")
	map = Settlement.create()
	state = Foundation.start(map)
	Market.initialize(map, state)
	# Disconnect the grain suppliers while leaving mills, shops and homes linked.
	var isolated := City.new()
	isolated.roads = Streets.segments(Vector2.ZERO, Vector2(500, 0), 20)
	isolated.roads.append_array(Streets.segments(Vector2(0, -200), Vector2(500, -200), 20))
	isolated.buildings = map.buildings.duplicate(true)
	for b: Dictionary in isolated.buildings:
		b.pos = Vector2(b.id, -180 if b.kind in ["farm", "warehouse"] else -20)
	Market.reconcile(isolated, state)
	Market.step(isolated, state)
	_check(state.market.production.flour == 0, "disconnected factories")
	isolated.roads.append_array(Streets.segments(Vector2.ZERO, Vector2(0, -200), 20))
	Market.reconcile(isolated, state)
	Market.step(isolated, state)
	_check(state.market.sold > 0 and state.market.traffic[2] > 0, "restored trade across new road")


func _test_replay() -> void:
	var map := Settlement.create()
	var state := Foundation.start(map)
	Market.initialize(map, state)
	for day in 7:
		_step(map, state)
	var path := "user://market-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var error := Save.save({"map":map.snapshot(), "state":state}, path)
	_check(error.is_empty(), "typed market save " + error)
	var restored := Save.load_state(path)
	if restored.is_empty():
		_check(false, "load market")
		return
	DirAccess.remove_absolute(path)
	var second := City.new()
	second.restore(restored.map)
	_check(Market.valid(second, restored.state), "validated market restore")
	for day in 14:
		_step(map, state)
		_step(second, restored.state)
	_check(map.snapshot() == second.snapshot() and state == restored.state, "deterministic market replay")


func _test_continuity() -> void:
	var map := Settlement.create()
	var state := Foundation.start(map)
	Market.initialize(map, state)
	_check(Market.valid(map, state), "initialized market")
	var start := Time.get_ticks_usec()
	for i in 365:
		_step(map, state)
	print("365 days %.2f ms, pop %d, food unmet %.3f" % [(Time.get_ticks_usec() - start)/1000.0, state.population, state.unmet])
	_check(state.population >= 215 and state.unmet < 0.05, "initial economy sustained")
	_check(Market.valid(map, state) and Foundation.valid(map, state), "year end invariants")
	var price: float = state.market.prices.bread
	state.trade_factor = 0.0
	for i in 15:
		_step(map, state)
	_check(state.market.imports == 0 and state.unmet > 0.1, "import shock")
	_check(state.market.prices.bread > price, "scarcity price")
