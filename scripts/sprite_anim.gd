extends RefCounted
class_name SpriteAnim

const C = preload("res://scripts/config.gd")

static func frames(tex: Texture2D, frames: int, fps: float = -1.0, loop: bool = true) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation(&"default")
	sf.add_animation(&"move")
	sf.set_animation_speed(&"move", C.ANIM_FPS if fps <= 0.0 else fps)
	sf.set_animation_loop(&"move", loop)
	var n := maxi(1, frames)
	if tex.get_height() % n != 0:
		push_warning("Sprite strip %s height %d not divisible by %d frames" % [tex.resource_path, tex.get_height(), n])
	var fh := float(tex.get_height()) / float(n)
	for i in range(n):
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(0.0, float(i) * fh, float(tex.get_width()), fh)
		sf.add_frame(&"move", at)
	return sf

static func node(frames: SpriteFrames, pos: Vector2, z: int, size: Vector2 = Vector2.ZERO) -> AnimatedSprite2D:
	var a := AnimatedSprite2D.new()
	a.sprite_frames = frames
	if size != Vector2.ZERO:
		a.centered = true
		a.position = pos + size / 2.0
	else:
		a.centered = false
		a.position = pos
	a.z_index = z
	a.play(&"move")
	return a
