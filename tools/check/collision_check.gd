extends Node
## Dev check: collision problems in a chapter, at the places Nora can reach.
## Run: godot --headless --path . res://tools/check/collision_check.tscn -- scene=res://scenes/home.tscn chapter=home checkpoint=c4_start
## Reports:
##   WALKTHRU  something that looks solid, standing where she walks, with nothing to bump into:
##             she (and Evan, who follows the navmesh) walks straight through it.
##   INVISIBLE a collider beside where she walks with nothing visible there: an invisible wall.
##   STUCK     a walkable spot where her standing capsule doesn't fit (she snags or sticks there).
##   LEDGE     a spot she can walk off: a free step of 1 m from the walkable area drops more than
##             1.2 m, or into nothing (VOID, out of the world).
##   STATS     sample counts.

var args := {}
var space: PhysicsDirectSpaceState3D
var nav_map: RID
var inst: Node3D
var samples: Array[Vector3] = []   # reachable navmesh points, ~0.5 m apart
var _seeds: Array = []
var _reach_cache := {}
var _faces := {}                   # mesh rid -> faces
var _ball := SphereShape3D.new()   # radius set in _ready: a shade under hers (0.3)


func _ready():
	_ball.radius = 0.26
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	Game.new_game()
	Game.settings.content_note_seen = true
	Game.chapter = args.get("chapter", "office")
	Game.checkpoint = args.get("checkpoint", "c1_start")
	inst = load(args.get("scene", "res://scenes/office.tscn")).instantiate()
	add_child(inst)
	for i in 4:
		await get_tree().physics_frame
	await get_tree().create_timer(3.0, true).timeout
	process_mode = Node.PROCESS_MODE_ALWAYS
	await CheckNav.ensure(inst)
	for i in 4:
		await get_tree().physics_frame
	get_tree().paused = true   # nothing moves while we look
	space = inst.get_world_3d().direct_space_state
	nav_map = inst.get_world_3d().navigation_map
	if args.has("probe"):
		for ps in String(args.probe).split(";"):
			var v := ps.split_floats(",")
			var e := Vector3(v[0], v[1], v[2])
			var rq := PhysicsRayQueryParameters3D.create(e, e - Vector3(0, 40, 0), 1)
			rq.hit_from_inside = true
			print("PROBE ", e, " -> ", space.intersect_ray(rq))
			var bq := PhysicsShapeQueryParameters3D.new()
			bq.shape = _ball
			bq.collision_mask = 1
			bq.transform = Transform3D(Basis(), e)
			bq.motion = Vector3(0, -40, 0)
			var bf := space.cast_motion(bq)
			print("BALL ", e, " -> ", bf, " rests at y ", e.y - 40.0 * (bf[0] if not bf.is_empty() else 1.0) - _ball.radius)
			bq.motion = Vector3.ZERO
			bq.transform = Transform3D(Basis(), e - Vector3(0, 40.0 * (bf[0] if not bf.is_empty() else 1.0) + 0.02, 0))
			for h in space.intersect_shape(bq, 6):
				print("   touching ", _col_desc(h.collider, h.shape))
	_sample_navmesh()
	var polys := 0
	for r in inst.find_children("*", "NavigationRegion3D", true, false):
		if (r as NavigationRegion3D).navigation_mesh:
			polys += (r as NavigationRegion3D).navigation_mesh.get_polygon_count()
	print("NAV regions %d polygons %d seeds %d" % [inst.find_children("*", "NavigationRegion3D", true, false).size(), polys, _seeds.size()])
	var out: Array[String] = []
	out.append_array(_walkthrough())
	out.append_array(_invisible())
	out.append_array(_stuck_and_ledges())
	for r in out:
		print(r)
	print("STATS samples %d, reported %d" % [samples.size(), out.size()])
	print("COLLISION done")
	get_tree().quit()


# ---------------------------------------------------------------- samples

func _sample_navmesh() -> void:
	var seen := {}
	for r in inst.find_children("*", "NavigationRegion3D", true, false):
		var reg := r as NavigationRegion3D
		var nm := reg.navigation_mesh
		if nm == null:
			continue
		var verts := nm.get_vertices()
		var xf := reg.global_transform
		for i in nm.get_polygon_count():
			var poly := nm.get_polygon(i)
			var pts: Array[Vector3] = []
			for k in poly:
				pts.append(xf * verts[k])
			var c := Vector3.ZERO
			for p in pts:
				c += p
			c /= pts.size()
			var cand: Array[Vector3] = [c]
			for p in pts:
				cand.append(c.lerp(p, 0.5))
				cand.append(c.lerp(p, 0.85))
			for p in cand:
				var key := Vector3i((p / Vector3(0.5, 0.6, 0.5)).floor())
				if seen.has(key):
					continue
				seen[key] = true
				if _reachable(p):
					samples.append(p)


func _reachable(c: Vector3) -> bool:
	if _seeds.is_empty():
		for n in inst.find_children("*", "Node3D", true, false):
			var s: Script = n.get_script()
			# Where she starts, the doors, and things she uses - but not one whose nearest walkable
			# spot is right under it (it sits on a cupboard or counter top she can't stand on).
			var gp := (n as Node3D).global_position
			var cp := NavigationServer3D.map_get_closest_point(nav_map, gp)
			if n.name == "Player" or (s and s.resource_path.ends_with("door.gd")):
				_seeds.append(cp)
			elif s and s.resource_path.ends_with("interactable.gd") and (n as Node3D).is_visible_in_tree() and gp.y - cp.y > 0.45 and Vector2(gp.x, gp.z).distance_to(Vector2(cp.x, cp.z)) < 1.6:
				_seeds.append(cp)
	var key := Vector3i((c / 1.0).floor())
	if _reach_cache.has(key):
		return _reach_cache[key]
	var near := _seeds.duplicate()
	near.sort_custom(func(a, b): return a.distance_squared_to(c) < b.distance_squared_to(c))
	var ok := false
	for i in mini(4, near.size()):
		var path := NavigationServer3D.map_get_path(nav_map, near[i], c, true)
		if not path.is_empty() and path[path.size() - 1].distance_to(c) < 0.5:
			ok = true
			break
	_reach_cache[key] = ok
	return ok


# ---------------------------------------------------------------- walk-through

func _walkthrough() -> Array[String]:
	var out: Array[String] = []
	# Bucket the samples on a 2 m grid for quick lookup.
	var grid := {}
	for p in samples:
		var k := Vector2i(floori(p.x / 2.0), floori(p.z / 2.0))
		if not grid.has(k):
			grid[k] = []
		grid[k].append(p)
	var reported := {}
	for node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or _moving(mi) or mi.get_world_3d() != inst.get_world_3d():
			continue
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var mat: Material = mi.material_override if mi.material_override else (mi.mesh.surface_get_material(0) if mi.mesh.get_surface_count() > 0 else null)
		if mat is ShaderMaterial:
			continue # rain, fog cards, the city backdrop
		if mat is BaseMaterial3D:
			var bm := mat as BaseMaterial3D
			if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and bm.albedo_color.a < 0.5 and bm.albedo_texture == null:
				continue # a light shaft, haze
		var ab := mi.global_transform * mi.get_aabb()
		var hx := maxf(ab.size.x, ab.size.z)
		if ab.size.y < 0.3 or hx < 0.3:
			continue
		# Her body is a 0.28 m capsule round each walkable spot (and nothing solid is nearer than
		# 0.4 m, the navmesh's margin), so any visible surface inside it is walked through.
		var hits: Array[Vector3] = []
		var R := 0.25
		var offs: Array[Vector3] = [Vector3.ZERO, Vector3(R, 0, 0), Vector3(-R, 0, 0), Vector3(0, 0, R), Vector3(0, 0, -R)]
		for gx in range(floori((ab.position.x - R) / 2.0), floori((ab.end.x + R) / 2.0) + 1):
			for gz in range(floori((ab.position.z - R) / 2.0), floori((ab.end.z + R) / 2.0) + 1):
				for p in grid.get(Vector2i(gx, gz), []):
					if p.x < ab.position.x - R or p.x > ab.end.x + R or p.z < ab.position.z - R or p.z > ab.end.z + R:
						continue
					if ab.end.y < p.y + 0.3 or ab.position.y > p.y + 1.6:
						continue
					for o in offs:
						if _segment_hits_mesh(mi, p + o + Vector3(0, 0.3, 0), p + o + Vector3(0, 1.6, 0)):
							hits.append(p)
							break
		if hits.is_empty():
			continue
		var owner_n := _owner_name(mi)
		var key := owner_n + str(hits[0].snapped(Vector3.ONE))
		if reported.has(key):
			continue
		reported[key] = true
		out.append("WALKTHRU %s %.2fx%.2fx%.2f at %s: %d walkable spots inside it, nothing to bump into" % [owner_n, ab.size.x, ab.size.y, ab.size.z, ab.get_center().snapped(Vector3.ONE * 0.01), hits.size()])
	return out


func _segment_hits_mesh(mi: MeshInstance3D, a: Vector3, b: Vector3) -> bool:
	var rid := mi.mesh.get_rid()
	if not _faces.has(rid):
		_faces[rid] = mi.mesh.get_faces() if mi.mesh.get_faces().size() <= 240000 else PackedVector3Array()
	var f: PackedVector3Array = _faces[rid]
	var inv := mi.global_transform.affine_inverse()
	var la := inv * a
	var lb := inv * b
	var lo := Vector3(minf(la.x, lb.x), minf(la.y, lb.y), minf(la.z, lb.z)) - Vector3.ONE * 0.001
	var hi := Vector3(maxf(la.x, lb.x), maxf(la.y, lb.y), maxf(la.z, lb.z)) + Vector3.ONE * 0.001
	var i := 0
	while i < f.size():
		var p0 := f[i]
		var p1 := f[i + 1]
		var p2 := f[i + 2]
		i += 3
		if maxf(p0.x, maxf(p1.x, p2.x)) < lo.x or minf(p0.x, minf(p1.x, p2.x)) > hi.x:
			continue
		if maxf(p0.z, maxf(p1.z, p2.z)) < lo.z or minf(p0.z, minf(p1.z, p2.z)) > hi.z:
			continue
		if maxf(p0.y, maxf(p1.y, p2.y)) < lo.y or minf(p0.y, minf(p1.y, p2.y)) > hi.y:
			continue
		if Geometry3D.segment_intersects_triangle(la, lb, p0, p1, p2) != null:
			return true
	return false


# ---------------------------------------------------------------- invisible walls

func _invisible() -> Array[String]:
	var out: Array[String] = []
	var boxes := {}   # 2 m cell -> visible mesh AABBs
	for node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.get_world_3d() != inst.get_world_3d():
			continue
		var ab := mi.global_transform * mi.get_aabb()
		if ab.size.length() > 120.0:
			continue
		for gx in range(floori(ab.position.x / 2.0), floori(ab.end.x / 2.0) + 1):
			for gz in range(floori(ab.position.z / 2.0), floori(ab.end.z / 2.0) + 1):
				var k := Vector2i(gx, gz)
				if not boxes.has(k):
					boxes[k] = []
				boxes[k].append(ab)
	var sgrid := {}
	for p in samples:
		var k := Vector2i(floori(p.x / 2.0), floori(p.z / 2.0))
		if not sgrid.has(k):
			sgrid[k] = []
		sgrid[k].append(p)
	for node in inst.find_children("*", "CollisionShape3D", true, false):
		var cs := node as CollisionShape3D
		var body := cs.get_parent()
		if not (body is StaticBody3D or body is AnimatableBody3D) or cs.disabled or cs.shape == null:
			continue
		if ((body as CollisionObject3D).collision_layer & 1) == 0 or _moving(body) or not (body as Node3D).is_visible_in_tree():
			continue # (a hidden part of the level: the next station before the train gets there)
		var sab := cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
		if sab.size.length() > 120.0:
			continue
		var grown := sab.grow(0.6)
		var near: Array[Vector3] = []
		for gx in range(floori(grown.position.x / 2.0), floori(grown.end.x / 2.0) + 1):
			for gz in range(floori(grown.position.z / 2.0), floori(grown.end.z / 2.0) + 1):
				for p in sgrid.get(Vector2i(gx, gz), []):
					if grown.has_point(p + Vector3(0, 0.5, 0)) or grown.has_point(p + Vector3(0, 1.2, 0)):
						near.append(p)
		if near.is_empty():
			continue
		var seen_it := false
		var probe := sab.grow(-0.01)
		for gx in range(floori(sab.position.x / 2.0), floori(sab.end.x / 2.0) + 1):
			for gz in range(floori(sab.position.z / 2.0), floori(sab.end.z / 2.0) + 1):
				for ab in boxes.get(Vector2i(gx, gz), []):
					if (ab as AABB).intersects(probe):
						seen_it = true
						break
				if seen_it:
					break
			if seen_it:
				break
		if not seen_it:
			out.append("INVISIBLE %s %.2fx%.2fx%.2f at %s: a collider beside %d walkable spots, nothing visible there" % [_owner_name(body), sab.size.x, sab.size.y, sab.size.z, sab.get_center().snapped(Vector3.ONE * 0.01), near.size()])
	return out


# ---------------------------------------------------------------- stuck spots and ledges

func _stuck_and_ledges() -> Array[String]:
	var out: Array[String] = []
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.66
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = 1
	var reported := {}
	var dirs: Array[Vector3] = []
	for i in 8:
		dirs.append(Vector3(cos(i * PI / 4.0), 0, sin(i * PI / 4.0)))
	for p in samples:
		var c := p + Vector3(0, 0.83 + 0.2, 0)
		q.transform = Transform3D(Basis(), c)
		q.motion = Vector3.ZERO
		var over := space.intersect_shape(q, 4).filter(func(h): return not _moving(h.collider) and String(h.collider.name) != "Blocker")
		if not over.is_empty():
			var key := "S" + str(Vector3i((p / 2.0).floor()))
			if not reported.has(key):
				reported[key] = true
				var names := []
				for h in over:
					names.append(_col_desc(h.collider, h.shape))
				out.append("STUCK at %s: her capsule overlaps %s" % [p.snapped(Vector3.ONE * 0.01), ", ".join(names)])
			continue
		for d in dirs:
			q.motion = d * 1.0
			var frac := space.cast_motion(q)
			if frac.is_empty() or frac[0] < 0.999:
				continue
			var e := c + d * 1.0
			var rq := PhysicsRayQueryParameters3D.create(e, e - Vector3(0, 40, 0), 1)
			rq.hit_from_inside = true   # starting inside something solid: she'd be stopped by it
			var hit := space.intersect_ray(rq)
			var drop: float = 99.0 if hit.is_empty() else p.y - (hit.position as Vector3).y
			if drop <= 1.2:
				continue
			# The ray found a drop. Let a ball as wide as she is fall the first 1.2 m too (in short
			# steps: one long cast can skip through thin floors): if it is stopped, the "hole" is
			# only a crack she can't fit through.
			if _ball_stops(e, p.y - 1.2):
				continue
			if drop <= 1.2:
				continue
			var kind := "VOID" if hit.is_empty() else "LEDGE"
			var key := kind + str(Vector3i((e / 3.0).floor()))
			if reported.has(key):
				continue
			reported[key] = true
			out.append("%s at %s heading %s: a free step off the walkable area drops %s" % [kind, p.snapped(Vector3.ONE * 0.01), d.snapped(Vector3.ONE * 0.01), "into nothing" if hit.is_empty() else "%.1f m onto %s" % [drop, _col_desc(hit.collider, hit.shape)]])
	return out


# ---------------------------------------------------------------- helpers

func _moving(n: Node) -> bool:
	var p := n
	while p:
		if p is CharacterBody3D or p is Skeleton3D or p is RigidBody3D or p is VehicleBody3D or p is Door:
			return true
		if p.name in ["Player", "Phone", "Stalker"]:
			return true
		p = p.get_parent()
	return false


func _ball_stops(from: Vector3, floor_y: float) -> bool:
	var bq := PhysicsShapeQueryParameters3D.new()
	bq.shape = _ball
	bq.collision_mask = 1
	var y := from.y
	while y - _ball.radius > floor_y:
		var step := minf(0.25, y - _ball.radius - floor_y)
		bq.transform = Transform3D(Basis(), Vector3(from.x, y, from.z))
		bq.motion = Vector3(0, -step, 0)
		var f := space.cast_motion(bq)
		if f.is_empty() or f[0] < 0.999:
			return true
		y -= step
	return false


func _col_desc(body: Object, shape_idx: int) -> String:
	var co := body as CollisionObject3D
	if co == null:
		return str(body)
	var owner_id := co.shape_find_owner(shape_idx)
	var cs := co.shape_owner_get_owner(owner_id) as CollisionShape3D
	if cs == null or cs.shape == null:
		return _owner_name(body)
	var ab := cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
	return "%s %.2fx%.2fx%.2f at %s" % [_owner_name(body), ab.size.x, ab.size.y, ab.size.z, ab.get_center().snapped(Vector3.ONE * 0.01)]


## A readable name: the nearest ancestor with a real name (model roots keep their file names).
func _owner_name(n: Object) -> String:
	var cur := n as Node
	while cur and cur != inst:
		var nm := String(cur.name)
		if not nm.begins_with("@") and not nm.begins_with("StaticBody") and not nm.begins_with("CollisionShape") and not nm.begins_with("MeshInstance"):
			return nm
		cur = cur.get_parent()
	return String((n as Node).name)
