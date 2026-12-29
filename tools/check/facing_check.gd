extends Node
## Dev check: lists models and text that face into a wall (their front, local +Z, is blocked close
## by while their back is open), and seats whose back is to a table.
##   -- scene=res://scenes/office.tscn chapter=office checkpoint=c1_start [all]
var args := {}
var space: PhysicsDirectSpaceState3D

func _ready():
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	Game.new_game()
	Game.settings.content_note_seen = true
	Game.chapter = args.get("chapter", "office")
	Game.checkpoint = args.get("checkpoint", "c1_start")
	var inst: Node3D = load(args.get("scene", "res://scenes/office.tscn")).instantiate()
	add_child(inst)
	for i in 4:
		await get_tree().physics_frame
	await get_tree().create_timer(2.0).timeout   # the level bakes its navigation mesh on load
	space = inst.get_world_3d().direct_space_state
	var flagged := 0
	var n := 0
	# Thin visible meshes (boards, panels, walls), collision or not: text that faces into one is hidden.
	var thin: Array = []
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		if not (mi as MeshInstance3D).is_visible_in_tree() or mi.mesh == null:
			continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var sz := ab.size
		if minf(sz.x, minf(sz.y, sz.z)) < 0.4 and maxf(sz.x, maxf(sz.y, sz.z)) < 30.0:
			thin.append([ab, String(mi.name)])
	for node in inst.find_children("*", "Node3D", true, false):
		var is_model: bool = String(node.scene_file_path).ends_with(".gltf")
		var is_text: bool = node is Label3D and (node as Label3D).billboard == BaseMaterial3D.BILLBOARD_DISABLED and (node as Label3D).text.strip_edges() != ""
		if not (is_model or is_text) or not node.is_visible_in_tree():
			continue
		n += 1
		var excl: Array[RID] = []
		for c in node.find_children("*", "CollisionObject3D", true, false):
			excl.append((c as CollisionObject3D).get_rid())
		var fwd: Vector3 = node.global_basis.z
		fwd.y = 0.0
		if fwd.length() < 0.3:
			continue   # lying flat: no front to speak of
		fwd = fwd.normalized()
		var centre: Vector3
		var half := 0.0
		if is_model:
			var a := _aabb(node)
			if a.size == Vector3.ZERO: continue
			centre = a.get_center()
			# half depth along the front axis
			half = absf(fwd.x) * a.size.x * 0.5 + absf(fwd.z) * a.size.z * 0.5
		else:
			centre = node.global_position
		var f := _ray(centre, fwd, excl)
		var b := _ray(centre, -fwd, excl)
		var name_: String = String(node.scene_file_path).get_file().get_basename() if is_model else "TEXT '%s'" % (node as Label3D).text.left(24).replace("\n", " ")
		var reason := ""
		if is_text:
			var cover := _covered(thin, centre, fwd)
			if f[0] < 0.02 and b[0] > 0.02:
				reason = "text faces into %s" % f[1]
			elif cover != "":
				reason = "text hidden behind %s (no collision)" % cover
			else:
				# One-sided text: is its readable side toward where the player can walk?
				var wf := _walkable(centre, fwd)
				var wb := _walkable(centre, -fwd)
				if wb > 0 and wf == 0:
					reason = "text faces away from the walkable side (%d points behind, 0 in front)" % wb
		else:
			if f[0] < half + 0.12 and b[0] > half + 0.45 and f[0] < b[0]:
				reason = "front against %s (%.2f m), back open (%.2f m)" % [f[1], f[0], b[0]]
			var seat := name_.contains("chair") or name_.contains("sofa") or name_.contains("stool") or name_.contains("bench")
			if seat and b[0] < half + 0.35 and f[0] > 1.2 and b[1].to_lower().contains("table"):
				reason = "seat with its back to %s" % b[1]
		if reason != "" or args.has("all"):
			flagged += 1 if reason != "" else 0
			print("FACE %s at %s rot %.0f: %s  [front %.2f %s | back %.2f %s]" % [name_, node.global_position.snapped(Vector3.ONE * 0.01), node.global_rotation_degrees.y, reason, f[0], f[1], b[0], b[1]])
	print("FACE done, checked %d, flagged %d" % [n, flagged])
	get_tree().quit()


## Name of a thin mesh just in front of the text (and not also just behind it), or "".
func _covered(thin: Array, c: Vector3, dir: Vector3) -> String:
	for t in thin:
		var ab: AABB = t[0]
		for d in [0.03, 0.07]:
			if ab.has_point(c + dir * d) and not ab.has_point(c - dir * 0.03):
				return "%s %s..%s" % [t[1], ab.position.snapped(Vector3.ONE * 0.01), ab.end.snapped(Vector3.ONE * 0.01)]
	return ""


func _walkable(from: Vector3, dir: Vector3) -> int:
	var map := get_viewport().get_world_3d().navigation_map
	var hits := 0
	for d in [0.8, 1.6, 2.6, 4.0]:
		var p: Vector3 = from + dir * d
		p.y -= 1.9   # about the floor under a sign at head height or above
		var cp := NavigationServer3D.map_get_closest_point(map, p)
		if Vector2(cp.x - p.x, cp.z - p.z).length() < 0.35 and absf(p.y - cp.y) < 1.6:
			hits += 1
	return hits


func _aabb(n: Node3D) -> AABB:
	var r := AABB(); var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		r = a if first else r.merge(a); first = false
	return r


func _ray(from: Vector3, dir: Vector3, excl: Array[RID]) -> Array:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 4.0)
	q.exclude = excl
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return [99.0, "-"]
	var c: Node = hit.collider
	var label := String(c.name)
	if c.get_parent(): label = String(c.get_parent().name) + "/" + label
	if c.get_parent() and String(c.get_parent().scene_file_path) != "":
		label = String(c.get_parent().scene_file_path).get_file().get_basename()
	return [from.distance_to(hit.position), label]
