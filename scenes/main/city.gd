extends Node2D

const Settlement := preload("res://scripts/world/settlement.gd")
const Camera := preload("res://scripts/presentation/map_camera.gd")
const StreetsView := preload("res://scripts/presentation/streets_view.gd")
const Town := preload("res://scripts/presentation/town_view.gd")

@onready var camera: Camera = $Camera
var map := Settlement.create()
var streets := StreetsView.new()
var town := Town.new()

func _ready() -> void:
	add_child(preload("res://scripts/presentation/terrain.gd").new())
	streets.map = map
	add_child(streets)
	add_child(town)
	camera.view_changed.connect(_refresh)
	town.rebuild(map)
	camera.home()

func _refresh() -> void:
	var corner := camera.ground(Vector2.ZERO)
	var view := Rect2(corner, camera.ground(get_viewport_rect().size) - corner)
	if streets.view.encloses(view):
		return
	streets.view = view.grow(230)
	town.view = view.grow(290)
	streets.queue_redraw()
	town.queue_redraw()
