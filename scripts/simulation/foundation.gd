extends RefCounted
## One deterministic daily settlement. All mutable simulation data lives in
## the caller's map and state snapshot, including displaced households.

const City := preload("res://scripts/world/city_map.gd")
const Land := preload("res://scripts/simulation/land_register.gd")
const GROUPS := ["workers", "traders", "clergy"]
static var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/foundation.json"))


static func start(map: City) -> Dictionary:
	var state := {
		"day":0, "treasury":rules.initial_treasury, "debt":0.0, "tax_rate":rules.initial_tax_rate,
		"taxes":0.0, "upkeep":0.0, "interest":0.0, "rents":0.0, "unmet":0.0, "population":0,
		"labour":0, "jobs":0, "reserve":0, "migration":0, "groups":{},
		"archive":{"buildings":[], "lots":[]}
	}
	for key: String in GROUPS:
		state.groups[key] = {"count":0, "displaced":0, "wealth":0.0, "unmet":0.0, "assets":0.0,
			"organisation":rules.groups[key].organisation, "influence":0.0}
	Land.assess(map, state, rules, true)
	for building: Dictionary in map.buildings:
		state.groups[building.group].count += building.residents
	for key: String in GROUPS:
		state.groups[key].wealth = state.groups[key].count * rules.groups[key].savings
	_refresh(map, state)
	return state


static func reconcile(map: City, state: Dictionary, previous: Dictionary = {}) -> void:
	Land.archive(map, state, previous)
	Land.assess(map, state, rules, false)
	for key: String in GROUPS:
		state.groups[key].displaced = state.groups[key].count
	for building: Dictionary in map.buildings:
		state.groups[building.group].displaced -= building.residents
	for building: Dictionary in map.buildings:
		var group: Dictionary = state.groups[building.group]
		var free := int(map.catalogue[building.kind].beds) - int(building.residents)
		var rehoused := mini(group.displaced, free)
		group.displaced -= rehoused
		building.residents += rehoused
	_refresh(map, state)


static func _refresh(map: City, state: Dictionary) -> void:
	state.population = 0
	for key: String in GROUPS:
		var group: Dictionary = state.groups[key]
		state.population += group.count
		group.assets = 0.0
	for lot: Dictionary in map.lots:
		if state.groups.has(lot.owner):
			state.groups[lot.owner].assets += lot.value
	var influence := 0.0
	# Saved dictionaries have sorted keys. Use a fixed accumulation order so
	# a reloaded city follows the same floating-point trajectory.
	for key: String in GROUPS:
		var group: Dictionary = state.groups[key]
		var resources: float = group.count + sqrt(group.wealth) + sqrt(group.assets)
		group.influence = resources * (0.5 + group.organisation)
		influence += group.influence
	if influence > 0:
		for key: String in GROUPS:
			state.groups[key].influence /= influence
	_staff(map, state)


static func _staff(map: City, state: Dictionary) -> void:
	var able := floori(state.population * rules.working_fraction)
	state.reserve = mini(state.reserve, able)
	state.labour = able - state.reserve
	# Fill one position per workplace per pass. The daily rotation shares
	# shortages across workplaces rather than starving the latest addition.
	var employers: Array[Dictionary] = []
	for building: Dictionary in map.buildings:
		building.employees = 0
		if map.catalogue[building.kind].jobs > 0:
			employers.append(building)
	state.jobs = 0
	while state.jobs < state.labour and not employers.is_empty():
		var vacancies: Array[Dictionary] = []
		for i in employers.size():
			if state.jobs == state.labour:
				break
			var building := employers[(i + state.day) % employers.size()]
			building.employees += 1
			state.jobs += 1
			if building.employees < map.catalogue[building.kind].jobs:
				vacancies.append(building)
		employers = vacancies


static func _ledger(map: City, state: Dictionary) -> void:
	state.taxes = 0.0
	state.rents = 0.0
	state.upkeep = state.road_upkeep
	var wages := 0.0
	for building: Dictionary in map.buildings:
		var reach: float = 0.4 + 0.6 * building.access
		var domestic: float = building.residents * rules.daily_household_earnings * reach
		var trade: float = building.employees * rules.daily_trade_earnings * reach
		var operator: String = building.operator if state.groups.has(building.operator) else building.group
		if state.has("market") and building.kind not in ["hall", "church"]:
			# The buyer prepaid inputs. Return the recovered principal to the
			# operator, then tax and distribute only the realised surplus.
			var recovered := minf(building.outlay, building.revenue)
			state.groups[operator].wealth += recovered
			trade = building.revenue - recovered
		building.tax = (domestic + trade) * state.tax_rate
		state.taxes += building.tax
		state.upkeep += building.maintenance
		var net: float = 1.0 - state.tax_rate
		state.groups[building.group].wealth += domestic * net
		wages += trade * net * rules.wage_fraction
		var proceeds: float = trade * net * (1.0 - rules.wage_fraction)
		if operator != building.landlord:
			var rent: float = proceeds * rules.rent_fraction
			if building.landlord == "commons":
				state.rents += rent
			else:
				state.groups[building.landlord].wealth += rent
			proceeds -= rent
		state.groups[operator].wealth += proceeds
	for key: String in GROUPS:
		var group: Dictionary = state.groups[key]
		if state.population > 0:
			group.wealth += wages * group.count / state.population
	state.interest = state.debt * rules.daily_interest
	var balance: float = state.treasury + state.taxes + state.rents - state.upkeep - state.interest
	var repayment := minf(state.debt, maxf(0.0, balance) * 0.25)
	state.treasury = maxf(0.0, balance - repayment)
	state.debt += maxf(0.0, -balance) - repayment


static func _needs(state: Dictionary, food: Dictionary) -> void:
	var missing := 0.0
	for key: String in GROUPS:
		var group: Dictionary = state.groups[key]
		if food.has(key):
			group.unmet = clampf(food[key], 0.0, 1.0)
		else:
			# Until inventories settle this group, buy staples from the hinterland.
			var cost: float = group.count * rules.staple_cost
			var spent := minf(cost, group.wealth)
			group.wealth -= spent
			group.unmet = 1.0 - spent / cost if cost > 0 else 0.0
		missing += group.count * group.unmet
	state.unmet = missing / maxi(1, state.population)


static func _migration(map: City, state: Dictionary) -> void:
	state.migration = 0
	for key: String in GROUPS:
		var group: Dictionary = state.groups[key]
		var leaving: bool = group.displaced > 0 or group.unmet > 0.15
		var change := 0
		if leaving and group.count > 0:
			if group.displaced > 0:
				group.displaced -= 1
			else:
				for building: Dictionary in map.buildings:
					if building.group == key and building.residents > 0:
						building.residents -= 1
						break
			group.wealth -= group.wealth / group.count
			change = -1
		elif group.unmet < 0.03 and (group.count == 0 or state.jobs > 0 or state.labour == 0):
			for building: Dictionary in map.buildings:
				if building.group == key and building.residents < map.catalogue[building.kind].beds:
					building.residents += 1
					group.wealth += rules.groups[key].savings
					change = 1
					break
		group.count += change
		state.migration += change


static func step(map: City, state: Dictionary, food: Dictionary = {}) -> void:
	state.day += 1
	_staff(map, state)
	_ledger(map, state)
	_needs(state, food)
	_migration(map, state)
	_refresh(map, state)


static func _amount(record: Dictionary, key: String, maximum := INF) -> bool:
	var value: Variant = record.get(key)
	return value is float and is_finite(value) and value >= 0.0 and value <= maximum


static func _count(record: Dictionary, key: String) -> bool:
	return record.get(key) is int and record[key] >= 0 and record[key] < 9223372036854775807


static func valid(map: City, state: Dictionary) -> bool:
	for key: String in ["day", "population", "labour", "jobs", "reserve"]:
		if not _count(state, key):
			return false
	for key: String in ["treasury", "debt", "taxes", "rents", "interest", "upkeep", "road_upkeep"]:
		if not _amount(state, key):
			return false
	if not _amount(state, "tax_rate", 1.0) or not _amount(state, "unmet", 1.0):
		return false
	if not state.get("archive") is Dictionary or not state.get("migration") is int:
		return false
	if not state.archive.get("lots") is Array or not state.archive.get("buildings") is Array:
		return false
	if not state.get("groups") is Dictionary or state.groups.size() != GROUPS.size():
		return false
	var housed := {}
	var population := 0
	for key: String in GROUPS:
		if not state.groups.get(key) is Dictionary:
			return false
		var group: Dictionary = state.groups[key]
		if not _count(group, "count") or not _count(group, "displaced") or group.displaced > group.count:
			return false
		if not _amount(group, "wealth") or not _amount(group, "assets"):
			return false
		for field: String in ["organisation", "influence", "unmet"]:
			if not _amount(group, field, 1.0):
				return false
		population += group.count
		housed[key] = group.count - group.displaced
	if population != state.population or state.labour + state.reserve != floori(population * rules.working_fraction):
		return false
	var holders := GROUPS + ["commons"]
	for lot: Dictionary in map.lots:
		if lot.owner not in holders or lot.rights not in holders:
			return false
		if not _amount(lot, "value") or not _amount(lot, "access", 1.0):
			return false
	var jobs := 0
	for building: Dictionary in map.buildings:
		if not housed.has(building.get("group")) or building.get("landlord") not in holders:
			return false
		if building.owner not in holders or building.operator not in holders:
			return false
		if not _amount(building, "tax") or not _amount(building, "maintenance") or not _amount(building, "access", 1.0):
			return false
		var kind: Dictionary = map.catalogue[building.kind]
		if not _count(building, "residents") or building.residents > kind.beds or building.employees > kind.jobs:
			return false
		housed[building.group] -= building.residents
		jobs += building.employees
	for count: int in housed.values():
		if count != 0:
			return false
	return jobs == state.jobs and jobs <= state.labour
