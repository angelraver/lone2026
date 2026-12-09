extends RefCounted
class_name GameConfig

const BLOCK_UNITY := 10
const SPEED_BACKGROUND_1 := 3
const SHOOT_SPEED := 20
const ENEMY_SHOOT_SPEED := 10
const GAME_SPEED := 0.045
const GAME_WIDTH := 480
const GAME_HEIGHT := 720
const JUMP_HEIGHT := BLOCK_UNITY * 3
const ENEMY_SPEED := 6
const ENEMY_SIZE := BLOCK_UNITY * 4
const PLAYER_SPEED := 5
const HERO_W := BLOCK_UNITY * 4
const HERO_H := BLOCK_UNITY * 4

# Star background (pixels per second, independent of the logic tick)
const STAR_SPEED_SLOW := 45.0
const STAR_SPEED_FAST := 110.0
const STAR_LINE_SPACING := 100.0
const STAR_MAX_OFFSET := 80.0

# Motion speeds in pixels per second (derived from the original per-tick values)
const PLAYER_SPEED_PX := PLAYER_SPEED / GAME_SPEED
const SHOOT_SPEED_PX := SHOOT_SPEED / GAME_SPEED
const ENEMY_SHOOT_SPEED_PX := ENEMY_SHOOT_SPEED / GAME_SPEED
const JUPITER_SPEED := 1.5
const JUPITER_SPEED_PX := JUPITER_SPEED / GAME_SPEED
const POWERUP_SPEED := 3
const POWERUP_SPEED_PX := POWERUP_SPEED / GAME_SPEED

# Train hairpin geometry (see paths.gd). Semicircular turn of this radius,
# so the return lane sits TRAIN_TURN_RADIUS * 2 pixels from the outbound lane.
# TRAIN_RUN leaves room for the arc radius plus the sprite at the screen edge.
const TRAIN_TURN_RADIUS := 40.0
const TRAIN_RUN := GAME_WIDTH - TRAIN_TURN_RADIUS - ENEMY_SIZE

# Sprite frame animation rate, shared by all animated sprites (independent of movement)
const ANIM_FPS := 15.0

static func rects_collide(a_pos: Vector2, a_size: Vector2, b_pos: Vector2, b_size: Vector2) -> bool:
	return a_pos.x + a_size.x > b_pos.x \
		and a_pos.y + a_size.y > b_pos.y \
		and a_pos.x < b_pos.x + b_size.x \
		and a_pos.y < b_pos.y + b_size.y

static func top_limit(pos: Vector2) -> bool:
	return pos.y < BLOCK_UNITY

static func right_limit(pos: Vector2, size: Vector2) -> bool:
	return pos.x + size.x + BLOCK_UNITY >= GAME_WIDTH

static func bottom_limit(pos: Vector2, size: Vector2) -> bool:
	return pos.y + size.y >= GAME_HEIGHT - BLOCK_UNITY

static func left_limit(pos: Vector2) -> bool:
	return pos.x - BLOCK_UNITY <= 0

static func randi_limit(limit: int) -> int:
	return randi() % limit
