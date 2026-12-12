extends SceneTree

const City := preload("res://scenes/main/city.gd")
const RESOLUTION := Vector2i(1280, 720)
const CENTER := Vector2(640, 360)
const WARMUP := 30
const CYCLE := 120
const FRAMES := 3 * CYCLE
const MIB := 1048576.0

var city: City
var street_draws := 0
var town_draws := 0

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name() == "headless" or root.size != RESOLUTION:
		push_error("This benchmark requires a real 1280×720 window.")
		quit(1)
		return
	if DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED or Engine.max_fps != 0:
		push_error("Launch with --disable-vsync --max-fps 0.")
		quit(1)
		return
	# Only the benchmark may drive this window. The normal viewport still
	# routes the synthetic drag events through the camera and UI.
	DisplayServer.window_set_input_event_callback(Callable())
	city = preload("res://scenes/main/city.tscn").instantiate()
	root.add_child(city)
	city.streets.draw.connect(func() -> void: street_draws += 1)
	city.town.draw.connect(func() -> void: town_draws += 1)
	print("GPU ", RenderingServer.get_video_adapter_name(), " window ", root.size)
	print("Scene roads=%d blocks=%d lots=%d buildings=%d sprites=%d" % [
		city.map.roads.size(), city.map.blocks.size(), city.map.lots.size(),
		city.map.buildings.size(), city.town.items.size()])
	var modes := ["static", "drag", "zoom"]
	if "--live" in OS.get_cmdline_user_args():
		modes = ["live"]
		city._act("speed")
		city._act("speed")
		city._act("toggle")
	for mode: String in modes:
		city.camera.home()
		for frame in WARMUP:
			await process_frame
		if not await _measure(mode):
			quit(1)
			return
	quit()

func _middle(pressed: bool) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_MIDDLE
	button.pressed = pressed
	button.position = CENTER
	root.push_input(button, true)

func _drive(mode: String, frame: int) -> void:
	var phase := TAU * (frame % CYCLE) / CYCLE
	if mode == "drag":
		var motion := InputEventMouseMotion.new()
		motion.position = CENTER + Vector2(440.0 * sin(phase), 195.0 * sin(phase * 2.0))
		motion.button_mask = MOUSE_BUTTON_MASK_MIDDLE
		root.push_input(motion, true)
	elif mode == "zoom":
		var target := 0.48 + (3.5 - 0.48) * (0.5 - 0.5 * cos(phase))
		city.camera.zoom_at(CENTER, target / city.camera.zoom.x)

func _measure(mode: String) -> bool:
	var timings := PackedInt64Array()
	var redraws := PackedInt64Array()
	var draw_calls := 0
	timings.resize(FRAMES)
	street_draws = 0
	town_draws = 0
	if mode == "drag":
		_middle(true)
		if not city.camera.down:
			push_error("Middle button did not reach the map.")
			return false
	var initial_frames := Engine.get_frames_drawn()
	var previous := Time.get_ticks_usec()
	for index in FRAMES:
		var draws_before := street_draws + town_draws
		_drive(mode, index + 1)
		# Consecutive process frames include the intervening draw and present.
		await process_frame
		var now := Time.get_ticks_usec()
		timings[index] = now - previous
		if street_draws + town_draws > draws_before:
			redraws.append(timings[index])
		draw_calls += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		previous = now
	var rendered := Engine.get_frames_drawn() - initial_frames
	if mode == "drag":
		_middle(false)
	var expected_speed := 4 if mode == "live" else 0
	if city.game.clock.speed != expected_speed or city.game.revision != 0:
		push_error("The scene changed during the benchmark.")
		return false
	if rendered != FRAMES or root.size != RESOLUTION:
		push_error("Expected %d rendered frames at %s, got %d at %s." % [
			FRAMES, RESOLUTION, rendered, root.size])
		return false
	timings.sort()
	redraws.sort()
	var total := 0
	var over_60 := 0
	var over_30 := 0
	for duration in timings:
		total += duration
		if duration * 60 > 1000000:
			over_60 += 1
		if duration * 30 > 1000000:
			over_30 += 1
	print(mode, " ", JSON.stringify({
		"frames": rendered, "avg_fps": FRAMES * 1000000.0 / total, "days": city.game.state.day,
		"p50_ms": _ms(timings, 0.50), "p95_ms": _ms(timings, 0.95),
		"p99_ms": _ms(timings, 0.99), "max_ms": _ms(timings, 1.0),
		"over_16.67ms": over_60, "over_33.33ms": over_30,
		"streets_draws": street_draws, "town_draws": town_draws,
		"avg_draw_calls": float(draw_calls) / FRAMES,
		"redraw_p50_ms": _ms(redraws, 0.5), "redraw_p95_ms": _ms(redraws, 0.95),
		"static_mib": Performance.get_monitor(Performance.MEMORY_STATIC) / MIB,
		"static_peak_mib": Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / MIB,
		"video_mib": Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / MIB,
		"textures_mib": Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / MIB,
	}))
	return true

func _ms(sorted: PackedInt64Array, fraction: float) -> float:
	if sorted.is_empty():
		return 0.0
	return sorted[ceili(sorted.size() * fraction) - 1] / 1000.0
