extends Node2D

const C = preload("res://scripts/config.gd")
const P = preload("res://scripts/paths.gd")
const L = preload("res://scripts/levels.gd")
const E = preload("res://scripts/enemy_defs.gd")
const PW = preload("res://scripts/powerup_defs.gd")
const HT = preload("res://scripts/hit_tint.gd")
const MAP = preload("res://scripts/map_defs.gd")

@onready var playfield_node: Node2D = $Background/Playfield
@onready var stars_node: Node2D = $Background/Playfield/Stars
@onready var jupiter: Sprite2D = $Background/Playfield/Jupiter
@onready var terrain: Sprite2D = $Background/Playfield/Terrain
@onready var hero: AnimatedSprite2D = $World/Hero
@onready var enemies_node: Node2D = $World/Enemies
@onready var powerups_node: Node2D = $World/Powerups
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
@onready var lbl_game_name: AnimatedSprite2D = $HUD/GameName
@onready var options_button: Button = $HUD/OptionsButton
@onready var options_panel: Panel = $HUD/OptionsPanel
@onready var music_button: Button = $HUD/OptionsPanel/VBox/MusicButton
@onready var fx_button: Button = $HUD/OptionsPanel/VBox/FxButton
@onready var back_button: Button = $HUD/OptionsPanel/VBox/BackButton

@onready var tick_timer: Timer = $TickTimer
@onready var time_timer: Timer = $TimeTimer

var global_time: float = 0.0
var mark_time: float = 0.0

var screen_name: String = "title"
var pause: bool = false
var game_over: bool = false
var set_new_game: bool = false
var options_open: bool = false

var current_level: int = 1
var level: Dictionary = {}
var spawn_index: Dictionary = {}
var lives: int = 1
var kill_count: int = 0
var shoot_count: int = 0

var shoots: Array = []
var enemys: Array = []
var enemy_shoots: Array = []
var powerups: Array = []

var star_lines: Array = []
var star_pool: Array[Sprite2D] = []
var star_scroll_accum: float = 0.0

var hero_hit: bool = false
const HERO_FRAME_TOTAL: int = 6
var hero_size: Vector2 = Vector2(C.HERO_W, C.HERO_H)

# Hero powerup stats (global for the session/game)
var hero_power := 0
var hero_energy := 0
var hero_speed := 0.0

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
var sf_hero: SpriteFrames
var sf_shoot: SpriteFrames
var sf_shoot2: SpriteFrames
var sf_explosion: SpriteFrames
var sf_title: SpriteFrames
var enemy_tex_cache: Dictionary = {} # type -> {sprite_frames, w, h, hp, speed, shoot, path}
var powerup_tex_cache: Dictionary = {} # type -> {sprite_frames, w, h}
var wave_powerups: Dictionary = {} # wave_id -> {remaining:int, total:int, powerup:String, dropped:bool}
var snake_groups: Dictionary = {} # group_id -> {trail:Array, head_dist:float, spacing:float, members:Array}
var terrain_speed_px := 0.0
var terrain_active := false

func _ready() -> void:
	randomize()
	_load_assets()
	_setup_visuals()
	_reset_stars()
	options_button.pressed.connect(_on_options_button_pressed)
	music_button.pressed.connect(_on_music_button_pressed)
	fx_button.pressed.connect(_on_fx_button_pressed)
	back_button.pressed.connect(_on_back_button_pressed)
	_show_title()
	tick_timer.wait_time = C.GAME_SPEED
	tick_timer.timeout.connect(_on_tick)
	time_timer.wait_time = 0.5
	time_timer.timeout.connect(_on_time_tick)
	tick_timer.start()
	time_timer.start()

func _process(delta: float) -> void:
	if pause:
		return
	if screen_name in ["title", "levelStart", "action"]:
		_update_stars(delta)
	if screen_name == "action":
		_update_planet(delta)
		_update_terrain(delta)
		_update_enemy_shots(delta)
		_update_enemies(delta)
		_update_powerups(delta)
		if not game_over:
			_update_player_shots(delta)
			_update_hero(delta)

func _load_assets() -> void:
	tex_star = load("res://assets/images/star.png")
	tex_shoot = load("res://assets/images/shoot.png")
	tex_shoot2 = load("res://assets/images/shoot2.png")
	tex_explosion = load("res://assets/images/explosion1.png")
	tex_hero = load("res://assets/images/shipHero.png")
	tex_jupiter = load("res://assets/images/jupiter.png")
	tex_title = load("res://assets/images/gamename.png")
	font_arcade = load("res://assets/fonts/arcadeClassic.ttf")
	# Build shared sprite-frame animations once
	sf_hero = _make_sprite_frames(tex_hero, HERO_FRAME_TOTAL)
	sf_shoot = _make_sprite_frames(tex_shoot, 2)
	sf_shoot2 = _make_sprite_frames(tex_shoot2, 2)
	sf_explosion = _make_sprite_frames(tex_explosion, 5, -1.0, false)
	sf_title = _make_sprite_frames(tex_title, 3)

	# Cache enemy sprite frames/defs once
	var defs := E.defs()
	for t in defs.keys():
		var d: Dictionary = defs[t]
		var routines_val = d.get("routines", d.get("rutines", d.get("routine", [])))
		enemy_tex_cache[t] = {
			"class": String(d.get("class", "creep")),
			"sprite_frames": _make_sprite_frames(load(E.texture_path(d)), int(d.frames), float(d.get("anim_fps", C.ANIM_FPS))),
			"w": int(d.w),
			"h": int(d.h),
			"hp": int(d.get("hp", 1)),
			"speed": float(d.get("speed", C.ENEMY_SPEED)),
			"shoot": d.get("shoot", ""),
			"shoot_every": float(d.get("shoot_every", 1.0)),
			"path": String(d.get("path", "")),
			"rotation_mode": String(d.get("rotation_mode", "")),
			"routines": routines_val if typeof(routines_val) == TYPE_ARRAY else [],
		}

	# Cache powerup sprite frames/defs once
	var pdefs := PW.defs()
	for t in pdefs.keys():
		var d: Dictionary = pdefs[t]
		powerup_tex_cache[t] = {
			"sprite_frames": _make_sprite_frames(load(PW.texture_path(d)), int(d.frames), float(d.get("anim_fps", C.ANIM_FPS))),
			"w": int(d.get("w", C.ENEMY_SIZE)),
			"h": int(d.get("h", C.ENEMY_SIZE)),
			"speed": float(d.get("speed", C.POWERUP_SPEED)),
			"type": t,
		}

func _setup_visuals() -> void:
	# Playfield is a centered square world inside a 1280x720 view.
	playfield_node.position = Vector2(C.PLAY_X, C.PLAY_Y)
	($World as Node2D).position = Vector2(C.PLAY_X, C.PLAY_Y)
	# Side curtains mask off-playfield objects (art plates can replace these later).
	var left_panel := get_node_or_null("SidePanels/LeftPanel") as ColorRect
	var right_panel := get_node_or_null("SidePanels/RightPanel") as ColorRect
	if left_panel:
		left_panel.position = Vector2.ZERO
		left_panel.size = Vector2(C.PLAY_X, C.VIEW_H)
	if right_panel:
		right_panel.position = Vector2(C.PLAY_X + C.PLAY_W, 0)
		right_panel.size = Vector2(C.VIEW_W - (C.PLAY_X + C.PLAY_W), C.VIEW_H)

	hero.sprite_frames = sf_hero
	hero.centered = false
	hero.z_index = 20
	hero.visible = false
	hero.play(&"move")

	jupiter.texture = tex_jupiter
	jupiter.centered = false
	jupiter.position = Vector2(C.PLAY_W / 3.0, -C.PLAY_H)
	jupiter.z_index = 1
	jupiter.visible = false

	lbl_game_name.sprite_frames = sf_title
	lbl_game_name.centered = false
	lbl_game_name.position = Vector2(C.PLAY_X + (C.PLAY_W / 2.0) - 150, C.PLAY_H / 4.0)
	lbl_game_name.visible = false
	lbl_game_name.play(&"move")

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
	lbl_kills.position = Vector2(C.PLAY_X + (C.PLAY_W / 2.0) - 50, C.HUD_MARGIN)
	lbl_kills.size = Vector2(100, 24)
	lbl_kill_count.position = Vector2(C.PLAY_X + (C.PLAY_W / 2.0) - 50, C.HUD_MARGIN + C.HUD_LINE_H)
	lbl_kill_count.size = Vector2(100, 24)
	lbl_level.position = Vector2(C.PLAY_X + (C.PLAY_W / 10.0) - 50, C.HUD_MARGIN)
	lbl_level.size = Vector2(120, 24)
	lbl_lives.position = Vector2(C.PLAY_X + C.PLAY_W - 110, C.HUD_MARGIN)
	lbl_lives.size = Vector2(100, 24)

	lbl_center_top.position = Vector2(C.PLAY_X, C.PLAY_H / 2.0 - 150)
	lbl_center_top.size = Vector2(C.PLAY_W, 30)
	lbl_center_mid.position = Vector2(C.PLAY_X, C.PLAY_H / 2.0 - 50)
	lbl_center_mid.size = Vector2(C.PLAY_W, 30)
	lbl_center_bottom.position = Vector2(0, C.PLAY_H / 2.0 - 25)
	lbl_center_bottom.size = Vector2(C.PLAY_W, 40)
	lbl_press_enter.position = Vector2(0, C.PLAY_H / 2.0)
	lbl_press_enter.size = Vector2(C.PLAY_W, 30)
	lbl_copyr.position = Vector2(0, C.PLAY_H - (C.PLAY_H / 10.0))
	lbl_copyr.size = Vector2(C.PLAY_W, 20)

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
	star_scroll_accum = 0.0
	# Pool star sprites (reused each frame)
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
	_clear_nodes(powerups_node)
	_clear_nodes(player_shots_node)
	_clear_nodes(enemy_shots_node)
	_clear_nodes(explosions_node)
	shoots.clear()
	enemys.clear()
	enemy_shoots.clear()
	powerups.clear()
	wave_powerups.clear()
	snake_groups.clear()
	_clear_terrain()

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
	key_left = false
	key_right = false
	key_up = false
	key_down = false
	shoot_pressed = false
	hero_power = 0
	hero_energy = 0
	hero_speed = 0.0
	_clear_world()
	level = L.level_config(current_level)
	spawn_index = L.build_spawn_index(level)
	hero.position = Vector2(C.PLAY_W / 2.0 - C.HERO_W / 2.0, C.PLAY_H - C.PLAY_H / 5.0)
	if audio_manager:
		audio_manager.play_level_music(String(level.get("music", "")))
	hero.position = Vector2(C.PLAY_W / 2.0 - C.BLOCK_UNITY / 2.0, C.PLAY_H - C.PLAY_H / 5.0)
	hero.rotation_degrees = 0
	hero.scale = Vector2.ONE
	hero.visible = true
	hero.frame = 0
	hero.play(&"move")
	jupiter.position = Vector2(C.PLAY_W / 3.0, -C.PLAY_H)
	jupiter.visible = true
	_setup_terrain()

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
	lbl_copyr.text = "lone"
	options_button.visible = true
	_close_options()
	_hide_action_hud()
	_hide_center_texts()
	if audio_manager:
		audio_manager.stop_bgm()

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
			if options_open:
				return
			screen_name = "levelStart"
			mark_time = global_time
			set_new_game = true
		"action":
			pause = not pause
			_set_anim_paused(pause)
			if audio_manager:
				audio_manager.play_start()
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
	pass

func _level_start_screen() -> void:
	if set_new_game:
		_new_game()
	lbl_game_name.visible = false
	lbl_press_enter.visible = false
	lbl_copyr.visible = false
	options_button.visible = false
	options_panel.visible = false
	_hide_action_hud()
	lbl_center_top.visible = true
	lbl_center_top.text = "LEVEL " + str(current_level)
	lbl_center_top.position = Vector2(C.PLAY_X, C.PLAY_H / 2.0 - 150)
	lbl_center_mid.visible = true
	lbl_center_mid.text = "GET READY!"
	lbl_center_mid.position = Vector2(C.PLAY_X, C.PLAY_H / 2.0 - 50)
	lbl_center_bottom.visible = false

	if is_equal_approx(global_time - mark_time, 3.0):
		screen_name = "action"
		mark_time = 0.0
		global_time = 0.0
		_hide_center_texts()
		_show_action_hud()

func _action_screen() -> void:
	_check_collisions()
	_check_powerup_collisions()
	_show_action_hud()
	_draw_enemy_shoots()
	_draw_enemys()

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
	lbl_center_top.position = Vector2(C.PLAY_X, C.PLAY_H / 2.0 - 150)
	lbl_center_mid.visible = true
	lbl_center_mid.text = "COMPLETED"
	lbl_center_mid.position = Vector2(C.PLAY_X, C.PLAY_H / 2.0 - 125)
	lbl_center_bottom.visible = true
	var accuracy := 0.0
	if shoot_count > 0:
		accuracy = (100.0 / shoot_count) * kill_count
	lbl_center_bottom.text = "ENEMYS KILLED: " + str(kill_count) + "\nACCURACY: " + str(snappedf(accuracy, 0.01))
	lbl_center_bottom.position = Vector2(C.PLAY_X, C.PLAY_H / 2.0 - 50)
	lbl_press_enter.visible = true
	lbl_press_enter.text = "PRESS ENTER"
	lbl_copyr.visible = false

func _game_over_screen() -> void:
	current_level = 1
	_hide_action_hud()
	lbl_center_top.visible = false
	lbl_center_mid.visible = true
	lbl_center_mid.text = "GAME OVER"
	lbl_center_mid.position = Vector2(C.PLAY_X, C.PLAY_H / 2.0 - 10)
	lbl_center_bottom.visible = false
	lbl_press_enter.visible = false
	lbl_copyr.visible = false
	options_button.visible = false
	if audio_manager:
		audio_manager.stop_bgm()

# -------------------------
# Hero / player shots
# -------------------------

func _hero_speed_px() -> float:
	return C.PLAYER_SPEED_PX * (1.0 + hero_speed)

func _update_hero(delta: float) -> void:
	if game_over or not hero.visible:
		return

	hero.rotation_degrees = 0.0
	hero.scale = Vector2.ONE

	var speed_px := _hero_speed_px()
	var move_y := 0.0
	if key_up:
		move_y = 0.0 if C.top_limit(hero.position) else -speed_px * delta
	if key_down:
		move_y = 0.0 if C.bottom_limit(hero.position, hero_size) else speed_px * delta

	var move_x := 0.0
	if key_right:
		move_x = 0.0 if C.right_limit(hero.position, hero_size) else speed_px * delta
	if key_left:
		move_x = 0.0 if C.left_limit(hero.position) else -speed_px * delta

	if key_up and key_right:
		hero.rotation_degrees = 5.0
		hero.scale.x = 0.92
	elif key_up and key_left:
		hero.rotation_degrees = -5.0
		hero.scale.x = 0.92

	hero.position += Vector2(move_x, move_y)

func _draw_hero() -> void:
	if hero_hit:
		if lives > 0:
			lives -= 1
			_spawn_explosion(hero.position, hero_size)
			if audio_manager:
				audio_manager.play_explosion1()
		hero_hit = false
		hero.visible = false
	else:
		hero.visible = true

func _spawn_player_shot(spawn_pos: Vector2) -> void:
	var node := _make_animated(sf_shoot, spawn_pos, 20)
	player_shots_node.add_child(node)
	shoots.append({
		"x": spawn_pos.x,
		"y": spawn_pos.y,
		"w": C.SHOT_SIZE,
		"h": C.SHOT_SIZE,
		"hit": false,
		"node": node,
	})

func _draw_shoots() -> void:
	if shoot_pressed and hero.visible and not game_over:
		var shot_w := C.SHOT_SIZE
		var base_x := hero.position.x + hero_size.x / 3.0
		var y := hero.position.y
		var shot_count := 1 + maxi(0, hero_power)
		# power 0: [base]. power 1: [base - shot_w, base + shot_w] (full shot-width offset).
		var start_x := base_x - shot_w * float(shot_count - 1)
		for i in range(shot_count):
			_spawn_player_shot(Vector2(start_x + shot_w * 2.0 * float(i), y))
		if audio_manager:
			audio_manager.play_shoot()
		shoot_pressed = false
		shoot_count += 1
	elif shoot_pressed:
		# consume press if we can't shoot (dead/over) to avoid stuck fire
		shoot_pressed = false

	for i in range(shoots.size() - 1, -1, -1):
		var s = shoots[i]
		if s.hit:
			_free_shot(i)

func _update_player_shots(delta: float) -> void:
	for i in range(shoots.size() - 1, -1, -1):
		var s = shoots[i]
		if bool(s.hit):
			continue
		s.y = float(s.y) - C.SHOOT_SPEED_PX * delta
		if float(s.y) < 0.0:
			_free_shot(i)
			continue
		var node: AnimatedSprite2D = s.node
		node.position = Vector2(float(s.x), float(s.y))

func _free_shot(index: int) -> void:
	var s = shoots[index]
	var node = s.get("node")
	if is_instance_valid(node):
		node.queue_free()
	shoots.remove_at(index)

func _make_sprite_frames(tex: Texture2D, frames: int, fps: float = -1.0, loop: bool = true) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	sf.add_animation(&"move")
	sf.set_animation_speed(&"move", C.ANIM_FPS if fps <= 0.0 else fps)
	sf.set_animation_loop(&"move", loop)
	var n := maxi(1, frames)
	if tex.get_height() % n != 0:
		push_warning("Spr  ite strip %s height %d not divisible by %d frames" % [tex.resource_path, tex.get_height(), n])
	var fh := float(tex.get_height()) / float(n)
	for i in range(n):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(0.0, float(i) * fh, float(tex.get_width()), fh)
		sf.add_frame(&"move", at)
	return sf

func _make_animated(frames: SpriteFrames, pos: Vector2, z: int, size: Vector2 = Vector2.ZERO) -> AnimatedSprite2D:
	var a := AnimatedSprite2D.new()
	a.sprite_frames = frames
	if size != Vector2.ZERO:
		a.centered = true
		a.position = pos + size / 2.0
	else:
		a.centered = false
		a.position = pos
	a.z_index = z
	a.play(&"move")
	return a

func _set_anim_paused(p: bool) -> void:
	var s := 0.0 if p else 1.0
	for n in find_children("*", "AnimatedSprite2D", true, false):
		(n as AnimatedSprite2D).speed_scale = s

# -------------------------
# Background
# -------------------------

func _update_stars(delta: float) -> void:
	var speed := C.STAR_SPEED_SLOW if screen_name == "title" else C.STAR_SPEED_FAST
	var amount := speed * delta
	star_scroll_accum += amount

	for line in star_lines:
		line.y = float(line.y) + amount

	# Spawn new rows so vertical spacing stays even while scrolling.
	while star_scroll_accum >= C.STAR_LINE_SPACING:
		star_scroll_accum -= C.STAR_LINE_SPACING
		var min_y := float(star_lines[0].y) if not star_lines.is_empty() else 0.0
		for line in star_lines:
			min_y = minf(min_y, float(line.y))
		var new_line := _new_star_line()
		new_line.y = min_y - C.STAR_LINE_SPACING
		star_lines.append(new_line)

	# Drop rows once they are fully past the bottom edge.
	for i in range(star_lines.size() - 1, -1, -1):
		if float(star_lines[i].y) > C.PLAY_H + C.STAR_MAX_OFFSET:
			star_lines.remove_at(i)

	_place_stars()

func _place_stars() -> void:
	# Count visible stars and place pooled nodes at sub-pixel positions.
	var needed := 0
	for line in star_lines:
		var blocks: String = line.blocks
		for i in range(blocks.length()):
			if blocks[i] != " ":
				needed += 1
	_ensure_star_pool(needed)

	var idx := 0
	for line in star_lines:
		var blocks: String = line.blocks
		for i in range(blocks.length()):
			var ch := blocks[i]
			if ch == " ":
				continue
			var star: Sprite2D = star_pool[idx]
			star.position = Vector2(i * C.STAR_CELL_W, float(line.y) - (int(ch) * C.STAR_DEPTH_STEP))
			star.visible = true
			idx += 1
	# hide unused pool items
	for j in range(idx, star_pool.size()):
		star_pool[j].visible = false

func _new_star_line() -> Dictionary:
	var blocks := ""
	for i in range(int(C.PLAY_W / C.STAR_CELL_W)):
		var block := " "
		if C.randi_limit(10) == 1:
			block = str(C.randi_limit(8) + 1)
		blocks = blocks + block
	return {"blocks": blocks, "y": 0.0}

func _update_planet(delta: float) -> void:
	jupiter.visible = true
	jupiter.position.y += C.JUPITER_SPEED_PX * delta

func _clear_terrain() -> void:
	terrain.texture = null
	terrain.position = Vector2.ZERO
	terrain.visible = false
	terrain_speed_px = 0.0
	terrain_active = false

func _setup_terrain() -> void:
	_clear_terrain()
	var map_data := MAP.build_texture(str(current_level))
	if map_data.is_empty():
		return
	var tex: Texture2D = map_data.get("texture", null)
	if tex == null:
		return
	terrain.texture = tex
	terrain_speed_px = float(map_data.get("speed_px", 80.0))
	var map_h := float((map_data.get("size", Vector2.ZERO) as Vector2).y)
	terrain.position = Vector2(0.0, -map_h + C.PLAY_H)
	terrain.visible = true
	terrain_active = true

func _update_terrain(delta: float) -> void:
	if not terrain_active or not terrain.visible:
		return
	terrain.position.y += terrain_speed_px * delta

# -------------------------
# Enemies
# -------------------------

func _enemy_path(enemy_type: String, path_name: String, ctx: Dictionary) -> Array[Vector3]:
	# prefer explicit path, fallback to enemy def default
	var name := path_name
	if name == "" and enemy_tex_cache.has(enemy_type):
		name = String(enemy_tex_cache[enemy_type].get("path", ""))
	if name == "":
		return []
	var points: Array[Vector3] = P.build_path(name, ctx)
	var def: Dictionary = enemy_tex_cache.get(enemy_type, {})
	if String(def.get("rotation_mode", "")) == "movement":
		points = P.apply_movement_rotations(points)
	return points

func _snake_group(group_id: String) -> Dictionary:
	if not snake_groups.has(group_id):
		snake_groups[group_id] = {
			"trail": [], # Array[Vector4(x,y,r,d)]
			"head_dist": 0.0,
			"spacing": float(C.ENEMY_SIZE),
			"members": [],
		}
	return snake_groups[group_id]

func _register_snake_member(e: Dictionary) -> void:
	var gid := String(e.get("group_id", ""))
	if gid == "":
		return
	var g := _snake_group(gid)
	g.spacing = maxf(1.0, float(e.get("group_spacing", g.get("spacing", C.ENEMY_SIZE))))
	(g.members as Array).append(e)
	if String(e.get("group_role", "")) == "head":
		g["head_ref"] = e
		var trail: Array = g.get("trail", [])
		if trail.is_empty():
			trail.append(Vector4(float(e.x) + float(e.w) / 2.0, float(e.y) + float(e.h) / 2.0, float(e.get("r", 0.0)), 0.0))
			g.trail = trail

func _prune_snake_group(g: Dictionary) -> void:
	var alive: Array = []
	for m in g.get("members", []):
		var e: Dictionary = m
		var node = e.get("node", null)
		if is_instance_valid(node) and not (node as Node).is_queued_for_deletion() and not bool(e.get("dying", false)):
			alive.append(e)
	g.members = alive

func _snake_trail_push(g: Dictionary, x: float, y: float, r: float) -> void:
	var trail: Array = g.get("trail", [])
	var d := float(g.get("head_dist", 0.0))
	if trail.is_empty():
		trail.append(Vector4(x, y, r, 0.0))
	else:
		var last: Vector4 = trail[trail.size() - 1]
		var prev := Vector2(last.x, last.y)
		var cur := Vector2(x, y)
		var seg := prev.distance_to(cur)
		if seg < 0.001:
			trail[trail.size() - 1] = Vector4(x, y, r, last.w)
			g.trail = trail
			return
		d += seg
		g.head_dist = d
		trail.append(Vector4(x, y, r, d))
	# prune trail to what bodies need
	var spacing := float(g.get("spacing", C.ENEMY_SIZE))
	var max_slot := 0
	for m in g.get("members", []):
		max_slot = maxi(max_slot, int((m as Dictionary).get("group_slot", 0)))
	var min_d: float = maxf(0.0, float(g.get("head_dist", 0.0)) - spacing * float(max_slot + 4))
	while trail.size() > 2 and float((trail[1] as Vector4).w) < min_d:
		trail.remove_at(0)
	g.trail = trail

func _snake_sample_trail(g: Dictionary, dist: float) -> Vector3:
	var trail: Array = g.get("trail", [])
	if trail.is_empty():
		return Vector3.ZERO
	if dist <= float((trail[0] as Vector4).w):
		var p0: Vector4 = trail[0]
		return Vector3(p0.x, p0.y, p0.z)
	for i in range(trail.size() - 1):
		var a: Vector4 = trail[i]
		var b: Vector4 = trail[i + 1]
		if dist <= float(b.w):
			var span := maxf(0.001, float(b.w) - float(a.w))
			var t := clampf((dist - float(a.w)) / span, 0.0, 1.0)
			var x := lerpf(a.x, b.x, t)
			var y := lerpf(a.y, b.y, t)
			var r := a.z
			if not is_nan(a.z) and not is_nan(b.z):
				r = rad_to_deg(lerp_angle(deg_to_rad(a.z), deg_to_rad(b.z), t))
			return Vector3(x, y, r)
	var p: Vector4 = trail[trail.size() - 1]
	return Vector3(p.x, p.y, p.z)

func _kill_snake_group(group_id: String) -> void:
	if group_id == "" or not snake_groups.has(group_id):
		return
	var g: Dictionary = snake_groups[group_id]
	var members: Array = (g.get("members", []) as Array).duplicate()
	snake_groups.erase(group_id)
	for m in members:
		var e: Dictionary = m
		if bool(e.get("dying", false)):
			continue
		var node = e.get("node", null)
		if not is_instance_valid(node):
			continue
		_start_boss_death(e)

func _remove_snake_group(group_id: String, destroyed: bool = false) -> void:
	if group_id == "" or not snake_groups.has(group_id):
		return
	snake_groups.erase(group_id)
	for i in range(enemys.size() - 1, -1, -1):
		if String(enemys[i].get("group_id", "")) == group_id:
			_free_enemy(i, destroyed)

func _register_wave_enemy(wave_id: int, wave_count: int, powerup_type: String) -> void:
	if not wave_powerups.has(wave_id):
		wave_powerups[wave_id] = {
			"remaining": maxi(1, wave_count),
			"total": maxi(1, wave_count),
			"powerup": powerup_type,
			"dropped": false,
		}

func _on_enemy_destroyed(e: Dictionary) -> void:
	var wid := int(e.get("wave_id", 0))
	if wid <= 0 or not wave_powerups.has(wid):
		return
	var w: Dictionary = wave_powerups[wid]
	if bool(w.get("dropped", false)):
		return
	w.remaining = maxi(0, int(w.get("remaining", 0)) - 1)
	if int(w.remaining) == 0:
		w.dropped = true
		_spawn_powerup(String(w.get("powerup", "")), Vector2(float(e.x), float(e.y)), Vector2(float(e.w), float(e.h)))

func _load_level_enemys() -> void:
	var key := L.time_key(global_time)
	var list = spawn_index.get(key, null)
	if list == null:
		return
	for enemy in list:
		if bool(enemy.spawned):
			continue
		var etype := String(enemy.type)
		var def: Dictionary = enemy_tex_cache.get(etype, enemy_tex_cache["enemy2"])
		var spawn_pos := Vector2(float(enemy.x), float(enemy.y))
		var forced_path := ""
		var target_arr: Array = enemy.get("target", [])
		var has_target := bool(enemy.get("has_target", false))
		var target_pos := Vector2.ZERO
		var enemy_class := String(def.get("class", "creep"))
		var routines_val = def.get("routines", [])
		var routines: Array = routines_val.duplicate(true) if typeof(routines_val) == TYPE_ARRAY else []
		var wave_path := String(enemy.get("path", ""))
		var def_path := String(def.get("path", ""))
		var entry_path_name := wave_path if wave_path != "" else def_path
		if has_target and target_arr.size() >= 2:
			target_pos = Vector2(float(target_arr[0]), float(target_arr[1]))
			if entry_path_name == "" or entry_path_name == "quiet":
				spawn_pos = target_pos
				forced_path = "quiet"
			elif not routines.has("quiet"):
				routines.append("quiet")
		var ctx := {
			"x": spawn_pos.x,
			"y": spawn_pos.y,
			"w": float(enemy.w),
			"h": float(enemy.h),
			"s": float(enemy.get("s", def.speed)),
			"type": etype,
			"target": [target_pos.x, target_pos.y],
			"has_target": has_target,
		}
		var has_routine_mode := (enemy_class == "boss" or routines.size() > 0) and forced_path == ""
		var path_points: Array[Vector3] = []
		var boss_phase := "path"
		var routine_idx := 0
		if has_routine_mode:
			var entry_path := entry_path_name
			if entry_path != "":
				path_points = _enemy_path(etype, entry_path, ctx)
				boss_phase = "entry"
			elif routines.size() > 0:
				boss_phase = "routine"
				routine_idx = 0
				path_points = _enemy_path(etype, String(routines[0]), ctx)
			else:
				boss_phase = "idle"
		else:
			var path_name := forced_path if forced_path != "" else entry_path_name
			path_points = _enemy_path(etype, path_name, ctx)
		var node := _make_animated(def.sprite_frames, spawn_pos, 20, Vector2(float(enemy.w), float(enemy.h)))
		var initial_r := 0.0
		if String(enemy.get("group_role", "")) == "head" and path_points.size() > 0 and not is_nan(path_points[0].z):
			initial_r = path_points[0].z
		node.rotation_degrees = initial_r
		enemies_node.add_child(node)
		var wid := int(enemy.get("wave_id", 0))
		if wid > 0 and String(enemy.get("powerup", "")) != "":
			_register_wave_enemy(wid, int(enemy.get("wave_count", 0)), String(enemy.get("powerup", "")))
		var edict := {
			"type": etype,
			"class": enemy_class,
			"routine_mode": has_routine_mode,
			"target": target_arr,
			"has_target": has_target,
			"x": spawn_pos.x,
			"y": spawn_pos.y,
			"w": float(enemy.w),
			"h": float(enemy.h),
			"r": initial_r,
			"path": path_points,
			"path_f": 0.0,
			"hit": false,
			"hits": 0,
			"hp": int(enemy.get("hp", def.hp)),
			"loops": int(enemy.loops),
			"current_loop": 0,
			"shoot": def.get("shoot", ""),
			"shoot_every": float(def.get("shoot_every", 1.0)),
			"shoot_cd": 0.0,
			"shot_idx": 0,
			"wave_id": wid,
			"routines": routines,
			"boss_phase": boss_phase,
			"routine_idx": routine_idx,
			"tint_t": 0.0,
			"tint_active": false,
			"tint_speed": 0.0,
			"node": node,
			"group_id": String(enemy.get("group_id", "")),
			"group_role": String(enemy.get("group_role", "")),
			"group_slot": int(enemy.get("group_slot", 0)),
			"group_spacing": float(enemy.get("group_spacing", C.ENEMY_SIZE)),
			"group_follow_dist": float(enemy.get("group_slot", 0)) * float(enemy.get("group_spacing", C.ENEMY_SIZE)),
		}
		enemys.append(edict)
		_register_snake_member(edict)
		enemy.spawned = true

func _compact_snake_after_body_death(group_id: String, removed_slot: int) -> void:
	if group_id == "" or not snake_groups.has(group_id):
		return
	var g: Dictionary = snake_groups[group_id]
	_prune_snake_group(g)
	for m in g.get("members", []):
		var e: Dictionary = m
		if String(e.get("group_role", "")) != "body":
			continue
		var slot := int(e.get("group_slot", 0))
		if slot > removed_slot:
			e.group_slot = slot - 1
	# keep group_follow_dist as-is for smooth catch-up; update loop eases it down

func _draw_enemys() -> void:
	_load_level_enemys()

	for i in range(enemys.size() - 1, -1, -1):
		var e = enemys[i]

		if bool(e.get("dying", false)):
			continue
		if bool(e.hit):
			e.hit = false
			e.hits = int(e.hits) + 1
			var hits_now := int(e.hits)
			var hp_now := int(e.hp)
			if HT.should_activate(hits_now, hp_now):
				e.tint_active = true
				e.tint_speed = HT.pulse_speed(hits_now, hp_now)
			if hits_now >= hp_now:
				var gid := String(e.get("group_id", ""))
				if gid != "" and String(e.get("group_role", "")) == "head":
					_kill_snake_group(gid)
					continue
				if gid != "" and String(e.get("group_role", "")) == "body":
					var slot := int(e.get("group_slot", 0))
					_spawn_explosion(Vector2(float(e.x), float(e.y)), Vector2(float(e.w), float(e.h)))
					if audio_manager:
						audio_manager.play_explosion2()
					_free_enemy(i, true)
					_compact_snake_after_body_death(gid, slot)
					continue
				if String(e.get("class", "creep")) == "boss":
					_start_boss_death(e)
				else:
					_spawn_explosion(Vector2(float(e.x), float(e.y)), Vector2(float(e.w), float(e.h)))
					if audio_manager:
						audio_manager.play_explosion2()
					_free_enemy(i, true)
				continue
			if String(e.get("class", "creep")) == "boss":
				_spawn_explosion(Vector2(float(e.x), float(e.y)), Vector2(float(e.w), float(e.h)))
				if audio_manager:
					audio_manager.play_explosion3()

		var shoot_def = e.get("shoot", "")
		var shoot_paths := _normalize_shoot_paths(shoot_def)
		if shoot_paths.size() > 0:
			var every_s := maxf(0.05, float(e.get("shoot_every", 1.0)))
			var cd := float(e.get("shoot_cd", 0.0)) - C.GAME_SPEED
			e.shoot_cd = cd
			if cd <= 0.0:
				e.shoot_cd = every_s
				var shot_idx := int(e.get("shot_idx", 0))
				_spawn_enemy_shoot(e, String(shoot_paths[shot_idx % shoot_paths.size()]))
				e.shot_idx = shot_idx + 1

func _update_enemies(delta: float) -> void:
	var step := delta / C.GAME_SPEED
	for i in range(enemys.size() - 1, -1, -1):
		var e = enemys[i]
		if bool(e.get("dying", false)):
			_update_boss_death(i, e, delta)
			continue
		if bool(e.get("tint_active", false)):
			e.tint_t = float(e.get("tint_t", 0.0)) + delta
			var speed := float(e.get("tint_speed", HT.PULSE_SPEED))
			HT.tick(e.node, float(e.tint_t), speed)
		var gid := String(e.get("group_id", ""))
		if gid != "" and String(e.get("group_role", "")) == "body":
			_update_snake_body(i, e, delta)
			continue
		if bool(e.get("routine_mode", false)):
			_update_boss_enemy(i, e, step)
			continue
		var path: Array = e.path
		if path.size() < 2:
			continue
		var last := float(path.size() - 1)
		var f := float(e.get("path_f", 0.0)) + step
		# Each full path traversal = 1 pass. "loops" = total passes (default 1).
		# Stationary paths (e.g. "quiet") loop in place instead of expiring.
		var completed := false
		while f >= last:
			if _path_is_stationary(path):
				f = fmod(f, maxf(last, 0.001))
				break
			f -= last
			e.current_loop = int(e.current_loop) + 1
			if int(e.current_loop) >= maxi(1, int(e.get("loops", 1))):
				_free_enemy(i)
				completed = true
				break
		if completed:
			continue
		e.path_f = f
		var pos := _sample_path(path, f)
		e.x = pos.x
		e.y = pos.y
		e.r = pos.z
		var node: AnimatedSprite2D = e.node
		node.position = Vector2(pos.x + float(e.w) / 2.0, pos.y + float(e.h) / 2.0)
		var r = pos.z
		node.rotation_degrees = 0.0 if (typeof(r) == TYPE_FLOAT and is_nan(r)) else float(r)
		node.visible = true
		if gid != "" and String(e.get("group_role", "")) == "head":
			_record_snake_head(e)

func _boss_ctx(e: Dictionary) -> Dictionary:
	return {
		"x": float(e.x),
		"y": float(e.y),
		"w": float(e.w),
		"h": float(e.h),
		"s": float(enemy_tex_cache.get(String(e.get("type", "")), {}).get("speed", C.ENEMY_SPEED)),
		"type": String(e.get("type", "")),
		"target": e.get("target", []),
		"has_target": bool(e.get("has_target", false)),
		"step_down": float(e.get("group_spacing", e.get("h", C.ENEMY_SIZE))),
		"dir": int(e.get("group_dir", 1)),
	}

func _start_boss_routine(e: Dictionary, idx: int) -> void:
	var routines: Array = e.get("routines", [])
	if routines.is_empty():
		e.boss_phase = "idle"
		e.path = []
		e.path_f = 0.0
		return
	var n := routines.size()
	for attempt in range(n):
		var i: int = (idx + attempt) % n
		var name := String(routines[i])
		var path_points: Array[Vector3] = _enemy_path(String(e.get("type", "")), name, _boss_ctx(e))
		if path_points.size() >= 2:
			e.routine_idx = i
			e.boss_phase = "routine"
			e.path_f = 0.0
			e.path = path_points
			return
	e.boss_phase = "idle"
	e.path = []
	e.path_f = 0.0

func _record_snake_head(e: Dictionary) -> void:
	var gid := String(e.get("group_id", ""))
	if gid == "":
		return
	var g := _snake_group(gid)
	_snake_trail_push(g, float(e.x) + float(e.w) / 2.0, float(e.y) + float(e.h) / 2.0, float(e.get("r", 0.0)))

func _update_snake_body(index: int, e: Dictionary, delta: float) -> void:
	var gid := String(e.get("group_id", ""))
	if gid == "" or not snake_groups.has(gid):
		return
	var g: Dictionary = snake_groups[gid]
	var trail: Array = g.get("trail", [])
	if trail.is_empty():
		return
	var spacing := maxf(1.0, float(g.get("spacing", C.ENEMY_SIZE)))
	var desired := spacing * float(e.get("group_slot", 0))
	var follow := float(e.get("group_follow_dist", desired))
	# smooth catch-up when a body segment is removed
	follow = lerpf(follow, desired, minf(1.0, delta * 6.0))
	e.group_follow_dist = follow
	var target_dist := maxf(0.0, float(g.get("head_dist", 0.0)) - follow)
	var pos := _snake_sample_trail(g, target_dist)
	e.x = pos.x - float(e.w) / 2.0
	e.y = pos.y - float(e.h) / 2.0
	e.r = pos.z
	var node: AnimatedSprite2D = e.node
	node.position = Vector2(pos.x, pos.y)
	var r = pos.z
	node.rotation_degrees = 0.0 if (typeof(r) == TYPE_FLOAT and is_nan(r)) else float(r)
	node.visible = true

func _update_boss_enemy(index: int, e: Dictionary, step: float) -> void:
	var node: AnimatedSprite2D = e.node
	var gid := String(e.get("group_id", ""))
	var path: Array = e.path
	if path.size() < 2:
		# no entry path / bad path: jump to routines or idle
		if gid != "" and String(e.get("group_role", "")) == "head" and String(e.get("boss_phase", "")) == "entry":
			_remove_snake_group(gid, false)
			return
		if String(e.get("boss_phase", "")) == "entry":
			_start_boss_routine(e, 0)
		elif String(e.get("boss_phase", "")) == "routine":
			_start_boss_routine(e, int(e.get("routine_idx", 0)) + 1)
		else:
			node.position = Vector2(float(e.x) + float(e.w) / 2.0, float(e.y) + float(e.h) / 2.0)
			node.visible = true
		return
	var last := float(path.size() - 1)
	var f := float(e.get("path_f", 0.0)) + step
	if f >= last:
		# snap to end of current path
		var end_pos: Vector3 = path[path.size() - 1]
		e.x = end_pos.x
		e.y = end_pos.y
		e.r = end_pos.z
		node.position = Vector2(end_pos.x + float(e.w) / 2.0, end_pos.y + float(e.h) / 2.0)
		var er = end_pos.z
		node.rotation_degrees = 0.0 if (typeof(er) == TYPE_FLOAT and is_nan(er)) else float(er)
		node.visible = true
		_record_snake_head(e)
		var phase := String(e.get("boss_phase", "entry"))
		if phase == "entry" and String(e.get("group_role", "")) == "head":
			_remove_snake_group(gid, false)
			return
		if phase == "entry":
			_start_boss_routine(e, 0)
		elif phase == "routine":
			_start_boss_routine(e, int(e.get("routine_idx", 0)) + 1)
		else:
			e.path_f = last
		return
	e.path_f = f
	var pos := _sample_path(path, f)
	e.x = pos.x
	e.y = pos.y
	e.r = pos.z
	node.position = Vector2(pos.x + float(e.w) / 2.0, pos.y + float(e.h) / 2.0)
	var r = pos.z
	node.rotation_degrees = 0.0 if (typeof(r) == TYPE_FLOAT and is_nan(r)) else float(r)
	node.visible = true
	_record_snake_head(e)

func _path_is_stationary(path: Array) -> bool:
	if path.size() < 2:
		return true
	var a: Vector3 = path[0]
	for i in range(1, path.size()):
		var p: Vector3 = path[i]
		if absf(p.x - a.x) > 0.001 or absf(p.y - a.y) > 0.001:
			return false
	return true

func _sample_path(path: Array, f: float) -> Vector3:
	var n := path.size()
	if n == 0:
		return Vector3.ZERO
	var i0 := clampi(int(floor(f)), 0, n - 1)
	var i1 := mini(i0 + 1, n - 1)
	var t := clampf(f - float(i0), 0.0, 1.0)
	var a: Vector3 = path[i0]
	var b: Vector3 = path[i1]
	var x := lerpf(a.x, b.x, t)
	var y := lerpf(a.y, b.y, t)
	var r := NAN
	if not is_nan(a.z) and not is_nan(b.z):
		r = rad_to_deg(lerp_angle(deg_to_rad(a.z), deg_to_rad(b.z), t))
	return Vector3(x, y, r)

func _free_enemy(index: int, destroyed: bool = false) -> void:
	var e = enemys[index]
	if destroyed:
		_on_enemy_destroyed(e)
	var node = e.get("node")
	if is_instance_valid(node):
		node.queue_free()
	enemys.remove_at(index)

# -------------------------
# Enemy shots / explosions
# -------------------------

func _normalize_shoot_paths(shoot_def) -> Array[String]:
	var out: Array[String] = []
	match typeof(shoot_def):
		TYPE_STRING:
			var s := String(shoot_def)
			if s != "":
				out.append(s)
		TYPE_ARRAY:
			for v in shoot_def:
				var s := String(v)
				if s != "":
					out.append(s)
	return out

func _spawn_enemy_shoot(enemy: Dictionary, shoot_path: String = "shoot_path_to_hero") -> void:
	var origin := Vector2(float(enemy.x) + float(enemy.w) / 2.0, float(enemy.y) + float(enemy.h))
	var target := Vector2(hero.position.x, hero.position.y)
	var shot := P.build_shoot_path(shoot_path, {"origin": origin, "target": target, "enemy": enemy})
	if shot.is_empty():
		return
	var shots: Array = shot.get("shots", [])
	if shots.is_empty():
		shots = [{"origin": origin, "dir": shot.get("dir", Vector2(0.0, 1.0))}]
	for s in shots:
		var o: Vector2 = s.get("origin", origin)
		var dir: Vector2 = s.get("dir", Vector2(0.0, 1.0))
		var node := _make_animated(sf_shoot2, o, 20)
		enemy_shots_node.add_child(node)
		enemy_shoots.append({
			"x": o.x,
			"y": o.y,
			"w": C.SHOT_SIZE,
			"h": C.SHOT_SIZE,
			"dir": dir,
			"hit": false,
			"node": node,
		})

func _draw_enemy_shoots() -> void:
	for i in range(enemy_shoots.size() - 1, -1, -1):
		var s = enemy_shoots[i]
		if bool(s.hit):
			_free_enemy_shot(i)

func _update_enemy_shots(delta: float) -> void:
	var step := C.ENEMY_SHOOT_SPEED_PX * delta
	for i in range(enemy_shoots.size() - 1, -1, -1):
		var s = enemy_shoots[i]
		if bool(s.hit):
			continue
		var dir: Vector2 = s.dir
		s.x = float(s.x) + dir.x * step
		s.y = float(s.y) + dir.y * step
		if float(s.x) < -20.0 or float(s.x) > C.PLAY_W + 20.0 \
				or float(s.y) < -20.0 or float(s.y) > C.PLAY_H + 20.0:
			_free_enemy_shot(i)
			continue
		var node: AnimatedSprite2D = s.node
		node.position = Vector2(float(s.x), float(s.y))

func _free_enemy_shot(index: int) -> void:
	var s = enemy_shoots[index]
	var node = s.get("node")
	if is_instance_valid(node):
		node.queue_free()
	enemy_shoots.remove_at(index)

func _spawn_explosion(pos: Vector2, size: Vector2) -> void:
	var node := _make_animated(sf_explosion, pos, 30)
	node.scale = Vector2(size.x / 40.0, size.y / 40.0)
	node.animation_finished.connect(_on_explosion_finished.bind(node))
	explosions_node.add_child(node)

func _start_boss_death(e: Dictionary) -> void:
	e.dying = true
	e.death_t = 0.0
	e.death_duration = 5.0
	e.death_count = 20
	e.death_done = 0
	e.shoot = ""
	e.hit = false
	e.tint_active = false
	HT.reset(e.node)

func _spawn_boss_death_boom(e: Dictionary) -> void:
	var size := Vector2(float(C.ENEMY_SIZE), float(C.ENEMY_SIZE))
	var rx := float(e.x) + randf() * maxf(0.0, float(e.w) - size.x)
	var ry := float(e.y) + randf() * maxf(0.0, float(e.h) - size.y)
	_spawn_explosion(Vector2(rx, ry), size)
	if audio_manager:
		audio_manager.play_explosion3()

func _update_boss_death(index: int, e: Dictionary, delta: float) -> void:
	var t := float(e.get("death_t", 0.0)) + delta
	e.death_t = t
	var duration := float(e.get("death_duration", 5.0))
	var total := int(e.get("death_count", 20))
	var done := int(e.get("death_done", 0))
	var target := clampi(int(floor((minf(t, duration) / maxf(0.001, duration)) * float(total))), 0, total)
	while done < target:
		_spawn_boss_death_boom(e)
		done += 1
	e.death_done = done
	if t >= duration and done >= total:
		_free_enemy(index, true)

func _on_explosion_finished(node: AnimatedSprite2D) -> void:
	if is_instance_valid(node):
		node.queue_free()

# -------------------------
# Collisions
# -------------------------

func _check_collisions() -> void:
	# Enemy vs player shots
	for e in enemys:
		if bool(e.hit) or bool(e.get("dying", false)):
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

# -------------------------
# Powerups
# -------------------------

func _spawn_powerup(type: String, pos: Vector2, source_size: Vector2 = Vector2.ZERO) -> void:
	var def: Dictionary = powerup_tex_cache.get(type, {})
	if def.is_empty():
		return
	var w := float(def.get("w", C.ENEMY_SIZE))
	var h := float(def.get("h", C.ENEMY_SIZE))
	var spawn_pos := pos
	if source_size != Vector2.ZERO:
		spawn_pos = pos + (source_size - Vector2(w, h)) / 2.0
	var node := _make_animated(def.sprite_frames, spawn_pos, 20, Vector2(w, h))
	powerups_node.add_child(node)
	powerups.append({
		"type": type,
		"x": spawn_pos.x,
		"y": spawn_pos.y,
		"w": w,
		"h": h,
		"speed": float(def.get("speed", C.POWERUP_SPEED)),
		"node": node,
	})

func _spawn_level_powerups() -> void:
	pass

func _update_powerups(delta: float) -> void:
	for i in range(powerups.size() - 1, -1, -1):
		var p = powerups[i]
		var speed := float(p.get("speed", C.POWERUP_SPEED))
		p.y = float(p.y) + speed / C.GAME_SPEED * delta
		if float(p.y) > C.PLAY_H:
			_free_powerup(i)
			continue
		var node: AnimatedSprite2D = p.node
		node.position = Vector2(float(p.x) + float(p.w) / 2.0, float(p.y) + float(p.h) / 2.0)

func _check_powerup_collisions() -> void:
	if not hero.visible or game_over or hero_hit:
		return
	for i in range(powerups.size() - 1, -1, -1):
		var p = powerups[i]
		var ppos := Vector2(float(p.x), float(p.y))
		var psize := Vector2(float(p.w), float(p.h))
		if C.rects_collide(ppos, psize, hero.position, hero_size):
			_apply_powerup(String(p.type))
			_free_powerup(i)

func _apply_powerup(type: String) -> void:
	match type:
		"energy":
			hero_energy += 10
		"power":
			if hero_power < 4:
				hero_power += 1
		"speed":
			hero_speed += 0.2
		_:
			pass

func _free_powerup(index: int) -> void:
	var p = powerups[index]
	var node = p.get("node")
	if is_instance_valid(node):
		node.queue_free()
	powerups.remove_at(index)

func _on_options_button_pressed() -> void:
	if screen_name != "title":
		return
	options_open = not options_open
	options_panel.visible = options_open
	_refresh_options_ui()

func _on_music_button_pressed() -> void:
	if audio_manager:
		audio_manager.set_music_enabled(not audio_manager.music_enabled)
	_refresh_options_ui()

func _on_fx_button_pressed() -> void:
	if audio_manager:
		audio_manager.set_sfx_enabled(not audio_manager.sfx_enabled)
	_refresh_options_ui()

func _on_back_button_pressed() -> void:
	_close_options()

func _close_options() -> void:
	options_open = false
	if options_panel:
		options_panel.visible = false
	_refresh_options_ui()

func _refresh_options_ui() -> void:
	var music_on := true
	var sfx_on := true
	if audio_manager:
		music_on = audio_manager.music_enabled
		sfx_on = audio_manager.sfx_enabled
	if music_button:
		music_button.text = "MUSIC: ON" if music_on else "MUSIC: OFF"
	if fx_button:
		fx_button.text = "FX: ON" if sfx_on else "FX: OFF"
