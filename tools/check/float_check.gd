extends Node
## Dev check: lists thin flat objects (paper, notes, folders) in a level that have nothing under them.
##   -- scene=res://scenes/office.tscn chapter=office checkpoint=c1_start
var args := {}
func _ready():
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	Game.new_game()
	Game.settings.content_note_seen = true
	Game.chapter = args.get("chapter", "office")
	Game.checkpoint = args.get("checkpoint", "c1_start")
	var inst: Node = load(args.get("scene", "res://scenes/office.tscn")).instantiate()
	add_child(inst)
	for i in 3:
		await get_tree().physics_frame
	var boxes := []   # [aabb, node]
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		if not (mi as MeshInstance3D).is_visible_in_tree() or (mi as MeshInstance3D).mesh == null:
			continue
		boxes.append([(mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb(), mi])
	if args.has("postits"):
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var bm = (mi as MeshInstance3D).mesh
			if bm is BoxMesh and is_equal_approx(bm.size.x, 0.065) and is_equal_approx(bm.size.z, 0.001) and mi.get_parent().get_child_count() > 4:
				var mon: Node3D = mi.get_parent()
				print("POSTIT at %s monitor at %s facing %.0f" % [mi.global_position, mon.global_position, mon.rotation_degrees.y])
	if args.has("box"):
		# List every flat mesh in a box: box=x,y,z,sx,sy,sz
		var v := Array(String(args["box"]).split(",")).map(func(t): return float(t))
		var q := AABB(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]))
		for b in boxes:
			if (b[0] as AABB).intersects(q) and (b[0] as AABB).size.y < 0.1:
				var mi: MeshInstance3D = b[1]
				print("INBOX %s parent %s at %s size %s" % [mi.name, mi.get_parent().name, (b[0] as AABB).position.snapped(Vector3.ONE * 0.001), (b[0] as AABB).size.snapped(Vector3.ONE * 0.001)])
	var floating := 0
	for b in boxes:
		var a: AABB = b[0]
		var mi: MeshInstance3D = b[1]
		if not (mi.mesh is BoxMesh or mi.mesh is PlaneMesh or mi.mesh is QuadMesh):
			continue
		var s := a.size
		var dims := [s.x, s.y, s.z]
		dims.sort()
		# Paper-like: one dimension paper-thin, the other two sheet-sized, and not part of a bigger build.
		if dims[0] > 0.012 or dims[1] < 0.04 or dims[2] > 0.7 or a.position.y < 0.01:
			continue
		var grown := a.grow(0.006)
		var touching := false
		for o in boxes:
			if o[1] == mi or (o[1] as Node).is_ancestor_of(mi) or mi.is_ancestor_of(o[1]):
				continue
			if grown.intersects(o[0]):
				touching = true
				break
		if not touching:
			# Report the nearest surface and its gap, so a wall item 2 cm off its wall is easy to see.
			var best := 9.0
			var best_n := ""
			for o in boxes:
				if o[1] == mi or (o[1] as Node).is_ancestor_of(mi) or mi.is_ancestor_of(o[1]):
					continue
				for g in [0.01, 0.02, 0.03, 0.05, 0.1]:
					if g < best and a.grow(g).intersects(o[0]):
						best = g
						best_n = str(inst.get_path_to(o[1]))
						break
			# For an upright item, how far behind it is the nearest solid surface (its wall)?
			var back := ""
			if dims[0] == s.x or dims[0] == s.z:
				var nrm := mi.global_basis.z.normalized()
				var c := mi.global_position
				var q := PhysicsRayQueryParameters3D.create(c, c - nrm * 0.3)
				var hit := get_viewport().world_3d.direct_space_state.intersect_ray(q)
				back = ("wall %.3f m behind" % c.distance_to(hit.position)) if hit else "no wall within 30 cm behind"
			floating += 1
			print("FLOAT at %s size %s  nearest within %.2f m: %s  %s" % [a.get_center(), s, best, best_n.get_file(), back])
	print("FLOAT done, floating: ", floating)
	get_tree().quit()
