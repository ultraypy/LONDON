extends SceneTree

const City := preload("res://scenes/main/city.gd")
const MapCamera := preload("res://scripts/presentation/map_camera.gd")
const TEST_FILE := "user://test_flow_"
var city: City
var failed := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error(title)

func start(path: String) -> void:
	city = load("res://scenes/main/city.tscn").instantiate()
	root.add_child(city)
	city.editor.save_path = path
	for i in 4:
		await process_frame

func click(p: Vector2) -> void:
	for held: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = held
		event.position = p
		root.push_input(event,true)
		await process_frame
	for i in 3:
		await process_frame

func button(id: String) -> void:
	var control := city.hud.content.find_child("Action_"+id,true,false) as Button
	check(control != null,"button "+id)
	if control:
		await click(control.get_global_rect().get_center())

func point(p: Vector2) -> void:
	await click(root.get_visible_rect().size * 0.5 + (MapCamera.project(p)-city.camera.position)*city.camera.zoom)

func run() -> void:
	var path := TEST_FILE + str(OS.get_process_id()) + ".json"
	await start(path)
	await button("menu")
	await button("empty")
	check(city.map.roads.is_empty(),"start empty")
	await button("straight")
	for p: Vector2 in [Vector2.ZERO, Vector2(122,0), Vector2(112,111),Vector2(0,103),Vector2.ZERO]:
		await point(p)
	check(city.map.roads.size() == 4 and city.map.lots.size() == 1,"irregular block from clicks")
	await button("split")
	await point(Vector2(56,55))
	await point(Vector2(56,110))
	check(city.map.lots.size() == 2, "split")
	await button("join")
	await point(Vector2(23,47))
	await point(Vector2(92,48))
	check(city.map.lots.size() == 1,"join")
	await button("build")
	await button("kind_shop")
	await point(Vector2(60,55))
	check(city.map.buildings.size() == 1,"placement")
	await button("undo")
	check(city.map.buildings.is_empty(),"undo")
	await button("redo")
	check(city.map.buildings.size() == 1,"redo")
	await button("save")
	var saved := city.game.snapshot()
	city.queue_free()
	await process_frame
	await start(path)
	await button("load")
	check(saved == city.game.snapshot(),"restart and restore full state")
	await point(Vector2(60,55))
	check(city.editor.selected > 0,"inspect")
	await button("plus")
	check(city.camera.zoom.x > 1.0,"zoom button")
	await button("home")
	check(city.camera.zoom.x == 1.0,"home")
	for suffix: String in ["",".tmp",".bak"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
	print("Interactive flow: ",checks," checks, ",failed," failed")
	quit(failed)
