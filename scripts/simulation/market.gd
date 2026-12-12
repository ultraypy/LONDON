extends RefCounted
## Quantities use one daily ration equivalent at each stage of the grain chain.
## Buyers pay now. The daily ledger distributes each seller's proceeds once.

const City := preload("res://scripts/world/city_map.gd")
const Routes := preload("res://scripts/simulation/freight_routes.gd")
const GOODS := ["grain", "flour", "bread"]
const GROUPS := ["workers", "traders", "clergy"]
static var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/goods.json"))
static var _routes: Routes


static func _zeros() -> Dictionary:
	return {"grain":0.0, "flour":0.0, "bread":0.0}


static func initialize(map: City, state: Dictionary) -> void:
	state.market = {"prices":{}, "supply":_zeros(), "demand":_zeros(), "production":_zeros(),
		"imports":0.0, "sold":0.0, "freight":0.0, "turnover":0.0, "import_cost":0.0}
	for good: String in GOODS:
		state.market.prices[good] = rules[good].base
	reconcile(map, state)


static func reconcile(map: City, state: Dictionary) -> void:
	var market: Dictionary = state.market
	market.traffic = []
	market.traffic.resize(map.roads.size())
	market.traffic.fill(0.0)
	for b: Dictionary in map.buildings:
		if not b.has("output"):
			b.output = 0.0
			b.revenue = 0.0
			b.outlay = 0.0
		for good: String in GOODS:
			if not b.inventory.has(good):
				b.inventory[good] = 0.0
	_totals(map, market)


static func _totals(map: City, market: Dictionary) -> void:
	market.stock = _zeros()
	for b: Dictionary in map.buildings:
		for good: String in GOODS:
			market.stock[good] += b.inventory[good]


static func _account(state: Dictionary, b: Dictionary) -> Dictionary:
	return state.groups.get(b.operator, state.groups[b.group])


static func _capacity(b: Dictionary) -> float:
	return b.employees * rules.throughput.get(b.kind, 0.0)


static func _haul(market: Dictionary, route: Dictionary, units: float) -> void:
	market.freight += units * route.distance * rules.freight_per_pixel
	for index: int in route.segments:
		market.traffic[index] += units


static func _offers(target: int, sellers: Array) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	for index: int in sellers:
		var route := _routes.route(index, target)
		if not route.is_empty():
			offers.append({"index":index,"route":route})
	offers.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.route.distance == b.route.distance:
			return a.index < b.index
		return a.route.distance < b.route.distance)
	return offers


static func _buy(map: City, state: Dictionary, target: int, sellers: Array, good: String, amount: float) -> void:
	var buyer: Dictionary = map.buildings[target]
	var account := _account(state, buyer)
	var market: Dictionary = state.market
	var price: float = market.prices[good]
	if good == "bread":
		price *= rules.wholesale_share
	for offer in _offers(target, sellers):
		if amount <= 0 or account.wealth <= 0:
			break
		var seller: Dictionary = map.buildings[offer.index]
		var delivered: float = price + offer.route.distance * rules.freight_per_pixel
		var units := minf(amount, minf(seller.inventory[good], account.wealth / delivered))
		if units <= 0:
			continue
		var paid := minf(account.wealth, units * delivered)
		account.wealth -= paid
		buyer.outlay += paid
		buyer.inventory[good] += units
		seller.inventory[good] -= units
		seller.revenue += units * price
		_haul(market, offer.route, units)
		amount -= units


static func _supply(map: City, state: Dictionary, sites: Dictionary) -> void:
	var market: Dictionary = state.market
	var local := 0.0
	for index: int in sites.farm:
		var farm: Dictionary = map.buildings[index]
		farm.output = maxf(0.0, _capacity(farm) - farm.inventory.grain)
		farm.inventory.grain += farm.output
		market.production.grain += farm.output
		local += farm.inventory.grain
	var missing := maxf(0.0, state.population * 1.04 - local)
	var unit_cost: float = market.prices.grain * rules.import_share
	for index: int in sites.warehouse:
		var depot: Dictionary = map.buildings[index]
		var account := _account(state, depot)
		var quota: float = _capacity(depot) * state.get("trade_factor", 1.0)
		var need := maxf(0.0, minf(missing, quota) - depot.inventory.grain)
		depot.output = minf(need, account.wealth / unit_cost)
		depot.inventory.grain += depot.output
		depot.outlay = minf(account.wealth, depot.output * unit_cost)
		account.wealth -= depot.outlay
		market.import_cost += depot.outlay
		market.imports += depot.output
		missing = maxf(0.0, missing - depot.inventory.grain)


static func _process(map: City, state: Dictionary, sites: Dictionary, source: String, product: String) -> void:
	var producers: Array = sites[rules[source].producer]
	for index: int in sites[rules[product].producer]:
		var b: Dictionary = map.buildings[index]
		var target := maxf(0.0, _capacity(b) - b.inventory[product])
		_buy(map, state, index, producers, source, target - b.inventory[source])
		if source == "grain" and b.inventory.grain < target:
			_buy(map, state, index, sites.warehouse, source, target - b.inventory.grain)
		b.output = minf(target, b.inventory[source])
		b.inventory[source] -= b.output
		b.inventory[product] += b.output
		state.market.production[product] += b.output


static func _retail(map: City, state: Dictionary, sites: Dictionary) -> Dictionary:
	var market: Dictionary = state.market
	var served := {"workers":0.0, "traders":0.0, "clergy":0.0}
	for i in map.buildings.size():
		var home: Dictionary = map.buildings[(i + state.day) % map.buildings.size()]
		if home.residents == 0:
			continue
		var group: Dictionary = state.groups[home.group]
		var need: float = home.residents
		for offer in _offers((i + state.day) % map.buildings.size(), sites.retail):
			if need <= 0 or group.wealth <= 0:
				break
			var shop: Dictionary = map.buildings[offer.index]
			var capacity := _capacity(shop) - float(shop.output)
			if capacity <= 0:
				continue
			var price: float = market.prices.bread + offer.route.distance * rules.freight_per_pixel
			var desired := minf(need, minf(capacity, group.wealth / price))
			if shop.inventory.bread < desired:
				_buy(map, state, offer.index, sites.bakery, "bread", desired - shop.inventory.bread)
			var units := minf(desired, minf(shop.inventory.bread, group.wealth / price))
			if units <= 0:
				continue
			var paid := minf(group.wealth, units * price)
			group.wealth -= paid
			shop.inventory.bread -= units
			shop.output += units
			shop.revenue += market.prices.bread * units
			served[home.group] += units
			market.sold += units
			market.turnover += paid
			_haul(market, offer.route, units)
			need -= units
	var shortage := {}
	for key: String in GROUPS:
		var count: int = state.groups[key].count
		shortage[key] = clampf(1.0 - served[key] / count, 0.0, 1.0) if count else 0.0
	return shortage


static func step(map: City, state: Dictionary) -> Dictionary:
	if _routes == null or not _routes.matches(map):
		_routes = Routes.new(map)
	var market: Dictionary = state.market
	var sites := {"farm":[], "warehouse":[], "mill":[], "bakery":[], "retail":[]}
	for i in map.buildings.size():
		var b: Dictionary = map.buildings[i]
		b.revenue = 0.0
		b.outlay = 0.0
		b.output = 0.0
		var role: String = "retail" if b.kind in ["shop", "market"] else b.kind
		if sites.has(role):
			sites[role].append(i)
	for field: String in ["imports", "sold", "freight", "turnover", "import_cost"]:
		market[field] = 0.0
	market.traffic.fill(0.0)
	market.production = _zeros()
	_totals(map, market)
	var opening: Dictionary = market.stock
	_supply(map, state, sites)
	_process(map, state, sites, "grain", "flour")
	_process(map, state, sites, "flour", "bread")
	var shortage := _retail(map, state, sites)
	_totals(map, market)
	for good: String in GOODS:
		market.supply[good] = opening[good] + market.production[good]
		if good == "grain":
			market.supply[good] += market.imports
		market.demand[good] = float(state.population)
		var pressure: float = (market.demand[good] + 10.0) / (market.supply[good] + 10.0)
		var target: float = rules[good].base * clampf(pressure, 0.8, 2.5)
		market.prices[good] = lerpf(market.prices[good], target, rules.price_response)
	return shortage


static func _amount(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= 0.0


static func valid(map: City, state: Dictionary) -> bool:
	if not state.get("market") is Dictionary:
		return false
	var market: Dictionary = state.market
	if not market.get("traffic") is Array or market.traffic.size() != map.roads.size():
		return false
	for flow: Variant in market.traffic:
		if not _amount(flow):
			return false
	for field: String in ["imports", "sold", "freight", "turnover", "import_cost"]:
		if not _amount(market.get(field)):
			return false
	for field: String in ["prices", "supply", "demand", "production", "stock"]:
		if not market.get(field) is Dictionary:
			return false
		for good: String in GOODS:
			if not _amount(market[field].get(good)) or (field == "prices" and market.prices[good] <= 0):
				return false
	var stock := _zeros()
	for building: Dictionary in map.buildings:
		for field: String in ["output", "revenue", "outlay"]:
			if not _amount(building.get(field)):
				return false
		for good: String in GOODS:
			if not _amount(building.inventory.get(good)):
				return false
			stock[good] += building.inventory[good]
	return stock == market.stock
