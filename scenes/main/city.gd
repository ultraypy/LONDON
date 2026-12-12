extends Node2D

const Session := preload("res://scripts/core/session.gd")
const Editor := preload("res://scripts/ui/editor.gd")
const HUD := preload("res://scripts/ui/hud.gd")
const Selection := preload("res://scripts/presentation/selection.gd")
const Camera := preload("res://scripts/presentation/map_camera.gd")
const StreetsView := preload("res://scripts/presentation/streets_view.gd")
const Town := preload("res://scripts/presentation/town_view.gd")

@onready var camera: Camera = $Camera
var game := Session.new()
var map := game.map
var editor := Editor.new(game)
var hud := HUD.new()
var selection := Selection.new()
var streets := StreetsView.new()
var town := Town.new()

func _ready() -> void:
	add_child(preload("res://scripts/presentation/terrain.gd").new())
	streets.map = map
	add_child(streets)
	add_child(town)
	selection.editor = editor
	add_child(selection)
	hud.editor = editor
	add_child(hud)
	camera.view_changed.connect(_refresh)
	camera.picked.connect(_pick)
	camera.preview.connect(_preview)
	hud.action.connect(_act)
	for id: String in SHORTCUTS:
		if not InputMap.has_action(id):
			InputMap.add_action(id)
			var key := InputEventKey.new()
			key.physical_keycode = SHORTCUTS[id]
			InputMap.action_add_event(id,key)
	town.rebuild(map)
	camera.home()

func _refresh() -> void:
	selection.scale_factor = camera.zoom.x
	selection.queue_redraw()
	var corner := camera.ground(Vector2.ZERO)
	var view := Rect2(corner, camera.ground(get_viewport_rect().size) - corner)
	if streets.view.encloses(view):
		return
	streets.view = view.grow(230)
	town.view = view.grow(290)
	streets.queue_redraw()
	town.queue_redraw()

const SHORTCUTS := {"straight":KEY_R,"curve":KEY_C,"split":KEY_X,"join":KEY_M,"build":KEY_B,
	"undo":KEY_Z,"redo":KEY_Y,"save":KEY_F5,"load":KEY_F9,"home":KEY_HOME,"inspect":KEY_ESCAPE,
	"plus":KEY_EQUAL,"minus":KEY_MINUS}

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		for action: String in SHORTCUTS:
			if event.is_action_pressed(action):
				_act(action)
				return
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_act("inspect")

func _preview(point: Vector2) -> void:
	if editor.anchor.is_finite():
		editor.cursor = editor.snap(point,camera.zoom.x)
		selection.queue_redraw()

func _pick(point: Vector2, inspect: bool) -> void:
	var revision := game.revision
	editor.pick(point,inspect,town.hit(point),camera.zoom.x)
	_update_map(revision)

func _act(action: String) -> void:
	var revision := game.revision
	match action:
		"home":
			camera.home()
		"plus","minus":
			camera.zoom_at(get_viewport_rect().size * 0.5,1.25 if action == "plus" else 0.8)
		"finish":
			editor.reset()
		_:
			editor.act(action)
	_update_map(revision)

func _update_map(revision: int) -> void:
	if game.revision != revision:
		streets.queue_redraw()
		town.rebuild(map)
	var faded := editor.tool in ["build","split","join","move","straight","curve"]
	if faded != town.faded:
		town.faded = faded
		town.queue_redraw()
	selection.queue_redraw()
	hud.refresh()
