extends SceneTree

const Settlement := preload("res://scripts/world/settlement.gd")
const Foundation := preload("res://scripts/simulation/foundation.gd")
const Market := preload("res://scripts/simulation/land_market.gd")

func _init() -> void:
	var city := Settlement.create()
	var state := Foundation.start(city)
	var checks: Array[bool] = []
	var lot := {}
	for candidate: Dictionary in city.lots:
		if candidate.owner == "commons" and city.occupant(candidate.id).is_empty():
			lot = candidate
			break
	for key: String in Foundation.GROUPS:
		state.groups[key].wealth += 200.0
	var offer := Market.quote(city,state,lot)
	checks.append(not offer.is_empty())
	var funds: float = state.treasury + state.groups[offer.to].wealth
	checks.append(Market.transfer(city,state,lot).is_empty())
	checks.append(lot.owner == offer.to and lot.rights == lot.owner)
	checks.append(is_equal_approx(funds, state.treasury + state.groups[offer.to].wealth))
	var treasury: float = state.treasury
	state.treasury = 0.0
	checks.append(not Market.transfer(city,state,lot).is_empty() and lot.owner == offer.to)
	state.treasury = treasury
	checks.append(Market.transfer(city,state,lot).is_empty() and lot.owner == "commons")
	var b: Dictionary = city.buildings[0]
	var plot := city.find_lot(b.lot)
	var former: String = plot.rights
	checks.append(Market.quote(city,state,plot).is_empty())
	state.groups[plot.owner].wealth = 0.0
	checks.append(Market.transfer(city,state,plot).is_empty())
	checks.append(plot.owner == "commons" and plot.rights == former and b.landlord == "commons")
	checks.append(Foundation.valid(city,state))
	print("Land market: ",checks.size()," checks, ",checks.count(false)," failed")
	quit(checks.count(false))
