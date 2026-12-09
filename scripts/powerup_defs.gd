extends RefCounted
class_name PowerupDefs

const DATA_PATH := "res://data/powerups.json"
const ASSETS_IMAGES_PATH := "res://assets/images/"

static var _defs_cache: Dictionary = {}

static func get_def(type: String) -> Dictionary:
	return defs().get(type, {}).duplicate(true)

static func defs() -> Dictionary:
	if not _defs_cache.is_empty():
		return _defs_cache
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("PowerupDefs: could not open %s" % DATA_PATH)
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("PowerupDefs: invalid JSON in %s" % DATA_PATH)
		return {}
	_defs_cache = parsed
	for k in _defs_cache.keys():
		var d = _defs_cache[k]
		if typeof(d) == TYPE_DICTIONARY and not d.has("type"):
			d["type"] = String(k)
	return _defs_cache

static func texture_path(def: Dictionary) -> String:
	return ASSETS_IMAGES_PATH + String(def.get("texture", ""))
