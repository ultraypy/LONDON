extends RefCounted
## Versioned, data-only snapshots. Domain validation belongs to the world.

const DEFAULT_PATH := "user://city.json"
const VERSION := 1
const MAX_BYTES := 16 * 1024 * 1024
const MAX_DEPTH := 48
static var _io_lock := Mutex.new()


class Snapshot:
	var state: Dictionary = {}
	var unsupported := false


## Dictionaries retain ordinary string keys. All arrays carry a tag in slot
## zero, so even user keys named "type" or "version" cannot masquerade as tags.
class Codec:
	var valid := true

	func encode(value: Variant, depth := 0) -> Variant:
		if depth > MAX_DEPTH:
			valid = false
			return null
		match typeof(value):
			TYPE_NIL, TYPE_BOOL, TYPE_STRING:
				return value
			TYPE_INT:
				return ["int", str(value)]
			TYPE_FLOAT:
				if is_finite(value):
					# JSON decimal parsing can round a double by one ULP.
					var bytes := PackedByteArray()
					bytes.resize(8)
					bytes.encode_double(0, value)
					return ["float", bytes.hex_encode()]
			TYPE_VECTOR2:
				if value.is_finite():
					return ["point", value.x, value.y]
			TYPE_PACKED_VECTOR2_ARRAY:
				var points := ["points"]
				for point: Vector2 in value:
					if not point.is_finite():
						valid = false
						return null
					points.append(point.x)
					points.append(point.y)
				return points
			TYPE_ARRAY:
				var items := ["array"]
				for item: Variant in value:
					items.append(encode(item, depth + 1))
					if not valid:
						return null
				return items
			TYPE_DICTIONARY:
				var fields := {}
				for key: Variant in value:
					# Assigning a new field via dot notation creates a StringName.
					if not (key is String or key is StringName):
						valid = false
						return null
					fields[str(key)] = encode(value[key], depth + 1)
					if not valid:
						return null
				return fields
		valid = false
		return null

	func decode(value: Variant, depth := 0) -> Variant:
		if depth > MAX_DEPTH:
			valid = false
			return null
		match typeof(value):
			TYPE_NIL, TYPE_BOOL, TYPE_STRING:
				return value
			TYPE_DICTIONARY:
				var fields := {}
				for key: String in value:
					fields[key] = decode(value[key], depth + 1)
					if not valid:
						return null
				return fields
			TYPE_ARRAY:
				if not value.is_empty() and value[0] is String:
					return _tagged(value, depth)
		valid = false
		return null

	func _tagged(wire: Array, depth: int) -> Variant:
		match wire[0]:
			"array":
				var result := []
				for i in range(1, wire.size()):
					result.append(decode(wire[i], depth + 1))
					if not valid:
						return null
				return result
			"int":
				if wire.size() == 2 and wire[1] is String and wire[1].length() <= 20 and wire[1].is_valid_int():
					var number: int = wire[1].to_int()
					if str(number) == wire[1]:
						return number
			"float":
				if wire.size() != 2 or not wire[1] is String:
					valid = false
					return null
				var hex: String = wire[1]
				if hex.length() == 16 and ("0x" + hex).is_valid_hex_number(true):
					var bytes: PackedByteArray = wire[1].hex_decode()
					if bytes.size() == 8 and is_finite(bytes.decode_double(0)):
						return bytes.decode_double(0)
			"point", "points":
				if wire.size() % 2 == 0 or (wire[0] == "point" and wire.size() != 3):
					valid = false
					return null
				var points := PackedVector2Array()
				for i in range(1, wire.size(), 2):
					if not wire[i] is float or not wire[i + 1] is float:
						valid = false
						return null
					var point := Vector2(wire[i], wire[i + 1])
					if not point.is_finite():
						valid = false
						return null
					points.append(point)
				if wire[0] == "point":
					return points[0]
				return points
		valid = false
		return null


static func _digest(fields: Dictionary) -> String:
	return JSON.stringify(fields, "", true, true).sha256_text()


static func _read(path: String) -> Snapshot:
	var snapshot := Snapshot.new()
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return snapshot
	if file.get_length() > MAX_BYTES:
		file.close()
		return snapshot
	var parser := JSON.new()
	var status := parser.parse(file.get_as_text())
	file.close()
	if status != OK or not parser.data is Dictionary:
		return snapshot
	var envelope: Dictionary = parser.data
	if not envelope.get("format") is String or envelope.format != "LONDON":
		return snapshot
	if not envelope.get("version") is float or envelope.version != VERSION:
		snapshot.unsupported = true
		return snapshot
	if not envelope.get("state") is Dictionary or not envelope.get("sha256") is String:
		return snapshot
	var codec := Codec.new()
	var state: Variant = codec.decode(envelope.state)
	# Re-encode parsed vector coordinates at the engine's real_t precision.
	if codec.valid and _digest(codec.encode(state)) == envelope.sha256:
		snapshot.state = state
	return snapshot


static func load_state(path: String = DEFAULT_PATH) -> Dictionary:
	_io_lock.lock()
	var state := {}
	for candidate: String in [path, path + ".bak", path + ".tmp"]:
		var snapshot := _read(candidate)
		if snapshot.unsupported:
			break
		if not snapshot.state.is_empty():
			state = snapshot.state
			break
	_io_lock.unlock()
	return state


static func save(state: Dictionary, path: String = DEFAULT_PATH) -> String:
	if state.is_empty():
		return "存档内容为空"
	var codec := Codec.new()
	var fields: Variant = codec.encode(state)
	if not codec.valid:
		return "存档含无效数据或嵌套过深"
	var envelope := {"format": "LONDON", "version": VERSION, "sha256": _digest(fields), "state": fields}
	var content := JSON.stringify(envelope, "", true, true)
	if content.to_utf8_buffer().size() > MAX_BYTES:
		return "存档超过容量上限"
	_io_lock.lock()
	var result := _write(state, content, path)
	_io_lock.unlock()
	return result


static func _write(state: Dictionary, content: String, path: String) -> String:
	var temporary := path + ".tmp"
	var backup := path + ".bak"
	if path.is_empty() or DirAccess.dir_exists_absolute(path) or DirAccess.dir_exists_absolute(backup):
		return "存档路径不可用"
	var current := _read(path)
	if current.unsupported:
		return "已有存档版本不兼容"
	if current.state.is_empty():
		var previous := _read(backup)
		if previous.unsupported:
			return "备份版本不兼容"
		# Never truncate the only verified copy after an interrupted first save.
		if previous.state.is_empty() and not _read(temporary).state.is_empty():
			if DirAccess.rename_absolute(temporary, backup) != OK:
				return "无法保护上次存档"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return "无法创建临时存档"
	var written := file.store_string(content)
	file.flush()
	var status := file.get_error()
	file.close()
	if not written or status != OK or _read(temporary).state != state:
		return "临时存档校验失败"
	if not current.state.is_empty() and DirAccess.rename_absolute(path, backup) != OK:
		return "无法更新存档备份"
	if DirAccess.rename_absolute(temporary, path) != OK:
		if not current.state.is_empty():
			DirAccess.rename_absolute(backup, path)
		return "无法完成存档替换"
	return ""
