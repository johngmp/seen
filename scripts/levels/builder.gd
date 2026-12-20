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
		for c in n.get_children():
			if (sub in String(c.name)) != keep_only:
				n.remove_child(c)
				c.free()
		var cx := local_aabb(n).get_center().x
		for c in n.get_children():
			if c is Node3D:
				c.position.x -= cx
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
