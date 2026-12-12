extends SceneTree

const Camera := preload("res://scripts/presentation/map_camera.gd")
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var camera := Camera.new()
	root.add_child(camera)
	camera.home()
	var spot := Vector2(334, 251)
	var start := camera.ground(spot)
	for factor: float in [1.8, 0.77, 9.0, 0.001]:
		camera.zoom_at(spot, factor)
		if camera.ground(spot).distance_to(start) > 0.01:
			failed += 1
	camera.home()
	camera._begin(spot, false)
	camera._drag(spot + Vector2(40, 50))
	if camera.ground(spot + Vector2(40, 50)).distance_to(start) > 0.01:
		failed += 1
	print("Camera: 5 checks, ", failed, " failed")
	quit(failed)
