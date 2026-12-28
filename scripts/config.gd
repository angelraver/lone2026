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

const SHOT_SPEED_PX := 444.0
const ENEMY_SHOT_SPEED_PX := 222.0
const LOGIC_TICK := 0.045
const ENEMY_SPEED_PX := 133.0
const ENEMY_SIZE := UNIT
const PLAYER_SPEED_PX := 178.0
const HERO_W := 80.0
const HERO_H := 72.0
const PATH_SAMPLE_PX := 4.0

# HUD / layout
const HUD_MARGIN := 10.0
const HUD_LINE_H := 30.0

# Star background (pixels per second)
static var STAR_SPEED := 1
const STAR_SPEED_UNIT_PX := 30.0
const STAR_LINE_SPACING := 100.0
const STAR_MAX_OFFSET := 80.0
const STAR_CELL_W := 10.0
const STAR_DEPTH_STEP := 10.0

# Shots
const SHOT_SIZE := 10.0

# Vertical laser beam
const LASER_WARN_SEC := 0.55
const LASER_EXTEND_PX_PER_SEC := 2200.0
const LASER_ACTIVE_SEC := 0.9
const LASER_WIDTH_PX := 24.0
const LASER_MAX_LEN_PX := PLAY_H
const LASER_DAMAGE_EVERY_SEC := 0.12
const LASER_ORIGIN_INSET_PX := 10.0

const POWERUP_SPEED_PX := 67.0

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

static func read_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("GameConfig: could not open %s" % path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("GameConfig: could not open %s" % path)
		return {}
	var bytes := file.get_buffer(file.get_length())
	file.close()
	var text := ""
	if bytes.size() >= 2 and bytes[0] == 0xFF and bytes[1] == 0xFE:
		text = bytes.get_string_from_utf16()
	elif bytes.size() >= 2 and bytes[0] == 0xFE and bytes[1] == 0xFF:
		var swapped := PackedByteArray()
		swapped.resize(bytes.size())
		for i in range(0, bytes.size() - 1, 2):
			swapped[i] = bytes[i + 1]
			swapped[i + 1] = bytes[i]
		text = swapped.get_string_from_utf16()
	else:
		text = bytes.get_string_from_utf8()
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("GameConfig: invalid JSON in %s" % path)
		return {}
	return parsed
