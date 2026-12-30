extends Node2D
class_name Starfield

const STAR_TEXTURE_PATH := "res://assets/images/star.png"
const DEFAULT_SPEED := 1
const DEFAULT_Z := 0
const DEFAULT_INTENSITY := 0.10
const SPEED_UNIT_PX := 30.0

var speed: int = DEFAULT_SPEED
var intensity: float = DEFAULT_INTENSITY
var field_size := Vector2(720.0, 720.0)
var cell_w := 10.0
var line_spacing := 100.0
var depth_levels := 8
var depth_step := 10.0
var tex_star: Texture2D
var star_lines: Array = []
var star_pool: Array[Sprite2D] = []

func setup(texture: Texture2D = null, size: Vector2 = Vector2.ZERO, density: float = -1.0) -> void:
	tex_star = texture if texture != null else load(STAR_TEXTURE_PATH)
	if size.x > 0.0 and size.y > 0.0:
		field_size = size
	if density >= 0.0:
		intensity = clampf(density, 0.0, 1.0)

func set_speed(value: int) -> void:
	speed = maxi(0, value)

func reset_speed() -> void:
	speed = DEFAULT_SPEED

func set_z(value: int) -> void:
	z_index = value

func reset_z() -> void:
	z_index = DEFAULT_Z

func set_intensity(value: float) -> void:
	intensity = clampf(value, 0.0, 1.0)

func reset_intensity() -> void:
	intensity = DEFAULT_INTENSITY

func _max_offset() -> float:
	return float(depth_levels) * depth_step

func _cols() -> int:
	return maxi(1, int(ceil(field_size.x / maxf(1.0, cell_w))))

func _visible_row_count() -> int:
	return maxi(1, int(ceil(field_size.y / maxf(1.0, line_spacing))) + 3)

func reset() -> void:
	star_lines.clear()
	var h := maxf(1.0, field_size.y)
	var spacing := maxf(1.0, line_spacing)
	var y := -spacing * 2.0
	while y <= h + spacing:
		star_lines.append(_new_star_line(y))
		y += spacing
	hide_all()
	_ensure_star_pool(int(ceil(float(_cols() * _visible_row_count()) * maxf(0.1, intensity) * 2.0)))

func hide_all() -> void:
	for s in star_pool:
		if is_instance_valid(s):
			s.visible = false

func step_motion(delta: float) -> void:
	var amount := float(speed) * SPEED_UNIT_PX * delta
	for line in star_lines:
		line.y = float(line.y) + amount
	var spacing := maxf(1.0, line_spacing)
	# Spawn new lines above the field so they enter smoothly.
	var top_y := _topmost_y()
	while top_y > -spacing:
		top_y -= spacing
		star_lines.append(_new_star_line(top_y))
	# Recycle lines that scrolled far below the field.
	var bottom_limit := maxf(1.0, field_size.y) + _max_offset()
	for i in range(star_lines.size() - 1, -1, -1):
		if float(star_lines[i].y) > bottom_limit:
			star_lines.remove_at(i)
	_place_stars()

func _topmost_y() -> float:
	if star_lines.is_empty():
		return 0.0
	var min_y := float(star_lines[0].y)
	for line in star_lines:
		min_y = minf(min_y, float(line.y))
	return min_y

func _ensure_star_pool(n: int) -> void:
	while star_pool.size() < n:
		var star := Sprite2D.new()
		star.texture = tex_star
		star.centered = false
		star.visible = false
		star.z_index = 0
		add_child(star)
		star_pool.append(star)

func _place_stars() -> void:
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
			star.position = Vector2(i * cell_w, float(line.y) - (int(ch) * depth_step))
			star.visible = true
			idx += 1
	for j in range(idx, star_pool.size()):
		star_pool[j].visible = false

func _new_star_line(y: float) -> Dictionary:
	var blocks := ""
	for i in range(_cols()):
		var block := " "
		if randf() < intensity:
			block = str(randi() % depth_levels + 1)
		blocks += block
	return {"blocks": blocks, "y": y}
