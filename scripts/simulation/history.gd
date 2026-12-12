extends RefCounted

const Council := preload("res://scripts/simulation/council.gd")
static var events: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/rising.json"))

static func initialize(state: Dictionary, campaign := false) -> void:
	state.history = {"campaign":campaign,"cursor":0,"choices":[],"short_days":0,"outcome":""}
	state.external_trade = 1.0
	if campaign:
		state.groups.workers.organisation = 0.4
		state.treasury = 230.0
		Council.log_event(state,"六月情境开始。目标为十二天内缺粮不超过三日，并维持偿付能力。")

static func pending(state: Dictionary) -> bool:
	var h: Dictionary = state.history
	return h.campaign and h.cursor < events.size() and state.day >= events[h.cursor].day

static func decide(state: Dictionary, public: bool) -> String:
	if not pending(state):
		return "当前没有待决事件"
	var h: Dictionary = state.history
	var event: Dictionary = events[h.cursor]
	var cost: float = [80.0,120.0,0.0][h.cursor] if public else 0.0
	if cost > state.treasury:
		return "市库不足"
	var workers: Dictionary = state.groups.workers
	var delegate: Dictionary = state.council.factions.workers
	if h.cursor == 2 and public and (workers.organisation < 0.32 or Council.vote(state,"charter").yes <= 0.5):
		return "需有 32% 组织度并获过半代表支持，可先洽谈"
	state.treasury -= cost
	match h.cursor:
		0:
			if not public:
				var due := 80.0
				for key: String in Council.GROUPS:
					var group: Dictionary = state.groups[key]
					var share := minf(group.wealth,80.0 * group.count / maxi(1,state.population))
					group.wealth -= share
					due -= share
				state.debt += maxf(0,due)
				delegate.trust = maxf(0,delegate.trust - 0.42)
				workers.organisation = minf(1.0,workers.organisation + 0.25)
		1:
			state.external_trade = 1.0 if public else 0.12
		2:
			if public:
				state.council.charter = true
				delegate.trust = minf(1,delegate.trust + 0.18)
			elif not state.council.charter:
				delegate.trust = maxf(0,delegate.trust - 0.24)
	h.choices.append(public)
	h.cursor += 1
	Council.log_event(state,event.title + " · " + (event.left if public else event.right))
	return ""

static func step(state: Dictionary) -> void:
	var h: Dictionary = state.history
	if not h.campaign or not h.outcome.is_empty():
		return
	if state.unmet > 0.05:
		h.short_days += 1
	if state.day == 10:
		state.external_trade = 1.0
		Council.log_event(state,"外地粮商恢复常规往来。")
	if state.day >= 12:
		var stable: bool = h.short_days <= 3 and state.debt < 0.01 and state.population > 0
		h.outcome = "市民安度危机" if stable else "赈济目标未达成"
		Council.log_event(state,h.outcome + "。保留本局地契、议席与欠款，继续治理。")

static func valid(state: Dictionary) -> bool:
	var h: Variant = state.get("history")
	if not h is Dictionary or not h.get("campaign") is bool or not h.get("cursor") is int or h.cursor < 0 or h.cursor > events.size():
		return false
	if not h.get("choices") is Array or h.choices.size() != h.cursor or not h.get("short_days") is int or h.short_days < 0:
		return false
	return h.get("outcome") is String and state.get("external_trade") is float and state.external_trade >= 0 and state.external_trade <= 1
