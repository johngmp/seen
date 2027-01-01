class_name ZFightPass
## After a level is built: stop flicker where two surfaces were built in the same plane.
## Two faces that face the same way, lie within a few millimetres of each other and overlap make
## the depth buffer pick one or the other from frame to frame (a poster on a partition, a step's
## end against the stair wall, a plinth flush with a wall). The smaller face of each such pair
## (the poster, the step, the plinth) is moved 2 mm out in front, so it always wins.
## Only box, plane and quad meshes, the level's built geometry; models are left alone, and so is
## anything that moves (doors, drawers, the train, cars), whose neighbours change as it moves.

const PLANE_EPS := 0.001
const MIN_OVERLAP := 0.004
const NUDGE := 0.002
const MOVERS := ["door", "train", "vehicle", "lift", "elevator", "drawer", "wardrobe", "sash", "gate", "shutter", "hatch", "car_", "bus"]

static var stats := {}


static func apply(level: Node3D) -> Array:
	var t0 := Time.get_ticks_usec()
	var first: Array = []
	var moved := 0
	var rounds := 0
	var faces := collect(level)
	var t1 := Time.get_ticks_usec()
	var only := {} # after the first round: just the planes a moved face now lies in
	# A face brought forward can land on one that was already 2 mm out: go again until none are left.
	for r in 6:
		var pairs := find_pairs(faces, only if r > 0 else null)
		if r == 0:
			first = pairs
		if pairs.is_empty():
			break
		rounds += 1
		var done := {}
		var meshes := {}
		for pr in pairs:
			var fa: Array = pr[0]
			var fb: Array = pr[1]
			# The smaller face comes forward (by its whole face, not the overlap).
			var small: Array = fa if (fa[4] < fb[4] or (fa[4] == fb[4] and fa[3].get_instance_id() < fb[3].get_instance_id())) else fb
			var key := "%d|%d" % [small[3].get_instance_id(), small[5]]
			if done.has(key):
				continue
			done[key] = true
			_nudge(small)
			meshes[small[3]] = true
		moved += done.size()
		# Refresh the moved meshes' faces and note the planes they are in now.
		faces = faces.filter(func(f): return not meshes.has(f[3]))
		var fresh: Array = []
		for mi in meshes:
			_faces_of(fresh, mi)
		only = {}
		for f in fresh:
			for k in _plane_keys(f):
				only[k] = true
		faces.append_array(fresh)
	stats = {"pairs": first.size(), "moved": moved, "rounds": rounds, "collect_ms": (t1 - t0) / 1000.0, "ms": (Time.get_ticks_usec() - t0) / 1000.0}
	var pairs := first
	if OS.has_environment("SEEN_SANITY"):
		print("ZFIGHTPASS ", level.name, " ", stats)
	return pairs


## Faces of every still box, plane and quad mesh: [normal, plane offset, corners, mesh, area, face index].
static func collect(level: Node) -> Array:
	var faces: Array = []
	for node in level.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		_faces_of(faces, mi)
	return faces


static func _faces_of(faces: Array, mi: MeshInstance3D) -> void:
	if true:
		var xf := mi.global_transform
		if mi.mesh is BoxMesh:
			var h: Vector3 = (mi.mesh as BoxMesh).size * 0.5
			for ax in 3:
				for sg in [-1, 1]:
					var c := Vector3.ZERO
					c[ax] = h[ax] * sg
					var u := Vector3.ZERO
					var v := Vector3.ZERO
					u[(ax + 1) % 3] = h[(ax + 1) % 3]
					v[(ax + 2) % 3] = h[(ax + 2) % 3]
					var nrm := Vector3.ZERO
					nrm[ax] = sg
					_add(faces, xf, c, u, v, nrm, mi, ax * 2 + (1 if sg > 0 else 0))
		elif mi.mesh is PlaneMesh:
			var pm := mi.mesh as PlaneMesh
			var hs := pm.size * 0.5
			var c2: Vector3 = pm.center_offset
			match pm.orientation:
				PlaneMesh.FACE_Y:
					_add(faces, xf, c2, Vector3(hs.x, 0, 0), Vector3(0, 0, hs.y), Vector3.UP, mi, 6)
				PlaneMesh.FACE_Z:
					_add(faces, xf, c2, Vector3(hs.x, 0, 0), Vector3(0, hs.y, 0), Vector3.BACK, mi, 6)
				PlaneMesh.FACE_X:
					_add(faces, xf, c2, Vector3(0, 0, hs.x), Vector3(0, hs.y, 0), Vector3.RIGHT, mi, 6)
		elif mi.mesh is QuadMesh:
			var qm := mi.mesh as QuadMesh
			var hq := qm.size * 0.5
			_add(faces, xf, qm.center_offset, Vector3(hq.x, 0, 0), Vector3(0, hq.y, 0), Vector3.BACK, mi, 6)


## The plane groups a face belongs to: its direction and 1 cm slice (and the next, near an edge).
static func _plane_keys(f: Array) -> Array:
	var n: Vector3 = f[0]
	var slice := floori(f[1] / 0.01)
	var out := [Vector4i(roundi(n.x * 20), roundi(n.y * 20), roundi(n.z * 20), slice)]
	if fposmod(f[1], 0.01) > 0.01 - PLANE_EPS:
		out.append(Vector4i(roundi(n.x * 20), roundi(n.y * 20), roundi(n.z * 20), slice + 1))
	return out


## Pairs of faces of different look that would flicker against each other.
static func find_pairs(faces: Array, only = null) -> Array:
	# Group by direction and plane (1 cm slices; a face near a slice edge also joins the next one),
	# then within a plane sweep the faces' extents along one axis so only neighbours are compared.
	var planes := {}
	for f in faces:
		for key in _plane_keys(f):
			if only != null and not (only as Dictionary).has(key):
				continue
			if not planes.has(key):
				planes[key] = []
			planes[key].append(f)
	var out: Array = []
	var seen := {}
	for key in planes:
		var b: Array = planes[key]
		if b.size() < 2:
			continue
		var n := Vector3(key.x, key.y, key.z).normalized()
		var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var bt := n.cross(t)
		var items := []
		for f in b:
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			for p in (f[2] as PackedVector3Array):
				var q := Vector2(p.dot(t), p.dot(bt))
				lo = lo.min(q)
				hi = hi.max(q)
			items.append([lo, hi, f])
		items.sort_custom(func(a, c): return a[0].x < c[0].x)
		var active := []
		for it in items:
			var lo: Vector2 = it[0]
			active = active.filter(func(a): return a[1].x > lo.x)
			var fa: Array = it[2]
			for a in active:
				if a[1].y <= lo.y or a[0].y >= it[1].y:
					continue
				var fb: Array = a[2]
				if fa[3] == fb[3] or absf(fa[1] - fb[1]) > PLANE_EPS or fa[0].dot(fb[0]) < 0.999 or fa[6] == fb[6]:
					continue # the same mesh, not the same plane, or the same surface either way
				if fa[7] != fb[7]:
					continue # one moves and the other doesn't (a door in its frame): they part anyway
				var pk := Vector2i(fa[3].get_instance_id(), fb[3].get_instance_id()) if fa[3].get_instance_id() < fb[3].get_instance_id() else Vector2i(fb[3].get_instance_id(), fa[3].get_instance_id())
				if seen.has(pk):
					continue
				if overlap(fa, fb) < MIN_OVERLAP:
					continue
				seen[pk] = true
				out.append([fa, fb])
			active.append(it)
	return out


static func _add(faces: Array, xf: Transform3D, c: Vector3, u: Vector3, v: Vector3, n: Vector3, mi: MeshInstance3D, idx: int) -> void:
	var wn := (xf.basis * n)
	if wn.length() < 0.001:
		return
	wn = wn.normalized()
	var corners := PackedVector3Array([xf * (c - u - v), xf * (c + u - v), xf * (c + u + v), xf * (c - u + v)])
	var area := (corners[1] - corners[0]).length() * (corners[3] - corners[0]).length()
	if not mi.has_meta("zf_look"):
		mi.set_meta("zf_look", _look(mi))
		mi.set_meta("zf_group", _mover(mi))
	faces.append([wn, wn.dot(corners[0]), corners, mi, area, idx, mi.get_meta("zf_look"), mi.get_meta("zf_group")])


## Overlap area (m²) of two coplanar rectangles.
static func overlap(fa: Array, fb: Array) -> float:
	var res := _intersection(fa, fb)
	var area := 0.0
	for poly in res:
		var a := 0.0
		for i in poly.size():
			var p1: Vector2 = poly[i]
			var p2: Vector2 = poly[(i + 1) % poly.size()]
			a += p1.x * p2.y - p2.x * p1.y
		area += absf(a) * 0.5
	return area


## The middle of the overlap, in the world.
static func overlap_centre(fa: Array, fb: Array) -> Vector3:
	var n: Vector3 = fa[0]
	var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var bt := n.cross(t)
	var res := _intersection(fa, fb)
	if res.is_empty():
		return (fa[2] as PackedVector3Array)[0]
	var c := Vector2.ZERO
	for p in res[0]:
		c += p
	c /= res[0].size()
	return t * c.x + bt * c.y + n * float(fa[1])


static func _intersection(fa: Array, fb: Array) -> Array:
	var n: Vector3 = fa[0]
	var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var bt := n.cross(t)
	var pa := PackedVector2Array()
	var pb := PackedVector2Array()
	for p in (fa[2] as PackedVector3Array):
		pa.append(Vector2(p.dot(t), p.dot(bt)))
	for p in (fb[2] as PackedVector3Array):
		pb.append(Vector2(p.dot(t), p.dot(bt)))
	return Geometry2D.intersect_polygons(pa, pb)


## What a face looks like: its material, or for plain colours the colour itself.
static func _look(mi: MeshInstance3D) -> String:
	var m: Material = mi.material_override
	if m == null and mi.mesh.get_surface_count() > 0:
		m = mi.get_surface_override_material(0) if mi.get_surface_override_material(0) else mi.mesh.surface_get_material(0)
	if m is BaseMaterial3D and (m as BaseMaterial3D).albedo_texture == null and (m as BaseMaterial3D).emission_enabled == false:
		return "c" + (m as BaseMaterial3D).albedo_color.to_html()
	if m is BaseMaterial3D and (m as BaseMaterial3D).uv1_world_triplanar:
		return "t" + (m as BaseMaterial3D).albedo_texture.resource_path + str((m as BaseMaterial3D).albedo_color)
	return "m%d" % (m.get_instance_id() if m else 0)


## The moving thing this mesh is part of (a door, the train, a car), or 0 for the still level.
## Faces that move together can be fixed like any other; a moving face and a still one can't.
static func _mover(n: Node) -> int:
	var p := n
	var found := 0
	while p and p.is_inside_tree() and not (p is Level):
		var s: Script = p.get_script()
		var nm := String(p.name).to_lower()
		var hit := p is AnimatableBody3D or p is RigidBody3D or p is CharacterBody3D or p is Skeleton3D or p.has_meta("moves")
		if s and (s.resource_path.ends_with("door.gd") or s.resource_path.ends_with("train.gd") or s.resource_path.ends_with("vehicle.gd")):
			hit = true
		for k in MOVERS:
			if nm.contains(k):
				hit = true
		if hit:
			found = p.get_instance_id() # the outermost moving ancestor wins: a train's doors ride with it
		p = p.get_parent()
	return found


## Bring one face 2 mm forward: a box grows on that side only; a plane or quad moves.
static func _nudge(f: Array) -> void:
	var mi: MeshInstance3D = f[3]
	var n: Vector3 = f[0]
	if mi.mesh is BoxMesh:
		var bm: BoxMesh = mi.mesh
		if not mi.has_meta("zf_own"):
			bm = bm.duplicate()
			mi.mesh = bm
			mi.set_meta("zf_own", true)
		var ax: int = int(f[5]) / 2
		var scale_ax: float = mi.global_basis[ax].length()
		if scale_ax < 0.0001:
			return
		var s := bm.size
		s[ax] += NUDGE / scale_ax
		bm.size = s
		mi.global_position += n * (NUDGE * 0.5)
	else:
		mi.global_position += n * NUDGE
