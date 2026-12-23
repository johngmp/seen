class_name B
extends RefCounted
## Level-building helpers: realistic PBR materials (Poly Haven textures with world-space
## triplanar UVs), boxes with collision, walls with openings, glass, props, text and lights.

static var _mats := {}
static var _scenes := {}


# ---------------------------------------------------------------- materials

## A Poly Haven texture set as a material. `repeat` is texture repeats per metre.
## `world` false projects the texture in each mesh's own space, for things that move (trains).
static func mat(slug: String, repeat := 0.5, tint := Color(1, 1, 1), rough_scale := 1.0, triplanar := true, world := true) -> ORMMaterial3D:
	var key := "%s|%s|%s|%s|%s|%s" % [slug, repeat, tint, rough_scale, triplanar, world]
	if _mats.has(key):
		return _mats[key]
	var base := "res://assets/textures/%s/%s_" % [slug, slug]
	var m := ORMMaterial3D.new()
	if ResourceLoader.exists(base + "albedo.jpg"):
		m.albedo_texture = load(base + "albedo.jpg")
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load(base + "normal.jpg")
	m.orm_texture = load(base + "arm.jpg")
	m.roughness = rough_scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = world
		m.uv1_triplanar_sharpness = 4.0
	m.uv1_scale = Vector3(repeat, repeat, repeat)
	_mats[key] = m
	return m


static func color(c: Color, rough := 0.6, metal := 0.0) -> StandardMaterial3D:
	var key := "c|%s|%s|%s" % [c, rough, metal]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	_mats[key] = m
	return m


static func emissive(c: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0, 0, 0)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	return m


static func glass_mat(tint := Color(0.75, 0.82, 0.88, 0.12), rough := 0.05) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = tint
	m.roughness = rough
	m.metallic = 0.2
	m.metallic_specular = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func shader_mat(path: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m


# ---------------------------------------------------------------- geometry

## A box with optional collision. `pos` is the centre.
static func box(parent: Node3D, size: Vector3, pos: Vector3, material: Material, collide := true, surface := "hard", rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = material
	parent.add_child(mi)
	mi.position = pos
	mi.rotation.y = deg_to_rad(rot_y)
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.set_meta("surface", surface)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	elif size.y <= 0.45 and size.x * size.z >= 2.0:
		# A ceiling (or any broad plate nobody walks on): no physics, but the audio rays need to
		# know there is a roof here (Audio, layer 10 only: not parsed for navigation).
		var ab := StaticBody3D.new()
		ab.collision_layer = Audio.AUDIO_LAYER
		ab.collision_mask = 0
		ab.set_meta("surface", surface)
		var acs := CollisionShape3D.new()
		var ash := BoxShape3D.new()
		ash.size = size
		acs.shape = ash
		ab.add_child(acs)
		mi.add_child(ab)
	return mi


## A collision-only box (invisible).
static func blocker(parent: Node3D, size: Vector3, pos: Vector3, surface := "hard") -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.set_meta("surface", surface)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	sb.add_child(cs)
	parent.add_child(sb)
	sb.position = pos
	return sb


## A wall from a to b (XZ), from y0 up h metres, with openings along it.
## Each opening is [distance_from_a_to_centre, width, bottom, top].
static func wall(parent: Node3D, a: Vector2, b: Vector2, y0: float, h: float, t: float, material: Material, openings := [], surface := "hard") -> void:
	var dir := (b - a)
	var length := dir.length()
	var n := dir / length
	var ang := atan2(-n.y, n.x)
	var spans := []
	var cursor := 0.0
	var sorted_open := openings.duplicate()
	sorted_open.sort_custom(func(x, y): return x[0] < y[0])
	for o in sorted_open:
		var s: float = o[0] - o[1] * 0.5
		var e: float = o[0] + o[1] * 0.5
		if s > cursor:
			spans.append([cursor, s, 0.0, h])
		if o[2] > 0.0:
			spans.append([s, e, 0.0, o[2]])
		if o[3] < h:
			spans.append([s, e, o[3], h])
		cursor = e
	if cursor < length:
		spans.append([cursor, length, 0.0, h])
	for sp in spans:
		var w: float = sp[1] - sp[0]
		var hh: float = sp[3] - sp[2]
		if w < 0.01 or hh < 0.01:
			continue
		var mid: float = (sp[0] + sp[1]) * 0.5
		var c2 := a + n * mid
		var mi := box(parent, Vector3(w, hh, t), Vector3(c2.x, y0 + sp[2] + hh * 0.5, c2.y), material, true, surface)
		mi.rotation.y = ang


## A floor or ceiling slab covering rect (x0,z0)-(x1,z1) at height y.
static func slab(parent: Node3D, x0: float, z0: float, x1: float, z1: float, y: float, t: float, material: Material, surface := "hard", collide := true) -> MeshInstance3D:
	return box(parent, Vector3(abs(x1 - x0), t, abs(z1 - z0)), Vector3((x0 + x1) * 0.5, y - t * 0.5, (z0 + z1) * 0.5), material, collide, surface)


static func glass(parent: Node3D, size: Vector3, pos: Vector3, rot_y := 0.0, material: Material = null, collide := true) -> MeshInstance3D:
	var mi := box(parent, size, pos, material if material else glass_mat(), collide, "hard", rot_y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func cylinder(parent: Node3D, r: float, h: float, pos: Vector3, material: Material, collide := false, segments := 24) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = h
	cm.radial_segments = segments
	mi.mesh = cm
	mi.material_override = material
	parent.add_child(mi)
	mi.position = pos
	if collide:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = h
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


# ---------------------------------------------------------------- props

## `variant` picks one of the versions some models ship side by side: "aged" drops every root
## node whose name contains "aged"; "!aged" keeps only those. The rest is re-centred on x.
static func prop(parent: Node3D, slug: String, pos: Vector3, rot_y := 0.0, scale := 1.0, collide := true, variant := "") -> Node3D:
	var path := "res://assets/models/%s/%s.gltf" % [slug, slug]
	if not _scenes.has(path):
		_scenes[path] = load(path)
	var ps: PackedScene = _scenes[path]
	if ps == null:
		push_warning("missing prop " + slug)
		return Node3D.new()
	var n: Node3D = ps.instantiate()
	parent.add_child(n)
	n.position = pos
	n.rotation.y = deg_to_rad(rot_y)
	n.scale = Vector3.ONE * scale
	if variant != "":
		var keep_only := variant.begins_with("!")
		var sub := variant.trim_prefix("!")
		# A trailing "$" matches names that end with the text (picks one item from a showcase set)
		# and re-centres on z too.
		var suffix := sub.ends_with("$")
		if suffix:
			sub = sub.trim_suffix("$")
		for c in n.get_children():
			var hit := String(c.name).ends_with(sub) if suffix else (sub in String(c.name))
			if hit != keep_only:
				n.remove_child(c)
				c.free()
		var ctr := local_aabb(n).get_center()
		for c in n.get_children():
			if c is Node3D:
				c.position.x -= ctr.x
				if suffix:
					c.position.z -= ctr.z
	if collide:
		var aabb := local_aabb(n)
		if aabb.size.length() > 0.01:
			var sb := StaticBody3D.new()
			sb.set_meta("surface", "hard")
			var cs := CollisionShape3D.new()
			var sh := BoxShape3D.new()
			sh.size = aabb.size
			cs.shape = sh
			cs.position = aabb.get_center()
			sb.add_child(cs)
			n.add_child(sb)
	return n


## Combined AABB of all meshes under n, in n's local space (unscaled).
static func local_aabb(n: Node3D) -> AABB:
	var result := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var t: Transform3D = Transform3D()
		var cur: Node = mi
		while cur != n and cur != null:
			t = (cur as Node3D).transform * t
			cur = cur.get_parent()
		var a: AABB = t * (mi as MeshInstance3D).get_aabb()
		if first:
			result = a
			first = false
		else:
			result = result.merge(a)
	return result


# ---------------------------------------------------------------- text, lights

static func text(parent: Node3D, s: String, pos: Vector3, size := 0.05, rot_y := 0.0, col := Color(0.1, 0.1, 0.1), font: Font = null, width := 0.0, unshaded := false) -> Label3D:
	var l := Label3D.new()
	l.text = s
	l.font = font if font else Hud.font_regular
	l.pixel_size = size / 64.0
	l.font_size = 64
	l.outline_size = 0
	l.modulate = col
	l.shaded = not unshaded
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if width > 0.0:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.width = width / l.pixel_size
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	parent.add_child(l)
	l.position = pos
	l.rotation.y = deg_to_rad(rot_y)
	return l


static func omni(parent: Node3D, pos: Vector3, col: Color, energy: float, rng: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	l.omni_attenuation = 1.4
	l.shadow_enabled = shadow
	l.light_specular = 0.6
	parent.add_child(l)
	l.position = pos
	return l


static func spot(parent: Node3D, pos: Vector3, col: Color, energy: float, rng: float, angle := 60.0, shadow := true) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.spot_range = rng
	l.spot_angle = angle
	l.spot_angle_attenuation = 0.9
	l.shadow_enabled = shadow
	parent.add_child(l)
	l.position = pos
	l.rotation_degrees = Vector3(-90, 0, 0)
	return l


## An image rendered into a texture (photos, screens). The node is built by `build`
## (a Callable taking the SubViewport); render it once and keep the texture.
static func render_once(owner: Node, size: Vector2i, build: Callable, transparent := false) -> ViewportTexture:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = transparent
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	owner.add_child(vp)
	build.call(vp)
	return vp.get_texture()

# ---------------------------------------------------------------- modular kits

static var _kits := {}


## The pieces of a modular kit (e.g. a facade set): name -> [mesh, transform in the kit's showcase layout].
static func kit(slug: String) -> Dictionary:
	if _kits.has(slug):
		return _kits[slug]
	var out := {}
	var ps: PackedScene = load("res://assets/models/%s/%s.gltf" % [slug, slug])
	var root: Node3D = ps.instantiate()
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D()
		var cur: Node = mi
		while cur != root and cur != null:
			t = (cur as Node3D).transform * t
			cur = cur.get_parent()
		out[String(mi.name)] = [(mi as MeshInstance3D).mesh, t]
	root.free()
	_kits[slug] = out
	return out


## Where a kit piece sits in the showcase layout.
static func piece_aabb(slug: String, piece_name: String) -> AABB:
	var k := kit(slug)
	if not k.has(piece_name):
		return AABB()
	return (k[piece_name][1] as Transform3D) * (k[piece_name][0] as Mesh).get_aabb()


## Place one kit piece. `ref` is the showcase point that lands on `pos`, so pieces that line up
## in the showcase (a wall and its window) keep lining up when moved with the same ref.
static func piece(parent: Node3D, slug: String, piece_name: String, ref: Vector3, pos: Vector3, rot_y := 0.0) -> MeshInstance3D:
	var k := kit(slug)
	if not k.has(piece_name):
		push_warning("missing kit piece %s/%s" % [slug, piece_name])
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = k[piece_name][0]
	parent.add_child(mi)
	var place := Transform3D(Basis(Vector3.UP, deg_to_rad(rot_y)), pos)
	mi.transform = place * Transform3D(Basis(), -ref) * (k[piece_name][1] as Transform3D)
	return mi


## Place one part of a kit by its own mesh origin (ignoring where it sits in the showcase):
## `xf` maps the mesh's local space into the parent.
static func part(parent: Node3D, slug: String, piece_name: String, xf: Transform3D, shadow := true) -> MeshInstance3D:
	var k := kit(slug)
	if not k.has(piece_name):
		push_warning("missing kit piece %s/%s" % [slug, piece_name])
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = k[piece_name][0]
	parent.add_child(mi)
	var t: Transform3D = k[piece_name][1]
	mi.transform = xf * Transform3D(t.basis, Vector3.ZERO)
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A street bench assembled from the modular seating kit (its file lays the parts out side by side).
static func bench(parent: Node3D, pos: Vector3, rot_y := 0.0, scale := 1.0, collide := true) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = pos
	root.rotation.y = deg_to_rad(rot_y)
	root.scale = Vector3.ONE * scale
	for nm in ["crossbar", "legs_double", "legs_single", "back_support_r", "back_support_l", "arm_rest_01", "arm_rest_02", "seat", "seat_back"]:
		piece(root, "modular_street_seating", nm, Vector3(-1.16, 0, 0), Vector3.ZERO)
	if collide:
		blocker(root, Vector3(2.4, 0.5, 0.55), Vector3(0, 0.25, 0))
	return root


## A red fire extinguisher on the floor or a bracket: cylinder, domed top, valve, hose, label.
static func extinguisher(parent: Node3D, pos: Vector3, rot_y := 0.0, scale := 1.0) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = pos
	root.rotation.y = deg_to_rad(rot_y)
	root.scale = Vector3.ONE * scale
	var red := color(Color(0.62, 0.04, 0.03), 0.3, 0.2)
	var black := color(Color(0.02, 0.02, 0.02), 0.6)
	cylinder(root, 0.075, 0.5, Vector3(0, 0.27, 0), red, false, 18)
	var dome := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.075
	sm.height = 0.1
	sm.radial_segments = 18
	sm.rings = 6
	dome.mesh = sm
	dome.material_override = red
	root.add_child(dome)
	dome.position = Vector3(0, 0.52, 0)
	cylinder(root, 0.078, 0.02, Vector3(0, 0.02, 0), black, false, 18)
	cylinder(root, 0.02, 0.06, Vector3(0, 0.58, 0), color(Color(0.6, 0.6, 0.6), 0.3, 0.9), false, 8)
	cbox(root, Vector3(0.14, 0.02, 0.03), Vector3(0.03, 0.62, 0), black, 0.006, false)
	var hose := cylinder(root, 0.012, 0.32, Vector3(0.09, 0.44, 0), black, false, 6)
	hose.rotation.z = 0.15
	cbox(root, Vector3(0.02, 0.05, 0.02), Vector3(0.11, 0.27, 0), black, 0.005, false)
	var label := box(root, Vector3(0.1, 0.16, 0.01), Vector3(0, 0.3, 0.072), color(Color(0.92, 0.92, 0.88), 0.6), false)
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## A basis whose local +Y points along `dir` (for kit pipes, which are modelled standing up).
static func y_along(dir: Vector3) -> Basis:
	var d := dir.normalized()
	var axis := Vector3.UP.cross(d)
	if axis.length() < 0.001:
		return Basis() if d.y > 0 else Basis(Vector3.RIGHT, PI)
	return Basis(axis.normalized(), Vector3.UP.angle_to(d))


## A basis whose local +Z points along `dir`, keeping +Y up.
static func z_along(dir: Vector3) -> Basis:
	var d := dir.normalized()
	return Basis(Vector3.UP, atan2(d.x, d.z))


# ---------------------------------------------------------------- shaped geometry and decals

static var _cbox_meshes := {}


## A box with chamfered edges (catches highlights the way real fittings do). `r` is the chamfer size.
static func cbox(parent: Node3D, size: Vector3, pos: Vector3, material: Material, r := 0.02, collide := true, rot_y := 0.0, surface := "hard") -> MeshInstance3D:
	var key := "%s|%s" % [size, r]
	if not _cbox_meshes.has(key):
		_cbox_meshes[key] = _chamfer_mesh(size, minf(r, minf(size.x, minf(size.y, size.z)) * 0.45))
	var mi := MeshInstance3D.new()
	mi.mesh = _cbox_meshes[key]
	mi.material_override = material
	parent.add_child(mi)
	mi.position = pos
	mi.rotation.y = deg_to_rad(rot_y)
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.set_meta("surface", surface)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


static func _chamfer_mesh(size: Vector3, r: float) -> ArrayMesh:
	var h := size * 0.5
	var tris: Array[PackedVector3Array] = []
	# Three points per corner, one on each face that meets there.
	var pt := func(sx: float, sy: float, sz: float, axis: int) -> Vector3:
		var v := Vector3(sx * (h.x - r), sy * (h.y - r), sz * (h.z - r))
		v[axis] = [sx, sy, sz][axis] * h[axis]
		return v
	var signs := [-1.0, 1.0]
	# Faces
	for axis in 3:
		for s in signs:
			var q: Array[Vector3] = []
			var a1 := (axis + 1) % 3
			var a2 := (axis + 2) % 3
			for c in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
				var sv := [0.0, 0.0, 0.0]
				sv[axis] = s
				sv[a1] = c[0]
				sv[a2] = c[1]
				q.append(pt.call(sv[0], sv[1], sv[2], axis))
			tris.append(PackedVector3Array([q[0], q[1], q[2]]))
			tris.append(PackedVector3Array([q[0], q[2], q[3]]))
	# Edge bevels: along each axis, between the two other axes' faces.
	for axis in 3:
		var a1 := (axis + 1) % 3
		var a2 := (axis + 2) % 3
		for s1 in signs:
			for s2 in signs:
				var ends: Array = []
				for e in signs:
					var sv := [0.0, 0.0, 0.0]
					sv[axis] = e
					sv[a1] = s1
					sv[a2] = s2
					ends.append([pt.call(sv[0], sv[1], sv[2], a1), pt.call(sv[0], sv[1], sv[2], a2)])
				tris.append(PackedVector3Array([ends[0][0], ends[1][0], ends[1][1]]))
				tris.append(PackedVector3Array([ends[0][0], ends[1][1], ends[0][1]]))
	# Corner triangles.
	for sx in signs:
		for sy in signs:
			for sz in signs:
				tris.append(PackedVector3Array([pt.call(sx, sy, sz, 0), pt.call(sx, sy, sz, 1), pt.call(sx, sy, sz, 2)]))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in tris:
		# Convex and centred on the origin: wind every triangle to face outward.
		var n := (t[1] - t[0]).cross(t[2] - t[0])
		var c := (t[0] + t[1] + t[2]) / 3.0
		var tt := t if n.dot(c) < 0.0 else PackedVector3Array([t[0], t[2], t[1]])
		var nn := -(tt[1] - tt[0]).cross(tt[2] - tt[0]).normalized()
		for v in tt:
			st.set_normal(nn)
			st.set_uv(Vector2(v.x + v.z, v.y))
			st.add_vertex(v)
	st.generate_tangents()
	return st.commit()


## Extrude a closed 2D profile (x = depth along local Z, y = height) along local X, `length` long and
## centred. Smooth-shaded around the profile, flat caps. Good for seats, rails, mouldings.
static func extrude(parent: Node3D, profile: PackedVector2Array, length: float, pos: Vector3, material: Material, rot_y := 0.0, collide := false) -> MeshInstance3D:
	var n := profile.size()
	var hx := length * 0.5
	# Orientation of the profile (we want counter-clockwise in (z, y) seen from +X).
	var area := 0.0
	for i in n:
		var a := profile[i]
		var b := profile[(i + 1) % n]
		area += a.x * b.y - b.x * a.y
	var prof := profile.duplicate()
	if area < 0.0:
		prof.reverse()
	# 2D outward normals per vertex (averaged from the two edges).
	var vn: Array[Vector2] = []
	for i in n:
		var p0 := prof[(i - 1 + n) % n]
		var p1 := prof[i]
		var p2 := prof[(i + 1) % n]
		var e1 := (p1 - p0).normalized()
		var e2 := (p2 - p1).normalized()
		var n1 := Vector2(e1.y, -e1.x)
		var n2 := Vector2(e2.y, -e2.x)
		# Keep sharp corners sharp: only average where the turn is gentle.
		vn.append((n1 + n2).normalized() if n1.dot(n2) > 0.5 else Vector2.ZERO)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	for i in n:
		var a := prof[i]
		var b := prof[(i + 1) % n]
		var e := (b - a).normalized()
		var fn := Vector2(e.y, -e.x)
		var na := vn[i] if vn[i] != Vector2.ZERO else fn
		var nb := vn[(i + 1) % n] if vn[(i + 1) % n] != Vector2.ZERO else fn
		var seg := a.distance_to(b)
		var quad := [
			[Vector3(-hx, a.y, a.x), na, Vector2(0, along)], [Vector3(hx, a.y, a.x), na, Vector2(length, along)],
			[Vector3(hx, b.y, b.x), nb, Vector2(length, along + seg)], [Vector3(-hx, b.y, b.x), nb, Vector2(0, along + seg)],
		]
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3(0, quad[k][1].y, quad[k][1].x))
			st.set_uv(quad[k][2])
			st.add_vertex(quad[k][0])
		along += seg
	var idx := Geometry2D.triangulate_polygon(prof)
	for side in [-1.0, 1.0]:
		for t in range(0, idx.size(), 3):
			var tri := [idx[t], idx[t + 1], idx[t + 2]]
			if side < 0.0:
				tri = [idx[t], idx[t + 2], idx[t + 1]]
			for k in tri:
				st.set_normal(Vector3(side, 0, 0))
				st.set_uv(prof[k])
				st.add_vertex(Vector3(side * hx, prof[k].y, prof[k].x))
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material
	parent.add_child(mi)
	mi.position = pos
	mi.rotation.y = deg_to_rad(rot_y)
	if collide:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var sh := ConvexPolygonShape3D.new()
		var pts := PackedVector3Array()
		for p in prof:
			pts.append(Vector3(-hx, p.y, p.x))
			pts.append(Vector3(hx, p.y, p.x))
		sh.points = pts
		cs.shape = sh
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


## A rounded-corner profile helper: a rectangle (w x h, bottom-left at `o`) with corners of radius r.
static func round_rect(o: Vector2, w: float, h: float, r: float, seg := 4) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cs := [[o + Vector2(w - r, r), -PI * 0.5], [o + Vector2(w - r, h - r), 0.0], [o + Vector2(r, h - r), PI * 0.5], [o + Vector2(r, r), PI]]
	for c in cs:
		for k in seg + 1:
			var a: float = c[1] + PI * 0.5 * k / seg
			pts.append(c[0] + Vector2(cos(a), sin(a)) * r)
	return pts


## A projected decal (grime, leaks, graffiti, gum). `facing` is the direction the surface faces:
## Vector3.UP for floors, a horizontal normal for walls. Size: x across, y depth of projection, z up/along.
static func decal(parent: Node3D, name: String, pos: Vector3, size: Vector3, facing := Vector3.UP, modulate := Color(1, 1, 1, 1), spin := 0.0) -> Decal:
	var d := Decal.new()
	d.texture_albedo = load("res://assets/decals/%s.png" % name)
	d.size = size
	d.modulate = modulate
	d.albedo_mix = 1.0
	d.upper_fade = 0.2
	d.lower_fade = 0.2
	d.cull_mask = 1
	parent.add_child(d)
	d.position = pos
	if facing.is_equal_approx(Vector3.UP):
		d.rotation.y = spin
	else:
		var yaw := atan2(facing.x, facing.z)
		d.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, spin)
	return d
