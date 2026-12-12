extends SceneTree

const City := preload("res://scripts/world/city_map.gd")
const Settlement := preload("res://scripts/world/settlement.gd")
const Foundation := preload("res://scripts/simulation/foundation.gd")
const Market := preload("res://scripts/simulation/market.gd")
const Council := preload("res://scripts/simulation/council.gd")
const Watch := preload("res://scripts/simulation/watch.gd")
const Save := preload("res://scripts/core/save_manager.gd")

var checks := 0
var failures := 0


func _init() -> void:
	_test_service()
	_test_treaty()
	_test_arrears()
	_test_replay()
	print("Watch: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func _state(map: City) -> Dictionary:
	var state := Foundation.start(map)
	Market.initialize(map, state)
	Council.initialize(state)
	Watch.initialize(map, state)
	return state


func _day(map: City, state: Dictionary) -> void:
	Council.prepare(state)
	Watch.prepare(map, state)
	Foundation.step(map, state, Market.step(map, state))
	Watch.step(map, state)
	Council.step(map, state)


func _valid(map: City, state: Dictionary) -> bool:
	return Foundation.valid(map, state) and Market.valid(map, state) and Council.valid(state) and Watch.valid(map, state)


func _test_service() -> void:
	var blank := City.new()
	var empty := _state(blank)
	_check(not Watch.command(blank, empty, "levy").is_empty(), "no workers")
	_check(_valid(blank, empty), "empty map")
	var map := Settlement.create()
	var state := _state(map)
	_check(_valid(map, state) and state.trade_factor == 1.0, "sandbox baseline")
	var labour: int = state.labour
	var jobs: int = state.jobs
	_check(not Watch.command(map, state, "deploy").is_empty(), "cannot deploy without service")
	_check(Watch.command(map, state, "levy").is_empty(), "levy")
	_check(_valid(map, state) and state.labour == labour - 8, "workers reassigned")
	_check(state.watch.block == 0 and state.watch.control > 0, "district assignment")
	_check(Watch.command(map, state, "deploy").is_empty() and state.watch.block == 1, "cycle")
	_check(Watch.command(map, state, "deploy:4").is_empty() and state.watch.block == 4, "select block")
	_check(not Watch.command(map, state, "deploy:70").is_empty(), "unknown block")
	_check(not Watch.command(map, state, "deploy:invalid").is_empty(), "malformed block")
	Foundation.step(map, state, Market.step(map, state))
	var treasury: float = state.treasury
	var stock: float = state.market.stock.bread
	Watch.step(map, state)
	_check(is_equal_approx(stock - state.market.stock.bread, 2.0), "physical rations")
	_check(is_equal_approx(treasury - state.treasury, state.watch.cost), "public expense")
	_check(_valid(map, state) and state.watch.supplies == 1, "balanced after duty")
	var marker: Vector2 = state.watch.marker
	map.blocks.reverse()
	for lot: Dictionary in map.lots:
		lot.block = map.blocks.size() - lot.block - 1
	Watch.reconcile(map, state)
	_check(state.watch.block == map.blocks.size() - 5 and state.watch.marker == marker, "geographic assignment")
	for i in 4:
		_check(Watch.command(map, state, "levy").is_empty() and _valid(map, state), "further levy")
	_check(state.jobs < jobs, "reduced employment")
	while state.reserve > 0:
		_check(Watch.command(map, state, "release").is_empty() and _valid(map, state), "release")
	_check(state.watch.block == -1 and state.labour > labour, "service ended after population growth")
	state.council.factions.workers.trust = 0.1
	_check(not Watch.command(map, state, "levy").is_empty(), "civic consent")
	_check(Council.negotiate(state, "workers").is_empty() and Watch.command(map, state, "levy").is_empty(), "negotiated levy")


func _test_treaty() -> void:
	var map := Settlement.create()
	var state := _state(map)
	for i in 5:
		_day(map, state)
	_check(not state.watch.embargo and state.market.imports > 0.0, "peaceful default")
	_check(Council.negotiate(state, "traders").is_empty(), "starting alliance")
	_check(Watch.command(map, state, "embargo").is_empty() and state.trade_factor == 0.0, "embargo")
	_check(not state.council.factions.traders.allied, "merchants leave")
	_day(map, state)
	_check(state.market.imports == 0 and _valid(map, state), "lost imports")
	var before := state.duplicate(true)
	_check(not Watch.command(map, state, "treaty").is_empty() and before == state, "refused peace preserves state")
	_check(Council.negotiate(state, "traders").is_empty(), "merchant support")
	var cash: float = state.treasury
	_check(Watch.command(map, state, "treaty").is_empty() and state.treasury < cash, "treaty cost")
	_check(state.watch.treaty == 30 and state.trade_factor > 1.0, "concession")
	_check(not Watch.command(map, state, "embargo").is_empty(), "cannot breach treaty")
	var access: float = state.trade_factor
	state.external_trade = 0.5
	Watch.prepare(map, state)
	_check(state.trade_factor == access * 0.5, "campaign trade modifier")
	state.external_trade = 1.0
	for i in 30:
		_day(map, state)
	_check(state.watch.treaty == 0 and state.trade_factor == 1.0 and _valid(map, state), "expiry")
	state.treasury = 0.0
	_check(not Watch.command(map, state, "treaty").is_empty(), "unaffordable treaty")
	state.council.office = false
	_check(not Watch.command(map, state, "embargo").is_empty(), "office required")


func _test_arrears() -> void:
	var map := Settlement.create()
	var state := _state(map)
	Council.negotiate(state, "workers")
	Watch.command(map, state, "levy")
	state.tax_rate = 0.0
	state.treasury = 0.0
	_day(map, state)
	_check(state.watch.arrears == 1 and state.watch.control < 0.5, "unpaid service")
	for i in 2:
		_day(map, state)
	_check(state.reserve == 0 and not state.council.factions.workers.allied, "arrears dissolve agreement")
	_check(_valid(map, state), "shortfall invariants")


func _test_replay() -> void:
	var map := Settlement.create()
	var state := _state(map)
	Watch.command(map, state, "levy")
	Watch.command(map, state, "treaty")
	_day(map, state)
	var path := "user://watch-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	_check(Save.save({"map":map.snapshot(), "state":state}, path).is_empty(), "save")
	var data := Save.load_state(path)
	if data.is_empty():
		_check(false, "load")
		return
	DirAccess.remove_absolute(path)
	var copy := City.new()
	copy.restore(data.map)
	_check(_valid(copy, data.state), "valid restoration")
	for i in 7:
		_day(map, state)
		_day(copy, data.state)
	_check(state == data.state and map.snapshot() == copy.snapshot(), "deterministic continuation")
	for key: String in ["block", "cost", "paid", "marker", "treaty", "control", "relation"]:
		var broken := state.duplicate(true)
		broken.watch[key] = null
		_check(not Watch.valid(map, broken), "invalid " + key)
