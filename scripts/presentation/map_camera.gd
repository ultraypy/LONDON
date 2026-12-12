extends Camera2D

signal view_changed
signal picked(point: Vector2, inspect: bool)
signal preview(point: Vector2)

const SLOPE := 0.573576436
const MIN_ZOOM := 0.48
const MAX_ZOOM := 3.5
const DRAG_THRESHOLD := 9.0
const HOLD_MS := 480
var touches: Dictionary[int, Vector2] = {}
var origin := Vector2.ZERO
var last := Vector2.ZERO
var pressed_at := 0
var down := false
var moved := false

static func project(point: Vector2) -> Vector2:
	return Vector2(point.x, point.y * SLOPE)

func ground(screen: Vector2) -> Vector2:
	var plane := position + (screen - get_viewport_rect().size * 0.5) / zoom
	return plane / Vector2(1, SLOPE)

func home() -> void:
	position = Vector2(0, -25)
	zoom = Vector2.ONE
	_update_view()

func _ready() -> void:
	get_viewport().size_changed.connect(_update_view)
	for action: String in ["zoom_in", "zoom_out", "map_select", "map_pan"]:
		if InputMap.has_action(action):
			continue
		var button := InputEventMouseButton.new()
		button.button_index = {"zoom_in": MOUSE_BUTTON_WHEEL_UP, "zoom_out": MOUSE_BUTTON_WHEEL_DOWN,
			"map_select": MOUSE_BUTTON_LEFT, "map_pan": MOUSE_BUTTON_MIDDLE}[action]
		InputMap.add_action(action)
		InputMap.action_add_event(action, button)

func zoom_at(screen: Vector2, factor: float) -> void:
	var anchor := project(ground(screen))
	zoom = Vector2.ONE * clampf(zoom.x * factor, MIN_ZOOM, MAX_ZOOM)
	position += anchor - project(ground(screen))
	_update_view()

func _update_view() -> void:
	position = position.clamp(Vector2(-1500, -950), Vector2(1500, 940))
	force_update_scroll()
	view_changed.emit()

func _begin(screen: Vector2, pan: bool) -> void:
	down = true
	moved = pan
	origin = screen
	last = screen
	pressed_at = Time.get_ticks_msec()

func _drag(screen: Vector2) -> void:
	if not down:
		return
	moved = moved or origin.distance_to(screen) > DRAG_THRESHOLD
	if moved:
		position -= (screen - last) / zoom
		_update_view()
	last = screen

func _finish(screen: Vector2) -> void:
	if down and not moved and origin.distance_to(screen) <= DRAG_THRESHOLD:
		picked.emit(ground(screen), Time.get_ticks_msec() - pressed_at >= HOLD_MS)
	down = false

func _process(_delta: float) -> void:
	if down and not moved and Time.get_ticks_msec() - pressed_at >= HOLD_MS:
		moved = true
		picked.emit(ground(last), true)

# Capture releases even if the pointer crosses into a Control during a drag.
func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not event.pressed and touches.has(event.index):
		touches.erase(event.index)
		if touches.is_empty():
			_finish(event.position)
		else:
			_begin(touches.values()[0], true)
	elif event is InputEventScreenDrag and touches.has(event.index):
		var old: Vector2 = touches[event.index]
		touches[event.index] = event.position
		if touches.size() == 1:
			_drag(event.position)
		elif touches.size() == 2:
			var ids := touches.keys()
			var other: Vector2 = touches[ids[1] if ids[0] == event.index else ids[0]]
			zoom_at((other + old) * 0.5, other.distance_to(event.position) / maxf(other.distance_to(old), 1))
			position -= (event.position - old) * 0.5 / zoom
			_update_view()
	elif event.device != InputEvent.DEVICE_ID_EMULATION and touches.is_empty():
		if event is InputEventMouseMotion and down:
			_drag(event.position)
		elif event is InputEventMouseButton and (event.is_action_released("map_select") or event.is_action_released("map_pan")):
			_finish(event.position)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		touches[event.index] = event.position
		_begin(event.position, touches.size() > 1)
	elif event.device != InputEvent.DEVICE_ID_EMULATION and touches.is_empty():
		if event is InputEventMouseMotion:
			preview.emit(ground(event.position))
		elif event is InputEventMouseButton and event.pressed:
			if event.is_action("zoom_in") or event.is_action("zoom_out"):
				zoom_at(event.position, 1.16 if event.is_action("zoom_in") else 1.0 / 1.16)
			elif event.is_action("map_select") or event.is_action("map_pan"):
				_begin(event.position, event.is_action("map_pan"))
