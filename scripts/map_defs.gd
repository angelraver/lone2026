extends RefCounted
class_name MapDefs

const C = preload("res://scripts/config.gd")
const GRIDS_DIR := "res://data/maps/grids/"
const TILES_DIR := "res://data/maps/tiles/"
const EMPTY_TOKENS := {"": true, ".": true, "..": true, "none": true, "null": true}

static var _grid_cache: Dictionary = {}
static var _tileset_cache: Dictionary = {}
static var _texture_cache: Dictionary = {}
static var _image_cache: Dictionary = {}

static func _read_json(path: String) -> Dictionary:
	if path == "":
		return {}
	if not FileAccess.file_exists(path):
		push_warning("MapDefs: missing file %s" % path)
		return {}
	return C.read_json_file(path)

static func _map_path(name: String) -> String:
	var raw := name.strip_edges()
	if raw == "":
		return ""
	if raw.begins_with("res://"):
		return raw if raw.ends_with(".json") else raw + ".json"
	if raw.begins_with("data/maps/grids/"):
		raw = raw.substr("data/maps/grids/".length())
	if not raw.ends_with(".json"):
		raw += ".json"
	return GRIDS_DIR + raw

static func get_grid(name: String) -> Dictionary:
	var path := _map_path(name)
	if path == "":
		return {}
	if _grid_cache.has(path):
		return _grid_cache[path]
	var def := _read_json(path)
	_grid_cache[path] = def
	return def

static func get_tileset(name: String) -> Dictionary:
	var raw := String(name).strip_edges()
	if raw == "":
		return {}
	if raw.begins_with("res://"):
		if _tileset_cache.has(raw):
			return _tileset_cache[raw]
		var direct := _read_json(raw if raw.ends_with(".json") else raw + ".json")
		_tileset_cache[raw] = direct
		return direct
	if raw.begins_with("data/maps/tiles/"):
		raw = raw.substr("data/maps/tiles/".length())
	if not raw.ends_with(".json"):
		raw += ".json"
	var path := TILES_DIR + raw
	if _tileset_cache.has(path):
		return _tileset_cache[path]
	var def := _read_json(path)
	_tileset_cache[path] = def
	return def

static func map_size(name: String) -> Vector2:
	var grid := get_grid(name)
	var rows_val = grid.get("rows", [])
	if typeof(rows_val) != TYPE_ARRAY:
		return Vector2.ZERO
	var max_cols := 0
	for row_val in rows_val:
		if typeof(row_val) == TYPE_ARRAY:
			max_cols = maxi(max_cols, (row_val as Array).size())
	var tileset := get_tileset(String(grid.get("tiles", "")))
	var tile_size := maxi(1, int(tileset.get("tile_size", grid.get("tile_size", 40))))
	return Vector2(max_cols * tile_size, (rows_val as Array).size() * tile_size)

static func default_speed(name: String) -> float:
	var grid := get_grid(name)
	return float(grid.get("speed_px", 80.0)) if not grid.is_empty() else 80.0

static func clear_cache() -> void:
	_grid_cache.clear()
	_tileset_cache.clear()
	_texture_cache.clear()
	_image_cache.clear()

static func _load_tile_image(path: String) -> Image:
	if _image_cache.has(path):
		var cached = _image_cache[path]
		return cached as Image if cached is Image else null
	var tex: Texture2D = load(path)
	if tex == null:
		_image_cache[path] = null
		return null
	var img := tex.get_image()
	if img == null:
		_image_cache[path] = null
		return null
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	_image_cache[path] = img
	return img

static func build_texture(map_name: String) -> Dictionary:
	var key := String(map_name).strip_edges()
	if key == "":
		return {}
	if _texture_cache.has(key):
		return _texture_cache[key]
	var grid := get_grid(key)
	if grid.is_empty():
		return {}
	var rows_val = grid.get("rows", [])
	if typeof(rows_val) != TYPE_ARRAY:
		push_warning("MapDefs: map '%s' has no rows array" % key)
		return {}
	var rows: Array = rows_val
	var max_cols := 0
	for row_val in rows:
		if typeof(row_val) != TYPE_ARRAY:
			push_warning("MapDefs: map '%s' has a non-array row" % key)
			continue
		max_cols = maxi(max_cols, (row_val as Array).size())
	var tileset_name := String(grid.get("tiles", ""))
	var tileset := get_tileset(tileset_name)
	var tile_size := maxi(1, int(tileset.get("tile_size", grid.get("tile_size", 40))))
	var w := max_cols * tile_size
	var h := rows.size() * tile_size
	if w <= 0 or h <= 0:
		return {}
	var canvas := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	var legend_val = tileset.get("legend", {})
	var legend: Dictionary = legend_val if typeof(legend_val) == TYPE_DICTIONARY else {}
	var folder := String(tileset.get("folder", "res://assets/images/"))
	var warned: Dictionary = {}
	for row_index in range(rows.size()):
		var row_val = rows[row_index]
		if typeof(row_val) != TYPE_ARRAY:
			continue
		var row_arr: Array = row_val
		for col in range(row_arr.size()):
			var token: String = str(row_arr[col]).strip_edges()
			if token.is_empty() or EMPTY_TOKENS.has(token.to_lower()):
				continue
			if not legend.has(token):
				var token_key := "token:" + token
				if not warned.has(token_key):
					warned[token_key] = true
					push_warning("MapDefs: token '%s' not in legend for map '%s'" % [token, key])
				continue
			var file_name = legend.get(token, null)
			if file_name == null or String(file_name).is_empty():
				continue
			var image_path := folder + String(file_name)
			var tile_img := _load_tile_image(image_path)
			if tile_img == null:
				var image_key := "image:" + image_path
				if not warned.has(image_key):
					warned[image_key] = true
					push_warning("MapDefs: failed to load tile image '%s' for map '%s'" % [image_path, key])
				continue
			canvas.blit_rect(tile_img, Rect2i(Vector2i.ZERO, tile_img.get_size()), Vector2i(col * tile_size, row_index * tile_size))
	var texture := ImageTexture.create_from_image(canvas)
	var result := {
		"texture": texture,
		"size": Vector2(w, h),
		"speed_px": float(grid.get("speed_px", 80.0)),
		"tile_size": tile_size,
		"tiles": tileset_name,
	}
	_texture_cache[key] = result
	return result
