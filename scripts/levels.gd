extends RefCounted
class_name Levels

const C = preload("res://scripts/config.gd")
const E = preload("res://scripts/enemy_defs.gd")
const DATA_PATH := "res://data/levels.json"

static var _levels_cache: Dictionary = {}
static var _wave_uid: int = 0

# Levels are declarative in data/levels.json.
# Format: { "1": { "time": <seconds>, "waves": [ ... ] }, ... }
# x/y accept numbers, "rand", "rand_half", "mid" (y), "max" (x), or null (type-based default).
# x/y also accept [base, offset] e.g. ["max", -40] => GAME_WIDTH - 40, ["mid", -50] => GAME_HEIGHT/2 - 50.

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
				return float(C.randi_limit(max(1, C.GAME_WIDTH)))
			"max":
				return float(C.GAME_WIDTH)
	if v == null:
		return float(C.randi_limit(max(1, C.GAME_WIDTH)))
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
				return float(C.randi_limit(max(1, C.GAME_HEIGHT)))
			"rand_half":
				return float(C.randi_limit(max(1, int(C.GAME_HEIGHT / 2.0))))
			"mid":
				return float(C.GAME_HEIGHT) / 2.0
			"max":
				return float(C.GAME_HEIGHT)
	if v == null:
		match enemy_type:
			"randomLeftToRight", "randomRightToLeft":
				return float(C.randi_limit(max(1, int(C.GAME_HEIGHT / 2.0))))
			_:
				return float(C.randi_limit(max(1, C.GAME_HEIGHT)))
	return float(v)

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
	_wave_uid += 1
	var wave_id := _wave_uid
	for i in range(count):
		enemys.append({
			"spawnAt": spawn_at,
			"type": enemy_type,
			"path": path_override if path_override != "" else String(def.get("path", "")),
			"h": int(def.get("h", C.ENEMY_SIZE)),
			"w": int(def.get("w", C.ENEMY_SIZE)),
			"x": _resolve_x(wave.get("x", null)),
			"y": _resolve_y(wave.get("y", null), enemy_type),
			"s": float(def.get("speed", C.ENEMY_SPEED)),
			"hp": int(def.get("hp", 1)),
			"loops": loops,
			"spawned": false,
			"wave_id": wave_id,
			"wave_count": count,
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
