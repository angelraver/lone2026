extends RefCounted

const C = preload("res://scripts/config.gd")

static func group(groups: Dictionary, group_id: String) -> Dictionary:
	if not groups.has(group_id):
		groups[group_id] = {
			"trail": [],
			"head_dist": 0.0,
			"spacing": float(C.ENEMY_SIZE),
			"members": [],
		}
	return groups[group_id]

static func register_member(groups: Dictionary, e: Dictionary) -> void:
	var gid := String(e.get("group_id", ""))
	if gid == "":
		return
	var g := group(groups, gid)
	g.spacing = maxf(1.0, float(e.get("group_spacing", g.get("spacing", C.ENEMY_SIZE))))
	(g.members as Array).append(e)
	if String(e.get("group_role", "")) == "head":
		g["head_ref"] = e
		var trail: Array = g.get("trail", [])
		if trail.is_empty():
			trail.append(Vector4(float(e.x) + float(e.w) / 2.0, float(e.y) + float(e.h) / 2.0, float(e.get("r", 0.0)), 0.0))
			g.trail = trail

static func prune(g: Dictionary) -> void:
	var alive: Array = []
	for m in g.get("members", []):
		var e: Dictionary = m
		var node = e.get("node", null)
		if is_instance_valid(node) and not (node as Node).is_queued_for_deletion() and not bool(e.get("dying", false)):
			alive.append(e)
	g.members = alive

static func trail_push(g: Dictionary, x: float, y: float, r: float) -> void:
	var trail: Array = g.get("trail", [])
	var d := float(g.get("head_dist", 0.0))
	if trail.is_empty():
		trail.append(Vector4(x, y, r, 0.0))
	else:
		var last: Vector4 = trail[trail.size() - 1]
		var prev := Vector2(last.x, last.y)
		var cur := Vector2(x, y)
		var seg := prev.distance_to(cur)
		if seg < 0.001:
			trail[trail.size() - 1] = Vector4(x, y, r, last.w)
			g.trail = trail
			return
		d += seg
		g.head_dist = d
		trail.append(Vector4(x, y, r, d))
	var spacing := float(g.get("spacing", C.ENEMY_SIZE))
	var max_slot := 0
	for m in g.get("members", []):
		max_slot = maxi(max_slot, int((m as Dictionary).get("group_slot", 0)))
	var min_d: float = maxf(0.0, float(g.get("head_dist", 0.0)) - spacing * float(max_slot + 4))
	while trail.size() > 2 and float((trail[1] as Vector4).w) < min_d:
		trail.remove_at(0)
	g.trail = trail

static func sample_trail(g: Dictionary, dist: float) -> Vector3:
	var trail: Array = g.get("trail", [])
	if trail.is_empty():
		return Vector3.ZERO
	if dist <= float((trail[0] as Vector4).w):
		var p0: Vector4 = trail[0]
		return Vector3(p0.x, p0.y, p0.z)
	for i in range(trail.size() - 1):
		var a: Vector4 = trail[i]
		var b: Vector4 = trail[i + 1]
		if dist <= float(b.w):
			var span := maxf(0.001, float(b.w) - float(a.w))
			var t := clampf((dist - float(a.w)) / span, 0.0, 1.0)
			var x := lerpf(a.x, b.x, t)
			var y := lerpf(a.y, b.y, t)
			var r := a.z
			if not is_nan(a.z) and not is_nan(b.z):
				r = rad_to_deg(lerp_angle(deg_to_rad(a.z), deg_to_rad(b.z), t))
			return Vector3(x, y, r)
	var p: Vector4 = trail[trail.size() - 1]
	return Vector3(p.x, p.y, p.z)

static func reset_group(groups: Dictionary, group_id: String, pos: Vector3) -> void:
	if not groups.has(group_id):
		return
	var g := group(groups, group_id)
	g.trail = [Vector4(pos.x, pos.y, pos.z, 0.0)]
	g.head_dist = 0.0
	for m in g.get("members", []):
		var e: Dictionary = m
		if String(e.get("group_role", "")) == "body":
			var slot := int(e.get("group_slot", 0))
			e.group_follow_dist = float(slot) * float(e.get("group_spacing", C.ENEMY_SIZE))
		elif String(e.get("group_role", "")) == "head":
			e.group_follow_dist = 0.0
