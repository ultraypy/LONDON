extends RefCounted
## Update the land assessment only on spatial edits.

const City := preload("res://scripts/world/city_map.gd")
const Geo := preload("res://scripts/world/geometry.gd")


static func _network_lengths(roads: Array) -> Dictionary:
	var graph := Geo.network(roads)
	var lengths := {}
	for start: Vector2 in graph:
		if lengths.has(start):
			continue
		var component: Array[Vector2] = [start]
		lengths[start] = 0.0
		var distance := 0.0
		var index := 0
		while index < component.size():
			var point := component[index]
			index += 1
			for neighbour: Vector2 in graph[point]:
				distance += point.distance_to(neighbour) * 0.5
				if not lengths.has(neighbour):
					lengths[neighbour] = 0.0
					component.append(neighbour)
		for point in component:
			lengths[point] = distance
	return lengths


static func _access(lot: Dictionary, roads: Array, lengths: Dictionary) -> float:
	var center := Geo.center(lot.poly)
	var best := INF
	var access := 0.0
	for road: Dictionary in roads:
		var hit := Geometry2D.get_closest_point_to_segment(center, road.a, road.b)
		var distance := center.distance_to(hit)
		if distance < best:
			best = distance
			var reach: float = lengths.get(road.a, lengths.get(road.b, 0.0))
			var width := minf(1.0, road.width / 30.0)
			access = width * 0.4 + 0.6 * reach / (reach + 1200.0)
	return access


static func assess(city: City, state: Dictionary, rules: Dictionary, initial: bool) -> void:
	var lengths := _network_lengths(city.roads)
	var lots := {}
	var road_area := 0.0
	for road: Dictionary in city.roads:
		road_area += road.a.distance_to(road.b) * road.width
	state.road_upkeep = road_area * rules.road_upkeep_per_area
	for lot: Dictionary in city.lots:
		lot.access = _access(lot, city.roads, lengths)
		lot.value = (Geo.area(lot.poly) * 0.002 + city.frontage(lot) * 0.08) * (0.5 + lot.access)
		lots[lot.id] = lot
	for building: Dictionary in city.buildings:
		var lot: Dictionary = lots[building.lot]
		building.access = lot.access
		building.landlord = lot.owner
		if building.has("residents"):
			continue
		var kind: Dictionary = city.catalogue[building.kind]
		building.group = rules.residential_group.get(building.kind, "workers")
		building.residents = roundi(kind.beds * rules.initial_occupancy) if initial else 0
		building.tax = 0.0
		building.maintenance = kind.cost * rules.building_upkeep_fraction
		building.history.append({"event":"established", "day":state.day, "lot":lot.id})
		# Seed formerly unassigned sample properties once. The hall remains civic.
		if initial and lot.owner == "commons" and lot.rights == "commons" and building.kind != "hall":
			lot.rights = building.group
			lot.owner = "traders" if building.kind == "farm" else building.group
			if building.kind == "house" and building.id % 4 == 0:
				lot.owner = "clergy"
			building.landlord = lot.owner
			if building.owner == "commons":
				building.owner = building.group
		if building.operator == "commons" and building.kind != "hall":
			building.operator = building.group if lot.rights == "commons" else lot.rights


static func archive(city: City, state: Dictionary, previous: Dictionary) -> void:
	if previous.is_empty():
		return
	for category: String in ["lots", "buildings"]:
		var active := {}
		for entry: Dictionary in city.get(category):
			active[entry.id] = entry
		for former: Dictionary in previous[category]:
			var current: Dictionary = active.get(former.id, {})
			if current.is_empty():
				state.archive[category].append({"day":state.day, "record":former.duplicate(true)})
			elif category == "lots":
				if former.owner != current.owner or former.rights != current.rights or former.poly != current.poly:
					state.archive.lots.append({"day":state.day, "record":former.duplicate(true)})
			elif former.lot != current.lot or former.owner != current.owner or former.operator != current.operator:
				current.history.append({"event":"transfer", "day":state.day, "lot":former.lot,
					"owner":former.owner, "operator":former.operator})
