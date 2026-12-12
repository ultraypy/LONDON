extends SceneTree

const LandMarket := preload("res://scripts/simulation/land_market.gd")

const City := preload("res://scripts/world/city_map.gd")
const Settlement := preload("res://scripts/world/settlement.gd")
const Foundation := preload("res://scripts/simulation/foundation.gd")
const Save := preload("res://scripts/core/save_manager.gd")
const Streets := preload("res://scripts/world/streets.gd")
const Validator := preload("res://scripts/world/map_validator.gd")

var checks := 0
var failures := 0


func _init() -> void:
	_test_sample()
	_test_housing()
	_test_finance()
	_test_replay()
	print("Foundation: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func _test_sample() -> void:
	var map := Settlement.create()
	var state := Foundation.start(map)
	_check(Validator.valid(map.snapshot()) and Foundation.valid(map, state), "initial city")
	_check(state.day == 0 and state.population > 0 and state.jobs > 0, "initial jobs and residents")
	_check(state.treasury == 600.0 and state.tax_rate == 0.1, "initial budget")
	var holders := {}
	for lot: Dictionary in map.lots:
		holders[lot.owner] = true
	_check(holders.size() == 4, "distinct owners")
	_check(map.lots.any(func(lot: Dictionary) -> bool: return lot.owner != lot.rights), "leases")
	var before := map.snapshot()
	Foundation.reconcile(map, state, before)
	_check(before == map.snapshot() and state.archive.lots.is_empty(), "idempotent assessment")
	_check(not Foundation.valid(map, {}), "missing fields")
	var bad := state.duplicate(true)
	bad.groups.workers.count += 1
	_check(not Foundation.valid(map, bad), "population mismatch")
	bad = state.duplicate(true)
	bad.groups.traders.wealth = NAN
	_check(not Foundation.valid(map, bad), "invalid cash")
	bad = state.duplicate(true)
	bad.tax_rate = 1.1
	_check(not Foundation.valid(map, bad), "out of bounds tax rate")
	var initial: int = state.population
	Foundation.step(map, state)
	_check(state.day == 1 and state.population == initial + state.migration, "day and migration")
	var tax := 0.0
	var upkeep: float = state.road_upkeep
	for building: Dictionary in map.buildings:
		tax += building.tax
		upkeep += building.maintenance
	_check(tax > 0 and is_equal_approx(tax, state.taxes), "building tax sum")
	_check(upkeep > 0 and is_equal_approx(upkeep, state.upkeep), "maintenance sum")
	_check(is_equal_approx(600 + tax + state.rents - upkeep, state.treasury), "municipal ledger")
	var now := Time.get_ticks_usec()
	for i in 365:
		Foundation.step(map, state)
	print("365 daily settlements: %.2f ms, population %d -> %d, jobs %d, treasury %.2f" % [
		(Time.get_ticks_usec() - now) / 1000.0, initial, state.population, state.jobs, state.treasury])
	_check(Foundation.valid(map, state) and state.day == 366, "year invariants")


func _test_housing() -> void:
	var map := City.new()
	var state := Foundation.start(map)
	Foundation.step(map, state)
	_check(Foundation.valid(map, state) and state.population == 0 and state.taxes == 0, "empty map")
	var corners := [Vector2.ZERO, Vector2(120, 0), Vector2(120, 120), Vector2(0, 120)]
	var roads := []
	for i in corners.size():
		roads.append_array(Streets.segments(corners[i-1], corners[i], 20))
	_check(map.change_roads(roads).is_empty(), "road loop")
	Foundation.reconcile(map, state)
	var lot: Dictionary = map.lots[0]
	var value: float = lot.value
	var before := map.snapshot()
	_check(map.change_roads(roads + Streets.segments(Vector2.ZERO, Vector2(0, -650), 20)).is_empty(), "extension")
	Foundation.reconcile(map, state, before)
	lot = map.lots[0]
	_check(lot.value > value, "network reach improves assessment")
	lot.owner = "clergy"
	lot.rights = "traders"
	before = map.snapshot()
	_check(map.place(lot.id, "shop").is_empty(), "new tenant")
	Foundation.reconcile(map, state, before)
	var shop: Dictionary = map.buildings[0]
	_check(shop.operator == "traders" and shop.owner == "clergy", "tenure preserved")
	_check(shop.residents == 0 and shop.employees == 0, "construction does not create workers")
	for i in 5:
		Foundation.step(map, state)
	_check(shop.residents > 0 and shop.employees > 0 and state.groups.clergy.wealth > 0, "labour and rents")
	shop.inventory.grain = 3
	before = map.snapshot()
	var count: int = state.population
	map.buildings.clear()
	Foundation.reconcile(map, state, before)
	_check(state.population == count and state.groups.traders.displaced == count, "displaced households")
	_check(state.archive.buildings[0].record.inventory.grain == 3, "lost property recorded")
	_check(state.jobs == 0 and Foundation.valid(map, state), "former employees released")
	Foundation.step(map, state)
	_check(state.population < count and state.migration == -1, "emigration")
	_check(not map.change_roads([]).is_empty(), "street removal cannot erase the lease")
	_check(LandMarket.transfer(map,state,lot).is_empty(), "purchase vacated land before clearing the streets")
	_check(state.archive.lots.back().record.owner == "clergy", "retired title recorded")
	before = map.snapshot()
	_check(map.change_roads([]).is_empty(), "remove roads")
	Foundation.reconcile(map, state, before)
	_check(state.archive.lots.back().record.owner == "commons", "cleared public land recorded")


func _test_finance() -> void:
	var map := Settlement.create()
	var state := Foundation.start(map)
	state.treasury = 0.0
	state.tax_rate = 0.0
	Foundation.step(map, state)
	_check(state.taxes == 0 and state.debt > 0 and state.treasury == 0, "unfunded upkeep")
	var debt: float = state.debt
	state.tax_rate = 0.4
	Foundation.step(map, state)
	_check(state.interest > 0 and state.debt < debt and state.treasury > 0, "repayment")
	state.reserve = state.labour
	Foundation.reconcile(map, state)
	_check(state.labour == 0 and state.jobs == 0, "conscription")
	var population: int = state.population
	Foundation.step(map, state, {"workers":1.0, "traders":1.0, "clergy":1.0})
	_check(state.unmet == 1.0 and state.population < population, "supply shock")
	_check(Foundation.valid(map, state), "post-shock invariants")


func _test_replay() -> void:
	var map := Settlement.create()
	var state := Foundation.start(map)
	for i in 7:
		Foundation.step(map, state)
	var path := "user://foundation-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var error := Save.save({"map":map.snapshot(), "state":state}, path)
	_check(error.is_empty(), "save simulation " + error)
	var data := Save.load_state(path)
	if data.is_empty():
		_check(false, "read simulation")
		return
	DirAccess.remove_absolute(path)
	var copy := City.new()
	copy.restore(data.map)
	_check(Validator.valid(data.map) and Foundation.valid(copy, data.state), "reload simulation")
	for i in 14:
		Foundation.step(map, state)
		Foundation.step(copy, data.state)
	_check(map.snapshot() == copy.snapshot() and state == data.state, "deterministic continuation")
