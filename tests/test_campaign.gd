extends SceneTree

const City := preload("res://scenes/main/city.gd")
const Session := preload("res://scripts/core/session.gd")
const Save := preload("res://scripts/core/save_manager.gd")
const Settlement := preload("res://scripts/world/settlement.gd")
const History := preload("res://scripts/simulation/history.gd")
const Land := preload("res://scripts/simulation/land_market.gd")
const Geo := preload("res://scripts/world/geometry.gd")

var path := "user://campaign-test-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var city: City
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _start() -> void:
	city = load("res://scenes/main/city.tscn").instantiate()
	city.editor.save_path = path
	root.add_child(city)
	for i in 3:
		await process_frame


func _press(action: String) -> void:
	var button := city.hud.content.find_child("Action_" + action, true, false) as Button
	_check(button != null and button.is_visible_in_tree() and not button.disabled, "available button " + action)
	if button != null:
		button.pressed.emit()
		await process_frame


func _days(count: int) -> void:
	for i in count:
		var before: int = city.game.state.day
		await _press("day")
		_check(city.game.state.day == before + 1, "advance day %d" % before)


func _campaign(public: bool) -> void:
	await _press("menu")
	await _press("campaign")
	var game := city.game
	_check(game.state.history.campaign and city.hud.page == "history", "scenario opens on the event")
	_check(History.pending(game.state) and game.state.day == 0, "initial decision")
	await _press("toggle")
	await _press("day")
	_check(game.clock.speed == 0 and game.state.day == 0, "decision pauses time")
	var choice := "choice_left" if public else "choice_right"
	await _press(choice)
	_check(game.state.treasury == (150.0 if public else 230.0), "tax burden")
	_check(game.state.history.cursor == 1, "first decision")
	await _days(2)
	_check(History.pending(game.state) and city.hud.page == "history", "second decision")
	if public:
		await _press("save")
		var pending := game.snapshot()
		await _press("choice_right")
		await _press("load")
		_check(game.snapshot() == pending and city.hud.page == "history", "reload pending decision")
	await _press(choice)
	_check(game.state.trade_factor == (1.0 if public else 0.12), "trade guarantee")
	await _days(2)
	_check(History.pending(game.state), "third decision")
	if public:
		await _press("politics")
		await _press("meet_clergy")
		_check(game.state.council.factions.clergy.pledge == 3, "community bargaining")
		await _press("history")
	await _press(choice)
	_check(game.state.history.choices == [public, public, public], "three recorded decisions")
	_check(game.state.council.charter == public, "institutional consequence")
	await _days(8)
	var expected := "市民安度危机" if public else "赈济目标未达成"
	var history: Dictionary = game.state.history
	print("Campaign ", history.choices, " | ", history.outcome, " | shortage days ", history.short_days)
	_check(history.outcome == expected, "day 12 outcome")
	_check((history.short_days <= 3) == public, "supply consequences")
	_check(city.hud.page == "history" and game.state.external_trade == 1.0, "show result and restore access")
	await _days(2)
	_check(game.state.day == 14 and history.outcome == expected, "continue after outcome")


func _civic_actions() -> void:
	await _press("menu")
	await _press("sample")
	var game := city.game
	_check(not game.state.history.campaign and game.state.day == 0, "sandbox restored")
	await _press("politics")
	await _press("vote_relief")
	_check(game.state.council.relief, "council relief")
	await _press("vote_cut_tax")
	_check(game.state.tax_rate == 0.1 and not city.editor.message.is_empty(), "one vote per day")
	await _press("military")
	await _press("watch_levy")
	await _press("watch_deploy")
	_check(game.state.reserve == 8 and game.state.watch.block == 1, "staff district")
	await _press("diplomacy")
	await _press("watch_embargo")
	await _days(1)
	_check(game.state.market.imports == 0 and game.state.trade_factor == 0, "embargo impacts market")
	await _press("watch_treaty")
	_check(game.state.watch.embargo and not city.editor.message.is_empty(), "merchant support required")
	await _press("politics")
	await _press("meet_traders")
	await _press("diplomacy")
	await _press("watch_treaty")
	_check(not game.state.watch.embargo and game.state.watch.treaty == 30, "negotiated restoration")
	var changed := false
	for lot: Dictionary in game.map.lots:
		if not game.map.occupant(lot.id).is_empty():
			continue
		var offer := Land.quote(game.map, game.state, lot)
		if offer.is_empty():
			continue
		city._pick(Geo.center(lot.poly), false)
		if city.editor.selected != lot.id:
			continue
		await _press("transfer")
		changed = lot.owner == offer.to
		break
	_check(changed and not game.state.archive.lots.is_empty(), "registered sale")
	await _press("save")
	var saved := game.snapshot()
	city.queue_free()
	await process_frame
	await _start()
	await _press("load")
	_check(city.game.snapshot() == saved, "restart after service and transfer")
	for day in 34:
		game.next_day()
		city.game.next_day()
		_check(game.snapshot() == city.game.snapshot(), "replay day %d" % day)
	_check(city.game.state.watch.treaty == 0, "treaty expiry after reload")


func _legacy() -> void:
	var game := Session.new()
	var original := game.snapshot()
	_check(not game.load_game(path).is_empty() and game.snapshot() == original, "missing save is nondestructive")
	var old := Settlement.create().snapshot()
	_check(Save.save({"map":old}, path).is_empty(), "map-only fixture")
	_check(game.load_game(path).is_empty(), "map-only migration")
	_check(game.map.roads == old.roads and game.map.buildings.size() == old.buildings.size(), "legacy layout")
	_check(game.state.has("history") and game.state.has("watch") and game.state.has("market"), "legacy systems")
	game.next_day()
	_check(game.state.day == 1 and game.state.population > 0, "legacy city continues")
	var partial := game.snapshot()
	partial.state.erase("watch")
	partial.state.erase("history")
	_check(Save.save(partial, path).is_empty() and game.load_game(path).is_empty(), "pre-campaign state")
	_check(game.state.day == 1 and game.state.market == partial.state.market, "prior economics preserved")


func _run() -> void:
	_legacy()
	await _start()
	await _campaign(true)
	await _campaign(false)
	await _civic_actions()
	city.queue_free()
	await process_frame
	for suffix: String in ["", ".tmp", ".bak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	print("Campaign: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
