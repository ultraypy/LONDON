extends SceneTree

const Session := preload("res://scripts/core/session.gd")
const Save := preload("res://scripts/core/save_manager.gd")
var failures := 0
var checks := 0

func check(result: bool, label: String) -> void:
	checks += 1
	if not result:
		failures += 1
		push_error(label)

func _init() -> void:
	var path := "user://london_session_%d.json" % OS.get_process_id()
	var game := Session.new()
	game.clock.speed = 2
	check(game.advance(1.25) == 0 and game.clock.hour == 18,"hourly advance")
	check(game.advance(1) == 1 and game.clock.hour == 2 and game.state.day == 1,"midnight")
	var populated := game.snapshot()
	check(Save.save(populated,path).is_empty(),"save populated city")
	var loaded := Session.new()
	check(loaded.load_game(path).is_empty() and loaded.snapshot() == populated,"settlement round trip")
	game.next_day()
	loaded.next_day()
	check(game.snapshot() == loaded.snapshot(),"deterministic after load")
	var original := game.snapshot()
	check(game.edit("empty",{}).is_empty() and game.state.population == 0,"empty")
	game.next_day()
	var empty := game.snapshot()
	check(game.edit("straight",{"a":Vector2.ZERO,"b":Vector2(200,0),"width":20.0}).is_empty(),"pave")
	check(game.state.treasury < empty.state.treasury,"street cost")
	var paved := game.snapshot()
	check(not game.edit("straight",{"a":Vector2.ZERO,"b":Vector2(150,0),"width":20.0}).is_empty(),"reject overlap")
	check(game.snapshot() == paved,"no charge on rejection")
	check(game.travel(false).is_empty() and game.snapshot() == empty,"undo street")
	check(game.travel(false).is_empty() and game.snapshot() == original,"undo reset")
	game.state.treasury = 0.0
	var before := game.snapshot()
	check(not game.edit("straight",{"a":Vector2(888,0),"b":Vector2(990,0),"width":20.0}).is_empty(),"reject deficit")
	check(game.snapshot() == before,"insufficient funds leaves map intact")
	check(Save.save({"map":original.map,"state":{},"clock":original.clock},path).is_empty(),"write invalid state")
	check(not game.load_game(path).is_empty() and game.snapshot() == before,"reject semantic mismatch")
	check(game.edit("sandbox",{"scarce":true,"charter":true}).is_empty(),"custom sandbox")
	check(game.state.council.charter and game.state.treasury == 180.0 and game.state.trade_factor == 0.52,"sandbox options")
	for i in 55:
		game.next_day()
	check(game.state.history.outcome.is_empty() and game.state.external_trade == 0.52,"no campaign override")
	for suffix: String in ["",".tmp",".bak"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Session: ",checks," checks, ",failures," failed")
	quit(failures)
