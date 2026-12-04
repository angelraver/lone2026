extends RefCounted
class_name Levels

const C = preload("res://scripts/config.gd")
const E = preload("res://scripts/enemy_defs.gd")

# Level data is declarative. Add waves by appending entries to a level's "waves".
# Each wave: {t, gap, count, enemy, x, y, loops, path(optional override)}

static func _rand_x() -> float:
	return float(C.randi_limit(max(1, C.GAME_WIDTH)))

static func _rand_y_any() -> float:
	return float(C.randi_limit(max(1, C.GAME_HEIGHT)))

static func _rand_y_half() -> float:
	return float(C.randi_limit(max(1, int(C.GAME_HEIGHT / 2.0))))

static func _spawn_y(y, enemy_type: String) -> float:
	if y == null:
		match enemy_type:
			"randomLeftToRight", "randomRightToLeft":
				return _rand_y_half()
			_:
				return _rand_y_any()
	return float(y)

static func train(time_start: float, time_gap: float, units: int, enemy_type: String, x, y, loops: int, path_override: String = "") -> Array:
	var enemys: Array = []
	var spawn_at: float = time_start
	var def := E.get_def(enemy_type)
	for i in range(units):
		var ex: float = _rand_x() if x == null else float(x)
		var ey: float = _spawn_y(y, enemy_type)
		enemys.append({
			"spawnAt": spawn_at,
			"type": enemy_type,
			"path": path_override if path_override != "" else String(def.get("path", "")),
			"h": int(def.get("h", C.ENEMY_SIZE)),
			"w": int(def.get("w", C.ENEMY_SIZE)),
			"x": ex,
			"y": ey,
			"s": float(def.get("speed", C.ENEMY_SPEED)),
			"hp": int(def.get("hp", 2)),
			"loops": loops,
			"spawned": false,
		})
		spawn_at = spawn_at + time_gap
	return enemys

static func boss() -> Dictionary:
	var def := E.get_def("boss1")
	return {
		"spawnAt": 0.0,
		"type": "boss1",
		"path": String(def.get("path", "boss1")),
		"h": int(def.get("h", 85)),
		"w": int(def.get("w", 120)),
		"x": 0.0,
		"y": float(C.BLOCK_UNITY * 10),
		"s": float(def.get("speed", 12)),
		"hp": int(def.get("hp", 2)),
		"loops": 1,
		"spawned": false,
	}

static func level_config(n: int) -> Dictionary:
	var levels := {
		1: {"time": 70.0, "enemys": []},
		2: {"time": 75.0, "enemys": []},
		3: {"time": 75.0, "enemys": []},
		4: {"time": 75.0, "enemys": [boss()]},
	}

	var e1: Array = []
	e1.append_array(train(1, 1, 30, "topDownRandom", null, 0, 2))
	e1.append_array(train(5, 0.5, 5, "topLeftTrain", -C.ENEMY_SIZE, C.BLOCK_UNITY * 4, 2))
	e1.append_array(train(10, 0.5, 5, "pathAngular", C.GAME_WIDTH - C.ENEMY_SIZE, 0, 1))
	e1.append_array(train(15, 0.5, 5, "pathAngular2", -C.ENEMY_SIZE, 0, 1))
	e1.append_array(train(25, 0.5, 5, "pathAngular", C.GAME_WIDTH - C.ENEMY_SIZE, 0, 1))
	e1.append_array(train(30, 2, 15, "topDownRandom", null, 0, 2))
	e1.append_array(train(35, 0.5, 5, "pathAngular2", -C.ENEMY_SIZE, 0, 1))
	e1.append_array(train(40, 0.5, 5, "zigZagDown1", C.GAME_WIDTH / 5.0, 0, 1))
	e1.append_array(train(45, 0.5, 5, "zigZagDown2", C.GAME_WIDTH - (C.GAME_WIDTH) / 5.0, 0, 1))
	e1.append_array(train(50, 0.5, 5, "topRightTrain", C.GAME_WIDTH, C.BLOCK_UNITY * 12, 2))
	e1.append_array(train(55, 0.5, 5, "topLeftTrain", 0, C.BLOCK_UNITY * 6, 2))
	e1.append_array(train(60, 0.5, 5, "randomLeftToRight", 0, null, 1))
	e1.append_array(train(65, 0.5, 5, "randomRightToLeft", C.GAME_WIDTH, null, 1))
	levels[1]["enemys"] = e1

	var e2: Array = []
	e2.append_array(train(1, 1.5, 50, "topDownRandom", null, 0, 2))
	e2.append_array(train(5, 0.5, 10, "topLeftTrain", -C.ENEMY_SIZE, C.BLOCK_UNITY * 4, 2))
	e2.append_array(train(15, 0.5, 10, "pathAngular", C.GAME_WIDTH - C.ENEMY_SIZE, 0, 1))
	e2.append_array(train(20, 0.5, 10, "pathAngular2", -C.ENEMY_SIZE, 0, 1))
	e2.append_array(train(25, 0.5, 10, "pathAngular", C.GAME_WIDTH - C.ENEMY_SIZE, 0, 1))
	e2.append_array(train(30, 1, 25, "topDownRandom", null, 0, 2))
	e2.append_array(train(35, 0.5, 10, "pathAngular2", -C.ENEMY_SIZE, 0, 1))
	e2.append_array(train(40, 0.5, 10, "zigZagDown1", C.GAME_WIDTH / 5.0, 0, 1))
	e2.append_array(train(45, 0.5, 10, "zigZagDown2", C.GAME_WIDTH - (C.GAME_WIDTH) / 5.0, 0, 1))
	e2.append_array(train(50, 0.5, 10, "topRightTrain", C.GAME_WIDTH, C.BLOCK_UNITY * 12, 2))
	e2.append_array(train(55, 0.5, 10, "topLeftTrain", 0, C.BLOCK_UNITY * 6, 2))
	e2.append_array(train(60, 0.5, 20, "randomLeftToRight", 0, null, 1))
	e2.append_array(train(65, 0.5, 20, "randomRightToLeft", C.GAME_WIDTH, null, 1))
	levels[2]["enemys"] = e2

	var e3: Array = []
	e3.append_array(train(1, 1, 60, "topDownRandom", null, 0, 2))
	e3.append_array(train(5, 0.5, 10, "topLeftTrain", -C.ENEMY_SIZE, C.BLOCK_UNITY * 4, 2))
	e3.append_array(train(15, 0.5, 10, "pathAngular", C.GAME_WIDTH - C.ENEMY_SIZE, 0, 1))
	e3.append_array(train(20, 0.5, 10, "pathAngular2", -C.ENEMY_SIZE, 0, 1))
	e3.append_array(train(25, 0.5, 10, "pathAngular", C.GAME_WIDTH - C.ENEMY_SIZE, 0, 1))
	e3.append_array(train(35, 0.5, 10, "pathAngular2", -C.ENEMY_SIZE, 0, 1))
	e3.append_array(train(40, 0.5, 10, "zigZagDown1", C.GAME_WIDTH / 5.0, 0, 1))
	e3.append_array(train(45, 0.5, 10, "zigZagDown2", C.GAME_WIDTH - (C.GAME_WIDTH) / 5.0, 0, 1))
	e3.append_array(train(50, 0.5, 10, "topRightTrain", C.GAME_WIDTH, C.BLOCK_UNITY * 12, 2))
	e3.append_array(train(55, 0.5, 10, "topLeftTrain", 0, C.BLOCK_UNITY * 6, 2))
	e3.append_array(train(60, 0.5, 10, "randomLeftToRight", 0, null, 1))
	e3.append_array(train(65, 0.5, 10, "randomRightToLeft", C.GAME_WIDTH, null, 1))
	levels[3]["enemys"] = e3

	return levels.get(n, levels[1])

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
