extends RefCounted

const City := preload("res://scripts/world/city_map.gd")
const Foundation := preload("res://scripts/simulation/foundation.gd")

# Land and structures have separate owners. Title transfer honours existing users.
static func quote(city: City, state: Dictionary, lot: Dictionary) -> Dictionary:
	if lot.is_empty():
		return {}
	var occupied := not city.occupant(lot.id).is_empty()
	var multiplier := 1.15 if occupied else 1.0
	if lot.owner != "commons":
		var owner: Dictionary = state.groups[lot.owner]
		if occupied and owner.wealth > owner.count * 0.65 and owner.unmet < 0.1:
			return {}
		return {"from":lot.owner,"to":"commons","price":lot.value * multiplier}
	var best := {}
	for key: String in Foundation.GROUPS:
		var bidder: Dictionary = state.groups[key]
		var price: float = lot.value * multiplier * (1 + bidder.influence * 0.2)
		if bidder.count > 0 and bidder.wealth - bidder.count * 0.3 >= price and price > best.get("price",0.0):
			best = {"from":"commons","to":key,"price":price}
	return best

static func transfer(city: City, state: Dictionary, lot: Dictionary) -> String:
	var offer := quote(city,state,lot)
	if offer.is_empty():
		return "目前没有愿意成交的对方"
	if offer.to == "commons":
		if state.treasury < offer.price:
			return "市库不足"
		state.treasury -= offer.price
		state.groups[offer.from].wealth += offer.price
	else:
		state.treasury += offer.price
		state.groups[offer.to].wealth -= offer.price
	state.archive.lots.append({"day":state.day,"record":lot.duplicate(true)})
	lot.owner = offer.to
	var building := city.occupant(lot.id)
	if building.is_empty():
		lot.rights = lot.owner
	else:
		building.history.append({"event":"sale","day":state.day,"from":offer.from,"to":offer.to,"price":offer.price})
	Foundation.reconcile(city,state)
	return ""
