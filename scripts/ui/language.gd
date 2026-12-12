extends RefCounted
## Translate at the display boundary so the same saved chronicle can be read
## in either language. Captured numbers keep their original formatting.

static var english: bool = false
static var _messages := {}
static var _patterns: Array[Dictionary] = []
static var _cache := {}


static func _load_catalogue() -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://localization/en.json"))
	_messages = catalog.messages
	for template: String in catalog.templates:
		var pattern := template.replace("+", "[+]")
		pattern = pattern.replace("{n}", "([0-9]+(?:[.][0-9]+)?)")
		pattern = pattern.replace("{s}", "(.+?)")
		pattern = pattern.replace(" ", " +")
		_patterns.append({
			"prefix":template.get_slice("{", 0).get_slice(" ", 0),
			"regex":RegEx.create_from_string("^" + pattern + "$"),
			"output":catalog.templates[template]
		})


static func _translate(value: String) -> String:
	if _messages.has(value):
		return _messages[value]
	if value.is_valid_float():
		return value
	for entry in _patterns:
		if not value.begins_with(entry.prefix):
			continue
		var found: RegExMatch = entry.regex.search(value)
		if found == null:
			continue
		var fields := []
		for i in range(1, found.get_group_count() + 1):
			fields.append(_translate(found.get_string(i).strip_edges()))
		return entry.output.format(fields)
	return value


static func text(value: String) -> String:
	if not english or value.is_empty():
		return value
	if _cache.has(value):
		return _cache[value]
	if _messages.is_empty():
		_load_catalogue()
	var trimmed := value.strip_edges()
	var result := value
	if not trimmed.is_empty() and not trimmed.is_valid_float():
		var offset := value.find(trimmed)
		result = value.left(offset) + _translate(trimmed) + value.substr(offset + trimmed.length())
	if _cache.size() >= 1024:
		_cache.clear()
	_cache[value] = result
	return result
