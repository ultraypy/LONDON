extends RefCounted
## Civic service, district administration and negotiated trade access.

const City := preload("res://scripts/world/city_map.gd")
const Geo := preload("res://scripts/world/geometry.gd")
const Foundation := preload("res://scripts/simulation/foundation.gd")
const Council := preload("res://scripts/simulation/council.gd")
const SHIFT := 8
const ALLOWANCE := 0.06
const EXTRA_RATION := 0.25
const TERM := 30


static func initialize(map: City, state: Dictionary) -> void:
	state.watch = {
		"block":-1, "marker":Vector2.ZERO, "cost":0.0, "supplies":1.0, "paid":1.0,
		"relation":0.65, "embargo":false, "treaty":0, "control":0.0, "arrears":0, "rations":0.0
	}
	if state.reserve > 0 and not map.blocks.is_empty():
		_assign(map, state.watch, 0)
	reconcile(map, state)


static func _assign(map: City, watch: Dictionary, block: int) -> void:
	watch.block = block
	watch.marker = Geo.center(map.blocks[block]) if block >= 0 else Vector2.ZERO


static func _eligible(state: Dictionary) -> int:
	return floori(state.groups.workers.count * Foundation.rules.working_fraction)


static func _change(map: City, state: Dictionary, count: int) -> void:
	state.reserve = count
	if count == 0:
		_assign(map, state.watch, -1)
		state.watch.supplies = 1.0
		state.watch.paid = 1.0
		state.watch.arrears = 0
	elif state.watch.block < 0:
		_assign(map, state.watch, 0)
	Foundation.reconcile(map, state)


static func reconcile(map: City, state: Dictionary) -> void:
	# Road edits can reorder the faces. Retain the geographical assignment
	# when possible; release the detail if its district has disappeared.
	var watch: Dictionary = state.watch
	if watch.block >= 0:
		var found := -1
		for i in map.blocks.size():
			if Geometry2D.is_point_in_polygon(watch.marker, map.blocks[i]):
				found = i
				break
		if found < 0:
			_change(map, state, 0)
			Council.log_event(state, "原辖区撤销，值役人员归户。")
		else:
			watch.block = found
	prepare(map, state)


static func prepare(map: City, state: Dictionary) -> void:
	var watch: Dictionary = state.watch
	var capacity := 0 if map.blocks.is_empty() else _eligible(state)
	if state.reserve > capacity or (state.reserve == 0 and watch.block >= 0):
		_change(map, state, mini(state.reserve, capacity))
	watch.control = 0.0
	var commercial := 0
	if watch.block >= 0:
		var sites := {}
		for lot: Dictionary in map.lots:
			if lot.block == watch.block:
				sites[lot.id] = true
		for b: Dictionary in map.buildings:
			if sites.has(b.lot) and b.kind in ["market", "warehouse", "shop"] and b.employees > 0:
				commercial += 1
		var coverage := minf(1.0, float(state.reserve) / (sites.size() + 2))
		watch.control = coverage * minf(watch.paid, watch.supplies)
	var access := 0.75 + minf(0.25, watch.relation * 0.4)
	if watch.treaty > 0:
		access += 0.15
	access += watch.control * minf(0.08, commercial * 0.04)
	state.trade_factor = 0.0 if watch.embargo else access * state.get("external_trade", 1.0)


static func _provision(map: City, state: Dictionary) -> void:
	var watch: Dictionary = state.watch
	var payroll: float = state.reserve * ALLOWANCE
	var wages := minf(payroll, state.treasury)
	state.treasury -= wages
	state.groups.workers.wealth += wages
	watch.paid = wages / payroll
	watch.cost = wages
	# Resident demand has already settled. Only purchase extra duty rations
	# from remaining physical bread, with a separate public account.
	var need: float = state.reserve * EXTRA_RATION
	var price: float = state.market.prices.bread
	var stock := 0.0
	for b: Dictionary in map.buildings:
		if b.kind in ["bakery", "shop", "market"] and watch.rations < need:
			var quantity := minf(need - watch.rations, minf(b.inventory.bread, state.treasury / price))
			var cost := minf(state.treasury, quantity * price)
			state.treasury -= cost
			state.groups.get(b.operator, state.groups[b.group]).wealth += cost
			b.inventory.bread -= quantity
			watch.rations += quantity
			watch.cost += cost
		stock += b.inventory.bread
	state.market.stock.bread = stock
	watch.supplies = clampf(watch.rations / need, 0.0, 1.0)


static func step(map: City, state: Dictionary) -> void:
	var watch: Dictionary = state.watch
	var workers: Dictionary = state.council.factions.workers
	watch.cost = 0.0
	watch.rations = 0.0
	if state.reserve > 0:
		_provision(map, state)
		if minf(watch.paid, watch.supplies) < 0.5:
			watch.arrears += 1
			workers.trust = maxf(0.0, workers.trust - 0.05)
			if watch.arrears >= 3:
				workers.allied = false
				workers.pledge = 0
				watch.arrears = 0
				_change(map, state, maxi(0, state.reserve - SHIFT))
				Council.log_event(state, "连续三日缺饷或缺粮，街坊撤回一班值役并退出联盟。")
		else:
			watch.arrears = 0
	if watch.embargo:
		watch.relation = maxf(0.0, watch.relation - 0.02)
	elif watch.treaty > 0:
		watch.treaty -= 1
		watch.relation = minf(1.0, watch.relation + 0.005)
		if watch.treaty == 0:
			Council.log_event(state, "通商协约届满，恢复常规额度。")
	prepare(map, state)


static func _treaty(state: Dictionary) -> String:
	var watch: Dictionary = state.watch
	var merchants: Dictionary = state.council.factions.traders
	if watch.treaty > 0:
		return "通商协约仍在有效期内"
	if state.groups.traders.count == 0:
		return "需要有商户参与谈判"
	if watch.embargo and not merchants.allied and merchants.pledge == 0:
		return "请先在议会与商户代表达成协议"
	var cost: float = 18.0 + 12.0 * (1.0 - watch.relation)
	if merchants.allied:
		cost *= 0.75
	if state.treasury < cost:
		return "缔约需要市库 %.1f" % cost
	state.treasury -= cost
	watch.treaty = TERM
	watch.embargo = false
	watch.relation = minf(1.0, watch.relation + 0.25)
	merchants.trust = minf(1.0, merchants.trust + 0.08)
	Council.log_event(state, "商户促成三十日通商协约，市库支付 %.1f。" % cost)
	return ""


static func command(map: City, state: Dictionary, op: String) -> String:
	if not state.council.office:
		return "需先恢复议会职权"
	var watch: Dictionary = state.watch
	var workers: Dictionary = state.council.factions.workers
	match op:
		"levy":
			if map.blocks.is_empty() or _eligible(state) - state.reserve < SHIFT or state.labour < SHIFT:
				return "需要一个辖区和八名可值役的劳动者"
			if workers.trust < 0.30 and workers.pledge == 0:
				return "请先在议会争取街坊支持"
			_change(map, state, state.reserve + SHIFT)
			workers.trust = maxf(0.0, workers.trust - (0.015 if workers.allied else 0.055))
			Council.log_event(state, "增派八人值役，可用劳力相应减少。")
		"release":
			if state.reserve == 0:
				return "现无值役人员"
			_change(map, state, maxi(0, state.reserve - SHIFT))
			Council.log_event(state, "一班值役结束，人员重返市内行业。")
		"embargo":
			if watch.embargo or watch.treaty > 0:
				return "已有禁运令或仍在协约期内"
			watch.embargo = true
			watch.relation = maxf(0.0, watch.relation - 0.20)
			var merchants: Dictionary = state.council.factions.traders
			merchants.trust = maxf(0.0, merchants.trust - 0.16)
			merchants.pledge = 0
			merchants.allied = false
			workers.trust = minf(1.0, workers.trust + 0.05)
			Council.log_event(state, "议会暂停进口，街坊支持本地货，商户退出联盟。")
		"treaty":
			var error := _treaty(state)
			if not error.is_empty():
				return error
		_:
			if op != "deploy" and not op.begins_with("deploy:"):
				return "未知值役指令"
			if state.reserve == 0 or map.blocks.is_empty():
				return "请先征调一班人员"
			var district: int = (watch.block + 1) % map.blocks.size()
			if op != "deploy":
				var index := op.trim_prefix("deploy:")
				if not index.is_valid_int() or index.to_int() < 0 or index.to_int() >= map.blocks.size():
					return "无效辖区"
				district = index.to_int()
			_assign(map, watch, district)
			Council.log_event(state, "值役改派至第 %d 街区。" % (district + 1))
	prepare(map, state)
	return ""


static func valid(map: City, state: Dictionary) -> bool:
	if not state.get("watch") is Dictionary:
		return false
	var watch: Dictionary = state.watch
	if not watch.get("block") is int or watch.block < -1 or watch.block >= map.blocks.size():
		return false
	if not watch.get("marker") is Vector2 or not watch.marker.is_finite():
		return false
	if (state.reserve > 0) != (watch.block >= 0) or state.reserve > _eligible(state):
		return false
	if watch.block >= 0 and not Geometry2D.is_point_in_polygon(watch.marker, map.blocks[watch.block]):
		return false
	if not watch.get("embargo") is bool or not watch.get("treaty") is int or not watch.get("arrears") is int:
		return false
	if watch.treaty < 0 or watch.treaty > TERM or watch.arrears < 0 or watch.arrears >= 3:
		return false
	if watch.embargo and (watch.treaty > 0 or state.get("trade_factor") != 0.0):
		return false
	for field: String in ["cost", "rations", "supplies", "paid", "relation", "control"]:
		if not watch.get(field) is float or not is_finite(watch[field]) or watch[field] < 0:
			return false
		if field not in ["cost", "rations"] and watch[field] > 1.0:
			return false
	for factor: Variant in [state.get("external_trade", 1.0), state.get("trade_factor")]:
		if not (factor is float or factor is int) or not is_finite(factor) or factor < 0:
			return false
	return true
