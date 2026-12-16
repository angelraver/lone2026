extends RefCounted
class_name MapDefs

const DATA_PATH := "res://data/maps.json"
const EMPTY_TOKENS := {"": true, ".": true, "none": true, "null": true}

static var _maps_cache: Dictionary = {}
static var _image_cache: Dictionary = {}

static func maps() -> Dictionary:
	if not _maps_cache.is_empty():
		return _maps_cache
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("MapDefs: could not open %s" % DATA_PATH)
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("MapDefs: invalid JSON in %s" % DATA_PATH)
		return {}
	_maps_cache = parsed
	return _maps_cache

static func get_map(level_key: String) -> Dictionary:
	return maps().get(level_key, {})

static func clear_cache() -> void:
	_maps_cache.clear()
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

static func build_texture(level_key: String) -> Dictionary:
	var def: Dictionary = get_map(level_key)
	if def.is_empty():
		return {}
	var rows_val = def.get("rows", [])
	if typeof(rows_val) != TYPE_ARRAY:
		push_warning("MapDefs: map '%s' has no rows array" % level_key)
		return {}
	var rows: Array = rows_val
	var max_cols := 0
	for row_val in rows:
		if typeof(row_val) != TYPE_ARRAY:
			push_warning("MapDefs: map '%s' has a non-array row" % level_key)
			continue
		max_cols = maxi(max_cols, (row_val as Array).size())
	var tile_size := maxi(1, int(def.get("tile_size", 40)))
	var w := max_cols * tile_size
	var h := rows.size() * tile_size
	if w <= 0 or h <= 0:
		return {}
	var canvas := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	var legend_val = def.get("legend", {})
	var legend: Dictionary = legend_val if typeof(legend_val) == TYPE_DICTIONARY else {}
	var folder := String(def.get("folder", ""))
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
					push_warning("MapDefs: token '%s' not in legend for map '%s'" % [token, level_key])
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
					push_warning("MapDefs: failed to load tile image '%s' for map '%s'" % [image_path, level_key])
				continue
			canvas.blit_rect(tile_img, Rect2i(Vector2i.ZERO, tile_img.get_size()), Vector2i(col * tile_size, row_index * tile_size))
	var texture := ImageTexture.create_from_image(canvas)
	return {
		"texture": texture,
		"size": Vector2(w, h),
		"speed_px": float(def.get("speed_px", 80.0)),
		"tile_size": tile_size,
	}
