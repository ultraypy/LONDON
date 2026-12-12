extends SceneTree

const Camera := preload("res://scripts/presentation/map_camera.gd")
var camera := Camera.new()
var taps := 0
var held := 0
var checks: Array[bool] = []

func _initialize() -> void:
	run.call_deferred()

func _touch(index: int, point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = point
	event.pressed = pressed
	root.push_input(event,true)

func _drag(index: int, point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = point
	root.push_input(event,true)

func run() -> void:
	root.add_child(camera)
	camera.home()
	camera.picked.connect(func(_position: Vector2, inspect: bool) -> void:
		taps += 1
		if inspect:
			held += 1)
	var p := Vector2(500,365)
	_touch(0,p,true)
	_touch(0,p,false)
	checks.append(taps == 1 and held == 0)
	var before := camera.ground(p)
	_touch(0,p,true)
	_drag(0,p + Vector2(40,55))
	_touch(0,p + Vector2(40,55),false)
	checks.append(camera.ground(p+Vector2(40,55)).distance_to(before) < 0.01)
	checks.append(taps == 1)
	_touch(0,p,true)
	_touch(1,p+Vector2(200,0),true)
	before = camera.ground(p+Vector2(100,0))
	_drag(1,p+Vector2(300,0))
	checks.append(is_equal_approx(camera.zoom.x,1.5))
	checks.append(camera.ground(p+Vector2(150,0)).distance_to(before) < 0.01)
	_touch(1,p+Vector2(300,0),false)
	_touch(0,p,false)
	checks.append(taps == 1)
	_touch(0,p,true)
	camera.pressed_at -= 500
	await process_frame
	await process_frame
	_touch(0,p,false)
	checks.append(taps == 2 and held == 1)
	print("Touch: ",checks.size()," checks, ",checks.count(false)," failed")
	quit(checks.count(false))
