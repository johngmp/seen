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
	d.distance_fade_enabled = true # cheap at a distance, and too small to see there anyway
	d.distance_fade_begin = 45.0
	d.distance_fade_length = 15.0
	parent.add_child(d)
	d.position = pos
	if facing.is_equal_approx(Vector3.UP):
		d.rotation.y = spin
	else:
		var yaw := atan2(facing.x, facing.z)
		d.basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, spin)
	return d


## A framed painting: a soft color-field canvas (two or three hazy blocks of muted color, the kind
## that hangs in every corporate lobby) in a thin dark frame. Facing +Z before rot_y.
static func painting(parent: Node3D, pos: Vector3, size: Vector2, rot_y := 0.0, seed := 0) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = pos
	root.rotation.y = deg_to_rad(rot_y)
	var key := "painting|%d" % seed
	var tex: ImageTexture = _mats.get(key)
	if tex == null:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed * 7919 + 17
		var w := 192
		var h := int(192.0 * size.y / size.x)
		var palettes := [
			[Color(0.52, 0.18, 0.12), Color(0.82, 0.55, 0.32), Color(0.22, 0.12, 0.1)],
			[Color(0.16, 0.22, 0.3), Color(0.55, 0.6, 0.62), Color(0.08, 0.1, 0.14)],
			[Color(0.32, 0.36, 0.24), Color(0.78, 0.72, 0.55), Color(0.15, 0.16, 0.12)],
			[Color(0.42, 0.3, 0.38), Color(0.85, 0.76, 0.68), Color(0.2, 0.14, 0.18)],
		]
		var pal: Array = palettes[seed % palettes.size()]
		var img := Image.create(w, h, false, Image.FORMAT_RGB8)
		var split := rng.randf_range(0.35, 0.62)
		var noise := FastNoiseLite.new()
		noise.seed = seed
		noise.frequency = 0.035
		for y in h:
			for x in w:
				var v := float(y) / h
				var edge := clampf((v - split) * 9.0 + noise.get_noise_2d(x, y) * 0.9, -1.0, 1.0) * 0.5 + 0.5
				var c: Color = (pal[0] as Color).lerp(pal[1], edge)
				# a darker hazy band and a soft margin, as brushed paint has
				var band := exp(-pow((v - split) * 11.0, 2.0)) * 0.35
				c = c.lerp(pal[2], band)
				var m := minf(minf(x, w - 1 - x), minf(y, h - 1 - y)) / 10.0
				c = c.lerp((pal[2] as Color).lerp(pal[0], 0.4), clampf(1.0 - m, 0.0, 1.0) * 0.6)
				c = c * (1.0 + noise.get_noise_2d(x * 4.0, y * 4.0) * 0.06)
				img.set_pixel(x, y, c)
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
		_mats[key] = tex
	var canvas := StandardMaterial3D.new()
	canvas.albedo_texture = tex
	canvas.roughness = 0.85
	box(root, Vector3(size.x, size.y, 0.03), Vector3(0, 0, 0.03), canvas, false)
	var fm := color(Color(0.04, 0.04, 0.045), 0.4, 0.3)
	var t := 0.03
	box(root, Vector3(size.x + t * 2, t, 0.05), Vector3(0, size.y * 0.5 + t * 0.5, 0.035), fm, false)
	box(root, Vector3(size.x + t * 2, t, 0.05), Vector3(0, -size.y * 0.5 - t * 0.5, 0.035), fm, false)
	box(root, Vector3(t, size.y, 0.05), Vector3(size.x * 0.5 + t * 0.5, 0, 0.035), fm, false)
	box(root, Vector3(t, size.y, 0.05), Vector3(-size.x * 0.5 - t * 0.5, 0, 0.035), fm, false)
	return root


static var _soft_meshes := {}


## Rebuilds normals (and tangents, when there are UVs) for a hand-made surface.
static func _finish(st: SurfaceTool, uv := true) -> ArrayMesh:
	st.generate_normals()
	if uv:
		st.generate_tangents()
	return st.commit()


## A soft cushion or pillow: a squared-off footprint whose thickness falls away to thin edges,
## `size` across (x, y, z). `square` near 0 squares the corners; 1 leaves an ellipsoid.
static func cushion(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, square := 0.35, collide := false) -> MeshInstance3D:
	var key := "cushion|%s|%s" % [size, square]
	if not _soft_meshes.has(key):
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		sm.radial_segments = 40
		sm.rings = 20
		var arr := sm.get_mesh_arrays()
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for k in verts.size():
			var v := verts[k] * 2.0
			var w := Vector3(signf(v.x) * pow(absf(v.x), square), v.y, signf(v.z) * pow(absf(v.z), square))
			# a slight sag in the middle of the top, where the filling has settled
			w.y *= 1.0 - 0.12 * (1.0 - absf(w.x)) * (1.0 - absf(w.z))
			verts[k] = w * 0.5 * size
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = null
		arr[Mesh.ARRAY_TANGENT] = null
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var st := SurfaceTool.new()
		st.create_from(am, 0)
		_soft_meshes[key] = _finish(st)
	var mi := MeshInstance3D.new()
	mi.mesh = _soft_meshes[key]
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = pos
	if collide:
		blocker(mi, size * 0.9, Vector3.ZERO, "soft")
	return mi


## A quilted duvet or blanket lying on a flat top (x0..x1 by z0..z1 at height `top_y`) and
## draping down over the edges by `drops` (x-, x+, z-, z+). Stitched squares `cell` apart puff up
## by `puff`; the hanging parts fall in loose folds.
static func quilt(parent: Node3D, x0: float, z0: float, x1: float, z1: float, top_y: float, drops: Vector4, mat: Material, puff := 0.03, cell := 0.32, seed := 0) -> MeshInstance3D:
	var res := 0.035
	var u0 := x0 - drops.x
	var u1 := x1 + drops.y
	var v0 := z0 - drops.z
	var v1 := z1 + drops.w
	var nu := int(ceil((u1 - u0) / res)) + 1
	var nv := int(ceil((v1 - v0) / res)) + 1
	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.frequency = 1.6
	var r := 0.06 # how round the mattress edge is
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nv:
		for i in nu:
			var u := lerpf(u0, u1, float(i) / (nu - 1))
			var v := lerpf(v0, v1, float(j) / (nv - 1))
			var px := clampf(u, x0, x1)
			var pz := clampf(v, z0, z1)
			var d := Vector2(u - px, v - pz)
			var l := d.length()
			var q := absf(sin(PI * (u - x0) / cell) * sin(PI * (v - z0) / cell))
			var h := puff * (0.45 + 0.55 * pow(q, 0.55)) + noise.get_noise_2d(u, v) * puff * 0.5
			var p := Vector3(px, top_y + h, pz)
			if l > 0.0001:
				var dir := d / l
				var out: float
				var down: float
				if l < r * PI * 0.5:
					out = r * sin(l / r)
					down = r * (1.0 - cos(l / r))
				else:
					out = r
					down = r + (l - r * PI * 0.5)
				# loose vertical folds where it hangs
				var along := (u if absf(dir.y) > absf(dir.x) else v)
				var hang := clampf(down / 0.12, 0.0, 1.0)
				out += (sin(along * 17.0 + seed) * 0.6 + sin(along * 7.0 + seed * 2.0) * 0.4) * 0.014 * hang
				h *= 1.0 - hang * 0.7
				p = Vector3(px + dir.x * (out + h), top_y + h * (1.0 - hang) - down, pz + dir.y * (out + h))
			st.set_uv(Vector2(u, v))
			st.add_vertex(p)
	for j in nv - 1:
		for i in nu - 1:
			var a := j * nu + i
			var b := a + 1
			var c := a + nu + 1
			var dd := a + nu
			st.add_index(a); st.add_index(b); st.add_index(c)
			st.add_index(a); st.add_index(c); st.add_index(dd)
	var mi := MeshInstance3D.new()
	mi.mesh = _finish(st)
	var cm: BaseMaterial3D = mat.duplicate()
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = cm
	parent.add_child(mi)
	return mi


## A coat, jacket or gown hanging from a hook at the origin of the returned node: a body whose
## cross-section narrows to the collar, tapers at the waist and flares at the hem, with folds that
## deepen towards the bottom, and two sleeves hanging at its sides. Front faces +X.
static func garment(parent: Node3D, top: Vector3, width: float, length: float, thick: float, mat: Material, yaw := 0.0, seed := 0) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	root.position = top
	root.rotation.y = deg_to_rad(yaw)
	var key := "garment|%s|%s|%s|%s" % [width, length, thick, seed % 5]
	if not _soft_meshes.has(key):
		var hw := width * 0.5
		var body := _tube(func(t: float) -> Vector3: return Vector3(0, -0.04 - t * (length - 0.04), 0),
			func(t: float) -> float: return _keys(t, [[0.0, 0.05], [0.07, hw * 0.82], [0.13, hw], [0.45, hw * 0.9], [1.0, hw * 1.12]]),
			func(t: float) -> float: return _keys(t, [[0.0, 0.035], [0.13, thick * 0.45], [0.5, thick * 0.5], [1.0, thick * 0.4]]),
			func(t: float) -> float: return 0.022 * pow(t, 1.4) * (width / 0.45), 40, 28, seed, true)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(body, 0, Transform3D.IDENTITY)
		for side in [-1.0, 1.0]:
			var sl := length * 0.6
			var sleeve := _tube(func(t: float) -> Vector3: return Vector3(0.015 * t, -0.11 - t * sl, side * hw * lerpf(0.95, 0.86, t)),
				func(t: float) -> float: return lerpf(0.058, 0.046, t) * (width / 0.45),
				func(t: float) -> float: return lerpf(0.05, 0.042, t) * (width / 0.45),
				func(t: float) -> float: return 0.006 * t, 16, 14, seed + 3, false)
			st.append_from(sleeve, 0, Transform3D.IDENTITY)
		_soft_meshes[key] = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _soft_meshes[key]
	var cm: BaseMaterial3D = mat.duplicate()
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = cm
	root.add_child(mi)
	return root


## Piecewise-smooth interpolation through [t, value] keys.
static func _keys(t: float, keys: Array) -> float:
	for k in range(1, keys.size()):
		if t <= keys[k][0]:
			var a: Array = keys[k - 1]
			var b: Array = keys[k]
			return lerpf(a[1], b[1], smoothstep(0.0, 1.0, (t - a[0]) / (b[0] - a[0])))
	return keys[-1][1]


## A soft tube along `path(t)` (t 0..1, rings in the XZ plane), half-width `hw(t)` along Z and
## half-depth `hd(t)` along X, rippled by folds of amplitude `fold(t)`. Squarish cross-section.
static func _tube(path: Callable, hw: Callable, hd: Callable, fold: Callable, rings: int, around: int, seed: int, cap_top: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var ph := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cols := around + 1
	for i in rings:
		var t := float(i) / (rings - 1)
		var c0: Vector3 = path.call(t)
		var w: float = hw.call(t)
		var d: float = hd.call(t)
		var f: float = fold.call(t)
		for a in cols:
			var th := TAU * a / around
			var cs := cos(th)
			var sn := sin(th)
			var e := 2.0 / 2.6
			var x := signf(cs) * pow(absf(cs), e) * d
			var z := signf(sn) * pow(absf(sn), e) * w
			var n := Vector2(cs * w, sn * d).normalized()
			var rip := f * (sin(th * 5.0 + ph[0]) * 0.55 + sin(th * 9.0 + ph[1] + t * 2.0) * 0.3 + sin(th * 3.0 + ph[2]) * 0.4)
			st.set_uv(Vector2(float(a) / around * (w + d) * 4.0, t * 2.0))
			st.add_vertex(c0 + Vector3(x + n.x * rip, 0, z + n.y * rip))
	for i in rings - 1:
		for a in around:
			var p0 := i * cols + a
			var p1 := p0 + 1
			var q1 := p0 + cols + 1
			var q0 := p0 + cols
			st.add_index(p0); st.add_index(q0); st.add_index(q1)
			st.add_index(p0); st.add_index(q1); st.add_index(p1)
	if cap_top:
		var top: Vector3 = path.call(0.0)
		var tip := rings * cols
		st.set_uv(Vector2(0.5, 0))
		st.add_vertex(top + Vector3(0, 0.02, 0))
		for a in around:
			st.add_index(tip); st.add_index(a); st.add_index(a + 1)
	return _finish(st)


## A rain-soaked ground material from a texture set: darkened, glossy, puddled and rippled
## (shaders/wet_ground.gdshader). `scale` is texture repeats per metre in world XZ.
static func wet(slug: String, scale := 0.22, tint := Color(1, 1, 1), puddles := 0.3, seed := 0.0, wetness := 0.85) -> ShaderMaterial:
	var key := "wet|%s|%s|%s|%s|%s|%s" % [slug, scale, tint, puddles, seed, wetness]
	if _mats.has(key):
		return _mats[key]
	var base := "res://assets/textures/%s/%s_" % [slug, slug]
	var sm := shader_mat("res://shaders/wet_ground.gdshader", {
		"albedo_tex": load(base + "albedo.jpg"), "normal_tex": load(base + "normal.jpg"), "arm_tex": load(base + "arm.jpg"),
		"scale": scale, "tint": tint, "puddle_amount": puddles, "seed": seed, "wetness": wetness})
	_mats[key] = sm
	return sm


## A thin box with a room behind its glass (shaders/window_room.gdshader). `lit` 0 dark,
## 1 lamp-lit, 2 television only.
static func window_room(parent: Node3D, size: Vector2, pos: Vector3, lit: int, seed: float, rot_y := 0.0) -> MeshInstance3D:
	var key := "winroom|%s" % size
	if not _mats.has(key):
		_mats[key] = shader_mat("res://shaders/window_room.gdshader", {"size": size})
	var q := box(parent, Vector3(size.x, size.y, 0.02), pos, _mats[key], false, "hard", rot_y)
	q.set_instance_shader_parameter("seed", seed)
	q.set_instance_shader_parameter("lit", float(lit))
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return q


## Rain: thin streaks of varied length that the street lights catch (lit, not glowing), drifting a
## little on the wind, and small splashes bouncing off the ground `ground_drop` below the emitter.
static func rain(parent: Node3D, extents: Vector3, amount: int, ground_drop: float, lifetime := 1.1, splashes := true) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.local_coords = false
	p.visibility_aabb = AABB(Vector3(-extents.x - 4, -ground_drop - 4, -extents.z - 4), Vector3(extents.x * 2 + 8, ground_drop + 8, extents.z * 2 + 8))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0.14, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 9.5
	pm.initial_velocity_max = 12.5
	pm.gravity = Vector3(0.4, -2, 0.1)
	pm.scale_min = 0.6
	pm.scale_max = 1.5
	p.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.007, 0.42)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.0))
	g.add_point(0.35, Color(1, 1, 1, 1.0))
	g.set_color(g.get_point_count() - 1, Color(1, 1, 1, 0.15))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	sm.albedo_texture = gt
	sm.albedo_color = Color(0.85, 0.88, 0.95, 0.4)
	sm.roughness = 0.2
	sm.emission_enabled = true
	sm.emission = Color(0.1, 0.11, 0.14)
	sm.emission_energy_multiplier = 0.6
	sm.disable_receive_shadows = true
	qm.material = sm
	p.draw_pass_1 = qm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	if not splashes:
		return p
	# Splashes: tiny crowns of spray where the drops land.
	var s := GPUParticles3D.new()
	s.amount = int(amount * 0.3)
	s.lifetime = 0.25
	s.local_coords = false
	s.visibility_aabb = AABB(Vector3(-extents.x - 2, -2, -extents.z - 2), Vector3(extents.x * 2 + 4, 4, extents.z * 2 + 4))
	var spm := ParticleProcessMaterial.new()
	spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	spm.emission_box_extents = Vector3(extents.x * 0.6, 0.01, extents.z * 0.6)
	spm.direction = Vector3(0, 1, 0)
	spm.spread = 35.0
	spm.initial_velocity_min = 0.6
	spm.initial_velocity_max = 1.3
	spm.gravity = Vector3(0, -7, 0)
	spm.scale_min = 0.5
	spm.scale_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.3))
	curve.add_point(Vector2(1, 1.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	spm.scale_curve = ct
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 0.5))
	ramp.set_color(1, Color(1, 1, 1, 0.0))
	var rt := GradientTexture1D.new()
	rt.gradient = ramp
	spm.color_ramp = rt
	s.process_material = spm
	var sq := QuadMesh.new()
	sq.size = Vector2(0.05, 0.035)
	var dot := Gradient.new()
	dot.set_color(0, Color(1, 1, 1, 1))
	dot.set_color(1, Color(1, 1, 1, 0))
	var dt := GradientTexture2D.new()
	dt.gradient = dot
	dt.fill = GradientTexture2D.FILL_RADIAL
	dt.fill_from = Vector2(0.5, 0.5)
	dt.fill_to = Vector2(1.0, 0.5)
	dt.width = 32
	dt.height = 32
	var ssm := StandardMaterial3D.new()
	ssm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ssm.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	ssm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	ssm.vertex_color_use_as_albedo = true
	ssm.albedo_texture = dt
	ssm.albedo_color = Color(0.85, 0.88, 0.95, 0.6)
	ssm.emission_enabled = true
	ssm.emission = Color(0.08, 0.09, 0.11)
	ssm.disable_receive_shadows = true
	sq.material = ssm
	s.draw_pass_1 = sq
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(s)
	s.position = Vector3(0, -ground_drop + 0.03, 0)
	return p


## A distant tower for a night skyline: lit-window facade (shaders/city_building.gdshader), and
## on top a parapet, plant rooms, sometimes a setback upper block, and on tall ones a blinking
## aircraft warning light. `base` is the ground height; `c` its centre (x, z).
static func tower(parent: Node3D, c: Vector3, w: float, d: float, hgt: float, base: float, rng: RandomNumberGenerator, lit_fraction: float) -> void:
	var mat := shader_mat("res://shaders/city_building.gdshader", {"seed": rng.randf() * 10.0, "lit_fraction": lit_fraction})
	var main_h := hgt
	var setback := hgt > 60.0 and rng.randf() < 0.45
	if setback:
		main_h = hgt * rng.randf_range(0.6, 0.75)
	var b := box(parent, Vector3(w, main_h, d), Vector3(c.x, base + main_h * 0.5, c.z), mat, false)
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var roof_y := base + main_h
	var top_w := w
	var top_d := d
	if setback:
		top_w = w * rng.randf_range(0.5, 0.7)
		top_d = d * rng.randf_range(0.5, 0.7)
		var up := box(parent, Vector3(top_w, hgt - main_h, top_d), Vector3(c.x, roof_y + (hgt - main_h) * 0.5, c.z), mat, false)
		up.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		roof_y = base + hgt
	var dark := color(Color(0.03, 0.032, 0.036), 0.85)
	# Parapet and rooftop plant: a lift overrun, a cooling box or a water tank.
	box(parent, Vector3(top_w + 0.4, 1.2, top_d + 0.4), Vector3(c.x, roof_y + 0.6, c.z), dark, false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in rng.randi_range(1, 3):
		var pw := rng.randf_range(3.0, 7.0)
		var ph := rng.randf_range(2.0, 5.0)
		var px := c.x + rng.randf_range(-top_w * 0.3, top_w * 0.3)
		var pz := c.z + rng.randf_range(-top_d * 0.3, top_d * 0.3)
		if rng.randf() < 0.3:
			cylinder(parent, pw * 0.4, ph, Vector3(px, roof_y + 1.2 + ph * 0.5, pz), dark, false, 12)
		else:
			box(parent, Vector3(pw, ph, pw * 0.8), Vector3(px, roof_y + 1.2 + ph * 0.5, pz), dark, false).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if hgt > 70.0:
		var key := "beacon"
		if not _mats.has(key):
			_mats[key] = shader_mat("res://shaders/beacon.gdshader")
		for corner in ([Vector2(-1, -1), Vector2(1, 1)] if hgt > 100.0 else [Vector2(0, 0)]):
			var bp := Vector3(c.x + corner.x * top_w * 0.45, roof_y + 1.6, c.z + corner.y * top_d * 0.45)
			var s := box(parent, Vector3(0.6, 0.6, 0.6), bp, _mats[key], false)
			s.set_instance_shader_parameter("seed", rng.randf())
			s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
