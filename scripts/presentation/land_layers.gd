extends Node2D

const Ground := preload("res://scripts/presentation/streets_view.gd")
const Geo := preload("res://scripts/world/geometry.gd")
const Map := preload("res://scripts/world/city_map.gd")
const Camera := preload("res://scripts/presentation/map_camera.gd")
const LABELS := {"value":"地价","owner":"产权","density":"人口","group":"阶层","activity":"经济","traffic":"货运","power":"政治影响","watch":"军政管辖"}
const OWNERS := {"workers":"居民","traders":"商户","clergy":"教会","commons":"公地"}
const COLORS := {"workers":"70bfac","traders":"e3ac5b","clergy":"ac9ede","commons":"a5b1c0"}

var map: Map
var state: Dictionary
var layer := ""

func _sample(lot: Dictionary) -> float:
	var b := map.occupant(lot.id)
	match layer:
		"value":
			return lot.value
		"density":
			return b.get("residents",0) * 10000.0 / Geo.area(lot.poly)
		"activity":
			return b.get("tax",0.0)
		"power":
			var group: Dictionary = state.groups.get(b.get("group",""),{})
			return group.get("influence",0.0) * (b.get("residents",0) + b.get("employees",0))
		"watch":
			return state.watch.control if lot.block == state.watch.block else 0.0
	return 0.0

func _draw() -> void:
	if layer.is_empty():
		return
	if layer == "traffic":
		var traffic: Array = state.market.traffic
		var peak := 0.0 if traffic.is_empty() else float(traffic.max())
		for i in map.roads.size():
			var road: Dictionary = map.roads[i]
			var ratio := float(traffic[i]) / maxf(peak,0.01)
			var color := Color("4c7771").lerp(Color("ffbc50"),ratio)
			draw_line(Camera.project(road.a),Camera.project(road.b),color,3.0+ratio*10.0,true)
		return
	var maximum := 0.001
	for lot: Dictionary in map.lots:
		maximum = maxf(maximum,_sample(lot))
	for lot: Dictionary in map.lots:
		var poly := Ground.flatten(lot.poly)
		var color := Color("4c7771").lerp(Color("ffbc50"),_sample(lot)/maximum)
		if layer == "owner":
			color = Color(COLORS.get(lot.owner,"a5b1c0"))
		elif layer == "group":
			color = Color(COLORS.get(map.occupant(lot.id).get("group",""),"a5b1c0"))
		draw_colored_polygon(poly,Color(color,0.78))
		poly.append(poly[0])
		draw_polyline(poly,Color("fff3d5aa"),1.3,true)
