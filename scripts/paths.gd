extends RefCounted
class_name Paths

const C = preload("res://scripts/config.gd")

# Path registry. Add a new path by adding a function and registering it in PATHS.
# Each point is a Vector3(x, y, r_degrees). r = NAN means "no rotation".

static var _registry: Dictionary = {}

static func build_path(path_name: String, ctx: Dictionary) -> Array[Vector3]:
	if _registry.is_empty():
		_registry = path_registry()
	var fn = _registry.get(path_name, null)
	if fn == null:
		return []
	return fn.call(ctx)

static func _step(name: String, x: float, y: float, unity: float) -> Dictionary:
	match name:
		"U": return _u(x, y, unity)
		"UR": return _ur(x, y, unity)
		"RD": return _rd(x, y, unity)
		"D": return _d(x, y, unity)
		"DL": return _dl(x, y, unity)
		"LU": return _lu(x, y, unity)
		_: return {"x": x, "y": y, "r": 0.0}

static func build_curve(curve_name: String, x: float, y: float, unity: float, no_rotate: bool = false) -> Array[Vector3]:
	var pattern: Array = []
	match curve_name:
		"3-6":
			pattern = ["DL","DL","DL","DL","DL","DL","DL","DL","DL","DL","DL","DL","DL","DL","DL"]
		"6-9":
			pattern = ["LU","LU","LU","LU","LU","LU","LU","LU","LU","LU","LU","LU","LU","LU","LU"]
		"12-3-6":
			pattern = ["RD","RD","RD","RD","D","D","D","D","D","D","DL","DL","DL","DL"]
		"6-9-12":
			pattern = ["LU","LU","LU","LU","U","U","U","U","U","U","UR","UR","UR","UR"]
		"zigzag-down-right":
			pattern = [
				"RD","RD","RD","RD","RD","RD","RD","RD",
				"RD","RD","RD","RD","RD","RD","RD","RD",
				"DL","DL","DL","DL","DL","DL","DL","DL",
				"DL","DL","DL","DL","DL","DL","DL","DL"
			]
		"zigzag-down-left":
			pattern = [
				"DL","DL","DL","DL","DL","DL","DL","DL",
				"DL","DL","DL","DL","DL","DL","DL","DL",
				"RD","RD","RD","RD","RD","RD","RD","RD",
				"RD","RD","RD","RD","RD","RD","RD","RD"
			]
		_:
			pattern = []
	var positions: Array[Vector3] = []
	var ax := x
	var ay := y
	for p in pattern:
		var pos: Dictionary = _step(p, ax, ay, unity)
		ax = pos.x
		ay = pos.y
		var r := NAN if no_rotate else float(pos.r)
		positions.append(Vector3(ax, ay, r))
	return positions

static func _u(x: float, y: float, unity: float) -> Dictionary:
	return {"x": x, "y": y - unity / 2.0, "r": 0.0}

static func _ur(x: float, y: float, unity: float) -> Dictionary:
	return {"x": x + unity / 4.0, "y": y - unity / 4.0, "r": 45.0}

static func _rd(x: float, y: float, unity: float) -> Dictionary:
	return {"x": x + unity / 4.0, "y": y + unity / 4.0, "r": 135.0}

static func _d(x: float, y: float, unity: float) -> Dictionary:
	return {"x": x, "y": y + unity / 2.0, "r": 180.0}

static func _dl(x: float, y: float, unity: float) -> Dictionary:
	return {"x": x - unity / 4.0, "y": y + unity / 4.0, "r": 225.0}

static func _lu(x: float, y: float, unity: float) -> Dictionary:
	return {"x": x - unity / 4.0, "y": y - unity / 4.0, "r": 315.0}

# --- Path implementations (ctx: x,y,w,h,s,type) ---

static func _zigzag_down(ctx: Dictionary, start_dir: int) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var spacing := C.PATH_SAMPLE_PX
	var x := float(ctx.x)
	var y := float(ctx.y)
	var dir := start_dir # +1 = down-right, -1 = down-left
	var amplitude := C.UNIT
	var leg_steps := maxi(2, int(round(amplitude / (spacing * 0.70710678))))
	var turn_radius := C.UNIT
	var turn_angle := PI * 0.5
	var turn_steps := maxi(4, int(round((turn_angle * turn_radius) / spacing)))
	var angle_step := turn_angle / float(turn_steps)
	var cycles := 12
	for _c in range(cycles):
		var h0 := 135.0 if dir > 0 else 225.0
		var move := Vector2(sin(deg_to_rad(h0)), -cos(deg_to_rad(h0)))
		for _i in range(leg_steps):
			x += move.x * spacing
			y += move.y * spacing
			positions.append(Vector3(x, y, h0))
		# Smooth 90-degree arc through straight-down (180) to the opposite diagonal.
		var turn_sign := 1.0 if dir > 0 else -1.0 # +1 clockwise, -1 counter-clockwise
		var h0r := deg_to_rad(h0)
		var normal := Vector2(cos(h0r), sin(h0r)) * turn_sign
		var center := Vector2(x, y) + normal * turn_radius
		for i in range(1, turn_steps + 1):
			var a := angle_step * float(i)
			var h := h0 + turn_sign * rad_to_deg(a)
			var hr := deg_to_rad(h)
			var nh := Vector2(cos(hr), sin(hr)) * turn_sign
			var p := center - nh * turn_radius
			positions.append(Vector3(p.x, p.y, h))
		dir = -dir
		var h1 := 135.0 if dir > 0 else 225.0
		var h1r := deg_to_rad(h1)
		var end_nh := Vector2(cos(h1r), sin(h1r)) * turn_sign
		var end_p := center - end_nh * turn_radius
		x = end_p.x
		y = end_p.y
	return positions

static func path_zigzag_down_right(ctx: Dictionary) -> Array[Vector3]:
	return _zigzag_down(ctx, 1)

static func path_zigzag_down_left(ctx: Dictionary) -> Array[Vector3]:
	return _zigzag_down(ctx, -1)

# Train hairpin: straight run, smooth tangent 180-degree turn, straight return.
# dir = +1 moves right, turns down and returns left; dir = -1 is the mirror
# (moves left, turns up and returns right). Points are sampled at ~speed spacing
# along the travel path so the enemy keeps a constant speed through the curve.
static func _train_hairpin(ctx: Dictionary, dir: int) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var spacing := C.PATH_SAMPLE_PX
	var s := float(dir)
	var x := float(ctx.x)
	var y := float(ctx.y)
	var run := C.TRAIN_RUN
	var radius := C.TRAIN_TURN_RADIUS

	var h0 := 90.0 * s
	var out_end := _append_straight(positions, Vector2(x, y), Vector2(s, 0.0), run, h0, spacing)

	var center := out_end + radius * Vector2(cos(deg_to_rad(h0)), sin(deg_to_rad(h0)))
	var steps := maxi(1, int(round(PI * radius / spacing)))
	for i in range(1, steps + 1):
		var h := h0 + 180.0 * float(i) / float(steps)
		var rad := deg_to_rad(h)
		var pos := center - radius * Vector2(cos(rad), sin(rad))
		positions.append(Vector3(pos.x, pos.y, h))

	var h1 := h0 + 180.0
	var arc_end := center - radius * Vector2(cos(deg_to_rad(h1)), sin(deg_to_rad(h1)))
	var in_dir := Vector2(sin(deg_to_rad(h1)), -cos(deg_to_rad(h1)))
	# Extend exit leg so the full body clears the screen before the path ends.
	_append_straight(positions, arc_end, in_dir, run + C.UNIT * 2.0, h1, spacing)
	return positions

static func _append_straight(positions: Array[Vector3], from: Vector2, dir: Vector2, length: float, rot: float, spacing: float) -> Vector2:
	var steps := maxi(1, int(round(length / spacing)))
	var step := length / float(steps)
	for i in range(1, steps + 1):
		var p := from + dir * (step * float(i))
		positions.append(Vector3(p.x, p.y, rot))
	return from + dir * length

static func path_right_then_curve_to_down_then_to_left(ctx: Dictionary) -> Array[Vector3]:
	return _train_hairpin(ctx, 1)

static func path_left_then_curve_to_up_then_to_right(ctx: Dictionary) -> Array[Vector3]:
	return _train_hairpin(ctx, -1)

static func _path_target(ctx: Dictionary) -> Vector2:
	var value = ctx.get("target", null)
	if typeof(value) == TYPE_ARRAY:
		var arr: Array = value
		return Vector2(float(arr[0]) if arr.size() > 0 else 0.0, float(arr[1]) if arr.size() > 1 else 0.0)
	if typeof(value) == TYPE_DICTIONARY:
		var d: Dictionary = value
		return Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
	if typeof(value) == TYPE_VECTOR2:
		return value
	return Vector2.ZERO

static func path_quiet(ctx: Dictionary) -> Array[Vector3]:
	var pos := _path_target(ctx) if bool(ctx.get("has_target", false)) else Vector2(float(ctx.get("x", 0.0)), float(ctx.get("y", 0.0)))
	return [Vector3(pos.x, pos.y, NAN), Vector3(pos.x, pos.y, NAN)]

static func path_small_circle(ctx: Dictionary) -> Array[Vector3]:
	return _circle_path(ctx, false, maxf(1.0, maxf(float(ctx.get("w", C.ENEMY_SIZE)), float(ctx.get("h", C.ENEMY_SIZE)))))

static func path_small_circle_counter(ctx: Dictionary) -> Array[Vector3]:
	return _circle_path(ctx, true, maxf(1.0, maxf(float(ctx.get("w", C.ENEMY_SIZE)), float(ctx.get("h", C.ENEMY_SIZE)))))

static func path_larger_circle(ctx: Dictionary) -> Array[Vector3]:
	return _circle_path(ctx, false, Vector2(C.PLAY_W / 2.0, C.PLAY_H / 2.0).length(), PI / 2.0)

static func path_larger_circle_counter(ctx: Dictionary) -> Array[Vector3]:
	return _circle_path(ctx, true, Vector2(C.PLAY_W / 2.0, C.PLAY_H / 2.0).length(), PI / 2.0)

static func path_big_circle(ctx: Dictionary) -> Array[Vector3]:
	return _circle_path(ctx, false, Vector2(C.PLAY_W / 2.0, C.PLAY_H / 2.0).length() / 3.0, PI / 2.0)

static func path_big_circle_counter(ctx: Dictionary) -> Array[Vector3]:
	return _circle_path(ctx, true, Vector2(C.PLAY_W / 2.0, C.PLAY_H / 2.0).length() / 3.0, PI / 2.0)

static func _circle_path(ctx: Dictionary, mirror: bool, radius: float, start_angle_override: float = NAN) -> Array[Vector3]:
	var origin := Vector2(float(ctx.get("x", 0.0)), float(ctx.get("y", 0.0)))
	var target := _path_target(ctx) if bool(ctx.get("has_target", false)) else origin
	var positions := path_origin_to_target(ctx)
	radius = maxf(1.0, radius)
	var start_angle := start_angle_override
	if is_nan(start_angle):
		start_angle = 3.0 * PI / 4.0 if mirror else PI / 4.0
	var angle_sign := 1.0 if mirror else -1.0
	var center := target - radius * Vector2(cos(start_angle), sin(start_angle))
	var steps := maxi(8, int(ceil(TAU * radius / C.PATH_SAMPLE_PX)))
	for i in range(1, steps + 1):
		var a := start_angle + angle_sign * TAU * float(i) / float(steps)
		var p := center + radius * Vector2(cos(a), sin(a))
		if i == steps:
			p = target
		positions.append(Vector3(p.x, p.y, NAN))
	return positions

static func path_origin_to_target(ctx: Dictionary) -> Array[Vector3]:
	var origin := Vector2(float(ctx.get("x", 0.0)), float(ctx.get("y", 0.0)))
	var target := _path_target(ctx) if bool(ctx.get("has_target", false)) else origin
	var delta := target - origin
	var dist := delta.length()
	var speed := C.PATH_SAMPLE_PX
	if dist < 0.001:
		return [Vector3(origin.x, origin.y, NAN), Vector3(target.x, target.y, NAN)]
	var dir := delta / dist
	var positions: Array[Vector3] = [Vector3(origin.x, origin.y, NAN)]
	var steps := maxi(1, int(ceil(dist / speed)))
	for i in range(1, steps + 1):
		var t := minf(dist, speed * float(i))
		var p := origin + dir * t
		positions.append(Vector3(p.x, p.y, NAN))
	return positions

static func path_z_path(ctx: Dictionary) -> Array[Vector3]:
	var origin := Vector2(float(ctx.get("x", 0.0)), float(ctx.get("y", 0.0)))
	var target := _path_target(ctx) if bool(ctx.get("has_target", false)) else origin
	var dx := target.x - origin.x
	var dy := target.y - origin.y
	var adx := absf(dx)
	var ady := absf(dy)
	var speed := C.PATH_SAMPLE_PX
	if adx < 0.001 and ady < 0.001:
		return [Vector3(origin.x, origin.y, NAN), Vector3(target.x, target.y, NAN)]
	var sx := 1.0 if dx >= 0.0 else -1.0
	var seg := (adx + ady) / 2.0
	var p0 := origin
	var p1 := origin + Vector2(sx * seg, 0.0)
	var p2 := p1 + Vector2(-sx * ady, dy)
	var p3 := target
	var positions: Array[Vector3] = [Vector3(p0.x, p0.y, NAN)]
	if seg > 0.001:
		_append_straight(positions, p0, Vector2(sx, 0.0), seg, NAN, speed)
	if ady > 0.001:
		_append_diagonal(positions, p1, p2, speed)
	var last := Vector2(positions[positions.size() - 1].x, positions[positions.size() - 1].y)
	var tail_len := last.distance_to(p3)
	if tail_len > 0.001:
		_append_straight(positions, last, (p3 - last).normalized(), tail_len, NAN, speed)
	positions[positions.size() - 1] = Vector3(p3.x, p3.y, NAN)
	return positions

static func apply_movement_rotations(points: Array[Vector3], down_rotation: float = 0.0) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var size := points.size()
	var last_rotation := down_rotation
	for i in range(size):
		var p: Vector3 = points[i]
		var from := p
		var to: Vector3 = p
		if i + 1 < size:
			to = points[i + 1]
		elif i > 0:
			from = points[i - 1]
		var delta := Vector2(to.x - from.x, to.y - from.y)
		var r := last_rotation
		if delta.length_squared() > 0.0001:
			if absf(delta.x) >= absf(delta.y):
				r = down_rotation + (-90.0 if delta.x > 0.0 else 90.0)
			else:
				r = down_rotation + (0.0 if delta.y > 0.0 else 180.0)
		elif is_nan(p.z):
			r = last_rotation
		else:
			r = p.z
		last_rotation = r
		out.append(Vector3(p.x, p.y, r))
	return out

static func path_lawnmower_sweep_down(ctx: Dictionary) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var x := float(ctx.get("x", 0.0))
	var y := float(ctx.get("y", 0.0))
	var w := float(ctx.get("w", C.ENEMY_SIZE))
	var h := float(ctx.get("h", C.ENEMY_SIZE))
	var speed := C.PATH_SAMPLE_PX
	var step_down := maxf(1.0, float(ctx.get("step_down", h)))
	var tail_trail := maxf(0.0, float(ctx.get("tail_trail", 0.0)))
	var left := 0.0
	var right := C.PLAY_W - w
	var pass_len := maxf(1.0, (right - left) + step_down)
	var y_limit := C.PLAY_H + h + step_down * tail_trail / pass_len
	var dir := int(ctx.get("dir", 1 if x <= C.PLAY_W / 2.0 else -1))
	if dir == 0:
		dir = 1
	positions.append(Vector3(x, y, NAN))
	var guard := 0
	while y < y_limit and guard < 512:
		guard += 1
		var target_x := right if dir > 0 else left
		var dx := target_x - x
		if absf(dx) > 0.001:
			var steps_x := maxi(1, int(ceil(absf(dx) / speed)))
			for i in range(1, steps_x + 1):
				var nx := x + signf(dx) * minf(absf(dx), speed * float(i))
				positions.append(Vector3(nx, y, NAN))
			x = target_x
		var dy := minf(step_down, y_limit - y)
		if dy <= 0.001:
			break
		var steps_y := maxi(1, int(ceil(absf(dy) / speed)))
		for i in range(1, steps_y + 1):
			var ny := y + minf(dy, speed * float(i))
			positions.append(Vector3(x, ny, NAN))
		y += dy
		dir = -dir
	return positions

static func path_vertical_to_target(ctx: Dictionary) -> Array[Vector3]:
	var origin := Vector2(float(ctx.get("x", 0.0)), float(ctx.get("y", 0.0)))
	var target := _path_target(ctx)
	var x := target.x if bool(ctx.get("has_target", false)) else origin.x
	var start_y := origin.y
	var speed := C.PATH_SAMPLE_PX
	var positions: Array[Vector3] = [Vector3(x, start_y, NAN)]
	var delta_y := target.y - start_y
	if absf(delta_y) < 0.001:
		positions.append(Vector3(x, start_y, NAN))
		return positions
	var dir := signf(delta_y)
	var steps := maxi(1, int(ceil(absf(delta_y) / speed)))
	for i in range(1, steps + 1):
		var y := start_y + dir * minf(absf(delta_y), speed * float(i))
		positions.append(Vector3(x, y, NAN))
	return positions

static func path_top_down(ctx: Dictionary) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var ey: float = ctx.y
	var speed := C.PATH_SAMPLE_PX
	var i := 0.0
	while i < C.PLAY_H:
		ey = ey + speed
		positions.append(Vector3(float(ctx.x), ey, 0.0))
		i = i + speed
	return positions

static func path_top_down_random(ctx: Dictionary) -> Array[Vector3]:
	var w := float(ctx.get("w", C.ENEMY_SIZE))
	var max_x := maxf(0.0, C.PLAY_W - w)
	var target_x := float(C.randi_limit(max(1, int(max_x) + 1)))
	return path_linear({"x": ctx.x, "y": ctx.y}, {"x": target_x, "y": C.PLAY_H}, C.PATH_SAMPLE_PX)

static func path_vertical_point(ctx: Dictionary) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var x := float(ctx.x)
	var start_y := float(ctx.y)
	var target_y := C.PLAY_H / 5.0
	var speed := C.PATH_SAMPLE_PX
	var total := target_y - start_y
	if absf(total) < 0.001:
		positions.append(Vector3(x, target_y, NAN))
		return positions
	var dir := signf(total)
	var steps := maxi(1, int(ceil(absf(total) / speed)))
	for i in range(1, steps + 1):
		var y := start_y + dir * minf(absf(total), speed * float(i))
		positions.append(Vector3(x, y, NAN))
	return positions



static func path_go_back_mid(ctx: Dictionary) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var y := float(ctx.y)
	var w := float(ctx.get("w", C.ENEMY_SIZE))
	var speed := C.PATH_SAMPLE_PX
	var left := 0.0
	var right := C.PLAY_W - w
	var center := float(ctx.x)
	var segments: Array[Vector2] = [
		Vector2(center, right),
		Vector2(right, center),
		Vector2(center, left),
		Vector2(left, center),
	]
	for seg: Vector2 in segments:
		var from_x: float = seg.x
		var to_x: float = seg.y
		var total: float = to_x - from_x
		if absf(total) < 0.001:
			continue
		var dir := signf(total)
		var steps := maxi(1, int(ceil(absf(total) / speed)))
		for i in range(1, steps + 1):
			var x: float = from_x + dir * minf(absf(total), speed * float(i))
			positions.append(Vector3(x, y, NAN))
	return positions

static func path_border_clock(ctx: Dictionary) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var speed := C.PATH_SAMPLE_PX
	var w := maxf(0.0, float(ctx.get("w", C.ENEMY_SIZE)))
	var h := maxf(0.0, float(ctx.get("h", C.ENEMY_SIZE)))
	var start := Vector2(float(ctx.x), float(ctx.y))
	var right := maxf(0.0, C.PLAY_W - w)
	var bottom := maxf(0.0, C.PLAY_H - h)
	var left := 0.0
	positions.append(Vector3(start.x, start.y, NAN))
	var cursor := start
	if absf(right - cursor.x) >= 0.001:
		var dx := right - cursor.x
		cursor = _append_straight(positions, cursor, Vector2.RIGHT if dx > 0.0 else Vector2.LEFT, absf(dx), NAN, speed)
	if absf(bottom - cursor.y) >= 0.001:
		var dy := bottom - cursor.y
		cursor = _append_straight(positions, cursor, Vector2.DOWN if dy > 0.0 else Vector2.UP, absf(dy), NAN, speed)
	if absf(left - cursor.x) >= 0.001:
		var dx := left - cursor.x
		cursor = _append_straight(positions, cursor, Vector2.RIGHT if dx > 0.0 else Vector2.LEFT, absf(dx), NAN, speed)
	if absf(start.y - cursor.y) >= 0.001:
		var dy := start.y - cursor.y
		cursor = _append_straight(positions, cursor, Vector2.DOWN if dy > 0.0 else Vector2.UP, absf(dy), NAN, speed)
	if absf(start.x - cursor.x) >= 0.001:
		var dx := start.x - cursor.x
		cursor = _append_straight(positions, cursor, Vector2.RIGHT if dx > 0.0 else Vector2.LEFT, absf(dx), NAN, speed)
	return positions

static func path_border_counter_clock(ctx: Dictionary) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var speed := C.PATH_SAMPLE_PX
	var w := maxf(0.0, float(ctx.get("w", C.ENEMY_SIZE)))
	var h := maxf(0.0, float(ctx.get("h", C.ENEMY_SIZE)))
	var start := Vector2(float(ctx.x), float(ctx.y))
	var right := maxf(0.0, C.PLAY_W - w)
	var bottom := maxf(0.0, C.PLAY_H - h)
	var left := 0.0
	positions.append(Vector3(start.x, start.y, NAN))
	var cursor := start
	if absf(left - cursor.x) >= 0.001:
		var dx := left - cursor.x
		cursor = _append_straight(positions, cursor, Vector2.RIGHT if dx > 0.0 else Vector2.LEFT, absf(dx), NAN, speed)
	if absf(bottom - cursor.y) >= 0.001:
		var dy := bottom - cursor.y
		cursor = _append_straight(positions, cursor, Vector2.DOWN if dy > 0.0 else Vector2.UP, absf(dy), NAN, speed)
	if absf(right - cursor.x) >= 0.001:
		var dx := right - cursor.x
		cursor = _append_straight(positions, cursor, Vector2.RIGHT if dx > 0.0 else Vector2.LEFT, absf(dx), NAN, speed)
	if absf(start.y - cursor.y) >= 0.001:
		var dy := start.y - cursor.y
		cursor = _append_straight(positions, cursor, Vector2.DOWN if dy > 0.0 else Vector2.UP, absf(dy), NAN, speed)
	if absf(start.x - cursor.x) >= 0.001:
		var dx := start.x - cursor.x
		cursor = _append_straight(positions, cursor, Vector2.RIGHT if dx > 0.0 else Vector2.LEFT, absf(dx), NAN, speed)
	return positions

static func _append_diagonal(positions: Array[Vector3], from: Vector2, to: Vector2, spacing: float) -> Vector2:
	var delta := to - from
	var dist := delta.length()
	if dist < 0.001:
		return to
	var steps := maxi(1, int(round(dist / spacing)))
	var step := dist / float(steps)
	var dir := delta / dist
	for i in range(1, steps + 1):
		var p := from + dir * (step * float(i))
		positions.append(Vector3(p.x, p.y, NAN))
	positions[positions.size() - 1] = Vector3(to.x, to.y, NAN)
	return to

static func path_border_diamond(ctx: Dictionary) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var speed := C.PATH_SAMPLE_PX
	var w := maxf(0.0, float(ctx.get("w", C.ENEMY_SIZE)))
	var h := maxf(0.0, float(ctx.get("h", C.ENEMY_SIZE)))
	var limit := maxf(0.0, minf(C.PLAY_W, C.PLAY_H) - maxf(w, h))
	var start := Vector2(
		clampf(float(ctx.x), 0.0, limit),
		clampf(float(ctx.y), 0.0, maxf(0.0, limit - float(ctx.x)))
	)
	var top := Vector2(start.x + start.y, 0.0)
	var right := Vector2(limit, limit - start.x - start.y)
	var bottom := Vector2(limit - start.x - start.y, limit)
	var left := Vector2(0.0, start.x + start.y)
	positions.append(Vector3(start.x, start.y, NAN))
	var cursor := start
	cursor = _append_diagonal(positions, cursor, top, speed)
	cursor = _append_diagonal(positions, cursor, right, speed)
	cursor = _append_diagonal(positions, cursor, bottom, speed)
	cursor = _append_diagonal(positions, cursor, left, speed)
	cursor = _append_diagonal(positions, cursor, start, speed)
	return positions

static func path_border_counter_diamond(ctx: Dictionary) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var speed := C.PATH_SAMPLE_PX
	var w := maxf(0.0, float(ctx.get("w", C.ENEMY_SIZE)))
	var h := maxf(0.0, float(ctx.get("h", C.ENEMY_SIZE)))
	var limit := maxf(0.0, minf(C.PLAY_W, C.PLAY_H) - maxf(w, h))
	var start := Vector2(
		clampf(float(ctx.x), 0.0, limit),
		clampf(float(ctx.y), 0.0, clampf(float(ctx.x), 0.0, limit))
	)
	var a := start.x - start.y
	var top := Vector2(a, 0.0)
	var left := Vector2(0.0, a)
	var bottom := Vector2(limit - a, limit)
	var right := Vector2(limit, limit - a)
	positions.append(Vector3(start.x, start.y, NAN))
	var cursor := start
	cursor = _append_diagonal(positions, cursor, top, speed)
	cursor = _append_diagonal(positions, cursor, left, speed)
	cursor = _append_diagonal(positions, cursor, bottom, speed)
	cursor = _append_diagonal(positions, cursor, right, speed)
	cursor = _append_diagonal(positions, cursor, start, speed)
	return positions

static func path_linear(origin: Dictionary, target: Dictionary, speed: float) -> Array[Vector3]:
	var distance_x: float = target.x - origin.x
	var distance_y: float = target.y - origin.y
	var y_steps: float = distance_y / speed
	var x_steps: float = abs(distance_x / (speed / 4.0))
	var x_steps_in_y_distance: float = 0.0
	if x_steps != 0:
		x_steps_in_y_distance = y_steps / x_steps
	var y_steps_limit: float = (C.PLAY_H - target.y) / speed
	var current_x_serie := 0
	var count_series := 0.0
	var positions: Array[Vector3] = []
	var total := int(y_steps + y_steps_limit)
	for idx in range(total):
		if x_steps_in_y_distance != 0 and count_series >= x_steps_in_y_distance:
			current_x_serie += 1
			count_series = 0.0
		var py: float
		if target.y < origin.y:
			py = origin.y - (speed * idx)
		else:
			py = origin.y + (speed * idx)
		var px: float
		if target.x < C.PLAY_W / 2.0:
			px = origin.x - (speed / 4.0 * current_x_serie)
		else:
			px = origin.x + (speed / 4.0 * current_x_serie)
		positions.append(Vector3(px, py, 0.0))
		count_series += 1.0
	return positions

static func path_linear_segment_h(origin: Dictionary, target: Dictionary, speed: float) -> Array[Vector3]:
	var distance_x: float = target.x - origin.x
	var distance_y: float = target.y - origin.y
	var x_steps: int = int(round(abs(distance_x) / speed))
	var y_speed: float = 0.0
	if x_steps != 0:
		y_speed = distance_y / x_steps
	var positions: Array[Vector3] = []
	var y: float = origin.y
	var x: float = origin.x
	var r: float = float(target.get("r", 0.0))
	for i in range(x_steps):
		if origin.x < target.x:
			x = x + speed
		else:
			x = x - speed
		y = y + y_speed
		positions.append(Vector3(x, y, r))
	return positions

# Angular bounce: a 45-degree descent that reflects off a side border with an
# equal, opposite angle, then keeps falling to the bottom. start_dir = -1 starts
# down-left (bounces off the left border); +1 starts down-right (right border).
# The corner is chamfered so the direction/rotation change reads as a smooth turn.
static func _angular_bounce(ctx: Dictionary, start_dir: int) -> Array[Vector3]:
	var positions: Array[Vector3] = []
	var spacing := C.PATH_SAMPLE_PX
	var w := float(ctx.get("w", C.UNIT))
	var x := float(ctx.x)
	var y := float(ctx.y)
	var down_left := Vector2(-1.0, 1.0).normalized()
	var down_right := Vector2(1.0, 1.0).normalized()
	var dir := down_left if start_dir < 0 else down_right
	var rot := 45.0 if start_dir < 0 else 315.0
	var dir2 := down_right if start_dir < 0 else down_left
	var rot2 := 315.0 if start_dir < 0 else 45.0
	var border_x := 0.0 if start_dir < 0 else C.PLAY_W - w
	var leg1 := absf(border_x - x) / absf(dir.x)
	var bounce := _append_straight(positions, Vector2(x, y), dir, leg1, rot, spacing)
	# Snap exactly to the border to avoid a visible gap/overshot.
	bounce.x = border_x
	if not positions.is_empty():
		positions[positions.size() - 1].x = border_x
		positions[positions.size() - 1].z = rot
	# Chamfer: go straight down at the wall, then ease into the reflected direction.
	var turn := spacing
	var mid := Vector2(border_x, bounce.y + turn)
	var r_mid := rad_to_deg(lerp_angle(deg_to_rad(rot), deg_to_rad(rot2), 0.5))
	positions.append(Vector3(mid.x, mid.y, r_mid))
	var after := Vector2(border_x + dir2.x * turn, mid.y + dir2.y * turn)
	after.x = clampf(after.x, 0.0, C.PLAY_W - w)
	positions.append(Vector3(after.x, after.y, rot2))
	var leg2 := maxf(0.0, (C.PLAY_H - after.y) / dir2.y)
	_append_straight(positions, after, dir2, leg2, rot2, spacing)
	return positions

static func path_angular_left(ctx: Dictionary) -> Array[Vector3]:
	return _angular_bounce(ctx, -1)

static func path_angular_right(ctx: Dictionary) -> Array[Vector3]:
	return _angular_bounce(ctx, 1)



static func _sube_baja_horizontal(ctx: Dictionary, dir_x: int, vertical_range: float = -1.0) -> Array[Vector3]:
	# Horizontal travel while oscillating up/down in wide parabolic arcs.
	# "Canal" bounds: top/bottom of the playfield. Each half-wave is a parabola
	# with its vertex at the turning limit, sampled at constant spacing.
	var positions: Array[Vector3] = []
	var spacing := C.PATH_SAMPLE_PX
	var x := float(ctx.x)
	var screen_top := 0.0
	var screen_bottom := C.PLAY_H - C.UNIT
	var full_range := screen_bottom - screen_top
	var vrange := full_range if vertical_range <= 0.0 else clampf(vertical_range, spacing * 2.0, full_range)
	var top := screen_top
	var bottom := screen_bottom
	if vrange < full_range:
		# Center a shorter band around the spawn Y, clamped to screen.
		top = clampf(float(ctx.y) - vrange / 2.0, screen_top, screen_bottom - vrange)
		bottom = top + vrange
	var y := clampf(float(ctx.y), top, bottom)
	var dir_y := -1.0 if y > (top + bottom) / 2.0 else 1.0 # start toward the farther limit
	var wave_width := C.PLAY_W * 0.375 # horizontal advance per half-wave (proportional)
	var samples := 120 # dense samples per half-wave for arc-length resampling
	var limit := float(C.PLAY_W + C.UNIT * 2.0)
	for _wave in range(12):
		var start := y
		var target := bottom if dir_y > 0.0 else top
		var dense: Array[Vector2] = []
		dense.append(Vector2(x, y))
		for j in range(1, samples + 1):
			var t := float(j) / float(samples)
			var ease := 0.5 - 0.5 * cos(PI * t)
			var nx := x + wave_width * t * float(dir_x)
			var ny := lerpf(start, target, ease)
			dense.append(Vector2(nx, ny))
		var carry := 0.0
		for j in range(1, dense.size()):
			var a := dense[j - 1]
			var b := dense[j]
			var seg := a.distance_to(b)
			if seg <= 0.0001:
				continue
			var t0 := 0.0
			while carry + (seg * (1.0 - t0)) >= spacing:
				var step_t := (spacing - carry) / seg
				t0 += step_t
				var p := a.lerp(b, t0)
				var d := (b - a).normalized()
				var r := rad_to_deg(atan2(d.x, -d.y))
				positions.append(Vector3(p.x, p.y, r))
				carry = 0.0
			carry += seg * (1.0 - t0)
		x = x + wave_width * float(dir_x)
		y = target
		dir_y *= -1.0
		if (dir_x > 0 and x > limit) or (dir_x < 0 and x < -limit):
			break
	return positions

static func path_up_down_right(ctx: Dictionary) -> Array[Vector3]:
	return _sube_baja_horizontal(ctx, 1)

static func path_up_down_left(ctx: Dictionary) -> Array[Vector3]:
	return _sube_baja_horizontal(ctx, -1)

static func path_up_down_right_short(ctx: Dictionary) -> Array[Vector3]:
	return _sube_baja_horizontal(ctx, 1, C.PLAY_H / 4.0)

static func path_up_down_left_short(ctx: Dictionary) -> Array[Vector3]:
	return _sube_baja_horizontal(ctx, -1, C.PLAY_H / 4.0)

static func _loop_horizontal(ctx: Dictionary, dir: int) -> Array[Vector3]:
	# Straight horizontal run to screen middle, full circular loop upward, then
	# resume horizontal until exiting screen.
	# dir=+1: left->right, loop is CCW (curves up first). dir=-1: mirrored (CW).
	var positions: Array[Vector3] = []
	var spacing := C.PATH_SAMPLE_PX
	var x := float(ctx.x)
	var y := float(ctx.y)
	var s := float(dir)
	var mid_x := C.PLAY_W / 2.0
	var radius := C.PLAY_W / 4.0 # diameter = half playfield width
	var h0 := 90.0 * s # 90 rightward, -90/270 leftward

	# 1) Straight to middle of screen.
	var to_mid := (mid_x - x) if dir > 0 else (x - mid_x)
	if to_mid > 0.0:
		var end_mid := _append_straight(positions, Vector2(x, y), Vector2(s, 0.0), to_mid, h0, spacing)
		x = end_mid.x
		y = end_mid.y

	# 2) Full circle, upward first, returning to (mid_x, y).
	# Heading convention: 0=up, 90=right, 180=down, 270=left.
	# dir=+1 (rightward, h0=90): curve up first => counter-clockwise on screen => turn_sign -1.
	# dir=-1 (leftward, h0=-90): mirrored => clockwise on screen => turn_sign +1.
	var turn_sign := -1.0 if dir > 0 else 1.0
	var h0r := deg_to_rad(h0)
	# Normal points to circle center (left of forward for CCW/turn_sign+1, right for CW/turn_sign-1).
	var normal := Vector2(cos(h0r), sin(h0r)) * turn_sign
	var center := Vector2(x, y) + normal * radius
	var total_angle := TAU
	var steps := maxi(16, int(round(total_angle * radius / spacing)))
	for i in range(1, steps + 1):
		var a := (total_angle * float(i)) / float(steps)
		var h := h0 + turn_sign * rad_to_deg(a)
		var hr := deg_to_rad(h)
		var nh := Vector2(cos(hr), sin(hr)) * turn_sign
		var p := center - nh * radius
		positions.append(Vector3(p.x, p.y, h))

	# 3) Resume horizontal to exit screen.
	var exit_x := C.PLAY_W + C.UNIT * 2.0 if dir > 0 else -C.UNIT * 2.0
	var remain := (exit_x - x) if dir > 0 else (x - exit_x)
	if remain > 0.0:
		_append_straight(positions, Vector2(x, y), Vector2(s, 0.0), remain, h0, spacing)
	return positions

static func path_left_to_right_loop(ctx: Dictionary) -> Array[Vector3]:
	return _loop_horizontal(ctx, 1)

static func path_right_to_left_loop(ctx: Dictionary) -> Array[Vector3]:
	return _loop_horizontal(ctx, -1)

static func path_left_to_right(ctx: Dictionary) -> Array[Vector3]:
	var target_y := float(C.randi_limit(max(1, int(C.PLAY_H / 2.0))))
	return path_linear_segment_h(ctx, {"x": C.PLAY_W + C.UNIT, "y": target_y}, C.PATH_SAMPLE_PX)

static func path_right_to_left(ctx: Dictionary) -> Array[Vector3]:
	var target_y := float(C.randi_limit(max(1, int(C.PLAY_H / 2.0))))
	return path_linear_segment_h(ctx, {"x": -C.UNIT, "y": target_y}, C.PATH_SAMPLE_PX)

static func path_left_to_right_perpen(ctx: Dictionary) -> Array[Vector3]:
	var target_y := float(ctx.y)
	return path_linear_segment_h(ctx, {"x": C.PLAY_W + C.UNIT, "y": target_y}, C.PATH_SAMPLE_PX)

static func path_right_to_left_perpen(ctx: Dictionary) -> Array[Vector3]:
	var target_y := float(ctx.y)
	return path_linear_segment_h(ctx, {"x": -C.UNIT, "y": target_y}, C.PATH_SAMPLE_PX)

static func path_registry() -> Dictionary:
	return {
		"right_curve_down_left": path_right_then_curve_to_down_then_to_left,
		"left_curve_up_right": path_left_then_curve_to_up_then_to_right,
		"quiet": path_quiet,
		"top_down": path_top_down,
		"top_down_random": path_top_down_random,
		"vertical_point": path_vertical_point,
		"vertical_to_target": path_vertical_to_target,
		"origin_to_target": path_origin_to_target,
		"lawnmower_sweep_down": path_lawnmower_sweep_down,
		"go_back_mid": path_go_back_mid,
		"border_clock": path_border_clock,
		"border_counter_clock": path_border_counter_clock,
		"border_diamond": path_border_diamond,
		"border_counter_diamond": path_border_counter_diamond,
		"zigzag_down_right": path_zigzag_down_right,
		"zigzag_down_left": path_zigzag_down_left,
		"up_down_right": path_up_down_right,
		"up_down_left": path_up_down_left,
		"up_down_right_short": path_up_down_right_short,
		"up_down_left_short": path_up_down_left_short,
		"angular_left": path_angular_left,
		"angular_right": path_angular_right,
		"left_to_right": path_left_to_right,
		"right_to_left": path_right_to_left,
		"left_to_right_perpen": path_left_to_right_perpen,
		"right_to_left_perpen": path_right_to_left_perpen,
		"left_to_right_loop": path_left_to_right_loop,
		"right_to_left_loop": path_right_to_left_loop,
		"z_path": path_z_path,
		"small_circle": path_small_circle,
		"path_small_circle": path_small_circle,
		"small_circle_counter": path_small_circle_counter,
		"path_small_circle_counter": path_small_circle_counter,
		"larger_circle": path_larger_circle,
		"path_larger_circle": path_larger_circle,
		"larger_circle_counter": path_larger_circle_counter,
		"path_larger_circle_counter": path_larger_circle_counter,
		"big_circle": path_big_circle,
		"path_big_circle": path_big_circle,
		"big_circle_counter": path_big_circle_counter,
		"path_big_circle_counter": path_big_circle_counter,
	}

static func is_infinite_loop_path(path_name: String) -> bool:
	return path_name in ["small_circle", "path_small_circle", "small_circle_counter", "path_small_circle_counter", "larger_circle", "path_larger_circle", "larger_circle_counter", "path_larger_circle_counter", "big_circle", "path_big_circle", "big_circle_counter", "path_big_circle_counter"]

static func loop_segment_start(path_name: String, ctx: Dictionary) -> float:
	if not is_infinite_loop_path(path_name):
		return -1.0
	return float(maxi(0, path_origin_to_target(ctx).size() - 1))

const PATHS := {} # unused; kept for compatibility if referenced

# --- Shot path registry ---
# Each shot path returns a Dictionary with shot runtime data.
# ctx: {origin: Vector2, target: Vector2, enemy: Dictionary}

static func build_shot_path(path_name: String, ctx: Dictionary) -> Dictionary:
	var reg := shot_path_registry()
	var fn = reg.get(path_name, null)
	if fn == null:
		return {}
	return fn.call(ctx)

static func shot_path_registry() -> Dictionary:
	return {
		"shot_path_to_hero": shot_path_to_hero,
		"shot_path_double_down": shot_path_double_down,
		"shot_path_triple_down": shot_path_triple_down,
		"shot_path_septuple_down": shot_path_septuple_down,
		"shot_path_octuple_radial": shot_path_octuple_radial,
		"shot_path_quindecuple_radial": shot_path_quindecuple_radial,
		"laser_down": shot_path_laser_down,
		"laser_top": shot_path_laser_top,
		"laser_right": shot_path_laser_right,
		"laser_left": shot_path_laser_left,
		"laser_spin_cw": shot_path_laser_spin_cw,
	}

static func shot_path_to_hero(ctx: Dictionary) -> Dictionary:
	var origin: Vector2 = ctx.get("origin", Vector2.ZERO)
	var target: Vector2 = ctx.get("target", Vector2.ZERO)
	var dir := target - origin
	if dir.length() < 0.001:
		dir = Vector2(0.0, 1.0)
	return {"dir": dir.normalized()}

static func shot_path_double_down(ctx: Dictionary) -> Dictionary:
	var origin: Vector2 = ctx.get("origin", Vector2.ZERO)
	var sep := 50.0
	var half := sep / 2.0
	return {
		"shots": [
			{"origin": origin + Vector2(-half, 0.0), "dir": Vector2(0.0, 1.0)},
			{"origin": origin + Vector2(half, 0.0), "dir": Vector2(0.0, 1.0)},
		]
	}

static func shot_path_triple_down(ctx: Dictionary) -> Dictionary:
	return _shot_path_fan_down(ctx, 3, 35.0)

static func shot_path_septuple_down(ctx: Dictionary) -> Dictionary:
	return _shot_path_fan_down(ctx, 7, 50.0)

static func shot_path_octuple_radial(ctx: Dictionary) -> Dictionary:
	return _shot_path_radial(ctx, 8)

static func shot_path_quindecuple_radial(ctx: Dictionary) -> Dictionary:
	return _shot_path_radial(ctx, 15)

static func shot_path_laser_down(ctx: Dictionary) -> Dictionary:
	return _shot_path_laser(ctx, Vector2(0.0, 1.0))

static func shot_path_laser_top(ctx: Dictionary) -> Dictionary:
	return _shot_path_laser(ctx, Vector2(0.0, -1.0))

static func shot_path_laser_right(ctx: Dictionary) -> Dictionary:
	return _shot_path_laser(ctx, Vector2(1.0, 0.0))

static func shot_path_laser_left(ctx: Dictionary) -> Dictionary:
	return _shot_path_laser(ctx, Vector2(-1.0, 0.0))

static func shot_path_laser_spin_cw(ctx: Dictionary) -> Dictionary:
	return _shot_path_laser(ctx, Vector2(0.0, -1.0))

static func _shot_path_laser(ctx: Dictionary, dir: Vector2) -> Dictionary:
	var origin: Vector2 = ctx.get("origin", Vector2.ZERO)
	return {"kind": "laser", "dir": dir, "dir_y": dir.y, "origin": origin, "shots": []}

static func _shot_path_radial(ctx: Dictionary, count: int) -> Dictionary:
	var origin := _shot_origin(ctx)
	var down := Vector2(0.0, 1.0)
	var step := 360.0 / float(count)
	var shots: Array = []
	for i in range(count):
		shots.append({"origin": origin, "dir": down.rotated(deg_to_rad(step * float(i)))})
	return {"shots": shots}

static func _shot_path_fan_down(ctx: Dictionary, count: int, max_angle_deg: float) -> Dictionary:
	var origin := _shot_origin(ctx)
	var down := Vector2(0.0, 1.0)
	var half := int(count / 2)
	var step := max_angle_deg / float(half) if half > 0 else 0.0
	var shots: Array = []
	for i in range(-half, half + 1):
		shots.append({"origin": origin, "dir": down.rotated(deg_to_rad(step * float(i)))})
	return {"shots": shots}

static func _shot_origin(ctx: Dictionary) -> Vector2:
	var origin: Vector2 = ctx.get("origin", Vector2.ZERO)
	var enemy = ctx.get("enemy", {})
	if enemy is Dictionary and enemy.has("x") and enemy.has("y") and enemy.has("w") and enemy.has("h"):
		origin = Vector2(
			float(enemy.x) + float(enemy.w) / 2.0,
			float(enemy.y) + float(enemy.h)
		)
	return origin
