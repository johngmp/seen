extends Node
## Dev check: lists models and decor that clip into walls, floors or ceilings.
## Run: godot --headless --path . res://tools/check/clip_check.tscn -- scene=res://scenes/street.tscn chapter=street checkpoint=c2_start
## "Walls" are the level's big static boxes (two sides of at least 0.9 m, not part of a model).
## Each object's oriented bounds (shrunk 1.5 cm) finds the walls it may touch; then its real mesh
## vertices are tested against each one. A vertex inside the wall within its extents counts as
## clipping, and one out past the far face counts as poking through (seen from the other side).

var args := {}
var space: PhysicsDirectSpaceState3D
const MIN_DEPTH := 0.03     # report clipping deeper than this
const THROUGH := 0.02       # or anything that pokes out of the far face by more than this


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
	await get_tree().create_timer(1.0).timeout
	space = inst.get_world_3d().direct_space_state

	# Candidates: whole models, and decor meshes (not part of a model, without collision of their own).
	var objs: Array = []
	for node in inst.find_children("*", "Node3D", true, false):
		if not (node as Node3D).is_visible_in_tree() or _moving(node):
			continue
		if String(node.scene_file_path).ends_with(".gltf"):
			objs.append(node)
		elif node is MeshInstance3D and (node as MeshInstance3D).mesh != null and not _in_model(node):
			if node.find_children("*", "CollisionObject3D", false, false).is_empty():
				var a: AABB = (node as MeshInstance3D).get_aabb()
				if a.size.length() > 0.02 and maxf(a.size.x, maxf(a.size.y, a.size.z)) < 4.0:
					objs.append(node)
	var flagged := 0
	for node in objs:
		var res := _check(node as Node3D)
		for r in res:
			flagged += 1
			print(r)
	print("CLIP done, checked %d, flagged %d" % [objs.size(), flagged])
	get_tree().quit()


func _moving(n: Node) -> bool:
	var p := n
	while p:
		if p is CharacterBody3D or p is Skeleton3D or p is RigidBody3D:
			return true
		p = p.get_parent()
	return false


func _in_model(n: Node) -> bool:
	var p := n.get_parent()
	while p:
		if String(p.scene_file_path).ends_with(".gltf"):
			return true
		p = p.get_parent()
	return false


func _meshes(n: Node3D) -> Array:
	if n is MeshInstance3D:
		return [n]
	return n.find_children("*", "MeshInstance3D", true, false).filter(func(m): return (m as MeshInstance3D).mesh != null and (m as MeshInstance3D).is_visible_in_tree())


func _check(n: Node3D) -> Array:
	var meshes := _meshes(n)
	if meshes.is_empty():
		return []
	# Bounds in the object's own frame.
	var inv := n.global_transform.affine_inverse()
	var la := AABB()
	var first := true
	for mi in meshes:
		var a: AABB = (inv * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
		la = a if first else la.merge(a)
		first = false
	var shrink := Vector3.ONE * 0.015
	var size := (la.size - shrink * 2.0).max(Vector3.ONE * 0.004)
	var box := BoxShape3D.new()
	box.size = size
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	var gt := n.global_transform
	q.transform = Transform3D(gt.basis, gt * la.get_center())
	q.collide_with_areas = false
	var excl: Array[RID] = []
	for c in n.find_children("*", "CollisionObject3D", true, false):
		excl.append((c as CollisionObject3D).get_rid())
	if n is CollisionObject3D:
		excl.append((n as CollisionObject3D).get_rid())
	q.exclude = excl
	var hits := space.intersect_shape(q, 32)
	var out: Array = []
	var verts: PackedVector3Array = []
	var centre: Vector3 = gt * la.get_center()
	for h in hits:
		var body = h.collider
		if not (body is StaticBody3D or body is AnimatableBody3D) or _in_model(body):
			continue
		var owner_id: int = body.shape_find_owner(h.shape)
		var cs = body.shape_owner_get_owner(owner_id)
		if not (cs is CollisionShape3D) or not ((cs as CollisionShape3D).shape is BoxShape3D):
			continue
		var wsize: Vector3 = ((cs as CollisionShape3D).shape as BoxShape3D).size
		var dims := [wsize.x, wsize.y, wsize.z]
		var k := 0
		for i in 3:
			if dims[i] < dims[k]:
				k = i
		var big := 0
		for i in 3:
			if i != k and dims[i] >= 0.9:
				big += 1
		if big < 2 or dims[k] < 0.03:
			continue   # not a wall, floor or ceiling (or a rug-thin overlay)
		var vis = body.get_parent()
		if not (vis is MeshInstance3D and (vis as MeshInstance3D).is_visible_in_tree()):
			continue   # an invisible blocker: nothing to see clipping
		var mass: bool = dims[k] > 1.0   # a solid block (a building's mass), not a wall
		if verts.is_empty():
			for mi in meshes:
				var t: Transform3D = (mi as MeshInstance3D).global_transform
				for v in (mi as MeshInstance3D).mesh.get_faces():
					verts.append(t * v)
		var wt: Transform3D = (cs as CollisionShape3D).global_transform
		var winv := wt.affine_inverse()
		var half := wsize * 0.5
		var c_local := winv * centre
		var side := 1.0 if c_local[k] >= 0.0 else -1.0
		var depth := 0.0
		var through := 0.0
		for v in verts:
			var lv := winv * v
			var inside := true
			for i in 3:
				if i != k and absf(lv[i]) > half[i] - 0.01:
					inside = false
					break
			if not inside:
				continue
			if mass:
				# Inside a solid block: depth to its nearest face.
				if absf(lv[k]) < half[k]:
					var dm := INF
					for i in 3:
						dm = minf(dm, half[i] - absf(lv[i]))
					depth = maxf(depth, dm)
				continue
			var d: float = half[k] - side * lv[k]   # how far in from the face on the object's side
			if d > depth:
				depth = d
			var beyond: float = -side * lv[k] - half[k]
			if beyond > through:
				through = beyond
		var what := "block" if mass else ("floor/ceiling" if k == 1 else "wall")
		var is_model: bool = n.scene_file_path != ""
		# Decor meshes overlapping walls are mostly the level's own structure: report only see-through ones.
		if through > THROUGH or (is_model and depth > MIN_DEPTH):
			var name_: String = String(n.scene_file_path).get_file().get_basename() if n.scene_file_path != "" else "mesh %s (%s)" % [n.name, n.get_parent().name]
			var tag := "THROUGH by %.2f m" % through if through > THROUGH else "into by %.2f m" % depth
			out.append("CLIP %s at %s rot %.0f: %s %s (%.2f thick, size %s at %s)" % [name_, n.global_position.snapped(Vector3.ONE * 0.01), n.global_rotation_degrees.y, tag, what, dims[k], wsize.snapped(Vector3.ONE * 0.01), wt.origin.snapped(Vector3.ONE * 0.01)])
	return out
