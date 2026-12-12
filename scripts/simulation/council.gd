extends RefCounted

const City := preload("res://scripts/world/city_map.gd")
const Foundation := preload("res://scripts/simulation/foundation.gd")
const MOTIONS := {"raise_tax":"增税","cut_tax":"减税","relief":"赈济法","charter":"佃户议席"}
const GROUPS := Foundation.GROUPS
static var leaders: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/council.json"))

static func initialize(state: Dictionary) -> void:
	var factions := {}
	for key: String in GROUPS:
		factions[key] = {"trust":leaders[key].loyalty,"allied":false,"pressure":0.0,"pledge":0}
	state.council = {"legitimacy":0.65,"office":true,"charter":false,"relief":false,"protest":false,
		"last_vote":-1,"factions":factions,"events":[],"subsidy":0.0,"mandate":0,"incumbent":"player"}
	log_event(state,"三方代表就席，议案须获过半权重支持。")

static func log_event(state: Dictionary, text: String) -> void:
	var entries: Array = state.council.events
	entries.append({"day":state.day,"text":text})
	if entries.size() > 80:
		entries.pop_front()

static func _seat(state: Dictionary, key: String) -> float:
	var g: Dictionary = state.groups[key]
	if g.count == 0:
		return 0
	var sway: float = 0.17 + 0.5 * g.influence
	if key == "workers":
		sway *= 1.5 if state.council.charter else 0.58
	return sway

static func vote(state: Dictionary, motion: String) -> Dictionary:
	var council: Dictionary = state.council
	var total := 0.0
	var yes := 0.0
	var supporters := []
	for key: String in GROUPS:
		var weight := _seat(state,key)
		total += weight
		if weight == 0:
			continue
		var faction: Dictionary = council.factions[key]
		var bias := 0.0
		match motion:
			"raise_tax":
				bias = 0.3 if state.debt > 0 else -0.24
				if key == "traders":
					bias -= 0.24
			"cut_tax":
				bias = 0.3 if key != "clergy" else -0.12
				if state.debt > 0:
					bias -= 0.45
			"relief":
				bias = 0.3 if key in ["workers","clergy"] else -0.28
				bias += state.unmet
				if council.relief:
					bias *= -1
			"charter":
				bias = 0.5 if key == "workers" else -0.29
			"petition":
				bias = council.legitimacy - 0.4
		var ally: Dictionary = council.factions[leaders[key].ally]
		var bonus := 0.35 if faction.pledge > 0 else 0.0
		if ally.allied:
			bonus += 0.09
		if faction.trust + bias + bonus >= 0.5:
			yes += weight
			supporters.append(key)
	return {"yes":yes/maxf(0.0001,total), "supporters":supporters}

static func negotiate(state: Dictionary, key: String) -> String:
	var faction: Dictionary = state.council.factions[key]
	if state.groups[key].count == 0 or faction.pledge > 0:
		return "该群体无人出席或已有协议"
	if state.council.office:
		var grant := minf(35,5 + state.groups[key].count * 0.12)
		if state.treasury < grant:
			return "市库不足以履行承诺"
		state.treasury -= grant
		state.groups[key].wealth += grant
		log_event(state,"与%s达成三日协议，拨付 %.1f。" % [leaders[key].office,grant])
	else:
		if state.council.mandate == state.day:
			return "今日已拜访代表"
		state.council.mandate = state.day
		log_event(state,"以在野身份拜访%s争取复职。" % leaders[key].office)
	faction.pledge = 3
	faction.trust = minf(1.0,faction.trust + 0.08)
	faction.allied = true
	return ""

static func propose(state: Dictionary, motion: String) -> String:
	var c: Dictionary = state.council
	if c.last_vote == state.day:
		return "今日已表决，次日可再提案"
	if c.office == (motion == "petition"):
		return "当前身份无法提出该议案"
	if motion == "charter" and (c.charter or state.groups.workers.organisation < 0.32):
		return "佃户议席须有 32% 组织度，且只能设立一次"
	if (motion == "cut_tax" and state.tax_rate < 0.059) or (motion == "raise_tax" and state.tax_rate > 0.319):
		return "已达税率边界"
	var ballot := vote(state,motion)
	var title: String = MOTIONS.get(motion,"复职")
	var passed: bool = ballot.yes > 0.5
	c.last_vote = state.day
	log_event(state,"%s获 %.0f%% 支持，%s。" % [title,ballot.yes * 100,"通过" if passed else "未通过"])
	if not passed:
		c.legitimacy = maxf(0,c.legitimacy - 0.04)
		return ""
	match motion:
		"raise_tax","cut_tax":
			state.tax_rate = snappedf(state.tax_rate + (0.04 if motion == "raise_tax" else -0.04),0.01)
		"relief":
			c.relief = not c.relief
		"charter":
			c.charter = true
		"petition":
			c.office = true
			c.legitimacy = 0.5
			c.incumbent = "player"
	return ""

static func prepare(state: Dictionary) -> void:
	var c: Dictionary = state.council
	var household: Dictionary = state.groups.workers
	c.subsidy = 0.0
	if c.relief:
		c.subsidy = minf(state.treasury,household.count * state.market.prices.bread * 0.35)
		state.treasury -= c.subsidy
		household.wealth += c.subsidy

static func step(map: City, state: Dictionary) -> void:
	var c: Dictionary = state.council
	var meeting := map.buildings.any(func(b: Dictionary) -> bool: return b.kind in ["market","church"] and b.employees > 0)
	var opposition := 0.0
	var contender := ""
	var strongest := -1.0
	var trust := 0.0
	var participants := 0
	for key: String in GROUPS:
		var g: Dictionary = state.groups[key]
		var f: Dictionary = c.factions[key]
		f.pledge = maxi(0,f.pledge - 1)
		if g.count == 0:
			continue
		participants += 1
		var hardship: float = g.unmet + float(g.displaced) / g.count + maxf(0,state.tax_rate-0.13) * 2
		if key == "workers" and not c.charter:
			hardship += 0.05
		g.organisation = clampf(g.organisation + (0.005 + hardship * 0.07 if meeting else -0.015),0.05,1)
		f.trust = clampf(f.trust + 0.012 - hardship*0.19 - float(state.debt > 0)*0.02,0,1)
		if f.allied and f.pledge == 0 and f.trust < 0.45:
			f.allied = false
			log_event(state,"%s因生计压力退出联盟。" % leaders[key].office)
		var reach := 0.3 if not meeting else 1.0
		f.pressure = hardship * g.organisation * (1.0 - f.trust) * leaders[key].ambition * reach
		opposition += f.pressure
		trust += f.trust
		if f.pressure + g.influence > strongest:
			strongest = f.pressure + g.influence
			contender = key
	if participants == 0:
		return
	if not c.protest and opposition > 0.13:
		c.protest = true
		log_event(state,"集会沿商路传播，%s要求重议税粮。" % leaders[contender].office)
	elif c.protest and opposition < 0.045:
		c.protest = false
		log_event(state,"生计压力缓解，集会散去。")
	c.legitimacy = clampf(lerpf(c.legitimacy,trust/participants,0.09) - (0.065 if c.protest else 0.0),0,1)
	if c.office and c.legitimacy < 0.18 and c.protest:
		c.office = false
		c.incumbent = contender
		c.relief = true
		state.tax_rate = 0.06
		log_event(state,"%s接管议会并减税赈济。可争取代表支持复职。" % leaders[contender].office)

static func valid(state: Dictionary) -> bool:
	var c: Variant = state.get("council")
	if not c is Dictionary or not c.get("factions") is Dictionary or not c.get("events") is Array:
		return false
	for key: String in ["office","relief","charter","protest"]:
		if not c.get(key) is bool:
			return false
	if not c.get("legitimacy") is float or c.legitimacy < 0 or c.legitimacy > 1:
		return false
	if not c.get("last_vote") is int or not c.get("mandate") is int or not c.get("subsidy") is float or c.get("incumbent") not in GROUPS + ["player"]:
		return false
	for event: Variant in c.events:
		if not event is Dictionary or not event.get("day") is int or not event.get("text") is String:
			return false
	for key: String in GROUPS:
		var f: Variant = c.factions.get(key)
		if not f is Dictionary or not f.get("trust") is float or not f.get("allied") is bool or not f.get("pledge") is int or not f.get("pressure") is float:
			return false
	return true
