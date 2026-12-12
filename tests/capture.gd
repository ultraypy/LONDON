extends SceneTree

func _initialize() -> void:
	capture.call_deferred()

func capture() -> void:
	var city: Node = load("res://scenes/main/city.tscn").instantiate()
	root.add_child(city)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	print("Screenshot ",picture.get_size())
	quit(picture.save_png("res://build/city.png"))
