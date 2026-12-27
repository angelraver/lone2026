extends RefCounted
class_name AmbientDefs

const C = preload("res://scripts/config.gd")
const DATA_PATH := "res://data/ambient.json"
const ASSETS_DIR := "res://assets/images/"

static var _cache: Dictionary = {}
static var _warned: Dictionary = {}

static func defs() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	_cache = C.read_json_file(DATA_PATH)
	return _cache

static func texture_path(d: Dictionary) -> String:
	return ASSETS_DIR + String(d.get("texture", ""))

static func get_def(t: String) -> Dictionary:
	var d: Dictionary = defs()
	if d.has(t):
		return (d[t] as Dictionary).duplicate(true)
	if not _warned.has(t):
		_warned[t] = true
		push_warning("AmbientDefs: unknown ambient type '%s'" % t)
	return {}
