extends Node2D

const C = preload("res://scripts/config.gd")
const P = preload("res://scripts/paths.gd")
const L = preload("res://scripts/levels.gd")
const E = preload("res://scripts/enemy_defs.gd")
const A = preload("res://scripts/ambient_defs.gd")
const PW = preload("res://scripts/powerup_defs.gd")
const HT = preload("res://scripts/hit_tint.gd")
const MAP = preload("res://scripts/map_defs.gd")
const SpriteAnim = preload("res://scripts/sprite_anim.gd")
const UIStyles = preload("res://scripts/ui_styles.gd")
const Projectiles = preload("res://scripts/projectiles.gd")
const Powerups = preload("res://scripts/powerups.gd")
const PlayerMotion = preload("res://scripts/player_motion.gd")
const Snake = preload("res://scripts/snake.gd")

const TITLE_SCENE := "res://scenes/title.tscn"
const LASER_TEXTURE_PATH := "res://assets/images/laser.png"
const GOD_MODE := true
const HERO_BANKING := true

@onready var playfield_node: Node2D = $Background/Playfield
@onready var stars_node = $Background/Playfield/Stars
@onready var ambients_node: Node2D = $Background/Playfield/Ambients
@onready var maps_node: Node2D = $Background/Playfield/Maps
@onready var hero: AnimatedSprite2D = $World/Hero
@onready var enemies_node: Node2D = $World/Enemies
@onready var powerups_node: Node2D = $World/Powerups
@onready var player_shots_node: Node2D = $World/PlayerShots
@onready var enemy_shots_node: Node2D = $World/EnemyShots
@onready var lasers_node: Node2D = get_node_or_null("World/Lasers")
@onready var explosions_node: Node2D = $World/Explosions

@onready var lbl_level: Label = $HUD/Level
@onready var lbl_power: Label = $HUD/Power
@onready var lbl_speed: Label = $HUD/Speed
@onready var lbl_kills: Label = $HUD/Kills
@onready var lbl_time: Label = $HUD/Time
@onready var lbl_hits_taken: Label = $HUD/HitsTaken
@onready var lbl_center_top: Label = $HUD/CenterTop
@onready var lbl_center_mid: Label = $HUD/CenterMid
@onready var lbl_center_bottom: Label = $HUD/CenterBottom
@onready var lbl_press_enter: Label = $HUD/PressEnter
@onready var lbl_copyr: Label = $HUD/Copyr

@onready var time_timer: Timer = $TimeTimer

var global_time: float = 0.0
var mark_time: float = 0.0
var tick_accum := 0.0

var debug_hud_on: bool = true
var debug_time_seconds: float = 0.0
var debug_time_running: bool = false

var INITIAL_LEVEL: int = 1
var screen_name: String = "action"
var pause: bool = false
var game_over: bool = false
var set_new_game: bool = false
var level_intro_active: bool = true

var current_level: int = INITIAL_LEVEL
var level: Dictionary = {}
var spawn_index: Dictionary = {}
var lives: int = 1
var kill_count: int = 0
var shot_count: int = 0
var hero_hits_taken: int = 0

var shots: Array = []
var enemys: Array = []
var enemy_shots: Array = []
var lasers: Array = []
var powerups: Array = []
var ambients: Array = []
var maps: Array = []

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
var burst_shots_left := 0
var burst_timer := 0.0

var tex_shot: Texture2D
var tex_shot2: Texture2D
var tex_explosion: Texture2D
var tex_hero: Texture2D
var tex_laser: Texture2D
var ambient_tex_cache: Dictionary = {} # type -> {texture, w, h, speed, path}
var font_arcade: Font
var sf_hero: SpriteFrames
var sf_shot: SpriteFrames
var sf_shot2: SpriteFrames
var sf_explosion: SpriteFrames
var enemy_tex_cache: Dictionary = {} # type -> {sprite_frames, w, h, hp, speed, shot, path}
var powerup_tex_cache: Dictionary = {} # type -> {sprite_frames, w, h}
var wave_powerups: Dictionary = {} # wave_id -> {remaining:int, total:int, powerup:String, dropped:bool}
var snake_groups: Dictionary = {} # group_id -> {trail:Array, head_dist:float, spacing:float, members:Array}
var missing_enemy_warned: Dictionary = {}
var audio: Node

func _ready() -> void:
	randomize()
	audio = get_node_or_null("/root/audio_manager")
	_load_assets()
	_ensure_lasers_node()
	_setup_visuals()
	stars_node.setup(null, Vector2(C.PLAY_W, C.PLAY_H))
	start_level(INITIAL_LEVEL)
	time_timer.wait_time = 0.5
	time_timer.timeout.connect(_on_time_tick)
	time_timer.start()

func _process(delta: float) -> void:
	_update_debug_time(delta)
	if pause:
		return
	if screen_name == "action":
		stars_node.step_motion(delta)
	if screen_name == "action":
		_update_ambients(delta)
		_update_maps(delta)
		_update_enemy_shots(delta)
		_update_enemies(delta)
		_update_powerups(delta)
		_update_player_shots(delta)
		_update_lasers(delta)
		if not game_over:
			_update_hero(delta)
			_update_hero_burst(delta)
	_tick_state_machine()

func _load_assets() -> void:
	tex_shot = load("res://assets/images/shot.png")
	tex_shot2 = load("res://assets/images/shot2.png")
	tex_explosion = load("res://assets/images/explosion1.png")
	tex_hero = load("res://assets/images/shipHero.png")
	tex_laser = _load_laser_texture()
	var adefs := A.defs()
	for t in adefs.keys():
		var d: Dictionary = adefs[t]
		ambient_tex_cache[t] = {
			"texture": load(A.texture_path(d)),
			"w": int(d.get("w", 40)),
			"h": int(d.get("h", 40)),
			"speed": float(d.get("speed", 33.0)),
			"path": String(d.get("path", "top_down")),
		}
	font_arcade = load("res://assets/fonts/arcadeClassic.ttf")
	# Build shared sprite-frame animations once
	sf_hero = SpriteAnim.frames(tex_hero, HERO_FRAME_TOTAL)
	sf_shot = SpriteAnim.frames(tex_shot, 2)
	sf_shot2 = SpriteAnim.frames(tex_shot2, 2)
	sf_explosion = SpriteAnim.frames(tex_explosion, 5, -1.0, false)

	# Cache enemy sprite frames/defs once
	var defs := E.defs()
	for t in defs.keys():

		var d: Dictionary = defs[t]
		var routines_val = d.get("routines", d.get("rutines", d.get("routine", [])))
		enemy_tex_cache[t] = {
			"class": String(d.get("class", "creep")),
			"sprite_frames": SpriteAnim.frames(load(E.texture_path(d)), int(d.frames), float(d.get("anim_fps", C.ANIM_FPS))),
			"w": int(d.w),
			"h": int(d.h),
			"hp": int(d.get("hp", 1)),
			"speed": float(d.get("speed", C.ENEMY_SPEED_PX)),
			"shot": d.get("shot", ""),
			"shoot_every": float(d.get("shoot_every", 1.0)),
			"shot_type": String(d.get("shot_type", "")),
			"laser_duration": d.get("laser_duration", d.get("laserduration", null)),
			"laser_rotation_speed": d.get("laser_rotation_speed", null),
			"path": String(d.get("path", "")),
			"rotation_mode": String(d.get("rotation_mode", "")),
			"routines": routines_val if typeof(routines_val) == TYPE_ARRAY else [],
		}

	# Cache powerup sprite frames/defs once
	var pdefs := PW.defs()
	for t in pdefs.keys():
		var d: Dictionary = pdefs[t]
		powerup_tex_cache[t] = {
			"sprite_frames": SpriteAnim.frames(load(PW.texture_path(d)), int(d.frames), float(d.get("anim_fps", C.ANIM_FPS))),
			"w": int(d.get("w", C.ENEMY_SIZE)),
			"h": int(d.get("h", C.ENEMY_SIZE)),
			"speed": float(d.get("speed", C.POWERUP_SPEED_PX)),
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
	hero.z_index = 5
	hero.visible = false
	hero.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if HERO_BANKING:
		PlayerMotion.ensure_bank_material(hero, hero_size.x)
	hero.play(&"move")

	UIStyles.label(lbl_level, 20, font_arcade)
	UIStyles.label(lbl_power, 20, font_arcade)
	UIStyles.label(lbl_speed, 20, font_arcade)
	UIStyles.label(lbl_kills, 20, font_arcade)
	UIStyles.label(lbl_time, 20, font_arcade)
	UIStyles.label(lbl_hits_taken, 20, font_arcade)
	UIStyles.label(lbl_center_top, 25, font_arcade)
	UIStyles.label(lbl_center_mid, 25, font_arcade)
	UIStyles.label(lbl_center_bottom, 25, font_arcade)
	UIStyles.label(lbl_press_enter, 25, font_arcade)
	UIStyles.label(lbl_copyr, 15, font_arcade)

	var debug_x := C.PLAY_X + C.PLAY_W + C.HUD_MARGIN
	var debug_w := C.VIEW_W - (C.PLAY_X + C.PLAY_W) - C.HUD_MARGIN * 2.0
	var debug_labels := [lbl_level, lbl_kills, lbl_power, lbl_speed, lbl_time, lbl_hits_taken]
	for i in range(debug_labels.size()):
		var l: Label = debug_labels[i]
		l.position = Vector2(debug_x, C.HUD_MARGIN + C.HUD_LINE_H * float(i))
		l.size = Vector2(debug_w, 24.0)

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

	for l in [lbl_level, lbl_kills, lbl_power, lbl_speed, lbl_time, lbl_hits_taken]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for l in [lbl_center_top, lbl_center_mid, lbl_center_bottom, lbl_press_enter, lbl_copyr]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

# -------------------------
# State / lifecycle
# -------------------------

func _clear_world() -> void:
	_clear_nodes(enemies_node)
	_clear_nodes(powerups_node)
	_clear_nodes(player_shots_node)
	_clear_nodes(enemy_shots_node)
	if is_instance_valid(lasers_node):
		_clear_nodes(lasers_node)
	_clear_nodes(explosions_node)
	_clear_nodes(ambients_node)
	lasers.clear()
	ambients.clear()
	_clear_maps()
	shots.clear()
	enemys.clear()
	enemy_shots.clear()
	powerups.clear()
	wave_powerups.clear()
	snake_groups.clear()
	burst_shots_left = 0
	burst_timer = 0.0

func _clear_nodes(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()

func _new_game() -> void:
	global_time = 0.0
	mark_time = 0.0
	shot_count = 0
	kill_count = 0
	hero_hits_taken = 0
	lives = 1
	game_over = false
	set_new_game = false
	hero_hit = false
	key_left = false
	key_right = false
	key_up = false
	key_down = false
	burst_shots_left = 0
	burst_timer = 0.0
	hero_power = 0
	hero_energy = 0
	hero_speed = 0.0
	stars_node.reset_speed()
	stars_node.reset_intensity()
	stars_node.reset_z()
	_clear_world()
	level = L.level_config(current_level)
	spawn_index = L.build_spawn_index(level)
	hero.position = Vector2(C.PLAY_W / 2.0 - C.HERO_W / 2.0, C.PLAY_H - C.PLAY_H / 5.0)
	if audio:
		audio.play_level_music(String(level.get("music", "")))
	hero.rotation_degrees = 0
	hero.scale = Vector2.ONE
	hero.visible = true
	hero.frame = 0
	hero.play(&"move")

func start_level(level_num: int) -> void:
	current_level = L.resolve_level(level_num, INITIAL_LEVEL)
	screen_name = "action"
	debug_time_seconds = 0.0
	debug_time_running = true
	tick_accum = 0.0
	mark_time = 0.0
	set_new_game = true
	level_intro_active = true
	_clear_world()
	stars_node.reset_speed()
	stars_node.reset_intensity()
	stars_node.reset_z()
	stars_node.reset()
	hero.visible = false
	_clear_nodes(ambients_node)
	ambients.clear()
	lbl_press_enter.visible = false
	lbl_copyr.visible = false
	_show_action_hud()
	_hide_center_texts()

func _hide_action_hud() -> void:
	_apply_debug_hud_visibility()

func _hide_center_texts() -> void:
	lbl_center_top.visible = false
	lbl_center_mid.visible = false
	lbl_center_bottom.visible = false

func _show_action_hud() -> void:
	_apply_debug_hud_visibility()
	lbl_level.text = "LEVEL " + str(current_level)
	lbl_kills.text = "KILLS " + str(kill_count)
	lbl_power.text = "POWER " + str(hero_power)
	lbl_speed.text = "SPEED " + str(snappedf(hero_speed, 0.1))
	lbl_hits_taken.text = "KILLED " + str(hero_hits_taken)

func _apply_debug_hud_visibility() -> void:
	var should_show := debug_hud_on and screen_name == "action"
	for l in [lbl_level, lbl_kills, lbl_power, lbl_speed, lbl_time, lbl_hits_taken]:
		l.visible = should_show

func _toggle_debug_hud() -> void:
	debug_hud_on = not debug_hud_on
	_apply_debug_hud_visibility()

func _update_debug_time(delta: float) -> void:
	if debug_time_running and screen_name == "action" and not pause:
		debug_time_seconds += delta
	if debug_hud_on:
		lbl_time.text = "TIME " + ("%.2f" % debug_time_seconds)

# -------------------------
# Timers / input
# -------------------------

func _on_time_tick() -> void:
	if screen_name == "action" and pause:
		return
	if screen_name in ["action", "gameOver", "levelCompleted"]:
		global_time += 0.5

func _tick_state_machine() -> void:
	tick_accum += get_process_delta_time()
	while tick_accum >= C.LOGIC_TICK:
		tick_accum -= C.LOGIC_TICK
		_on_tick()

func _on_tick() -> void:
	match screen_name:
		"action":
			_action_screen()
		"gameOver":
			_game_over_screen()
		"levelCompleted":
			_level_completed_screen()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_hud"):
		_toggle_debug_hud()
		return
	if event.is_action_pressed("start_pause"):
		_handle_enter()
		return
	# Movement/shot state (ignore releases as "not pressed" only for matching key)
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
	if event.is_action_pressed("shot"):
		burst_shots_left = C.HERO_SHOT_BURST
		burst_timer = 0.0

func _handle_enter() -> void:
	match screen_name:
		"action":
			if level_intro_active:
				return
			pause = not pause
			_set_anim_paused(pause)
			if audio:
				audio.play_start()
			if pause:
				time_timer.stop()
			else:
				time_timer.start()
		"gameOver":
			if audio:
				audio.stop_bgm()
			get_tree().change_scene_to_file(TITLE_SCENE)
		"levelCompleted":
			var next_id := L.next_level(current_level)
			if next_id == 0:
				if audio:
					audio.stop_bgm()
				get_tree().change_scene_to_file(TITLE_SCENE)
			else:
				start_level(next_id)

# -------------------------
# Screens
# -------------------------

func _action_screen() -> void:
	if set_new_game:
		_new_game()
	_show_action_hud()
	if level_intro_active:
		lbl_press_enter.visible = false
		lbl_copyr.visible = false
		lbl_center_top.visible = true
		lbl_center_top.text = "LEVEL " + str(current_level)
		lbl_center_top.position = Vector2(C.PLAY_X, C.PLAY_H / 2.0 - 150)
		lbl_center_mid.visible = true
		lbl_center_mid.text = "GET READY!"
		lbl_center_mid.position = Vector2(C.PLAY_X, C.PLAY_H / 2.0 - 50)
		lbl_center_bottom.visible = false
		if is_equal_approx(global_time - mark_time, 3.0):
			level_intro_active = false
			_hide_center_texts()
	else:
		lbl_press_enter.visible = false
		lbl_copyr.visible = false

	_check_collisions()
	_update_laser_damage()
	_check_powerup_collisions()
	_draw_enemy_shots()
	_draw_enemys()
	_draw_shots()

	if not game_over:
		_draw_hero()

	if lives == 0 and mark_time == 0.0:
		game_over = true
		mark_time = global_time

	if is_equal_approx(global_time - mark_time, 5.0) and mark_time > 0.0:
		screen_name = "gameOver"
		mark_time = 0.0
		_clear_world()
		hero.visible = false
		_clear_nodes(ambients_node)
		ambients.clear()
		stars_node.hide_all()
		return

	if global_time > float(level.get("time", 0.0)) and enemys.is_empty() and not game_over:
		screen_name = "levelCompleted"
		_clear_world()
		hero.visible = false
		_clear_nodes(ambients_node)
		ambients.clear()
		stars_node.hide_all()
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
	if shot_count > 0:
		accuracy = (100.0 / shot_count) * kill_count
	lbl_center_bottom.text = "ENEMYS KILLED: " + str(kill_count) + "\nACCURACY: " + str(snappedf(accuracy, 0.01))
	lbl_center_bottom.position = Vector2(C.PLAY_X, C.PLAY_H / 2.0 - 50)
	lbl_press_enter.visible = true
	lbl_press_enter.text = "PRESS ENTER"
	lbl_copyr.visible = false

func _game_over_screen() -> void:
	_hide_action_hud()
	lbl_center_top.visible = false
	lbl_center_mid.visible = true
	lbl_center_mid.text = "GAME OVER"
	lbl_center_mid.position = Vector2(C.PLAY_X, C.PLAY_H / 2.0 - 10)
	lbl_center_bottom.visible = false
	lbl_press_enter.visible = false
	lbl_copyr.visible = false
	if audio:
		audio.stop_bgm()

# -------------------------
# Hero / player shots
# -------------------------

func _hero_speed_px() -> float:
	return C.PLAYER_SPEED_PX * (1.0 + hero_speed)

func _update_hero(delta: float) -> void:
	if game_over or not hero.visible:
		if HERO_BANKING:
			PlayerMotion.update_bank(hero, 0.0, delta, hero_size.x)
		return

	hero.rotation_degrees = 0.0
	hero.scale = Vector2.ONE

	PlayerMotion.move(hero, hero_size, _hero_speed_px(), delta, {
		"left": key_left,
		"right": key_right,
		"up": key_up,
		"down": key_down,
	}, HERO_BANKING)

func _draw_hero() -> void:
	if hero_hit:
		hero_hits_taken += 1
		_spawn_explosion(hero.position, hero_size)
		if audio:
			audio.play_explosion1()
		hero_hit = false
		if GOD_MODE:
			hero.visible = true
		else:
			if lives > 0:
				lives -= 1
			hero.visible = false
	else:
		hero.visible = true

func _spawn_player_shot(spawn_pos: Vector2) -> void:
	Projectiles.spawn_player(player_shots_node, shots, sf_shot, spawn_pos)

func _update_hero_burst(delta: float) -> void:
	if burst_shots_left <= 0:
		return
	if not hero.visible:
		burst_shots_left = 0
		burst_timer = 0.0
		return
	burst_timer -= delta
	if burst_timer <= 0.0:
		_fire_player_shot()
		burst_shots_left -= 1
		burst_timer = C.HERO_SHOT_GAP_SEC

func _fire_player_shot() -> void:
	var shot_w := C.SHOT_SIZE
	var base_x := hero.position.x + hero_size.x / 2 - shot_w / 2
	var y := hero.position.y
	var shot_count := 1 + maxi(0, hero_power)
	var start_x := base_x - shot_w * float(shot_count - 1)
	for i in range(shot_count):
		_spawn_player_shot(Vector2(start_x + shot_w * 2.0 * float(i), y))
	if audio:
		audio.play_shot()

func _draw_shots() -> void:
	Projectiles.free_hit(shots)

func _update_player_shots(delta: float) -> void:
	Projectiles.update_player(shots, delta)

func _free_shot(index: int) -> void:
	Projectiles.free_at(shots, index)

func _set_anim_paused(p: bool) -> void:
	var s := 0.0 if p else 1.0
	for n in find_children("*", "AnimatedSprite2D", true, false):
		(n as AnimatedSprite2D).speed_scale = s

# -------------------------
# Background
# -------------------------

func _spawn_ambient(entry: Dictionary) -> void:
	var atype := String(entry.get("type", ""))
	var def: Dictionary = ambient_tex_cache.get(atype, {})
	if def.is_empty():
		return
	var scale := maxf(0.001, float(entry.get("scale", 1.0)))
	var base_w := float(entry.get("w", def.w))
	var base_h := float(entry.get("h", def.h))
	var w := base_w * scale
	var h := base_h * scale
	var ctx := {
		"x": float(entry.get("x", 0.0)),
		"y": float(entry.get("y", 0.0)),
		"w": w,
		"h": h,
		"s": float(entry.get("speed", def.speed)),
		"type": atype,
		"target": entry.get("target", []),
		"has_target": bool(entry.get("has_target", false)),
	}
	var path: Array[Vector3] = P.build_path(String(entry.get("path", def.path)), ctx)
	if path.size() < 2:
		return
	var node := Sprite2D.new()
	node.texture = def.texture
	node.centered = false
	node.z_index = int(entry.get("z", 0))
	node.scale = Vector2(scale, scale)
	var rotation_dir := clampi(int(entry.get("rotation", 0)), -1, 1)
	var rotation_speed := maxf(0.0, float(entry.get("rotation_speed", 0.0)))
	if rotation_dir != 0:
		node.offset = Vector2(-base_w / 2.0, -base_h / 2.0)
		node.position = Vector2(path[0].x + w / 2.0, path[0].y + h / 2.0)
	else:
		node.position = Vector2(path[0].x, path[0].y)
	ambients_node.add_child(node)
	ambients.append({
		"type": atype,
		"node": node,
		"path": path,
		"path_f": 0.0,
		"speed_px": float(entry.get("speed", def.speed)),
		"w": w,
		"h": h,
		"base_w": base_w,
		"base_h": base_h,
		"rotation_dir": rotation_dir,
		"rotation_speed": rotation_speed,
	})

func _update_ambients(delta: float) -> void:
	for i in range(ambients.size() - 1, -1, -1):
		var a: Dictionary = ambients[i]
		var path: Array = a.path
		if path.size() < 2:
			continue
		var last := float(path.size() - 1)
		var move_dist := float(a.get("speed_px", 33.0)) * delta
		var f := float(a.get("path_f", 0.0)) + (move_dist / C.PATH_SAMPLE_PX)
		if f >= last:
			var node: Sprite2D = a.node
			node.queue_free()
			ambients.remove_at(i)
			continue
		a.path_f = f
		var pos := _sample_path(path, f)
		var n: Sprite2D = a.node
		var rot_dir := int(a.get("rotation_dir", 0))
		if rot_dir != 0:
			var w := float(a.get("w", 0.0))
			var h := float(a.get("h", 0.0))
			n.position = Vector2(pos.x + w / 2.0, pos.y + h / 2.0)
			n.rotation += float(rot_dir) * deg_to_rad(float(a.get("rotation_speed", 0.0))) * delta
		else:
			n.position = Vector2(pos.x, pos.y)
		n.visible = true

func _clear_maps() -> void:
	_clear_nodes(maps_node)
	maps.clear()

func _spawn_map(entry: Dictionary) -> void:
	var map_name := String(entry.get("map", ""))
	var map_data := MAP.build_texture(map_name)
	var tex: Texture2D = map_data.get("texture", null)
	if tex == null:
		push_warning("main: could not build map texture '%s'" % map_name)
		return
	var pos := Vector2(float(entry.get("x", 0.0)), float(entry.get("y", 0.0)))
	var node := Sprite2D.new()
	node.texture = tex
	node.centered = false
	node.z_index = int(entry.get("z", 0))
	node.position = pos
	maps_node.add_child(node)
	var size: Vector2 = map_data.get("size", Vector2.ZERO)
	maps.append({
		"map": map_name,
		"node": node,
		"x": pos.x,
		"y": pos.y,
		"origin_x": pos.x,
		"origin_y": pos.y,
		"target_x": float(entry.get("target_x", pos.x)),
		"target_y": float(entry.get("target_y", pos.y)),
		"w": size.x,
		"h": size.y,
		"speed_px": maxf(0.0, float(entry.get("speed", map_data.get("speed_px", 80.0)))),
		"direction": String(entry.get("direction", "static")),
		"loops": int(entry.get("loops", 1)),
		"pass": 0,
	})

func _update_maps(delta: float) -> void:
	for i in range(maps.size() - 1, -1, -1):
		var m: Dictionary = maps[i]
		var dir := String(m.get("direction", "static"))
		if dir == "static":
			continue
		var speed := float(m.get("speed_px", 0.0))
		if speed <= 0.0:
			continue
		var dist := speed * delta
		var x := float(m.get("x", 0.0))
		var y := float(m.get("y", 0.0))
		var tx := float(m.get("target_x", x))
		var ty := float(m.get("target_y", y))
		var to_target := Vector2(tx - x, ty - y)
		var done := false
		if to_target.length() <= dist:
			m.x = tx
			m.y = ty
			done = true
		else:
			var step := to_target.normalized() * dist
			m.x = x + step.x
			m.y = y + step.y
		var node: Sprite2D = m.node
		node.position = Vector2(float(m.x), float(m.y))
		if done:
			var passes := int(m.get("pass", 0)) + 1
			var loops := int(m.get("loops", 1))
			if loops == 0 or passes < maxi(1, loops):
				m.pass = passes
				m.x = float(m.get("origin_x", 0.0))
				m.y = float(m.get("origin_y", 0.0))
				node.position = Vector2(float(m.x), float(m.y))
			else:
				node.queue_free()
				maps.remove_at(i)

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
		if String(enemy.get("kind", "")) == "map":
			_spawn_map(enemy)
			enemy["spawned"] = true
			continue
		if String(enemy.get("kind", "")) == "star_speed":
			stars_node.set_speed(int(enemy.get("star_speed", 1)))
			stars_node.set_z(int(enemy.get("z", 0)))
			enemy["spawned"] = true
			continue
		if String(enemy.get("kind", "")) == "star_intensity":
			stars_node.set_intensity(float(enemy.get("star_intensity", 0.1)))
			enemy["spawned"] = true
			continue
		if String(enemy.get("kind", "")) == "ambient":
			_spawn_ambient(enemy)
			enemy["spawned"] = true
			continue
		var etype := String(enemy.type)
		if not enemy_tex_cache.has(etype):
			if not missing_enemy_warned.has(etype):
				missing_enemy_warned[etype] = true
				push_warning("main: unknown enemy type '%s' in level %d" % [etype, current_level])
			enemy["spawned"] = true
			continue
		var def: Dictionary = enemy_tex_cache[etype]
		var scale := maxf(0.001, float(enemy.get("scale", 1.0)))
		var base_w := float(enemy.w)
		var base_h := float(enemy.h)
		var draw_w := base_w * scale
		var draw_h := base_h * scale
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
			"w": draw_w,
			"h": draw_h,
			"s": float(enemy.get("s", def.speed)),
			"type": etype,
			"target": [target_pos.x, target_pos.y],
			"has_target": has_target,
			"step_down": float(enemy.get("group_spacing", draw_h)),
			"tail_trail": float(enemy.get("group_slot_max", 0)) * float(enemy.get("group_spacing", 0.0)) + draw_h,
			"dir": int(enemy.get("group_dir", 1)),
		}
		var resolved_path_name := forced_path if forced_path != "" else entry_path_name
		if resolved_path_name == "":
			resolved_path_name = String(enemy_tex_cache[etype].get("path", ""))
		var has_routine_mode := (enemy_class == "boss" or (routines.size() > 0 and not P.is_infinite_loop_path(resolved_path_name))) and forced_path == ""
		var path_points: Array[Vector3] = []
		var boss_phase := "path"
		var routine_idx := 0
		var loop_start_f := P.loop_segment_start(resolved_path_name, ctx)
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
			path_points = _enemy_path(etype, resolved_path_name, ctx)
		var node := SpriteAnim.node(def.sprite_frames, spawn_pos, 5, Vector2(draw_w, draw_h))
		node.scale = Vector2(scale, scale)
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
			"w": draw_w,
			"h": draw_h,
			"base_w": base_w,
			"base_h": base_h,
			"scale": scale,
			"r": initial_r,
			"path": path_points,
			"path_f": 0.0,
			"loop_start_f": loop_start_f,
			"removed": false,
			"hit": false,
			"hits": 0,
			"hp": int(enemy.get("hp", def.hp)),
			"loops": int(enemy.loops),
			"current_loop": 0,
			"shot": enemy.get("shot", ""),
			"shoot_every": float(enemy.get("shoot_every", 1.0)),
			"shoot_once": bool(enemy.get("shoot_once", false)),
			"shot_type": String(enemy.get("shot_type", def.get("shot_type", ""))),
			"laser_duration": enemy.get("laser_duration", def.get("laser_duration", null)),
			"laser_rotation_speed": enemy.get("laser_rotation_speed", def.get("laser_rotation_speed", null)),
			"shot_cd": _enemy_shoot_every(enemy),
			"speed_px": float(enemy.get("s", def.speed)),
			"shot_fired": false,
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
			"origin_x": float(enemy.get("origin_x", enemy.x)),
			"origin_y": float(enemy.get("origin_y", enemy.y)),
			"entry_passes": 0,
			"entry_path": String(def.get("path", "")),
		}
		enemys.append(edict)
		Snake.register_member(snake_groups, edict)
		enemy.spawned = true

func _compact_snake_after_body_death(group_id: String, removed_slot: int) -> void:
	if group_id == "" or not snake_groups.has(group_id):
		return
	var g: Dictionary = snake_groups[group_id]
	Snake.prune(g)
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
			var hit_pos: Vector2 = e.get("hit_pos", Vector2(float(e.x) + float(e.w) / 2.0, float(e.y) + float(e.h) / 2.0))
			e.erase("hit_pos")
			var boom_pos := hit_pos - Vector2(C.ENEMY_SIZE / 2.0, C.ENEMY_SIZE / 2.0)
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
					_spawn_explosion(boom_pos, Vector2(C.ENEMY_SIZE, C.ENEMY_SIZE))
					if audio:
						audio.play_explosion2()
					_free_enemy(i, true)
					_compact_snake_after_body_death(gid, slot)
					continue
				if String(e.get("class", "creep")) == "boss":
					_start_boss_death(e)
				else:
					_spawn_explosion(boom_pos, Vector2(C.ENEMY_SIZE, C.ENEMY_SIZE))
					if audio:
						audio.play_explosion2()
					_free_enemy(i, true)
				continue
			if String(e.get("class", "creep")) == "boss":
				_spawn_explosion(boom_pos, Vector2(C.ENEMY_SIZE, C.ENEMY_SIZE))
				if audio:
					audio.play_explosion3()



func _update_enemies(delta: float) -> void:
	for i in range(enemys.size() - 1, -1, -1):
		var e = enemys[i]
		if bool(e.get("dying", false)):
			_update_boss_death(i, e, delta)
			continue
		if bool(e.get("tint_active", false)):
			e.tint_t = float(e.get("tint_t", 0.0)) + delta
			var speed := float(e.get("tint_speed", HT.PULSE_SPEED))
			HT.tick(e.node, float(e.tint_t), speed)
		var shot_def = e.get("shot", "")
		var shot_paths := _normalize_shot_paths(shot_def)
		var can_shot := shot_paths.size() > 0 and not (String(e.get("group_role", "")) == "body")
		var shoot_once := bool(e.get("shoot_once", false))
		if can_shot and not (shoot_once and bool(e.get("shot_fired", false))):
			var every_s := _enemy_shoot_every(e)
			var cd := float(e.get("shot_cd", 0.0)) - delta
			e.shot_cd = cd
			if cd <= 0.0:
				if not shoot_once:
					e.shot_cd = every_s
				e.shot_fired = true
				var shot_idx := int(e.get("shot_idx", 0))
				_spawn_enemy_shot(e, String(shot_paths[shot_idx % shot_paths.size()]))
				e.shot_idx = shot_idx + 1
		var gid := String(e.get("group_id", ""))
		if gid != "" and String(e.get("group_role", "")) == "body":
			_update_snake_body(i, e, delta)
			continue
		var move_dist := float(e.get("speed_px", C.ENEMY_SPEED_PX)) * delta
		if bool(e.get("routine_mode", false)):
			_update_boss_enemy(i, e, move_dist)
			continue
		var path: Array = e.path
		if path.size() < 2:
			continue
		var last := float(path.size() - 1)
		var f := float(e.get("path_f", 0.0)) + (move_dist / C.PATH_SAMPLE_PX)
		# Each full path traversal = 1 pass. "loops" = total passes (default 1).
		# Stationary paths (e.g. "quiet") loop in place instead of expiring.
		var completed := false
		var loops_limit := int(e.get("loops", 1))
		var loop_start := float(e.get("loop_start_f", -1.0))
		var wrap_to := loop_start if loop_start >= 0.0 and float(e.get("path_f", 0.0)) >= loop_start else 0.0
		var wrap_len := maxf(last - wrap_to, 0.001)
		while f >= last:
			if _path_is_stationary(path) or loops_limit <= 0:
				f = wrap_to + fmod(f - wrap_to, wrap_len)
				break
			f -= wrap_len
			e.current_loop = int(e.current_loop) + 1
			if int(e.current_loop) >= maxi(1, loops_limit):
				if loop_start >= 0.0:
					var end_pos: Vector3 = path[path.size() - 1]
					var hold := [Vector3(end_pos.x, end_pos.y, NAN), Vector3(end_pos.x, end_pos.y, NAN)]
					e.path = hold
					e.path_f = 0.0
					e.loop_start_f = -1.0
					e.current_loop = loops_limit
					path = hold
					last = 1.0
					f = 0.0
					break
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
		"s": float(enemy_tex_cache.get(String(e.get("type", "")), {}).get("speed", C.ENEMY_SPEED_PX)),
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
	var g := Snake.group(snake_groups, gid)
	Snake.trail_push(g, float(e.x) + float(e.w) / 2.0, float(e.y) + float(e.h) / 2.0, float(e.get("r", 0.0)))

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
	var pos := Snake.sample_trail(g, target_dist)
	e.x = pos.x - float(e.w) / 2.0
	e.y = pos.y - float(e.h) / 2.0
	e.r = pos.z
	var node: AnimatedSprite2D = e.node
	node.position = Vector2(pos.x, pos.y)
	var r = pos.z
	node.rotation_degrees = 0.0 if (typeof(r) == TYPE_FLOAT and is_nan(r)) else float(r)
	node.visible = true

func _update_boss_enemy(index: int, e: Dictionary, move_dist: float) -> void:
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
	var f := float(e.get("path_f", 0.0)) + (move_dist / C.PATH_SAMPLE_PX)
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
			var loops := maxi(1, int(e.get("loops", 1)))
			var passes := int(e.get("entry_passes", 0)) + 1
			e.entry_passes = passes
			if passes >= loops:
				_remove_snake_group(gid, false)
				return
			var entry_name := String(e.get("entry_path", "lawnmower_sweep_down"))
			var restart := _spawn_head_restart_pos(e)
			e.x = restart.x
			e.y = restart.y
			e.path_f = 0.0
			e.path = _enemy_path(String(e.get("type", "")), entry_name, _boss_ctx(e))
			if entry_name == "lawnmower_sweep_down":
				var center := Vector3(restart.x + float(e.w) / 2.0, restart.y + float(e.h) / 2.0, NAN)
				Snake.reset_group(snake_groups, gid, center)
				_place_snake_members_at(gid, center)
			_record_snake_head(e)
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
	e["removed"] = true
	if destroyed:
		_on_enemy_destroyed(e)
	var node = e.get("node")
	if is_instance_valid(node):
		node.queue_free()
	enemys.remove_at(index)

# -------------------------
# Enemy shots / explosions
# -------------------------

func _enemy_shoot_every(enemy: Dictionary) -> float:
	return maxf(0.05, float(enemy.get("shoot_every", 1.0)))

func _normalize_shot_paths(shot_def) -> Array[String]:
	var out: Array[String] = []
	match typeof(shot_def):
		TYPE_STRING:
			var s := String(shot_def)
			if s != "":
				out.append(s)
		TYPE_ARRAY:
			for v in shot_def:
				var s := String(v)
				if s != "":
					out.append(s)
	return out

func _laser_origin_for(enemy: Dictionary, dir: Vector2) -> Vector2:
	var cx := float(enemy.x) + float(enemy.w) / 2.0
	var cy := float(enemy.y) + float(enemy.h) / 2.0
	var edge: Vector2
	if absf(dir.x) > absf(dir.y):
		edge = Vector2(float(enemy.x) + float(enemy.w) if dir.x > 0.0 else float(enemy.x), cy)
	else:
		edge = Vector2(cx, float(enemy.y) + float(enemy.h) if dir.y > 0.0 else float(enemy.y))
	return edge - dir.normalized() * C.LASER_ORIGIN_INSET_PX

func _spawn_enemy_shot(enemy: Dictionary, shot_path: String = "shot_path_to_hero") -> void:
	var origin := Vector2(float(enemy.x) + float(enemy.w) / 2.0, float(enemy.y) + float(enemy.h))
	var rot_val = enemy.get("laser_rotation_speed", null)
	var rot_speed := float(rot_val) if rot_val != null else (90.0 if shot_path == "laser_spin_cw" else 0.0)
	var dur_val = enemy.get("laser_duration", enemy.get("laserduration", 0.0))
	var duration := maxf(0.0, float(dur_val)) if dur_val != null else 0.0
	if String(enemy.get("shot_type", "")) == "laser" and not shot_path.begins_with("laser_"):
		shot_path = "laser_spin_cw" if not is_zero_approx(rot_speed) else "laser_down"
	if shot_path.begins_with("laser_"):
		var dir := Vector2(0.0, -1.0) if shot_path == "laser_spin_cw" else Vector2(0.0, 1.0)
		match shot_path:
			"laser_top":
				dir = Vector2(0.0, -1.0)
			"laser_right":
				dir = Vector2(1.0, 0.0)
			"laser_left":
				dir = Vector2(-1.0, 0.0)
		spawn_laser(_laser_origin_for(enemy, dir), dir, "enemy", 1, duration, rot_speed, enemy)
		return
	var target := Vector2(hero.position.x, hero.position.y)
	var shot := P.build_shot_path(shot_path, {"origin": origin, "target": target, "enemy": enemy})
	if shot.is_empty():
		return
	if String(shot.get("kind", "")) == "laser":
		var ldir: Vector2 = shot.get("dir", Vector2(0.0, float(shot.get("dir_y", 1.0))))
		var lorigin: Vector2 = _laser_origin_for(enemy, ldir)
		spawn_laser(lorigin, ldir, "enemy", 1, duration, rot_speed, enemy)
		return
	var shots: Array = shot.get("shots", [])
	if shots.is_empty():
		shots = [{"origin": origin, "dir": shot.get("dir", Vector2(0.0, 1.0))}]
	for s in shots:
		var o: Vector2 = s.get("origin", origin)
		var dir: Vector2 = s.get("dir", Vector2(0.0, 1.0))
		Projectiles.spawn_enemy(enemy_shots_node, enemy_shots, sf_shot2, o, dir)

func _draw_enemy_shots() -> void:
	Projectiles.free_hit(enemy_shots)

func _update_enemy_shots(delta: float) -> void:
	Projectiles.update_enemy(enemy_shots, delta)

func _free_enemy_shot(index: int) -> void:
	Projectiles.free_at(enemy_shots, index)

func _spawn_explosion(pos: Vector2, size: Vector2) -> void:
	var node := SpriteAnim.node(sf_explosion, pos, 10)
	node.scale = Vector2(size.x / 40.0, size.y / 40.0)
	node.animation_finished.connect(_on_explosion_finished.bind(node))
	explosions_node.add_child(node)

func _start_boss_death(e: Dictionary) -> void:
	e.dying = true
	e.death_t = 0.0
	e.death_duration = 5.0
	e.death_count = 20
	e.death_done = 0
	e.shot = ""
	e.hit = false
	e.tint_active = false
	HT.reset(e.node)

func _spawn_boss_death_boom(e: Dictionary) -> void:
	var size := Vector2(float(C.ENEMY_SIZE), float(C.ENEMY_SIZE))
	var rx := float(e.x) + randf() * maxf(0.0, float(e.w) - size.x)
	var ry := float(e.y) + randf() * maxf(0.0, float(e.h) - size.y)
	_spawn_explosion(Vector2(rx, ry), size)
	if audio:
		audio.play_explosion3()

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
# Vertical laser
# -------------------------

func _load_laser_texture() -> Texture2D:
	if not ResourceLoader.exists(LASER_TEXTURE_PATH):
		push_warning("Laser: missing texture %s, using fallback" % LASER_TEXTURE_PATH)
		return _make_laser_fallback_texture()
	var tex := load(LASER_TEXTURE_PATH) as Texture2D
	if tex == null:
		push_warning("Laser: failed to load %s, using fallback" % LASER_TEXTURE_PATH)
		return _make_laser_fallback_texture()
	return tex

func _make_laser_fallback_texture() -> Texture2D:
	var img := Image.create(8, 8, true, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 0.96, 0.8, 1.0))
	return ImageTexture.create_from_image(img)

func _ensure_lasers_node() -> void:
	if is_instance_valid(lasers_node):
		return
	var world: Node = get_node_or_null("World")
	if world == null:
		return
	var node := Node2D.new()
	node.name = "Lasers"
	world.add_child(node)
	var explosions: Node = world.get_node_or_null("Explosions")
	if explosions != null:
		world.move_child(node, explosions.get_index())
	lasers_node = node

func spawn_laser(origin_pos: Vector2, dir: Variant, owner_kind: String = "hero", damage: int = 1, duration: float = 0.0, rotation_speed: float = 0.0, source = null) -> Dictionary:
	_ensure_lasers_node()
	if not is_instance_valid(lasers_node) or tex_laser == null:
		return {}
	var dir_vec := Vector2.ZERO
	if typeof(dir) == TYPE_VECTOR2:
		dir_vec = dir.normalized()
	elif absf(float(dir)) > 0.001:
		dir_vec = Vector2(0.0, 1.0 if float(dir) > 0.0 else -1.0)
	else:
		dir_vec = Vector2(0.0, 1.0)
	var continuous := duration > 0.0
	var node := Sprite2D.new()
	node.texture = tex_laser
	node.centered = false
	node.z_index = 4
	lasers_node.add_child(node)
	var laser := {
		"node": node,
		"origin": origin_pos,
		"dir": dir_vec,
		"base_dir": dir_vec,
		"dir_y": dir_vec.y,
		"owner": owner_kind,
		"damage": maxi(1, damage),
		"state": "ACTIVE" if continuous else "WARN",
		"age": 0.0,
		"active_age": 0.0,
		"damage_accum": C.LASER_DAMAGE_EVERY_SEC if continuous else 0.0,
		"duration": maxf(0.0, duration),
		"rotation_speed": float(rotation_speed),
		"rotation_deg": 0.0,
		"source": source,
		"length": C.LASER_MAX_LEN_PX,
		"width": C.LASER_WIDTH_PX if continuous else maxf(2.0, C.LASER_WIDTH_PX * 0.25),
	}
	lasers.append(laser)
	_apply_laser_visual(laser)
	return laser

func _update_lasers(delta: float) -> void:
	for i in range(lasers.size() - 1, -1, -1):
		var l: Dictionary = lasers[i]
		var src = l.get("source")
		if src is Dictionary and bool(src.get("removed", false)):
			_free_laser(i)
			continue
		var rot_speed := float(l.get("rotation_speed", 0.0))
		if not is_zero_approx(rot_speed):
			var rot_deg := float(l.get("rotation_deg", 0.0)) + rot_speed * delta
			l.rotation_deg = rot_deg
			var base_dir: Vector2 = l.get("base_dir", Vector2(0.0, -1.0))
			var new_dir := base_dir.rotated(deg_to_rad(rot_deg))
			l.dir = new_dir
			l.dir_y = new_dir.y
		if src is Dictionary and src.has("x") and src.has("y") and src.has("w") and src.has("h"):
			l.origin = _laser_origin_for(src, l.get("dir", Vector2(0.0, 1.0)))
		l.age = float(l.age) + delta
		if String(l.state) == "WARN":
			l.length = C.LASER_MAX_LEN_PX
			l.width = maxf(2.0, C.LASER_WIDTH_PX * 0.25)
			if float(l.age) >= C.LASER_WARN_SEC:
				l.state = "ACTIVE"
				l.active_age = 0.0
				l.length = 0.0
				l.width = C.LASER_WIDTH_PX
				l.damage_accum = C.LASER_DAMAGE_EVERY_SEC
		else:
			l.active_age = float(l.active_age) + delta
			var duration := float(l.get("duration", 0.0))
			if duration > 0.0:
				l.length = C.LASER_MAX_LEN_PX
				l.width = C.LASER_WIDTH_PX
				l.damage_accum = float(l.damage_accum) + delta
				if float(l.active_age) >= duration:
					_free_laser(i)
					continue
			else:
				l.length = minf(C.LASER_MAX_LEN_PX, float(l.length) + C.LASER_EXTEND_PX_PER_SEC * delta)
				l.width = C.LASER_WIDTH_PX
				l.damage_accum = float(l.damage_accum) + delta
				if float(l.active_age) >= C.LASER_ACTIVE_SEC:
					_free_laser(i)
					continue
		_apply_laser_visual(l)
		if float(l.get("duration", 0.0)) <= 0.0:
			var rect := _laser_rect(l)
			if float(l.length) >= 1.0 and not C.rects_collide(rect.position, rect.size, Vector2.ZERO, Vector2(C.PLAY_W, C.PLAY_H)):
				_free_laser(i)

func _apply_laser_visual(l: Dictionary) -> void:
	var node: Sprite2D = l.node
	if not is_instance_valid(node) or tex_laser == null:
		return
	var w := maxf(0.001, float(l.width))
	var len := maxf(0.001, float(l.length))
	var origin: Vector2 = l.origin
	var dir: Vector2 = l.get("dir", Vector2(0.0, -1.0 if float(l.get("dir_y", -1.0)) < 0.0 else 1.0))
	node.scale = Vector2(w / maxf(1.0, float(tex_laser.get_width())), len / maxf(1.0, float(tex_laser.get_height())))
	if absf(dir.x) > absf(dir.y):
		node.offset = Vector2(-w / 2.0, -len / 2.0)
		node.rotation_degrees = -90.0 if dir.x > 0.0 else 90.0
		node.position = Vector2(origin.x + (len / 2.0 if dir.x > 0.0 else -len / 2.0), origin.y)
	else:
		node.offset = Vector2.ZERO
		node.rotation_degrees = 0.0
		var top_y := origin.y - len if dir.y < 0.0 else origin.y
		node.position = Vector2(origin.x - w / 2.0, top_y)
	if String(l.state) == "WARN":
		var blink := 0.22 + 0.18 * (0.5 + 0.5 * sin(float(l.age) * 24.0))
		node.modulate = Color(1.0, 0.72, 0.3, blink)
	else:
		node.modulate = Color(1.0, 0.98, 0.85, 1.0)

func _laser_rect(l: Dictionary) -> Rect2:
	var w := float(l.width)
	var len := maxf(0.0, float(l.length))
	var origin: Vector2 = l.origin
	var dir: Vector2 = l.get("dir", Vector2(0.0, -1.0 if float(l.get("dir_y", -1.0)) < 0.0 else 1.0))
	if absf(dir.x) > absf(dir.y):
		var x := origin.x if dir.x > 0.0 else origin.x - len
		return Rect2(x, origin.y - w / 2.0, len, w)
	var y := origin.y - len if dir.y < 0.0 else origin.y
	return Rect2(origin.x - w / 2.0, y, w, len)

func _free_laser(index: int) -> void:
	var l: Dictionary = lasers[index]
	var node = l.get("node")
	if is_instance_valid(node):
		node.queue_free()
	lasers.remove_at(index)

func _update_laser_damage() -> void:
	for l in lasers:
		if String(l.state) != "ACTIVE" or float(l.damage_accum) < C.LASER_DAMAGE_EVERY_SEC:
			continue
		l.damage_accum = float(l.damage_accum) - C.LASER_DAMAGE_EVERY_SEC
		var rect := _laser_rect(l)
		var dmg := int(l.damage)
		if String(l.owner) == "hero":
			for i in range(enemys.size() - 1, -1, -1):
				var e = enemys[i]
				if bool(e.hit) or bool(e.get("dying", false)):
					continue
				var epos := Vector2(float(e.x), float(e.y))
				var esize := Vector2(float(e.w), float(e.h))
				if C.rects_collide(rect.position, rect.size, epos, esize):
					kill_count += 1
					e.hit_pos = _overlap_center(rect, Rect2(epos, esize))
					if dmg > 1:
						e.hits = int(e.hits) + (dmg - 1)
					e.hit = true
		elif not game_over and hero.visible and not hero_hit:
			if C.rects_collide(rect.position, rect.size, hero.position, hero_size):
				hero_hit = true

func _overlap_center(a: Rect2, b: Rect2) -> Vector2:
	var r := a.intersection(b)
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return a.position + a.size / 2.0
	return r.position + r.size / 2.0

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
		for s in shots:
			if s.hit:
				continue
			if C.rects_collide(epos, esize, Vector2(float(s.x), float(s.y)), Vector2(float(s.w), float(s.h))):
				kill_count += 1
				e.hit_pos = Vector2(float(s.x) + float(s.w) / 2.0, float(s.y) + float(s.h) / 2.0)
				e.hit = true
				s.hit = true
				break
		# Enemy vs hero
		if not bool(e.hit) and not hero_hit and hero.visible and not game_over:
			if C.rects_collide(epos, esize, hero.position, hero_size):
				hero_hit = true
				e.hit_pos = Vector2(epos.x + esize.x / 2.0, epos.y + esize.y / 2.0)
				e.hit = true

	# Enemy shots vs hero
	if hero_hit or not hero.visible or game_over:
		return
	for s in enemy_shots:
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
	Powerups.spawn(powerups_node, powerups, powerup_tex_cache.get(type, {}), type, pos, source_size)

func _update_powerups(delta: float) -> void:
	Powerups.update(powerups, delta)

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
	Powerups.free_at(powerups, index)

func _spawn_head_restart_pos(e: Dictionary) -> Vector3:
	var origin_x := float(e.get("origin_x", e.get("x", 0.0)))
	var origin_y := float(e.get("origin_y", e.get("y", 0.0)))
	return Vector3(origin_x, origin_y, NAN)

func _place_snake_members_at(group_id: String, pos: Vector3) -> void:
	if not snake_groups.has(group_id):
		return
	var g := Snake.group(snake_groups, group_id)
	for m in g.get("members", []):
		var e: Dictionary = m
		if String(e.get("group_role", "")) != "body":
			continue
		var node: AnimatedSprite2D = e.node
		node.position = Vector2(pos.x, pos.y)
		node.visible = true
		e.x = pos.x - float(e.w) / 2.0
		e.y = pos.y - float(e.h) / 2.0
		e.r = pos.z
