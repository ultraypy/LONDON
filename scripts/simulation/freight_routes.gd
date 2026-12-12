extends RefCounted
## Derived route cache. Each business and household enters at a projection
## on its nearest street, splitting that graph edge at the entrance.

const City := preload("res://scripts/world/city_map.gd")
const Geo := preload("res://scripts/world/geometry.gd")

var roads: Array
var positions: Array[Vector2] = []
var gates: Array[int] = []
var walks: Array[float] = []
var graph := AStar2D.new()
var streets := {}
var routes := {}


func matches(city: City) -> bool:
	if city.roads != roads or city.buildings.size() != positions.size():
		return false
	for i in positions.size():
		if city.buildings[i].pos != positions[i]:
			return false
	return true


func _init(city: City) -> void:
	roads = city.roads.duplicate(true)
	var nodes := Geo.network(roads).keys()
	var points: Array[Array] = []
	for road: Dictionary in roads:
		var cuts := []
		for point: Vector2 in nodes:
			var hit := Geometry2D.get_closest_point_to_segment(point, road.a, road.b)
			if point.distance_to(hit) <= Geo.EPS:
				cuts.append(point)
		points.append(cuts)
	var entries: Array[Vector2] = []
	for building: Dictionary in city.buildings:
		positions.append(building.pos)
		var nearest := INF
		var index := -1
		var entrance := Vector2.ZERO
		for i in roads.size():
			var road: Dictionary = roads[i]
			var hit := Geometry2D.get_closest_point_to_segment(building.pos, road.a, road.b)
			var distance: float = hit.distance_to(building.pos)
			if distance < nearest:
				nearest = distance
				entrance = hit
				index = i
		if index >= 0:
			for existing: Vector2 in points[index]:
				if existing.distance_to(entrance) <= Geo.EPS:
					entrance = existing
					break
			points[index].append(entrance)
		entries.append(entrance)
		walks.append(nearest)
	var ids := {}
	for i in roads.size():
		var start: Vector2 = roads[i].a
		points[i].sort_custom(func(a: Vector2, b: Vector2) -> bool:
			return start.distance_squared_to(a) < start.distance_squared_to(b))
		var last := -1
		for point: Vector2 in points[i]:
			if not ids.has(point):
				var id := ids.size()
				ids[point] = id
				graph.add_point(id, point)
			var current: int = ids[point]
			if last >= 0 and current != last:
				graph.connect_points(last, current)
				streets[Vector2i(last, current)] = i
				streets[Vector2i(current, last)] = i
			last = current
	for point in entries:
		gates.append(ids.get(point, -1))


func route(source: int, target: int) -> Dictionary:
	var key := Vector2i(source, target)
	if routes.has(key):
		return routes[key]
	var result := {}
	routes[key] = result
	if gates[source] < 0 or gates[target] < 0:
		return result
	var path := graph.get_id_path(gates[source], gates[target])
	if path.is_empty():
		return result
	var distance := walks[source] + walks[target] if source != target else 0.0
	var segments := []
	for i in range(1, path.size()):
		var street: int = streets[Vector2i(path[i-1], path[i])]
		var length := graph.get_point_position(path[i-1]).distance_to(graph.get_point_position(path[i]))
		distance += length * 20.0 / roads[street].width
		if segments.is_empty() or segments.back() != street:
			segments.append(street)
	result.distance = distance
	result.segments = segments
	return result
