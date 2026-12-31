extends RefCounted
class_name Levels

const C = preload("res://scripts/config.gd")
const P = preload("res://scripts/paths.gd")
const E = preload("res://scripts/enemy_defs.gd")
const A = preload("res://scripts/ambient_defs.gd")
const MAP = preload("res://scripts/map_defs.gd")
const DATA_PATH := "res://data/levels.json"
const LEVELS_DIR := "res://data/levels/"

static var _registry_cache: Dictionary = {}
static var _level_cache: Dictionary = {}
static var _wave_uid: int = 0

# data/levels.json registers level files manually: { "1": "nivel1.json", ... }.
# Each registered file holds { "time": <seconds>, "music": "...", "waves": [ ... ] }.
# spawn origin comes from the enemy def origin_x/origin_y; target: [x, y].
# targets: [[x, y], ...] or lines: [{from, to, count}, ...] expand one enemy per point.
# x/y values accept numbers, "rand", "mid", "max", "rand_half" (y), null, or [base, offset].

static func _load_registry() -> Dictionary:
	if not _registry_cache.is_empty():
		return _registry_cache
	_registry_cache = C.read_json_file(DATA_PATH)
	return _registry_cache

static func _level_path(value: Variant) -> String:
	var raw := String(value).strip_edges()
	if raw == "":
		return ""
	if raw.begins_with("res://"):
		return raw
	return LEVELS_DIR + raw

static func _load_level_body(key: String) -> Dictionary:
	if _level_cache.has(key):
		return _level_cache[key]
	_level_cache[key] = {}
	var registry := _load_registry()
	if not registry.has(key):
		return {}
	var path := _level_path(registry[key])
	if path == "":
		push_warning("Levels: empty file for level %s" % key)
		return {}
	var parsed := C.read_json_file(path)
	if parsed.is_empty():
		return {}
	_level_cache[key] = parsed
	return parsed

static func level_numbers() -> Array[int]:
	var ids: Array[int] = []
	for key in _load_registry().keys():
		var s := String(key)
		if not s.is_valid_int():
			continue
		var n := s.to_int()
		if not ids.has(n):
			ids.append(n)
	ids.sort()
	return ids

static func resolve_level(n: int, fallback: int = 1) -> int:
	var ids := level_numbers()
	if ids.is_empty():
		return fallback
	if ids.has(n):
		return n
	if ids.has(fallback):
		return fallback
	return ids[0]

static func next_level(n: int) -> int:
	var ids := level_numbers()
	for i in range(ids.size()):
		if ids[i] == n and i + 1 < ids.size():
			return ids[i + 1]
	return 0

static func _resolve_x(v, enemy_type: String = "", size: Vector2 = Vector2.ZERO) -> float:
	if typeof(v) == TYPE_ARRAY:
		var arr: Array = v
		var base := _resolve_x_scalar(arr[0], enemy_type, size) if arr.size() > 0 else 0.0
		var offset := float(arr[1]) if arr.size() > 1 else 0.0
		return base + offset
	return _resolve_x_scalar(v, enemy_type, size)

static func _def_for_type(t: String) -> Dictionary:
	if E.defs().has(t):
		return E.get_def(t)
	if A.defs().has(t):
		return A.get_def(t)
	return {}

static func _resolve_scale(wave: Dictionary, def: Dictionary = {}) -> float:
	var v := float(_wave_or_def(wave, def, "scale", 1.0))
	return v if v > 0.0 else 1.0

static func _wave_or_def(wave: Dictionary, def: Dictionary, key: String, default = null):
	var value = wave.get(key, null)
	if value != null:
		return value
	value = def.get(key, null)
	if value != null:
		return value
	return default

static func _resolve_x_scalar(v, enemy_type: String = "", size: Vector2 = Vector2.ZERO) -> float:
	var w := size.x if size.x > 0.0 else float(_def_for_type(enemy_type).get("w", C.ENEMY_SIZE))
	var max_x := maxf(0.0, C.PLAY_W - w)
	if typeof(v) == TYPE_STRING:
		match String(v):
			"rand":
				return float(C.randi_limit(max(1, int(max_x) + 1)))
			"mid":
				return max_x / 2.0
			"max":
				return max_x
	if v == null:
		return float(C.randi_limit(max(1, int(max_x) + 1)))
	return float(v)

static func _resolve_y(v, enemy_type: String, size: Vector2 = Vector2.ZERO) -> float:
	if typeof(v) == TYPE_ARRAY:
		var arr: Array = v
		var base := _resolve_y_scalar(arr[0], enemy_type, size) if arr.size() > 0 else 0.0
		var offset := float(arr[1]) if arr.size() > 1 else 0.0
		return base + offset
	return _resolve_y_scalar(v, enemy_type, size)

static func _resolve_y_scalar(v, enemy_type: String, size: Vector2 = Vector2.ZERO) -> float:
	var h := size.y if size.y > 0.0 else float(_def_for_type(enemy_type).get("h", C.ENEMY_SIZE))
	var max_y := maxf(0.0, C.PLAY_H - h)
	if typeof(v) == TYPE_STRING:
		match String(v):
			"rand":
				return float(C.randi_limit(max(1, int(max_y) + 1)))
			"rand_half":
				return float(C.randi_limit(max(1, int(max_y / 2.0) + 1)))
			"mid":
				return max_y / 2.0
			"max":
				return max_y
	if v == null:
		match enemy_type:
			"randomLeftToRight", "randomRightToLeft":
				return float(C.randi_limit(max(1, int(max_y / 2.0) + 1)))
			_:
				return float(C.randi_limit(max(1, int(max_y) + 1)))
	return float(v)

static func _resolve_point_xy(point: Variant, enemy_type: String) -> Vector2:
	if typeof(point) == TYPE_ARRAY:
		var arr: Array = point
		return Vector2(
			_resolve_x(arr[0] if arr.size() > 0 else null, enemy_type),
			_resolve_y(arr[1] if arr.size() > 1 else null, enemy_type)
		)
	if typeof(point) == TYPE_DICTIONARY:
		var d: Dictionary = point
		return Vector2(
			_resolve_x(d.get("x", null), enemy_type),
			_resolve_y(d.get("y", null), enemy_type)
		)
	return Vector2.ZERO

static func _expand_line(line: Variant, enemy_type: String) -> Array:
	if typeof(line) != TYPE_DICTIONARY:
		return []
	var d: Dictionary = line
	if not d.has("from") or not d.has("to"):
		return []
	var from := _resolve_point_xy(d.get("from"), enemy_type)
	var to := _resolve_point_xy(d.get("to"), enemy_type)
	var count := maxi(1, int(d.get("count", 2)))
	var points: Array = []
	if count == 1:
		points.append([from.x, from.y])
		return points
	for i in range(count):
		var t := float(i) / float(count - 1)
		points.append([lerpf(from.x, to.x, t), lerpf(from.y, to.y, t)])
	return points

static func _wave_targets(wave: Dictionary, enemy_type: String) -> Array:
	var targets: Array = []
	if wave.has("targets"):
		var list = wave.get("targets", [])
		if typeof(list) == TYPE_ARRAY:
			for t in list:
				targets.append(t)
	if wave.has("lines"):
		var lines = wave.get("lines", [])
		if typeof(lines) == TYPE_ARRAY:
			for line in lines:
				targets.append_array(_expand_line(line, enemy_type))
	return targets

static func _make_spawn(enemy_type: String, wave: Dictionary, spawn_at: float, wave_id: int, wave_count: int, target_spec = null, use_target_list: bool = false) -> Dictionary:
	var def: Dictionary = E.get_def(enemy_type)
	var path_override := String(wave.get("path", ""))
	var resolved_path := path_override if path_override != "" else String(def.get("path", ""))
	var loops := maxi(0, int(wave.get("loops", 0 if P.is_infinite_loop_path(resolved_path) else 1)))
	var powerup := String(wave.get("powerup", ""))
	var shot = _wave_or_def(wave, def, "shot", "")
	var shoot_every := float(_wave_or_def(wave, def, "shoot_every", 1.0))
	var shoot_once := bool(_wave_or_def(wave, def, "shoot_once", false))
	var shot_type := String(_wave_or_def(wave, def, "shot_type", ""))
	var dur_val = _wave_or_def(wave, def, "laser_duration", null)
	if dur_val == null:
		dur_val = _wave_or_def(wave, def, "laserduration", null)
	var laser_duration := maxf(0.0, float(dur_val)) if dur_val != null else 0.0
	var rot_val = _wave_or_def(wave, def, "laser_rotation_speed", null)
	var laser_rotation_speed: Variant = rot_val
	if shot_type == "laser" and String(shot) == "":
		shot = "laser_down"
	var scale := _resolve_scale(wave, def)
	var origin := Vector2(
		_resolve_x(_wave_or_def(wave, def, "origin_x", null), enemy_type),
		_resolve_y(_wave_or_def(wave, def, "origin_y", null), enemy_type)
	)
	var has_target := false
	var target := Vector2.ZERO
	if target_spec != null:
		has_target = true
		target = _resolve_point_xy(target_spec, enemy_type)
	elif not use_target_list and wave.has("target"):
		has_target = true
		target = _resolve_point_xy(wave.get("target", [0, 0]), enemy_type)
	elif wave.get("target_x", null) != null or wave.get("target_y", null) != null:
		has_target = true
		target = Vector2(
			_resolve_x(_wave_or_def(wave, def, "target_x", origin.x), enemy_type),
			_resolve_y(_wave_or_def(wave, def, "target_y", C.PLAY_H), enemy_type)
		)
	return {
		"spawnAt": spawn_at,
		"type": enemy_type,
		"path": path_override if path_override != "" else String(def.get("path", "")),
		"has_path_override": path_override != "",
		"h": int(def.get("h", C.ENEMY_SIZE)),
		"w": int(def.get("w", C.ENEMY_SIZE)),
		"scale": scale,
		"x": origin.x,
		"y": origin.y,
		"origin": [origin.x, origin.y],
		"target": [target.x, target.y] if has_target else [],
		"has_target": has_target,
		"s": float(def.get("speed", C.ENEMY_SPEED_PX)),
		"hp": int(def.get("hp", 1)),
		"shot": shot,
		"shoot_every": shoot_every,
		"shoot_once": shoot_once,
		"shot_type": shot_type,
		"laser_duration": laser_duration,
		"laser_rotation_speed": laser_rotation_speed,
		"loops": loops,
		"spawned": false,
		"wave_id": wave_id,
		"wave_count": wave_count,
		"powerup": powerup,
	}

static func _expand_wave(wave: Dictionary) -> Array:
	var enemys: Array = []
	var enemy_type := String(wave.get("type", ""))
	if E.get_def(enemy_type).is_empty():
		return enemys
	var count := maxi(1, int(wave.get("count", 1)))
	var gap := float(wave.get("gap", 0.0))
	var spawn_at := float(wave.get("at", 0.0))
	var use_target_list := wave.has("targets") or wave.has("lines")
	var target_specs := _wave_targets(wave, enemy_type)
	var expanded_count := target_specs.size() if use_target_list else count
	if expanded_count <= 0:
		expanded_count = count
	_wave_uid += 1
	var wave_id := _wave_uid
	var formation = wave.get("formation", null)
	if typeof(formation) == TYPE_DICTIONARY and String((formation as Dictionary).get("kind", "")) == "snake":
		var f: Dictionary = formation
		var body_type := String(f.get("body_type", enemy_type))
		var body_def: Dictionary = E.get_def(body_type)
		var head_def: Dictionary = E.get_def(enemy_type)
		var length := maxi(0, int(f.get("length", 4)))
		var spacing := float(f.get("spacing", float(head_def.get("w", C.ENEMY_SIZE))))
		var group_id := "snake_%d" % wave_id
		var group_total := 1 + length
		var head := _make_spawn(enemy_type, wave, spawn_at, wave_id, group_total, target_specs[0] if target_specs.size() > 0 else null, use_target_list)
		head["group_id"] = group_id
		head["group_role"] = "head"
		head["group_slot"] = 0
		head["group_spacing"] = spacing
		head["group_length"] = length
		head["group_slot_max"] = length
		head["group_dir"] = 1 if float(head.get("x", 0.0)) <= C.PLAY_W / 2.0 else -1
		enemys.append(head)
		for i in range(length):
			var body := _make_spawn(body_type, wave, spawn_at, wave_id, group_total, target_specs[0] if target_specs.size() > 0 else null, use_target_list)
			body["type"] = body_type
			body["path"] = String(body_def.get("path", "quiet"))
			body["has_path_override"] = false
			var body_scale := _resolve_scale(wave, body_def)
			body["scale"] = body_scale
			body["w"] = float(body_def.get("w", C.ENEMY_SIZE)) * body_scale
			body["h"] = float(body_def.get("h", C.ENEMY_SIZE)) * body_scale
			body["hp"] = int(body_def.get("hp", 1))
			body["s"] = float(body_def.get("speed", C.ENEMY_SPEED_PX))
			body["shot"] = ""
			body["shoot_once"] = false
			body["group_id"] = group_id
			body["group_role"] = "body"
			body["group_slot"] = i + 1
			body["group_spacing"] = spacing
			body["group_length"] = length
			body["group_slot_max"] = length
			body["group_dir"] = int(head.get("group_dir", 1))
			enemys.append(body)
		return enemys
	for i in range(expanded_count):
		var spec = target_specs[i] if i < target_specs.size() else null
		var e := _make_spawn(enemy_type, wave, spawn_at, wave_id, expanded_count, spec, use_target_list)
		enemys.append(e)
		spawn_at = spawn_at + gap
	return enemys

static func _make_ambient_spawn(obj_type: String, wave: Dictionary, spawn_at: float, wave_id: int, total_count: int, target_spec, use_target_list: bool) -> Dictionary:
	var def := A.get_def(obj_type)
	var x := _resolve_x(_wave_or_def(wave, def, "origin_x", null), obj_type)
	var y := _resolve_y(_wave_or_def(wave, def, "origin_y", null), obj_type)
	var has_target := false
	var target_pos := Vector2.ZERO
	if target_spec != null:
		has_target = true
		target_pos = _resolve_point_xy(target_spec, obj_type)
	elif not use_target_list and wave.has("target"):
		has_target = true
		target_pos = _resolve_point_xy(wave.get("target", [0, 0]), obj_type)
	elif wave.get("target_x", null) != null or wave.get("target_y", null) != null or def.has("target_x") or def.has("target_y"):
		has_target = true
		target_pos = Vector2(
			_resolve_x(_wave_or_def(wave, def, "target_x", x), obj_type),
			_resolve_y(_wave_or_def(wave, def, "target_y", C.PLAY_H), obj_type)
		)
	return {
		"spawnAt": spawn_at,
		"type": obj_type,
		"kind": "ambient",
		"x": x,
		"y": y,
		"w": int(def.get("w", 40)),
		"h": int(def.get("h", 40)),
		"scale": _resolve_scale(wave, def),
		"speed": float(_wave_or_def(wave, def, "speed", 33.0)),
		"path": String(wave.get("path", def.get("path", "top_down"))),
		"has_path_override": wave.has("path"),
		"target": [target_pos.x, target_pos.y],
		"has_target": has_target,
		"rotation": int(wave.get("rotation", def.get("rotation", 0))),
		"rotation_speed": float(wave.get("rotation_speed", def.get("rotation_speed", 0.0))),
		"z": int(wave.get("z", 0)),
		"spawned": false,
		"wave_id": wave_id,
		"wave_count": total_count,
	}

static func _expand_ambient_wave(wave: Dictionary) -> Array:
	var events: Array = []
	var at := float(wave.get("at", 0.0))
	var gap := float(wave.get("gap", 0.0))
	var count := int(wave.get("count", 1))
	var obj_type := String(wave.get("type", ""))
	if obj_type == "" or A.get_def(obj_type).is_empty():
		return events
	_wave_uid += 1
	var wave_id := _wave_uid
	var target_specs := _wave_targets(wave, obj_type)
	var has_target_list := wave.has("targets") or wave.has("lines")
	var expanded_count := target_specs.size() if has_target_list else count
	var spawn_at := at
	for i in range(maxi(1, expanded_count)):
		var spec = target_specs[i] if i < target_specs.size() else null
		events.append(_make_ambient_spawn(obj_type, wave, spawn_at, wave_id, expanded_count, spec, has_target_list))
		spawn_at = spawn_at + gap
	return events

static func _expand_event_wave(wave: Dictionary) -> Array:
	var events: Array = []
	var at := float(wave.get("at", 0.0))
	if wave.has("star_speed"):
		events.append({
			"spawnAt": at,
			"kind": "star_speed",
			"star_speed": int(wave.get("star_speed", 1)),
			"z": int(wave.get("z", 0)),
			"spawned": false,
		})
	if wave.has("star_intensity"):
		events.append({
			"spawnAt": at,
			"kind": "star_intensity",
			"star_intensity": float(wave.get("star_intensity", 0.1)),
			"spawned": false,
		})
	return events

static func _normalize_map_direction(v) -> String:
	return "move" if String(v).strip_edges().to_lower() == "move" else "static"

static func _expand_map_wave(wave: Dictionary) -> Array:
	var map_name := String(wave.get("map", "")).strip_edges()
	if map_name == "":
		return []
	var size := MAP.map_size(map_name)
	var grid := MAP.get_grid(map_name)
	var speed_val = wave.get("speed", wave.get("speed_px", null))
	var speed := float(speed_val) if speed_val != null else MAP.default_speed(map_name)
	var loops := maxi(0, int(wave.get("loops", 1)))
	var x := _resolve_x(_wave_or_def(wave, grid, "origin_x", null), "", size)
	var y := _resolve_y(_wave_or_def(wave, grid, "origin_y", null), "", size)
	var target_x := _resolve_x(_wave_or_def(wave, grid, "target_x", x), "", size)
	var target_y := _resolve_y(_wave_or_def(wave, grid, "target_y", y), "", size)
	return [{
		"spawnAt": float(wave.get("at", 0.0)),
		"kind": "map",
		"map": map_name,
		"x": x,
		"y": y,
		"w": size.x,
		"h": size.y,
		"speed": speed,
		"loops": loops,
		"z": int(wave.get("z", 0)),
		"direction": _normalize_map_direction(wave.get("direction", "static")),
		"target_x": target_x,
		"target_y": target_y,
		"spawned": false,
	}]

static func level_config(n: int) -> Dictionary:
	var src := _load_level_body(str(n))
	if src.is_empty():
		var ids := level_numbers()
		if not ids.is_empty():
			src = _load_level_body(str(ids[0]))
	if src.is_empty():
		src = {"time": 70.0, "waves": [], "music": ""}
	var enemys: Array = []
	var waves = src.get("waves", [])
	if typeof(waves) == TYPE_ARRAY:
		for w in waves:
			if typeof(w) != TYPE_DICTIONARY:
				continue
			if String(w.get("kind", "")) == "map" or (String(w.get("map", "")) != "" and String(w.get("type", "")) == ""):
				enemys.append_array(_expand_map_wave(w))
			elif (w.has("star_speed") or w.has("star_intensity")) and String(w.get("type", "")) == "":
				enemys.append_array(_expand_event_wave(w))
			elif A.defs().has(String(w.get("type", ""))):
				enemys.append_array(_expand_ambient_wave(w))
			else:
				enemys.append_array(_expand_wave(w))
	return {"time": float(src.get("time", 70.0)), "enemys": enemys, "music": String(src.get("music", ""))}

# Pre-group spawns by time key for O(1) lookup per tick.
# Key uses tenths-of-second integer to avoid float string drift.
static func time_key(t: float) -> int:
	return int(round(t * 2.0)) # 0.5s steps -> unique ints (0,1,2,...)

static func build_spawn_index(level: Dictionary) -> Dictionary:
	var index := {}
	if not level.has("enemys"):
		return index
	for enemy in level.enemys:
		var key := time_key(float(enemy.spawnAt))
		if not index.has(key):
			index[key] = []
		(index[key] as Array).append(enemy)
	return index
