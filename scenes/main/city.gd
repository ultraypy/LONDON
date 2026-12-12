extends Node2D

const Session := preload("res://scripts/core/session.gd")
const Editor := preload("res://scripts/ui/editor.gd")
const HUD := preload("res://scripts/ui/hud.gd")
const Selection := preload("res://scripts/presentation/selection.gd")
const Layers := preload("res://scripts/presentation/land_layers.gd")
const History := preload("res://scripts/simulation/history.gd")
const Soundscape := preload("res://scripts/presentation/soundscape.gd")
const Life := preload("res://scripts/presentation/street_life.gd")
const Camera := preload("res://scripts/presentation/map_camera.gd")
const StreetsView := preload("res://scripts/presentation/streets_view.gd")
const Town := preload("res://scripts/presentation/town_view.gd")

@onready var camera: Camera = $Camera
var game := Session.new()
var map := game.map
var editor := Editor.new(game)
var hud := HUD.new()
var selection := Selection.new()
var layers := Layers.new()
var sound := Soundscape.new()
var life := Life.new()
var streets := StreetsView.new()
var town := Town.new()

func _ready() -> void:
	add_child(preload("res://scripts/presentation/terrain.gd").new())
	streets.map = map
	add_child(streets)
	layers.map = map
	layers.state = game.state
	add_child(layers)
	life.game = game
	add_child(life)
	add_child(town)
	add_child(sound)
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
	life.view = streets.view
	life.queue_redraw()
	streets.queue_redraw()
	town.queue_redraw()

const SHORTCUTS := {"straight":KEY_R,"curve":KEY_C,"split":KEY_X,"join":KEY_M,"build":KEY_B,
	"undo":KEY_Z,"redo":KEY_Y,"save":KEY_F5,"load":KEY_F9,"home":KEY_HOME,"inspect":KEY_ESCAPE,
	"plus":KEY_EQUAL,"minus":KEY_MINUS,"toggle":KEY_SPACE,"day":KEY_N}

func _process(delta: float) -> void:
	if game.clock.speed == 0:
		return
	var old_hour := game.clock.hour
	if game.advance(delta) > 0:
		life.rebuild()
		layers.queue_redraw()
		if History.pending(game.state) or (game.state.history.campaign and game.state.day == 12):
			hud.page = "history"
			editor.reset()
		hud.refresh_day()
	elif old_hour != game.clock.hour:
		hud.update_time()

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
	hud.page = ""
	editor.pick(point,inspect,town.hit(point),camera.zoom.x)
	_update_map(revision)

func _act(action: String) -> void:
	var revision := game.revision
	if action in ["day","toggle"] and History.pending(game.state):
		hud.page = "history"
		editor.reset()
		hud.refresh()
		return
	if action in Editor.TOOLS and action != "inspect":
		game.clock.speed = 0
		hud.page = ""
	if action.begins_with("layer_"):
		layers.layer = action.trim_prefix("layer_")
		layers.queue_redraw()
	match action:
		"sound":
			sound.set_enabled(not sound.enabled)
			hud.audio_enabled = sound.enabled
			sound.cue()
		"toggle":
			game.clock.speed = 0 if game.clock.speed else game.rate
			editor.reset()
		"speed":
			game.rate = {1:2,2:4,4:1}[game.rate]
			if game.clock.speed:
				game.clock.speed = game.rate
		"day":
			game.next_day()
			life.rebuild()
			layers.queue_redraw()
		"home":
			camera.home()
		"plus","minus":
			camera.zoom_at(get_viewport_rect().size * 0.5,1.25 if action == "plus" else 0.8)
		"finish":
			editor.reset()
		_:
			if not action.begins_with("layer_"):
				editor.act(action)
	if action in ["campaign","load","day"] and (History.pending(game.state) or (game.state.history.campaign and game.state.day == 12)):
		hud.page = "history"
		editor.reset()
	_update_map(revision)

func _update_map(revision: int) -> void:
	if game.revision != revision:
		sound.cue()
		life.rebuild()
		layers.state = game.state
		streets.queue_redraw()
		layers.queue_redraw()
		town.rebuild(map)
	var faded := not layers.layer.is_empty() or editor.tool in ["build","split","join","move","straight","curve"]
	life.visible = not faded
	if faded != town.faded:
		town.faded = faded
		town.queue_redraw()
	selection.queue_redraw()
	hud.refresh()
