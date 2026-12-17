extends RefCounted

const C = preload("res://scripts/config.gd")
const SpriteAnim = preload("res://scripts/sprite_anim.gd")

static func spawn_player(container: Node, items: Array, frames: SpriteFrames, pos: Vector2) -> void:
	var node := SpriteAnim.node(frames, pos, 20)
	container.add_child(node)
	items.append({
		"x": pos.x,
		"y": pos.y,
		"w": C.SHOT_SIZE,
		"h": C.SHOT_SIZE,
		"hit": false,
		"node": node,
	})

static func spawn_enemy(container: Node, items: Array, frames: SpriteFrames, pos: Vector2, dir: Vector2) -> void:
	var node := SpriteAnim.node(frames, pos, 20)
	container.add_child(node)
	items.append({
		"x": pos.x,
		"y": pos.y,
		"w": C.SHOT_SIZE,
		"h": C.SHOT_SIZE,
		"dir": dir,
		"hit": false,
		"node": node,
	})

static func free_hit(items: Array) -> void:
	for i in range(items.size() - 1, -1, -1):
		if bool(items[i].get("hit", false)):
			free_at(items, i)

static func update_player(items: Array, delta: float) -> void:
	var step := C.SHOOT_SPEED_PX * delta
	for i in range(items.size() - 1, -1, -1):
		var s = items[i]
		if bool(s.get("hit", false)):
			continue
		s.y = float(s.y) - step
		if float(s.y) < 0.0:
			free_at(items, i)
			continue
		var node: AnimatedSprite2D = s.node
		node.position = Vector2(float(s.x), float(s.y))

static func update_enemy(items: Array, delta: float) -> void:
	var step := C.ENEMY_SHOOT_SPEED_PX * delta
	for i in range(items.size() - 1, -1, -1):
		var s = items[i]
		if bool(s.get("hit", false)):
			continue
		var dir: Vector2 = s.dir
		s.x = float(s.x) + dir.x * step
		s.y = float(s.y) + dir.y * step
		if float(s.x) < -20.0 or float(s.x) > C.PLAY_W + 20.0 \
				or float(s.y) < -20.0 or float(s.y) > C.PLAY_H + 20.0:
			free_at(items, i)
			continue
		var node: AnimatedSprite2D = s.node
		node.position = Vector2(float(s.x), float(s.y))

static func free_at(items: Array, index: int) -> void:
	var s = items[index]
	var node = s.get("node")
	if is_instance_valid(node):
		node.queue_free()
	items.remove_at(index)
