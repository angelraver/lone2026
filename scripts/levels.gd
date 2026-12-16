extends RefCounted
class_name Levels

const C = preload("res://scripts/config.gd")
const E = preload("res://scripts/enemy_defs.gd")
const DATA_PATH := "res://data/levels.json"

static var _levels_cache: Dictionary = {}
static var _wave_uid: int = 0

# Levels are declarative in data/levels.json.
# Format: { "1": { "time": <seconds>, "waves": [ ... ] }, ... }
# origin/target: [x, y]. x/y fallback is also supported.
# targets: [[x, y], ...] or lines: [{from, to, count}, ...] expand one enemy per point.
# x/y values accept numbers, "rand", "mid", "max", "rand_half" (y), null, or [base, offset].

static func _load_levels() -> Dictionary:
	if not _levels_cache.is_empty():
		return _levels_cache
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("Levels: could not open %s" % DATA_PATH)
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("Levels: invalid JSON in %s" % DATA_PATH)
		return {}
	_levels_cache = parsed
	return _levels_cache

static func _resolve_x(v) -> float:
	if typeof(v) == TYPE_ARRAY:
		var arr: Array = v
		var base := _resolve_x_scalar(arr[0]) if arr.size() > 0 else 0.0
		var offset := float(arr[1]) if arr.size() > 1 else 0.0
		return base + offset
	return _resolve_x_scalar(v)

static func _resolve_x_scalar(v) -> float:
	if typeof(v) == TYPE_STRING:
		match String(v):
			"rand":
				return float(C.randi_limit(max(1, int(C.PLAY_W))))
			"mid":
				return C.PLAY_W / 2.0
			"max":
				return float(C.PLAY_W)
	if v == null:
		return float(C.randi_limit(max(1, int(C.PLAY_W))))
	return float(v)

static func _resolve_y(v, enemy_type: String) -> float:
	if typeof(v) == TYPE_ARRAY:
		var arr: Array = v
		var base := _resolve_y_scalar(arr[0], enemy_type) if arr.size() > 0 else 0.0
		var offset := float(arr[1]) if arr.size() > 1 else 0.0
		return base + offset
	return _resolve_y_scalar(v, enemy_type)

static func _resolve_y_scalar(v, enemy_type: String) -> float:
	if typeof(v) == TYPE_STRING:
		match String(v):
			"rand":
				return float(C.randi_limit(max(1, int(C.PLAY_H))))
			"rand_half":
				return float(C.randi_limit(max(1, int(C.PLAY_H / 2.0))))
			"mid":
				return C.PLAY_H / 2.0
			"max":
				return float(C.PLAY_H)
	if v == null:
		match enemy_type:
			"randomLeftToRight", "randomRightToLeft":
				return float(C.randi_limit(max(1, int(C.PLAY_H / 2.0))))
			_:
				return float(C.randi_limit(max(1, int(C.PLAY_H))))
	return float(v)

static func _resolve_point_xy(point: Variant, enemy_type: String) -> Vector2:
	if typeof(point) == TYPE_ARRAY:
		var arr: Array = point
		return Vector2(
			_resolve_x(arr[0] if arr.size() > 0 else null),
			_resolve_y(arr[1] if arr.size() > 1 else null, enemy_type)
		)
	if typeof(point) == TYPE_DICTIONARY:
		var d: Dictionary = point
		return Vector2(
			_resolve_x(d.get("x", null)),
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

static func _expand_wave(wave: Dictionary) -> Array:
	var enemys: Array = []
	var enemy_type := String(wave.get("type", "enemy2"))
	var def: Dictionary = E.get_def(enemy_type)
	var count := maxi(1, int(wave.get("count", 1)))
	var gap := float(wave.get("gap", 0.0))
	var spawn_at := float(wave.get("at", 0.0))
	var path_override := String(wave.get("path", ""))
	var loops := maxi(1, int(wave.get("loops", 1)))
	var powerup := String(wave.get("powerup", ""))
	var use_target_list := wave.has("targets") or wave.has("lines")
	var target_specs := _wave_targets(wave, enemy_type)
	var expanded_count := target_specs.size() if use_target_list else count
	if expanded_count <= 0:
		expanded_count = count
	_wave_uid += 1
	var wave_id := _wave_uid
	for i in range(expanded_count):
		var origin := _resolve_point_xy(wave.get("origin", [wave.get("x", null), wave.get("y", null)]), enemy_type)
		var has_target := false
		var target := Vector2.ZERO
		if i < target_specs.size():
			has_target = true
			target = _resolve_point_xy(target_specs[i], enemy_type)
		elif not use_target_list and wave.has("target"):
			has_target = true
			target = _resolve_point_xy(wave.get("target", [0, 0]), enemy_type)
		enemys.append({
			"spawnAt": spawn_at,
			"type": enemy_type,
			"path": path_override if path_override != "" else String(def.get("path", "")),
			"has_path_override": path_override != "",
			"h": int(def.get("h", C.ENEMY_SIZE)),
			"w": int(def.get("w", C.ENEMY_SIZE)),
			"x": origin.x,
			"y": origin.y,
			"origin": [origin.x, origin.y],
			"target": [target.x, target.y] if has_target else [],
			"has_target": has_target,
			"s": float(def.get("speed", C.ENEMY_SPEED)),
			"hp": int(def.get("hp", 1)),
			"loops": loops,
			"spawned": false,
			"wave_id": wave_id,
			"wave_count": expanded_count,
			"powerup": powerup,
		})
		spawn_at = spawn_at + gap
	return enemys

static func level_config(n: int) -> Dictionary:
	var levels := _load_levels()
	var key := str(n)
	var src: Dictionary = levels.get(key, {})
	if src.is_empty() and not levels.is_empty():
		var keys := levels.keys()
		keys.sort()
		src = levels.get(str(keys[0]), {})
	if src.is_empty():
		src = {"time": 70.0, "waves": []}
	var enemys: Array = []
	for w in src.get("waves", []):
		if typeof(w) == TYPE_DICTIONARY:
			enemys.append_array(_expand_wave(w))
	return {"time": float(src.get("time", 70.0)), "enemys": enemys}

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
