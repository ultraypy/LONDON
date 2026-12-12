extends SceneTree

const Saves := preload("res://scripts/core/save_manager.gd")
var directory := "user://save-test-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
var failures := 0
var checks := 0


func _init() -> void:
	if DirAccess.make_dir_absolute(directory) != OK:
		push_error("Cannot create isolated test directory")
		quit(1)
		return
	_test_values(directory.path_join("values.json"))
	_test_rotation(directory.path_join("rotation.json"))
	_test_validation(directory.path_join("invalid.json"))
	_test_write_failures(directory.path_join("blocked.json"))
	_test_threads(directory.path_join("shared.json"))
	var folder := DirAccess.open(directory)
	for file in folder.get_files():
		folder.remove(file)
	DirAccess.remove_absolute(directory)
	print("Save: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func _write_file(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _test_values(path: String) -> void:
	var points := PackedVector2Array([Vector2(0.1, -152.003), Vector2(90.3, 1678.2)])
	var source := {
		"title": "伦敦 · Thames\n“港口”", "open": true, "empty": null,
		"id": 9007199254740993, "minimum": -9223372036854775807 - 1,
		"maximum": 9223372036854775807, "integral": 14.0,
		"float": PI, "fraction": 90.30000305175781, "tiny": 1e-270, "large": 5.4e202,
		"point": Vector2(132.23, 0.1), "ring": points,
		"nested": [{"type": "Vector2", "version": 1, "value": ["int", "123"]}, false, null],
		"unused": [{}, [], PackedVector2Array()]
	}
	_check(Saves.load_state(path).is_empty(), "absent file")
	var error := Saves.save(source, path)
	_check(error.is_empty(), "write typed data " + error)
	var restored := Saves.load_state(path)
	_check(restored == source, "typed snapshot round trip")
	if restored.is_empty():
		return
	_check(restored.id is int and restored.maximum is int and restored.minimum is int, "int64")
	_check(restored.integral is float and restored.float is float, "float kept")
	_check(restored.point is Vector2 and restored.ring is PackedVector2Array, "vectors kept")
	restored.nested[0].version += 1
	_check(Saves.load_state(path) == source, "no aliasing")
	_check(not Saves.save({"bad": NAN}, path).is_empty(), "NaN")
	_check(not Saves.save({"bad": Vector2.INF}, path).is_empty(), "infinite point")
	_check(not Saves.save({"bad": PackedVector2Array([Vector2.INF])}, path).is_empty(), "infinite polygon")
	_check(not Saves.save({"bad": RefCounted.new()}, path).is_empty(), "object")
	_check(not Saves.save({"bad": {42: "value"}}, path).is_empty(), "non-string key")
	_check(not Saves.save({}, path).is_empty(), "reserved empty state")
	var cycle := []
	cycle.append(cycle)
	_check(not Saves.save({"bad": cycle}, path).is_empty(), "cycle bounded")
	cycle.clear()
	_check(Saves.load_state(path) == source, "rejected writes preserve the original")
	var rng := RandomNumberGenerator.new()
	rng.seed = 711
	var sample := PackedVector2Array()
	for i in 500:
		sample.append(Vector2(rng.randf_range(-2150, 2150), rng.randf_range(-2000, 2000)))
	_check(Saves.save({"ring": sample}, path).is_empty(), "irregular positions")
	_check(Saves.load_state(path) == {"ring": sample}, "precise coordinate recovery")


func _test_rotation(path: String) -> void:
	var first := {"turn": 1}
	var second := {"turn": 2}
	var third := {"turn": 3}
	_check(Saves.save(first, path).is_empty(), "initial save")
	_check(Saves.save(second, path).is_empty(), "rotate")
	_check(Saves.save(third, path).is_empty(), "replace old backup")
	_check(Saves.load_state(path) == third, "latest committed")
	_check(Saves.load_state(path + ".bak") == second, "previous committed")
	DirAccess.rename_absolute(path, path + ".tmp")
	_check(Saves.load_state(path) == second, "interrupted rename prioritizes committed backup")
	DirAccess.remove_absolute(path + ".bak")
	_check(Saves.load_state(path) == third, "only verified temporary remains")
	_check(Saves.save(first, path).is_empty(), "recover interrupted first save")
	_check(Saves.load_state(path + ".bak") == third, "preserve sole verified copy")
	_write_file(path, "{")
	_check(Saves.load_state(path) == third, "corrupt primary fallback")
	_check(Saves.save(second, path).is_empty(), "save after corrupt primary")
	_check(Saves.load_state(path + ".bak") == third, "keep last good backup")
	var envelope: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	envelope.version = 999
	var unknown := JSON.stringify(envelope)
	_write_file(path, unknown)
	_check(Saves.load_state(path).is_empty(), "unknown version blocks silent rollback")
	_check(not Saves.save(first, path).is_empty(), "unknown version blocks overwrite")
	_check(FileAccess.get_file_as_string(path) == unknown, "preserve future data")


func _test_validation(path: String) -> void:
	for raw: String in ["{", "null", "[]", "{}", "true", '{"format":4}', '{"format":"LONDON"}']:
		_write_file(path, raw)
		_check(Saves.load_state(path).is_empty(), "reject invalid envelope " + raw)
	_check(Saves.save({"turn": 4}, path + ".fixture").is_empty(), "fixture")
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path + ".fixture"))
	doc.state.turn = ["int", "5"]
	_write_file(path, JSON.stringify(doc))
	_check(Saves.load_state(path).is_empty(), "detect unauthorized data change")
	for bad: Array in [
		[], [42], ["Object", "Node"], ["point", 1], ["point", 1, 2, 3, 4],
		["points", false, 3], ["points", null, 4], ["points", 1],
		["int", "9223372036854775808"], ["int", "001"], ["int", "2.1"], ["int", 3],
		["float", "000000000000f07f"], ["float", "+aaaaaaaaaaaaaaa"], ["float", []]
	]:
		doc.state.turn = bad
		doc.sha256 = JSON.stringify(doc.state, "", true, true).sha256_text()
		_write_file(path, JSON.stringify(doc, "", true, true))
		_check(Saves.load_state(path).is_empty(), "reject malformed tag " + str(bad))


func _test_write_failures(path: String) -> void:
	var original := {"serial": 3}
	_check(Saves.save(original, path).is_empty(), "prepare write failures")
	_check(not Saves.save(original, path + "/missing/city.json").is_empty(), "unavailable directory")
	for suffix: String in [".tmp", ".bak"]:
		var target := path + suffix
		DirAccess.make_dir_absolute(target)
		_check(not Saves.save({"serial": 4}, path).is_empty(), "blocked destination " + suffix)
		_check(Saves.load_state(path) == original, "failed write preserves data " + suffix)
		DirAccess.remove_absolute(target)


func _test_threads(path: String) -> void:
	var workers: Array[Thread] = []
	for i in 4:
		var thread := Thread.new()
		thread.start(Saves.save.bind({"writer": i}, path))
		workers.append(thread)
	for worker in workers:
		_check(worker.wait_to_finish() == "", "concurrent writer")
	var latest := Saves.load_state(path)
	var previous := Saves.load_state(path + ".bak")
	_check(latest.has("writer") and previous.has("writer") and latest != previous, "consistent rotation")
