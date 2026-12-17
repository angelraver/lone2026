extends RefCounted

const C = preload("res://scripts/config.gd")

static func move(hero: AnimatedSprite2D, size: Vector2, speed_px: float, delta: float, keys: Dictionary) -> void:
	hero.rotation_degrees = 0.0
	hero.scale = Vector2.ONE

	var step := speed_px * delta
	var move_y := 0.0
	if bool(keys.get("up", false)):
		move_y = 0.0 if C.top_limit(hero.position) else -step
	if bool(keys.get("down", false)):
		move_y = 0.0 if C.bottom_limit(hero.position, size) else step

	var move_x := 0.0
	if bool(keys.get("right", false)):
		move_x = 0.0 if C.right_limit(hero.position, size) else step
	if bool(keys.get("left", false)):
		move_x = 0.0 if C.left_limit(hero.position) else -step

	if bool(keys.get("up", false)) and bool(keys.get("right", false)):
		hero.rotation_degrees = 5.0
		hero.scale.x = 0.92
	elif bool(keys.get("up", false)) and bool(keys.get("left", false)):
		hero.rotation_degrees = -5.0
		hero.scale.x = 0.92

	hero.position += Vector2(move_x, move_y)
