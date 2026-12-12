extends SceneTree

const City := preload("res://scenes/main/city.gd")
const Panels := preload("res://scripts/ui/city_panels.gd")
var city: City
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	city = load("res://scenes/main/city.tscn").instantiate()
	root.add_child(city)
	for locale in 2:
		if locale == 1:
			city.hud._press("language")
		for action: String in Panels.PAGES.keys() + ["menu","rules","sandbox","straight","move","build","inspect","campaign","sample"]:
			city.hud._press(action)
			for i in 4:
				await process_frame
			var seen: Array[Rect2] = []
			for shell: Control in city.hud.content.get_children():
				var box := shell.get_global_rect()
				checks += 1
				if not root.get_visible_rect().encloses(box):
					failures += 1
					push_error("Offscreen %s %s" % [action,box])
				for other in seen:
					if box.intersects(other):
						failures += 1
						push_error("Overlap %d %s %s %s" % [locale,action,box,other])
				seen.append(box)
	print("Layout: ",checks," checks, ",failures," failed")
	quit(failures)
