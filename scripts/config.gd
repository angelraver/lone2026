extends RefCounted
class_name GameConfig

# Base unit = hero size. Gameplay sizes/geometry are expressed in pixels from this.
const UNIT := 40.0

# Playfield (game world) is a centered vertical field inside the view.
const PLAY_W := 720.0
const PLAY_H := 720.0
const VIEW_W := 1280.0
const VIEW_H := 720.0
const PLAY_X := (VIEW_W - PLAY_W) / 2.0
const PLAY_Y := 0.0

const SHOOT_SPEED := 20
const ENEMY_SHOOT_SPEED := 10
const GAME_SPEED := 0.045
const ENEMY_SPEED := 6
const ENEMY_SIZE := UNIT
const PLAYER_SPEED := 5
const HERO_W := UNIT
const HERO_H := UNIT

# HUD / layout
const HUD_MARGIN := 10.0
const HUD_LINE_H := 30.0

# Star background (pixels per second, independent of the logic tick)
const STAR_SPEED_SLOW := 45.0
const STAR_SPEED_FAST := 110.0
const STAR_LINE_SPACING := 100.0
const STAR_MAX_OFFSET := 80.0
const STAR_CELL_W := 10.0
const STAR_DEPTH_STEP := 10.0

# Shots
const SHOT_SIZE := 10.0

# Motion speeds in pixels per second (derived from logic-tick tuning values)
const PLAYER_SPEED_PX := PLAYER_SPEED / GAME_SPEED
const SHOOT_SPEED_PX := SHOOT_SPEED / GAME_SPEED
const ENEMY_SHOOT_SPEED_PX := ENEMY_SHOOT_SPEED / GAME_SPEED
const JUPITER_SPEED := 1.5
const JUPITER_SPEED_PX := JUPITER_SPEED / GAME_SPEED
const POWERUP_SPEED := 3
const POWERUP_SPEED_PX := POWERUP_SPEED / GAME_SPEED

# Train hairpin geometry (see paths.gd), relative to playfield/unit.
# Semicircular turn of this radius, return lane offset = radius * 2.
const TRAIN_TURN_RADIUS := UNIT
const TRAIN_RUN := PLAY_W - TRAIN_TURN_RADIUS - ENEMY_SIZE

# Sprite frame animation rate, shared by all animated sprites (independent of movement)
const ANIM_FPS := 15.0

static func rects_collide(a_pos: Vector2, a_size: Vector2, b_pos: Vector2, b_size: Vector2) -> bool:
	return a_pos.x + a_size.x > b_pos.x \
		and a_pos.y + a_size.y > b_pos.y \
		and a_pos.x < b_pos.x + b_size.x \
		and a_pos.y < b_pos.y + b_size.y

static func top_limit(pos: Vector2) -> bool:
	return pos.y < HUD_MARGIN

static func right_limit(pos: Vector2, size: Vector2) -> bool:
	return pos.x + size.x + HUD_MARGIN >= PLAY_W

static func bottom_limit(pos: Vector2, size: Vector2) -> bool:
	return pos.y + size.y >= PLAY_H - HUD_MARGIN

static func left_limit(pos: Vector2) -> bool:
	return pos.x - HUD_MARGIN <= 0

static func randi_limit(limit: int) -> int:
	return randi() % limit
