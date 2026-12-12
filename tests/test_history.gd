extends SceneTree

const Settlement := preload("res://scripts/world/settlement.gd")
const Foundation := preload("res://scripts/simulation/foundation.gd")
const Market := preload("res://scripts/simulation/market.gd")
const Council := preload("res://scripts/simulation/council.gd")
const History := preload("res://scripts/simulation/history.gd")

func _init() -> void:
	var map := Settlement.create()
	var state := Foundation.start(map)
	Market.initialize(map,state)
	Council.initialize(state)
	History.initialize(state,true)
	var checks: Array[bool] = [History.valid(state),History.pending(state)]
	var alternative := state.duplicate(true)
	checks.append(History.decide(state,true).is_empty() and state.treasury == 150)
	checks.append(History.decide(alternative,false).is_empty() and alternative.groups.workers.wealth < state.groups.workers.wealth)
	checks.append(not History.decide(state,true).is_empty())
	state.day = 2
	alternative.day = 2
	checks.append(History.decide(state,true).is_empty() and History.decide(alternative,false).is_empty())
	checks.append(state.external_trade > alternative.external_trade)
	state.day = 4
	checks.append(not History.decide(state,true).is_empty())
	Council.negotiate(state,"clergy")
	checks.append(History.decide(state,true).is_empty() and state.council.charter)
	state.day = 12
	History.step(state)
	checks.append(not state.history.outcome.is_empty() and History.valid(state))
	print("History: ",checks.size()," checks, ",checks.count(false)," failed")
	quit(checks.count(false))
