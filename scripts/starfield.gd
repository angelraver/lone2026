extends Node2D
class_name Starfield

const C = preload("res://scripts/config.gd")

var tex_star: Texture2D
var star_lines: Array = []
var star_pool: Array[Sprite2D] = []

func setup(texture: Texture2D) -> void:
	tex_star = texture

func reset() -> void:
	star_lines = [
		{"blocks": " 1            5                3      4         ", "y": 570.0},
		{"blocks": "                      4   6                     ", "y": 470.0},
		{"blocks": "   66      6  1  2     2 6  6                   ", "y": 370.0},
		{"blocks": "  4      5    32                       7        ", "y": 270.0},
		{"blocks": "                       8        6               ", "y": 170.0},
		{"blocks": "               861          6                   ", "y": 70.0},
	]
	# Pre-fill above and below so movement starts seamless with no pop-in.
	var top_y := 70.0
	while top_y > -C.STAR_LINE_SPACING * 2.0:
		top_y -= C.STAR_LINE_SPACING
		star_lines.append(_new_star_line(top_y))
	var bottom_y := 570.0
	while bottom_y < C.PLAY_H + C.STAR_LINE_SPACING:
		bottom_y += C.STAR_LINE_SPACING
		star_lines.append(_new_star_line(bottom_y))
	hide_all()
	_ensure_star_pool(220)

func hide_all() -> void:
	for s in star_pool:
		if is_instance_valid(s):
			s.visible = false

func step_motion(delta: float, _slow: bool = false) -> void:
	var speed := float(C.STAR_SPEED) * C.STAR_SPEED_UNIT_PX
	var amount := speed * delta
	for line in star_lines:
		line.y = float(line.y) + amount
	# Spawn new lines above the playfield so they enter smoothly.
	var top_y := _topmost_y()
	while top_y > -C.STAR_LINE_SPACING:
		top_y -= C.STAR_LINE_SPACING
		star_lines.append(_new_star_line(top_y))
	# Recycle lines that scrolled far below the playfield.
	for i in range(star_lines.size() - 1, -1, -1):
		if float(star_lines[i].y) > C.PLAY_H + C.STAR_MAX_OFFSET:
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
			star.position = Vector2(i * C.STAR_CELL_W, float(line.y) - (int(ch) * C.STAR_DEPTH_STEP))
			star.visible = true
			idx += 1
	for j in range(idx, star_pool.size()):
		star_pool[j].visible = false

func _new_star_line(y: float) -> Dictionary:
	var blocks := ""
	for i in range(int(C.PLAY_W / C.STAR_CELL_W)):
		var block := " "
		if C.randi_limit(10) == 1:
			block = str(C.randi_limit(8) + 1)
		blocks = blocks + block
	return {"blocks": blocks, "y": y}
