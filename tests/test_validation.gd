extends SceneTree

const City := preload("res://scripts/world/city_map.gd")
const Settlement := preload("res://scripts/world/settlement.gd")
const Validator := preload("res://scripts/world/map_validator.gd")
const Saves := preload("res://scripts/core/save_manager.gd")
const Streets := preload("res://scripts/world/streets.gd")
const Geo := preload("res://scripts/world/geometry.gd")

var checks := 0
var failures := 0


func _init() -> void:
	var empty := City.new()
	_check(Validator.valid(empty.snapshot()), "empty map")
	_check(not Validator.valid({}), "no snapshot")
	_test_edits()
	_test_curves()
	var initial := Settlement.create().snapshot()
	_check(Validator.valid(initial), "initial map")
	_test_load(initial)
	_test_corruption(initial)
	print("Validation: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func _test_edits() -> void:
	var city := City.new()
	var corners := [Vector2.ZERO, Vector2(120, 0), Vector2(120, 120), Vector2(0, 120)]
	for i in corners.size():
		var roads := city.roads + Streets.segments(corners[i-1], corners[i], 20)
		_check(city.change_roads(roads).is_empty() and Validator.valid(city.snapshot()), "partial construction")
	var id: int = city.lots[0].id
	var error := city.split_lot(id, Vector2(60, 0), Vector2(60, 120))
	_check(error.is_empty() and Validator.valid(city.snapshot()), "manual division")
	var overlap := city.snapshot()
	overlap.lots[0].poly = overlap.lots[1].poly
	_check(not Validator.valid(overlap), "overlap with equal area sum")
	var gap := city.snapshot()
	gap.lots.remove_at(0)
	_check(not Validator.valid(gap), "valid outline with missing lot")
	_check(city.place(id, "house").is_empty() and Validator.valid(city.snapshot()), "building")
	_check(city.join(id, city.lots[1].id).is_empty() and Validator.valid(city.snapshot()), "joined")
	var expanded := city.snapshot()
	expanded.lots[0].land_value = 15.2
	expanded.buildings[0].employees = 2
	expanded.buildings[0].inventory = {"grain": 1.5, "bread": 7}
	expanded.buildings[0].history = [{"year": 3}]
	expanded.buildings[0].custom = "future"
	_check(Validator.valid(expanded), "additional lot and building fields")


func _test_load(initial: Dictionary) -> void:
	var path := "user://validate-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	var start := Time.get_ticks_usec()
	var error := Saves.save(initial, path)
	var written := Time.get_ticks_usec()
	_check(error.is_empty(), "save initial city " + error)
	var data := Saves.load_state(path)
	var read := Time.get_ticks_usec()
	_check(Validator.valid(data), "load and validate initial city")
	var validated := Time.get_ticks_usec()
	if not data.is_empty():
		var city := City.new()
		city.restore(data)
		_check(initial == city.snapshot(), "full restoration")
		print("Map %d bytes: save %.2f ms, load %.2f ms, validate %.2f ms" % [
			FileAccess.open(path, FileAccess.READ).get_length(),
			(written - start) / 1000.0, (read - written) / 1000.0, (validated - read) / 1000.0])
	DirAccess.remove_absolute(path)


func _test_curves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4905
	for trial in 40:
		var offset := Vector2(rng.randf_range(-1700, 1700), rng.randf_range(-1600, -350))
		var transform := Transform2D(rng.randf_range(-PI, PI), offset)
		var start := transform * Vector2(-170, -90)
		var end := transform * Vector2(160, -105)
		var bend := transform * Vector2(10, rng.randf_range(-250, 25))
		var corners := [end, transform * Vector2(145, 110), transform * Vector2(-130, 95), start]
		var roads := Streets.segments(start, end, 20, bend)
		for i in range(1, corners.size()):
			roads.append_array(Streets.segments(corners[i-1], corners[i], 14))
		var city := City.new()
		var result := city.change_roads(roads)
		_check(result.is_empty() and city.blocks.size() == 1, "curved loop %d" % trial)
		_check(Validator.valid(city.snapshot()), "validate curved loop %d" % trial)
		var joined := false
		for lot: Dictionary in city.lots:
			if city.join(city.lots[0].id, lot.id).is_empty():
				joined = true
				break
		_check(joined and Validator.valid(city.snapshot()), "validate angled merge %d" % trial)
		for lot: Dictionary in city.lots:
			var a := Geo.center(lot.poly)
			var b := a + Vector2.from_angle(rng.randf_range(-PI, PI)) * 75.0
			if city.split_lot(lot.id, a, b).is_empty():
				break
		_check(Validator.valid(city.snapshot()), "validate angled edit %d" % trial)


func _test_corruption(source: Dictionary) -> void:
	for field: String in ["roads", "blocks", "lots", "buildings", "serial"]:
		var missing := source.duplicate(true)
		missing.erase(field)
		_check(not Validator.valid(missing), "missing " + field)
		var wrong := source.duplicate(true)
		wrong[field] = {}
		_check(not Validator.valid(wrong), "mistyped " + field)
	for field: String in ["roads", "blocks", "lots", "buildings"]:
		var wrong := source.duplicate(true)
		var records := []
		records.append_array(wrong[field])
		records[0] = null
		wrong[field] = records
		_check(not Validator.valid(wrong), "null record " + field)
	_reject(source, "roads", {"a": "0,0", "b": Vector2.INF, "width": -1.0})
	_reject(source, "lots", {
		"id": source.lots[1].id, "block": source.blocks.size(), "owner": " ", "rights": 0,
		"poly": PackedVector2Array([Vector2.ZERO, Vector2.ONE, Vector2.INF])
	})
	_reject(source, "buildings", {
		"id": source.lots[1].id, "lot": -1, "owner": null, "operator": "", "pos": Vector2(2150, 2000),
		"kind": "unknown", "employees": -1, "inventory": {"grain": -1.0}, "history": {}
	})
	var invalid := source.duplicate(true)
	invalid.serial = 1
	_check(not Validator.valid(invalid), "serial precedes IDs")
	invalid = source.duplicate(true)
	invalid.buildings[0].lot = invalid.buildings[1].lot
	invalid.buildings[0].pos = invalid.buildings[1].pos
	_check(not Validator.valid(invalid), "duplicate occupancy")
	invalid = source.duplicate(true)
	invalid.blocks[0][0] += Vector2(8, 0)
	_check(not Validator.valid(invalid), "stale road face")
	invalid = source.duplicate(true)
	invalid.lots[0].poly[0] = Vector2(-2199, 0)
	_check(not Validator.valid(invalid), "outside block")


func _reject(source: Dictionary, group: String, replacements: Dictionary) -> void:
	for key: String in replacements:
		var data := source.duplicate(true)
		data[group][0][key] = replacements[key]
		_check(not Validator.valid(data), "invalid %s.%s" % [group, key])
