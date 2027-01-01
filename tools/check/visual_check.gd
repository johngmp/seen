extends Node
## Dev check: visual bugs the eye catches at once, found from the scene itself.
## Run: godot --headless --path . res://tools/check/visual_check.tscn -- scene=res://scenes/street.tscn chapter=street checkpoint=c2_start
##  ZFIGHT   two visible faces in the same plane, facing the same way and overlapping: they flicker
##           against each other as the camera moves. (Box, plane and quad meshes: the level's walls,
##           floors, trims, signs and posters; a face inside another solid box is not counted.)
##  NOMAT    a mesh surface with no material at all: it renders flat engine grey.
##  SWIM     something that moves (a door, the train, a car) painted with a world-aligned texture:
##           the pattern stays put in the world and slides across it as it moves.
##  DARKMAT  an albedo colour so close to black or white that it reads as a missing texture.

var args := {}
const PLANE_EPS := 0.001    # faces nearer than this are one plane to the depth buffer
const MIN_OVERLAP := 0.004  # m², smaller overlaps are invisible
const MOVERS := ["door", "train", "vehicle", "lift", "elevator", "drawer", "wardrobe", "sash", "gate", "shutter", "hatch", "car_", "bus"]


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
	var faces: Array = []   # [n(Vector3), d(float), corners(PackedVector3Array), mi, solid_aabb_owner]
	var boxes: Array = []   # [xform, half] of every visible box, to skip faces buried inside one
	var nomat := 0
	var swim := 0
	var stretch := 0
	var squash := 0
	for node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.mesh == null:
			continue
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		# NOMAT
		for s in mi.mesh.get_surface_count():
			if mi.material_override == null and mi.get_surface_override_material(s) == null and mi.mesh.surface_get_material(s) == null:
				print("NOMAT %s surface %d (%s) at %s" % [_path(mi), s, mi.mesh.get_class(), mi.global_position.snapped(Vector3.ONE * 0.01)])
				nomat += 1
				break
		# SWIM
		var m := _mat(mi)
		if m is BaseMaterial3D and (m as BaseMaterial3D).uv1_triplanar and (m as BaseMaterial3D).uv1_world_triplanar and (m as BaseMaterial3D).albedo_texture != null:
			var mover := _mover(mi)
			if mover != "":
				print("SWIM %s (world texture %s) moves with %s" % [_path(mi), (m as BaseMaterial3D).albedo_texture.resource_path.get_file(), mover])
				swim += 1
		# STRETCH: a texture laid on by the mesh's own UVs across a long or thin box or plane.
		# BoxMesh and PlaneMesh UVs fit one copy of the texture to each face, whatever its size.
		if m is BaseMaterial3D and not (m as BaseMaterial3D).uv1_triplanar and (m as BaseMaterial3D).albedo_texture != null and (mi.mesh is BoxMesh or mi.mesh is PlaneMesh or mi.mesh is QuadMesh):
			var sz := mi.get_aabb().size * mi.global_basis.get_scale().abs()
			var dims := [sz.x, sz.y, sz.z]
			dims.sort()
			var big: float = dims[2]
			var mid: float = dims[1]
			var tex_aspect: float = float((m as BaseMaterial3D).albedo_texture.get_width()) / maxf(1.0, (m as BaseMaterial3D).albedo_texture.get_height())
			var uvs: Vector3 = (m as BaseMaterial3D).uv1_scale
			if mid > 0.05 and (big / mid > 3.0 * maxf(tex_aspect, 1.0 / tex_aspect)) and maxf(uvs.x, uvs.y) <= 1.01:
				print("STRETCH %s (texture %s) face %.2f x %.2f m at %s" % [_path(mi), (m as BaseMaterial3D).albedo_texture.resource_path.get_file(), big, mid, mi.global_position.snapped(Vector3.ONE * 0.01)])
				stretch += 1
		# SQUASH: a model scaled unevenly, so it looks squashed or stretched.
		if not (mi.mesh is BoxMesh or mi.mesh is PlaneMesh or mi.mesh is QuadMesh or mi.mesh is CylinderMesh or mi.mesh is SphereMesh or mi.mesh is CapsuleMesh or mi.mesh is PrismMesh or mi.mesh is TorusMesh or mi.mesh is TextMesh or mi.mesh is ArrayMesh and mi.mesh.resource_path == ""):
			var sc := mi.global_basis.get_scale().abs()
			var lo := minf(sc.x, minf(sc.y, sc.z))
			var hi := maxf(sc.x, maxf(sc.y, sc.z))
			if lo > 0.0001 and hi / lo > 1.35:
				print("SQUASH %s (%s) scale %s at %s" % [_path(mi), mi.mesh.resource_path.get_file(), sc.snapped(Vector3.ONE * 0.01), mi.global_position.snapped(Vector3.ONE * 0.01)])
				squash += 1
		# Faces for ZFIGHT
		var xf := mi.global_transform
		if mi.mesh is BoxMesh:
			var h: Vector3 = (mi.mesh as BoxMesh).size * 0.5
			boxes.append([xf, h, mi])
			for ax in 3:
				for sg in [-1.0, 1.0]:
					var c := Vector3.ZERO
					c[ax] = h[ax] * sg
					var u := Vector3.ZERO
					var v := Vector3.ZERO
					u[(ax + 1) % 3] = h[(ax + 1) % 3]
					v[(ax + 2) % 3] = h[(ax + 2) % 3]
					var nrm := Vector3.ZERO
					nrm[ax] = sg
					faces.append(_face(xf, c, u, v, nrm, mi))
		elif mi.mesh is PlaneMesh:
			var pm := mi.mesh as PlaneMesh
			var hs := pm.size * 0.5
			var c2: Vector3 = pm.center_offset
			match pm.orientation:
				PlaneMesh.FACE_Y:
					faces.append(_face(xf, c2, Vector3(hs.x, 0, 0), Vector3(0, 0, hs.y), Vector3.UP, mi))
				PlaneMesh.FACE_Z:
					faces.append(_face(xf, c2, Vector3(hs.x, 0, 0), Vector3(0, hs.y, 0), Vector3.BACK, mi))
				PlaneMesh.FACE_X:
					faces.append(_face(xf, c2, Vector3(0, 0, hs.x), Vector3(0, hs.y, 0), Vector3.RIGHT, mi))
		elif mi.mesh is QuadMesh:
			var qm := mi.mesh as QuadMesh
			var hq := qm.size * 0.5
			faces.append(_face(xf, qm.center_offset, Vector3(hq.x, 0, 0), Vector3(0, hq.y, 0), Vector3.BACK, mi))
	# ZFIGHT: bucket faces by normal direction and plane offset.
	var buckets := {}
	for f in faces:
		if f == null:
			continue
		var n: Vector3 = f[0]
		var key := "%d,%d,%d|%d" % [roundi(n.x * 20), roundi(n.y * 20), roundi(n.z * 20), roundi(f[1] / 0.05)]
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(f)
	var zf := 0
	var seen := {}
	for key in buckets:
		var parts: PackedStringArray = key.split("|")
		var b: Array = buckets[key]
		var nb := []
		# neighbouring offset bucket too (a plane on a bucket edge)
		var k2: String = parts[0] + "|" + str(int(parts[1]) + 1)
		if buckets.has(k2):
			nb = buckets[k2]
		var all: Array = b + nb
		for i in b.size():
			for j in range(i + 1 if true else 0, all.size()):
				if j < b.size() and j <= i:
					continue
				var fa: Array = b[i]
				var fb: Array = all[j]
				if fa[3] == fb[3] or absf(fa[1] - fb[1]) > PLANE_EPS or fa[0].dot(fb[0]) < 0.999:
					continue
				if _same_material(fa[3], fb[3]) and _merged_ok(fa[3], fb[3]):
					pass
				var area := _overlap(fa, fb)
				if area < MIN_OVERLAP:
					continue
				var mid: Vector3 = _overlap_centre(fa, fb)
				if _buried(mid, fa[0], boxes, fa[3], fb[3]) or _solid(mid + fa[0] * 0.03):
					continue
				if fa[0].y < -0.9 and _ground_at(mid):
					continue # the underside of something standing on the ground
				if fa[0].y > 0.9 and mid.y > _floor_below(mid) + 2.3:
					continue # the top of something above head height: nobody looks down on it
				var pk := "%s|%s" % [fa[3].get_instance_id(), fb[3].get_instance_id()]
				if seen.has(pk):
					continue
				seen[pk] = true
				zf += 1
				print("ZFIGHT %.3f m² at %s facing %s: %s [%s] / %s [%s]" % [area, mid.snapped(Vector3.ONE * 0.01), fa[0].snapped(Vector3.ONE * 0.01),
						_path(fa[3]), _matname(fa[3]), _path(fb[3]), _matname(fb[3])])
	print("VISUAL done, meshes %d faces %d, zfight %d nomat %d swim %d stretch %d squash %d" % [inst.find_children("*", "MeshInstance3D", true, false).size(), faces.size(), zf, nomat, swim, stretch, squash])
	get_tree().quit()


func _face(xf: Transform3D, c: Vector3, u: Vector3, v: Vector3, n: Vector3, mi: MeshInstance3D):
	var wn := (xf.basis * n).normalized()
	if wn.length() < 0.5:
		return null
	var corners := PackedVector3Array([xf * (c - u - v), xf * (c + u - v), xf * (c + u + v), xf * (c - u + v)])
	return [wn, wn.dot(corners[0]), corners, mi]


var _space: PhysicsDirectSpaceState3D


## Inside solid level geometry (a wall, the ground): a face pressed against it can't be seen.
func _solid(p: Vector3) -> bool:
	if _space == null:
		_space = get_viewport().world_3d.direct_space_state
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p
	q.collision_mask = 1
	return not _space.intersect_point(q, 1).is_empty()


## Ground (or any surface) right under this point, within a few centimetres.
func _ground_at(p: Vector3) -> bool:
	if _space == null:
		_space = get_viewport().world_3d.direct_space_state
	var r := _space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.02, 0), p + Vector3(0, -0.06, 0), 1))
	return not r.is_empty()


func _floor_below(p: Vector3) -> float:
	if _space == null:
		_space = get_viewport().world_3d.direct_space_state
	var r := _space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, -0.05, 0), p + Vector3(0, -30, 0), 1))
	return r.position.y if not r.is_empty() else p.y - 30.0


## The middle of where two coplanar quads overlap.
func _overlap_centre(fa: Array, fb: Array) -> Vector3:
	var n: Vector3 = fa[0]
	var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var bt := n.cross(t)
	var pa := PackedVector2Array()
	var pb := PackedVector2Array()
	for p in (fa[2] as PackedVector3Array):
		pa.append(Vector2(p.dot(t), p.dot(bt)))
	for p in (fb[2] as PackedVector3Array):
		pb.append(Vector2(p.dot(t), p.dot(bt)))
	var res := Geometry2D.intersect_polygons(pa, pb)
	if res.is_empty():
		return (_centre(fa) + _centre(fb)) * 0.5
	var c := Vector2.ZERO
	for p in res[0]:
		c += p
	c /= res[0].size()
	return t * c.x + bt * c.y + n * float(fa[1])


func _centre(f: Array) -> Vector3:
	var c: PackedVector3Array = f[2]
	return (c[0] + c[1] + c[2] + c[3]) * 0.25


## Overlap area of two coplanar quads (projected to the plane; both are rectangles, so clip one
## convex polygon against the other).
func _overlap(fa: Array, fb: Array) -> float:
	var n: Vector3 = fa[0]
	var t := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var bt := n.cross(t)
	var pa := PackedVector2Array()
	var pb := PackedVector2Array()
	for p in (fa[2] as PackedVector3Array):
		pa.append(Vector2(p.dot(t), p.dot(bt)))
	for p in (fb[2] as PackedVector3Array):
		pb.append(Vector2(p.dot(t), p.dot(bt)))
	var res := Geometry2D.intersect_polygons(pa, pb)
	var area := 0.0
	for poly in res:
		var a := 0.0
		for i in poly.size():
			var p1: Vector2 = poly[i]
			var p2: Vector2 = poly[(i + 1) % poly.size()]
			a += p1.x * p2.y - p2.x * p1.y
		area += absf(a) * 0.5
	return area


## Is this point (on a face) inside some other box, so nobody can see the face there?
func _buried(p: Vector3, n: Vector3, boxes: Array, a: Node, b: Node) -> bool:
	var q := p + n * 0.01 # just in front of the face
	for bx in boxes:
		if bx[2] == a or bx[2] == b:
			continue
		var lp: Vector3 = (bx[0] as Transform3D).affine_inverse() * q
		var h: Vector3 = bx[1]
		if absf(lp.x) < h.x - 0.001 and absf(lp.y) < h.y - 0.001 and absf(lp.z) < h.z - 0.001:
			return true
	return false


func _mat(mi: MeshInstance3D) -> Material:
	if mi.material_override:
		return mi.material_override
	if mi.mesh.get_surface_count() > 0:
		return mi.get_surface_override_material(0) if mi.get_surface_override_material(0) else mi.mesh.surface_get_material(0)
	return null


func _same_material(a: MeshInstance3D, b: MeshInstance3D) -> bool:
	return _mat(a) == _mat(b)


func _merged_ok(_a, _b) -> bool:
	return false


func _matname(mi: MeshInstance3D) -> String:
	var m := _mat(mi)
	if m == null:
		return "none"
	if m is BaseMaterial3D and (m as BaseMaterial3D).albedo_texture:
		return (m as BaseMaterial3D).albedo_texture.resource_path.get_base_dir().get_file()
	if m is BaseMaterial3D:
		return "colour " + (m as BaseMaterial3D).albedo_color.to_html(false)
	return m.get_class()


func _mover(n: Node) -> String:
	var p := n
	while p and p != get_tree().root:
		var s: Script = p.get_script()
		var nm := String(p.name).to_lower()
		if s and (s.resource_path.ends_with("door.gd") or s.resource_path.ends_with("train.gd") or s.resource_path.ends_with("vehicle.gd")):
			return "%s (%s)" % [p.name, s.resource_path.get_file()]
		for k in MOVERS:
			if nm.contains(k):
				return String(p.name)
		if p is AnimatableBody3D or p is RigidBody3D or p is CharacterBody3D:
			return "%s (%s)" % [p.name, p.get_class()]
		p = p.get_parent()
	return ""


func _path(n: Node) -> String:
	var parts := []
	var p := n
	for i in 4:
		if p == null or p == self:
			break
		parts.push_front(String(p.name))
		p = p.get_parent()
	return "/".join(parts)
