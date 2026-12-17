extends RefCounted

const C = preload("res://scripts/config.gd")
const SpriteAnim = preload("res://scripts/sprite_anim.gd")

static func spawn(container: Node, items: Array, def: Dictionary, type: String, pos: Vector2, source_size: Vector2) -> void:
	if def.is_empty():
		return
	var w := float(def.get("w", C.ENEMY_SIZE))
	var h := float(def.get("h", C.ENEMY_SIZE))
	var spawn_pos := pos
	if source_size != Vector2.ZERO:
		spawn_pos = pos + (source_size - Vector2(w, h)) / 2.0
	var frames: SpriteFrames = def.get("sprite_frames", null)
	var node := SpriteAnim.node(frames, spawn_pos, 20, Vector2(w, h))
	container.add_child(node)
	items.append({
		"type": type,
		"x": spawn_pos.x,
		"y": spawn_pos.y,
		"w": w,
		"h": h,
		"speed": float(def.get("speed", C.POWERUP_SPEED)),
		"node": node,
	})

static func update(items: Array, delta: float) -> void:
	for i in range(items.size() - 1, -1, -1):
		var p = items[i]
		var speed := float(p.get("speed", C.POWERUP_SPEED))
		p.y = float(p.y) + speed / C.GAME_SPEED * delta
		if float(p.y) > C.PLAY_H:
			free_at(items, i)
			continue
		var node: AnimatedSprite2D = p.node
		node.position = Vector2(float(p.x) + float(p.w) / 2.0, float(p.y) + float(p.h) / 2.0)

static func free_at(items: Array, index: int) -> void:
	var p = items[index]
	var node = p.get("node")
	if is_instance_valid(node):
		node.queue_free()
	items.remove_at(index)
