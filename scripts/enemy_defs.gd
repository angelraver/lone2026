extends RefCounted
class_name EnemyDefs

const C = preload("res://scripts/config.gd")
const DATA_PATH := "res://data/enemies.json"
const ASSETS_IMAGES_PATH := "res://assets/images/"

static var _defs_cache: Dictionary = {}

# Single source of truth for enemies lives in data/enemies.json.
# To add a new enemy:
# 1) add its texture to assets/images
# 2) add an entry in data/enemies.json (keyed by enemy name -> texture/frames/size/hp/speed/path/shoot/shoot_every_s)
static func get_def(type: String) -> Dictionary:
	return defs().get(type, defs()["enemy2"]).duplicate(true)

static func defs() -> Dictionary:
	if not _defs_cache.is_empty():
		return _defs_cache
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("EnemyDefs: could not open %s" % DATA_PATH)
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("EnemyDefs: invalid JSON in %s" % DATA_PATH)
		return {}
	_defs_cache = parsed
	return _defs_cache

static func texture_path(def: Dictionary) -> String:
	return ASSETS_IMAGES_PATH + String(def.get("texture", ""))
