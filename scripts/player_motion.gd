extends RefCounted

const C = preload("res://scripts/config.gd")

const BANK_MAX := 0.55
const BANK_RESPONSE := 4.0
const PERSPECTIVE_STRENGTH := 0.3

static func ensure_bank_material(hero: CanvasItem, sprite_width: float) -> ShaderMaterial:
	var mat := hero.material as ShaderMaterial
	if mat == null or mat.shader == null:
		mat = ShaderMaterial.new()
		mat.shader = load("res://scripts/hero_bank.gdshader")
		hero.material = mat
	mat.set_shader_parameter("perspective_strength", PERSPECTIVE_STRENGTH)
	mat.set_shader_parameter("sprite_width", sprite_width)
	if mat.get_shader_parameter("bank_angle") == null:
		mat.set_shader_parameter("bank_angle", 0.0)
	return mat

static func update_bank(hero: CanvasItem, dir_x: float, delta: float, sprite_width: float = 80.0) -> void:
	var mat := ensure_bank_material(hero, sprite_width)
	var target := clampf(dir_x, -1.0, 1.0) * BANK_MAX
	var current := float(mat.get_shader_parameter("bank_angle"))
	var t := 1.0 - exp(-BANK_RESPONSE * delta)
	mat.set_shader_parameter("bank_angle", lerpf(current, target, t))

static func move(hero: AnimatedSprite2D, size: Vector2, speed_px: float, delta: float, keys: Dictionary, banking: bool = true) -> void:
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

	hero.position += Vector2(move_x, move_y)
	var dir_x := 0.0
	if step > 0.0:
		dir_x = clampf(move_x / step, -1.0, 1.0)
	if banking:
		update_bank(hero, dir_x, delta, size.x)
	else:
		var mat := hero.material as ShaderMaterial
		if mat:
			mat.set_shader_parameter("bank_angle", 0.0)
