extends Node2D

const C = preload("res://scripts/config.gd")
const P = preload("res://scripts/paths.gd")
const L = preload("res://scripts/levels.gd")
const E = preload("res://scripts/enemy_defs.gd")

@onready var stars_node: Node2D = $Background/Stars
@onready var jupiter: Sprite2D = $Background/Jupiter
@onready var hero: Sprite2D = $World/Hero
@onready var enemies_node: Node2D = $World/Enemies
@onready var player_shots_node: Node2D = $World/PlayerShots
@onready var enemy_shots_node: Node2D = $World/EnemyShots
@onready var explosions_node: Node2D = $World/Explosions

@onready var lbl_level: Label = $HUD/Level
@onready var lbl_lives: Label = $HUD/Lives
@onready var lbl_kills: Label = $HUD/Kills
@onready var lbl_kill_count: Label = $HUD/KillCount
@onready var lbl_center_top: Label = $HUD/CenterTop
@onready var lbl_center_mid: Label = $HUD/CenterMid
@onready var lbl_center_bottom: Label = $HUD/CenterBottom
@onready var lbl_press_enter: Label = $HUD/PressEnter
@onready var lbl_copyr: Label = $HUD/Copyr
@onready var lbl_game_name: Sprite2D = $HUD/GameName

@onready var snd_start: AudioStreamPlayer = $Audio/Start
@onready var snd_shoot: AudioStreamPlayer = $Audio/Shoot1
@onready var snd_explosion1: AudioStreamPlayer = $Audio/Explosion1
@onready var snd_explosion2: AudioStreamPlayer = $Audio/Explosion2

@onready var tick_timer: Timer = $TickTimer
@onready var time_timer: Timer = $TimeTimer

var global_time: float = 0.0
var mark_time: float = 0.0

var screen_name: String = "title"
var pause: bool = false
var game_over: bool = false
var set_new_game: bool = false

var current_level: int = 1
var level: Dictionary = {}
var spawn_index: Dictionary = {}
var lives: int = 1
var kill_count: int = 0
var shoot_count: int = 0

var shoots: Array = []
var enemys: Array = []
var enemy_shoots: Array = []
var explosions: Array = []

var star_lines: Array = []
var star_pool: Array[Sprite2D] = []
var add_star_line: bool = false

var hero_hit: bool = false
var hero_frame: int = 0
const HERO_FRAME_TOTAL: int = 6
var hero_size: Vector2 = Vector2(C.HERO_W, C.HERO_H)

var key_left := false
var key_right := false
var key_up := false
var key_down := false
var shoot_pressed := false

var tex_star: Texture2D
var tex_shoot: Texture2D
var tex_shoot2: Texture2D
var tex_explosion: Texture2D
var tex_hero: Texture2D
var tex_jupiter: Texture2D
var tex_title: Texture2D
var font_arcade: Font
var enemy_tex_cache: Dictionary = {} # type -> {tex, frames, def}

func _ready() -> void:
	randomize()
	_load_assets()
	_setup_visuals()
	_reset_stars()
	_show_title()
	tick_timer.wait_time = C.GAME_SPEED
	tick_timer.timeout.connect(_on_tick)
	time_timer.wait_time = 0.5
	time_timer.timeout.connect(_on_time_tick)
	tick_timer.start()
	time_timer.start()

func _load_assets() -> void:
	tex_star = load("res://assets/images/star.png")
	tex_shoot = load("res://assets/images/shoot.png")
	tex_shoot2 = load("res://assets/images/shoot2.png")
	tex_explosion = load("res://assets/images/explosion1.png")
	tex_hero = load("res://assets/images/shipHero.png")
	tex_jupiter = load("res://assets/images/jupiter.png")
	tex_title = load("res://assets/images/gamename.png")
	font_arcade = load("res://assets/fonts/arcadeClassic.ttf")
	# Cache enemy textures/defs once
	for t in E.defs().keys():
		var d: Dictionary = E.defs()[t]
		enemy_tex_cache[t] = {
			"tex": load(d.texture),
			"frames": int(d.frames),
			"w": int(d.w),
			"h": int(d.h),
			"hp": int(d.get("hp", 1)),
			"speed": float(d.speed),
			"shoot": bool(d.get("shoot", false)),
			"shoot_every_x": int(d.get("shoot_every_x", 14)),
			"path": String(d.path),
		}

func _setup_visuals() -> void:
	hero.texture = tex_hero
	hero.hframes = 1
	hero.vframes = HERO_FRAME_TOTAL
	hero.frame = 0
	hero.centered = false
	hero.z_index = 20
	hero.visible = false

	jupiter.texture = tex_jupiter
	jupiter.centered = false
	jupiter.position = Vector2(C.GAME_WIDTH / 3.0, -C.GAME_HEIGHT)
	jupiter.z_index = 1
	jupiter.visible = false

	lbl_game_name.texture = tex_title
	lbl_game_name.centered = false
	lbl_game_name.hframes = 1
	lbl_game_name.vframes = 3
	lbl_game_name.frame = 0
	lbl_game_name.position = Vector2((C.GAME_WIDTH / 2.0) - 150, C.GAME_HEIGHT / 4.0)
	lbl_game_name.visible = false

	_style_label(lbl_level, 20)
	_style_label(lbl_lives, 20)
	_style_label(lbl_kills, 20)
	_style_label(lbl_kill_count, 20)
	_style_label(lbl_center_top, 25)
	_style_label(lbl_center_mid, 25)
	_style_label(lbl_center_bottom, 25)
	_style_label(lbl_press_enter, 25)
	_style_label(lbl_copyr, 15)

	lbl_kills.text = "KILLS"
	lbl_kills.position = Vector2((C.GAME_WIDTH / 2.0) - 50, C.BLOCK_UNITY)
	lbl_kills.size = Vector2(100, 24)
	lbl_kill_count.position = Vector2((C.GAME_WIDTH / 2.0) - 50, C.BLOCK_UNITY * 3)
	lbl_kill_count.size = Vector2(100, 24)
	lbl_level.position = Vector2((C.GAME_WIDTH / 10.0) - 50, C.BLOCK_UNITY)
	lbl_level.size = Vector2(120, 24)
	lbl_lives.position = Vector2(C.GAME_WIDTH - 110, C.BLOCK_UNITY)
	lbl_lives.size = Vector2(100, 24)

	lbl_center_top.position = Vector2(0, C.GAME_HEIGHT / 2.0 - 150)
	lbl_center_top.size = Vector2(C.GAME_WIDTH, 30)
	lbl_center_mid.position = Vector2(0, C.GAME_HEIGHT / 2.0 - 50)
	lbl_center_mid.size = Vector2(C.GAME_WIDTH, 30)
	lbl_center_bottom.position = Vector2(0, C.GAME_HEIGHT / 2.0 - 25)
	lbl_center_bottom.size = Vector2(C.GAME_WIDTH, 40)
	lbl_press_enter.position = Vector2(0, C.GAME_HEIGHT / 2.0)
	lbl_press_enter.size = Vector2(C.GAME_WIDTH, 30)
	lbl_copyr.position = Vector2(0, C.GAME_HEIGHT - (C.GAME_HEIGHT / 10.0))
	lbl_copyr.size = Vector2(C.GAME_WIDTH, 20)

	for l in [lbl_level, lbl_lives, lbl_kills, lbl_kill_count, lbl_center_top, lbl_center_mid, lbl_center_bottom, lbl_press_enter, lbl_copyr]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _style_label(lbl: Label, font_size: int) -> void:
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", Color(0.91, 0.91, 0.91))
	if font_arcade:
		lbl.add_theme_font_override("font", font_arcade)

# -------------------------
# State / lifecycle
# -------------------------

func _reset_stars() -> void:
	star_lines = [
		{"blocks": " 1            5                3      4         ", "y": 570.0},
		{"blocks": "                      4   6                     ", "y": 470.0},
		{"blocks": "   66      6  1  2     2 6  6                   ", "y": 370.0},
		{"blocks": "  4      5    32                       7        ", "y": 270.0},
		{"blocks": "                       8        6               ", "y": 170.0},
		{"blocks": "               861          6                   ", "y": 70.0},
	]
	add_star_line = false
	# Pool star sprites (reused each tick)
	for s in star_pool:
		if is_instance_valid(s):
			s.visible = false
	# Pre-create a reasonable pool
	_ensure_star_pool(220)

func _ensure_star_pool(n: int) -> void:
	while star_pool.size() < n:
		var star := Sprite2D.new()
		star.texture = tex_star
		star.centered = false
		star.visible = false
		star.z_index = 0
		stars_node.add_child(star)
		star_pool.append(star)

func _clear_world() -> void:
	_clear_nodes(enemies_node)
	_clear_nodes(player_shots_node)
	_clear_nodes(enemy_shots_node)
	_clear_nodes(explosions_node)
	shoots.clear()
	enemys.clear()
	enemy_shoots.clear()
	explosions.clear()

func _clear_nodes(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()

func _hide_stars() -> void:
	for s in star_pool:
		s.visible = false

func _new_game() -> void:
	global_time = 0.0
	mark_time = 0.0
	shoot_count = 0
	kill_count = 0
	lives = 1
	game_over = false
	set_new_game = false
	hero_hit = false
	hero_frame = 0
	key_left = false
	key_right = false
	key_up = false
	key_down = false
	shoot_pressed = false
	_clear_world()
	level = L.level_config(current_level)
	spawn_index = L.build_spawn_index(level)
	hero.position = Vector2(C.GAME_WIDTH / 2.0 - C.BLOCK_UNITY / 2.0, C.GAME_HEIGHT - C.GAME_HEIGHT / 5.0)
	hero.rotation_degrees = 0
	hero.scale = Vector2.ONE
	hero.visible = true
	hero.frame = 0
	jupiter.position = Vector2(C.GAME_WIDTH / 3.0, -C.GAME_HEIGHT)
	jupiter.visible = true

func _show_title() -> void:
	screen_name = "title"
	_clear_world()
	_hide_stars()
	hero.visible = false
	jupiter.visible = false
	lbl_game_name.visible = true
	lbl_press_enter.visible = true
	lbl_press_enter.text = "PRESS ENTER"
	lbl_copyr.visible = true
	lbl_copyr.text = "raver  games  2019"
	_hide_action_hud()
	_hide_center_texts()

func _hide_action_hud() -> void:
	lbl_level.visible = false
	lbl_lives.visible = false
	lbl_kills.visible = false
	lbl_kill_count.visible = false

func _hide_center_texts() -> void:
	lbl_center_top.visible = false
	lbl_center_mid.visible = false
	lbl_center_bottom.visible = false

func _show_action_hud() -> void:
	lbl_level.visible = true
	lbl_lives.visible = true
	lbl_kills.visible = true
	lbl_kill_count.visible = true
	lbl_level.text = "LEVEL " + str(current_level)
	lbl_lives.text = "LIVES " + str(lives)
	lbl_kill_count.text = str(kill_count)

# -------------------------
# Timers / input
# -------------------------

func _on_time_tick() -> void:
	if screen_name == "action" and pause:
		return
	if screen_name in ["action", "levelStart", "gameOver", "levelCompleted", "title"]:
		global_time += 0.5

func _on_tick() -> void:
	match screen_name:
		"title":
			_title_screen()
		"levelStart":
			_level_start_screen()
		"action":
			_action_screen()
		"gameOver":
			_game_over_screen()
		"levelCompleted":
			_level_completed_screen()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("start_pause"):
		_handle_enter()
		return
	# Movement/shoot state (ignore releases as "not pressed" only for matching key)
	if event.is_action_pressed("move_left"):
		key_left = true
	elif event.is_action_released("move_left"):
		key_left = false
	if event.is_action_pressed("move_right"):
		key_right = true
	elif event.is_action_released("move_right"):
		key_right = false
	if event.is_action_pressed("move_up"):
		key_up = true
	elif event.is_action_released("move_up"):
		key_up = false
	if event.is_action_pressed("move_down"):
		key_down = true
	elif event.is_action_released("move_down"):
		key_down = false
	if event.is_action_pressed("shoot"):
		shoot_pressed = true

func _handle_enter() -> void:
	match screen_name:
		"title":
			screen_name = "levelStart"
			mark_time = global_time
			set_new_game = true
		"action":
			pause = not pause
			snd_start.play()
			if pause:
				tick_timer.stop()
				time_timer.stop()
			else:
				tick_timer.start()
				time_timer.start()
		"gameOver":
			screen_name = "title"
			_show_title()
		"levelCompleted":
			current_level += 1
			if current_level > 4:
				current_level = 1
				screen_name = "title"
				_show_title()
			else:
				screen_name = "levelStart"
				mark_time = global_time
				set_new_game = true

# -------------------------
# Screens
# -------------------------

func _title_screen() -> void:
	lbl_game_name.frame = (lbl_game_name.frame + 1) % 3
	_draw_stars(2.0)

func _level_start_screen() -> void:
	if set_new_game:
		_new_game()
	lbl_game_name.visible = false
	lbl_press_enter.visible = false
	lbl_copyr.visible = false
	_hide_action_hud()
	lbl_center_top.visible = true
	lbl_center_top.text = "LEVEL " + str(current_level)
	lbl_center_top.position = Vector2(0, C.GAME_HEIGHT / 2.0 - 150)
	lbl_center_mid.visible = true
	lbl_center_mid.text = "GET READY!"
	lbl_center_mid.position = Vector2(0, C.GAME_HEIGHT / 2.0 - 50)
	lbl_center_bottom.visible = false
	_draw_stars(5.0)

	if is_equal_approx(global_time - mark_time, 3.0):
		screen_name = "action"
		mark_time = 0.0
		global_time = 0.0
		_hide_center_texts()
		_show_action_hud()

func _action_screen() -> void:
	_check_collisions()
	_show_action_hud()
	_draw_stars(5.0)
	_draw_planet(1.5)
	_draw_enemy_shoots()
	_draw_enemys()
	_draw_explosions()

	if not game_over:
		_draw_shoots()
		_draw_hero()

	if lives == 0 and mark_time == 0.0:
		game_over = true
		mark_time = global_time

	if is_equal_approx(global_time - mark_time, 5.0) and mark_time > 0.0:
		screen_name = "gameOver"
		mark_time = 0.0
		_clear_world()
		hero.visible = false
		jupiter.visible = false
		_hide_stars()
		return

	if global_time > float(level.get("time", 0.0)) and enemys.is_empty() and not game_over:
		screen_name = "levelCompleted"
		_clear_world()
		hero.visible = false
		jupiter.visible = false
		_hide_stars()
		lbl_press_enter.visible = true
		lbl_press_enter.text = "PRESS ENTER"

func _level_completed_screen() -> void:
	_hide_action_hud()
	lbl_center_top.visible = true
	lbl_center_top.text = "LEVEL " + str(current_level)
	lbl_center_top.position = Vector2(0, C.GAME_HEIGHT / 2.0 - 150)
	lbl_center_mid.visible = true
	lbl_center_mid.text = "COMPLETED"
	lbl_center_mid.position = Vector2(0, C.GAME_HEIGHT / 2.0 - 125)
	lbl_center_bottom.visible = true
	var accuracy := 0.0
	if shoot_count > 0:
		accuracy = (100.0 / shoot_count) * kill_count
	lbl_center_bottom.text = "ENEMYS KILLED: " + str(kill_count) + "\nACCURACY: " + str(snappedf(accuracy, 0.01))
	lbl_center_bottom.position = Vector2(0, C.GAME_HEIGHT / 2.0 - 50)
	lbl_press_enter.visible = true
	lbl_press_enter.text = "PRESS ENTER"
	lbl_copyr.visible = false

func _game_over_screen() -> void:
	current_level = 1
	_hide_action_hud()
	lbl_center_top.visible = false
	lbl_center_mid.visible = true
	lbl_center_mid.text = "GAME OVER"
	lbl_center_mid.position = Vector2(0, C.GAME_HEIGHT / 2.0 - 10)
	lbl_center_bottom.visible = false
	lbl_press_enter.visible = false
	lbl_copyr.visible = false

# -------------------------
# Hero / player shots
# -------------------------

func _draw_hero() -> void:
	var move_y := 0.0
	hero.rotation_degrees = 0.0
	hero.scale = Vector2.ONE

	if key_up:
		move_y = 0.0 if C.top_limit(hero.position) else -C.PLAYER_SPEED
	if key_down:
		move_y = 0.0 if C.bottom_limit(hero.position, hero_size) else C.PLAYER_SPEED

	var move_x := 0.0
	if key_right:
		move_x = 0.0 if C.right_limit(hero.position, hero_size) else C.PLAYER_SPEED
	if key_left:
		move_x = 0.0 if C.left_limit(hero.position) else -C.PLAYER_SPEED

	if key_up and key_right:
		hero.rotation_degrees = 5.0
		hero.scale.x = 0.92
	elif key_up and key_left:
		hero.rotation_degrees = -5.0
		hero.scale.x = 0.92

	hero.position += Vector2(move_x, move_y)
	hero.frame = hero_frame
	hero_frame = (hero_frame + 1) % HERO_FRAME_TOTAL

	if hero_hit:
		if lives > 0:
			lives -= 1
			_spawn_explosion(hero.position, hero_size)
			snd_explosion1.play()
		hero_hit = false
		hero.visible = false
	else:
		hero.visible = true

func _draw_shoots() -> void:
	if shoot_pressed and hero.visible and not game_over:
		var spawn_pos := Vector2(hero.position.x + hero_size.x / 3.0, hero.position.y)
		var node := _make_sprite(tex_shoot, 1, 2, spawn_pos, 20)
		player_shots_node.add_child(node)
		shoots.append({
			"x": spawn_pos.x,
			"y": spawn_pos.y,
			"w": float(C.BLOCK_UNITY),
			"h": float(C.BLOCK_UNITY),
			"hit": false,
			"frame": 0,
			"total_frames": 2,
			"node": node,
		})
		snd_shoot.play()
		shoot_pressed = false
		shoot_count += 1
	elif shoot_pressed:
		# consume press if we can't shoot (dead/over) to avoid stuck fire
		shoot_pressed = false

	for i in range(shoots.size() - 1, -1, -1):
		var s = shoots[i]
		if s.hit:
			_free_shot(i)
			continue
		s.y = float(s.y) - C.SHOOT_SPEED
		if float(s.y) < 0.0:
			_free_shot(i)
			continue
		s.frame = (int(s.frame) + 1) % int(s.total_frames)
		var node: Sprite2D = s.node
		node.frame = s.frame
		node.position = Vector2(float(s.x), float(s.y))

func _free_shot(index: int) -> void:
	var s = shoots[index]
	var node = s.get("node")
	if is_instance_valid(node):
		node.queue_free()
	shoots.remove_at(index)

func _make_sprite(tex: Texture2D, hframes: int, vframes: int, pos: Vector2, z: int) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.centered = false
	sp.hframes = hframes
	sp.vframes = vframes
	sp.frame = 0
	sp.position = pos
	sp.z_index = z
	return sp

# -------------------------
# Background
# -------------------------

func _draw_stars(speed: float) -> void:
	if add_star_line:
		star_lines.append(_new_star_line())
		add_star_line = false
	if star_lines.size() == 8:
		star_lines.pop_front()

	# compute visible stars and move pooled nodes (no per-tick allocations)
	var needed := 0
	for line in star_lines:
		var blocks: String = line.blocks
		for i in range(blocks.length()):
			if blocks[i] != " ":
				needed += 1
	_ensure_star_pool(needed)

	var idx := 0
	for line in star_lines:
		line.y = float(line.y) + speed
		add_star_line = (C.GAME_HEIGHT / 6.0 - float(line.y)) < 3.0
		var blocks: String = line.blocks
		for i in range(blocks.length()):
			var ch := blocks[i]
			if ch == " ":
				continue
			var star: Sprite2D = star_pool[idx]
			star.position = Vector2(i * C.BLOCK_UNITY, float(line.y) - (int(ch) * 10))
			star.visible = true
			idx += 1
	# hide unused pool items
	for j in range(idx, star_pool.size()):
		star_pool[j].visible = false

func _new_star_line() -> Dictionary:
	var blocks := ""
	for i in range(int(C.GAME_WIDTH / float(C.BLOCK_UNITY))):
		var block := " "
		if C.randi_limit(10) == 1:
			block = str(C.randi_limit(8) + 1)
		blocks = blocks + block
	return {"blocks": blocks, "y": 0.0}

func _draw_planet(speed: float) -> void:
	jupiter.visible = true
	jupiter.position.y += speed

# -------------------------
# Enemies
# -------------------------

func _enemy_path(enemy_type: String, path_name: String, ctx: Dictionary) -> Array[Vector3]:
	# prefer explicit path, fallback to enemy def default
	var name := path_name
	if name == "" and enemy_tex_cache.has(enemy_type):
		name = String(enemy_tex_cache[enemy_type].path)
	return P.build_path(name, ctx)

func _load_level_enemys() -> void:
	var key := L.time_key(global_time)
	var list = spawn_index.get(key, null)
	if list == null:
		return
	for enemy in list:
		if bool(enemy.spawned):
			continue
		var etype := String(enemy.type)
		var def: Dictionary = enemy_tex_cache.get(etype, enemy_tex_cache["topDownRandom"])
		var ctx := {
			"x": float(enemy.x),
			"y": float(enemy.y),
			"w": float(enemy.w),
			"h": float(enemy.h),
			"s": float(enemy.get("s", def.speed)),
			"type": etype,
		}
		var path_points := _enemy_path(etype, String(enemy.get("path", "")), ctx)
		var node := _make_sprite(def.tex, 1, int(def.frames), Vector2(ctx.x, ctx.y), 20)
		enemies_node.add_child(node)
		enemys.append({
			"type": etype,
			"x": ctx.x,
			"y": ctx.y,
			"w": float(enemy.w),
			"h": float(enemy.h),
			"r": 0.0,
			"path": path_points,
			"path_index": 0,
			"hit": false,
			"hits": 0,
			"hp": int(enemy.get("hp", def.hp)),
			"loops": int(enemy.loops),
			"current_loop": 0,
			"frame": 0,
			"total_frames": int(def.frames),
			"shoot": bool(def.get("shoot", false)),
			"shoot_every_x": int(def.get("shoot_every_x", 14)),
			"last_shot_x": -999999,
			"node": node,
		})
		enemy.spawned = true

func _draw_enemys() -> void:
	_load_level_enemys()

	for i in range(enemys.size() - 1, -1, -1):
		var e = enemys[i]
		var path: Array = e.path
		if int(e.path_index) >= path.size():
			_free_enemy(i)
			continue

		var pos: Vector3 = path[int(e.path_index)]
		e.x = pos.x
		e.y = pos.y
		e.r = pos.z

		if bool(e.hit):
			e.hit = false
			e.hits = int(e.hits) + 1
			if int(e.hits) >= int(e.hp):
				_spawn_explosion(Vector2(e.x, e.y), Vector2(e.w, e.h))
				snd_explosion2.play()
				_free_enemy(i)
				continue
			# hit but alive: keep moving this tick (faithful)

		# loop/bounds check (legacy)
		if float(e.x) + C.BLOCK_UNITY * 4 <= 0 or float(e.x) >= C.GAME_WIDTH or float(e.y) >= C.GAME_HEIGHT - C.BLOCK_UNITY:
			e.current_loop = int(e.current_loop) + 1

		if int(e.current_loop) < int(e.loops):
			_update_enemy_node(e)
			if bool(e.get("shoot", false)):
				var xi := int(round(float(e.x)))
				var every := maxi(1, int(e.get("shoot_every_x", 14)))
				if xi % every == 0:
					if xi != int(e.get("last_shot_x", -999999)):
						_spawn_enemy_shoot(e)
						e.last_shot_x = xi
				else:
					e.last_shot_x = -999999
		else:
			_free_enemy(i)
			continue

		e.path_index = int(e.path_index) + 1
		if int(e.path_index) >= path.size():
			if int(e.current_loop) < int(e.loops):
				e.path_index = 0
			else:
				_free_enemy(i)

func _free_enemy(index: int) -> void:
	var e = enemys[index]
	var node = e.get("node")
	if is_instance_valid(node):
		node.queue_free()
	enemys.remove_at(index)

func _update_enemy_node(e: Dictionary) -> void:
	var node: Sprite2D = e.node
	node.position = Vector2(float(e.x), float(e.y))
	var r = e.r
	node.rotation_degrees = 0.0 if (typeof(r) == TYPE_FLOAT and is_nan(r)) else float(r)
	e.frame = (int(e.frame) + 1) % max(1, int(e.total_frames))
	node.frame = int(e.frame)
	node.visible = true

# -------------------------
# Enemy shots / explosions
# -------------------------

func _spawn_enemy_shoot(enemy: Dictionary) -> void:
	var origin := Vector2(float(enemy.x) + float(enemy.w) / 2.0, float(enemy.y) + float(enemy.h))
	var target := Vector2(hero.position.x, hero.position.y)
	var path: Array[Vector3] = P.path_linear({"x": origin.x, "y": origin.y}, {"x": target.x, "y": target.y}, C.ENEMY_SHOOT_SPEED)
	var node := _make_sprite(tex_shoot2, 1, 2, origin, 20)
	enemy_shots_node.add_child(node)
	enemy_shoots.append({
		"x": origin.x,
		"y": origin.y,
		"w": float(C.BLOCK_UNITY),
		"h": float(C.BLOCK_UNITY),
		"frame": 0,
		"total_frames": 2,
		"path": path,
		"path_index": 0,
		"hit": false,
		"node": node,
	})

func _draw_enemy_shoots() -> void:
	for i in range(enemy_shoots.size() - 1, -1, -1):
		var s = enemy_shoots[i]
		var path: Array = s.path
		if bool(s.hit) or int(s.path_index) >= path.size():
			_free_enemy_shot(i)
			continue
		var pos: Vector3 = path[int(s.path_index)]
		s.x = pos.x
		s.y = pos.y
		s.frame = (int(s.frame) + 1) % int(s.total_frames)
		var node: Sprite2D = s.node
		node.frame = int(s.frame)
		node.position = Vector2(float(s.x), float(s.y))
		s.path_index = int(s.path_index) + 1
		if bool(s.hit) or int(s.path_index) >= path.size():
			_free_enemy_shot(i)

func _free_enemy_shot(index: int) -> void:
	var s = enemy_shoots[index]
	var node = s.get("node")
	if is_instance_valid(node):
		node.queue_free()
	enemy_shoots.remove_at(index)

func _spawn_explosion(pos: Vector2, size: Vector2) -> void:
	var node := _make_sprite(tex_explosion, 1, 5, pos, 30)
	node.scale = Vector2(size.x / 40.0, size.y / 40.0)
	explosions_node.add_child(node)
	explosions.append({
		"node": node,
		"frame": 0,
		"total_frames": 5,
		"loops": 1,
		"current_loop": 0,
	})

func _draw_explosions() -> void:
	for i in range(explosions.size() - 1, -1, -1):
		var ex = explosions[i]
		if int(ex.current_loop) < int(ex.loops):
			if int(ex.frame) == int(ex.total_frames) - 1:
				ex.current_loop = int(ex.current_loop) + 1
			ex.frame = (int(ex.frame) + 1) % int(ex.total_frames)
			var node: Sprite2D = ex.node
			node.frame = int(ex.frame)
		else:
			var node = ex.get("node")
			if is_instance_valid(node):
				node.queue_free()
			explosions.remove_at(i)

# -------------------------
# Collisions
# -------------------------

func _check_collisions() -> void:
	# Enemy vs player shots
	for e in enemys:
		if bool(e.hit):
			continue
		var epos := Vector2(float(e.x), float(e.y))
		var esize := Vector2(float(e.w), float(e.h))
		for s in shoots:
			if s.hit:
				continue
			if C.rects_collide(epos, esize, Vector2(float(s.x), float(s.y)), Vector2(float(s.w), float(s.h))):
				kill_count += 1
				e.hit = true
				s.hit = true
				break
		# Enemy vs hero
		if not bool(e.hit) and not hero_hit and hero.visible and not game_over:
			if C.rects_collide(epos, esize, hero.position, hero_size):
				hero_hit = true
				e.hit = true

	# Enemy shots vs hero
	if hero_hit or not hero.visible or game_over:
		return
	for s in enemy_shoots:
		if s.hit:
			continue
		if C.rects_collide(Vector2(float(s.x), float(s.y)), Vector2(float(s.w), float(s.h)), hero.position, hero_size):
			hero_hit = true
			s.hit = true
			return
