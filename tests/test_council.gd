extends SceneTree

const Politics := preload("res://scripts/simulation/council.gd")
const Settlement := preload("res://scripts/world/settlement.gd")
const Foundation := preload("res://scripts/simulation/foundation.gd")
const Market := preload("res://scripts/simulation/market.gd")

func _init() -> void:
	var map := Settlement.create()
	var state := Foundation.start(map)
	Market.initialize(map,state)
	Politics.initialize(state)
	var checks: Array[bool] = [Politics.valid(state)]
	checks.append(not Politics.propose(state,"charter").is_empty())
	checks.append(Politics.vote(state,"raise_tax").yes < 0.5)
	checks.append(Politics.negotiate(state,"workers").is_empty())
	checks.append(Politics.negotiate(state,"clergy").is_empty())
	checks.append(Politics.vote(state,"raise_tax").yes > 0.5)
	checks.append(Politics.propose(state,"raise_tax").is_empty() and state.tax_rate > 0.1)
	checks.append(not Politics.propose(state,"relief").is_empty())
	state.trade_factor = 0.0
	for b: Dictionary in map.buildings:
		if b.kind == "farm":
			b.kind = "warehouse"
	for day in 20:
		Politics.prepare(state)
		Foundation.step(map,state,Market.step(map,state))
		Politics.step(map,state)
	checks.append(state.council.protest)
	checks.append(not state.council.office)
	checks.append(state.council.subsidy > 0 and state.day == 20)
	checks.append(Politics.valid(state))
	state.trade_factor = 1.0
	for day in 60:
		Politics.prepare(state)
		Foundation.step(map,state,Market.step(map,state))
		Politics.step(map,state)
	checks.append(not state.council.protest)
	checks.append(Politics.propose(state,"petition").is_empty() and state.council.office)
	print("Council: ",checks.size()," checks, ",checks.count(false)," failed ",checks)
	quit(checks.count(false))
