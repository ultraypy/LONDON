extends Node2D
## A visual sample of local residents and the last day's freight activity.
## Positions are deliberately presentation-only. Stocks settle in Market.

const Camera := preload("res://scripts/presentation/map_camera.gd")
const Session := preload("res://scripts/core/session.gd")
const Streets := preload("res://scripts/world/streets.gd")
var game: Session
var portraits: Array[Texture2D] = []
var people: Array[Dictionary] = []
var view: Rect2
var elapsed := 0.0
var frame := -1

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for i in 9:
		portraits.append(load("res://assets/characters/person%d.png" % i))
	rebuild()

func rebuild() -> void:
	people.clear()
	var roads := game.map.roads
	var traffic: Array = game.state.market.traffic
	for building: Dictionary in game.map.buildings:
		if building.residents + building.employees == 0:
			continue
		var index := Streets.nearest(building.pos, roads, 100)
		if index < 0:
			continue
		var road: Dictionary = roads[index]
		_add(road,building.id,building.id % 9)
	for i in traffic.size():
		if traffic[i] >= 12:
			_add(roads[i],100+i,0 if i%2==0 else 3)
	queue_redraw()

func _add(road: Dictionary, id: int, kind: int) -> void:
	var p: Vector2 = road.a
	var q: Vector2 = road.b
	if p.distance_to(q) < 40:
		return
	if id % 2 == 1:
		p = road.b
		q = road.a
	var verge: Vector2 = p.direction_to(q).orthogonal() * road.width * 0.22
	people.append({"a":p + verge, "b":q + verge, "kind":kind,"phase":fposmod(id*0.61803,1.0),
		"pace":(12.0+id%5)/p.distance_to(q)})

func _process(delta: float) -> void:
	if not visible or game.clock.speed == 0:
		return
	elapsed += delta * sqrt(float(game.clock.speed))
	if int(elapsed * 24) != frame:
		frame = int(elapsed * 24)
		queue_redraw()

func _draw() -> void:
	for person in people:
		var t := fposmod(elapsed * person.pace + person.phase,1.0)
		var pos: Vector2 = person.a.lerp(person.b,t)
		if not view.has_point(pos):
			continue
		var p := Camera.project(pos)
		var face_right: bool = person.kind in [0,2,4,5,8]
		var flip: bool = (person.b.x > person.a.x) != face_right
		var texture := portraits[person.kind]
		var height: float = 15.0 + person.phase * 3.0
		var width := height * texture.get_width() / texture.get_height()
		var alpha := minf(1.0,minf(t,1.0-t)*20)
		var footfall := absf(sin((elapsed+person.phase) * 5.0))*0.68
		draw_line(p + Vector2(-2,0),p + Vector2(5,1),Color(0.19,0.13,0.08,alpha*0.36),2.4,true)
		var target := Rect2(p-Vector2(width*0.5,height*0.95+footfall),Vector2(-width if flip else width,height))
		draw_texture_rect(texture,target,false,Color(1,1,1,alpha))
