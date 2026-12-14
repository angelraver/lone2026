extends RefCounted
class_name HitTint

const TINT_COLOR := Color(1.0, 0.2, 0.2, 1.0)
const PULSE_SPEED := 10.0
const PULSE_SPEED_CRITICAL := 20.0

static func should_activate(hits: int, hp: int) -> bool:
	return hp > 0 and float(hits) >= float(hp) / 2.0

static func is_critical(hits: int, hp: int) -> bool:
	if hp <= 0:
		return false
	return float(hp - hits) <= float(hp) / 5.0

static func pulse_speed(hits: int, hp: int) -> float:
	if is_critical(hits, hp):
		return PULSE_SPEED_CRITICAL
	if should_activate(hits, hp):
		return PULSE_SPEED
	return 0.0

static func tick(node: CanvasItem, time_sec: float, speed: float = PULSE_SPEED) -> void:
	if not is_instance_valid(node):
		return
	var t := (sin(time_sec * speed) + 1.0) * 0.5
	node.modulate = Color.WHITE.lerp(TINT_COLOR, t)

static func reset(node: CanvasItem) -> void:
	if is_instance_valid(node):
		node.modulate = Color.WHITE
