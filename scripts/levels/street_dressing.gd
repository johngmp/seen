class_name StreetDressing
extends RefCounted
## Set dressing for Chapter 2: power lines over Arbor Street, posters, litter and the small signs
## of people (and of him) that make the walk feel lived in. Nothing here is interactive, and
## anything that collides stays out of the chase route through the bay, the lot and Halden St.
## Called once from StreetBuild._build().

static var s: StreetBuild
static var r := RandomNumberGenerator.new()
static var wire_mat: StandardMaterial3D


static func build(owner: StreetBuild) -> void:
	s = owner
	r.seed = 5150
	wire_mat = B.color(Color(0.03, 0.03, 0.035), 0.6, 0.3)
	_power_lines()
	_posters()
	_litter()
	_store_front()
	_where_he_waited()
	_alley()
	_bay_and_lot()
	_halden()


# ---------------------------------------------------------------- power lines

## A sagging cable from a to b: a thin square tube along a parabola.
static func wire(parent: Node3D, a: Vector3, b: Vector3, sag: float, radius := 0.011) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 18
	var pts: Array[Vector3] = []
	for i in n + 1:
		var t := float(i) / n
		pts.append(a.lerp(b, t) + Vector3(0, -4.0 * sag * t * (1.0 - t), 0))
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP).normalized() * radius
	var up := side.cross(dir).normalized() * radius
	var ring := [side, up, -side, -up]
	for i in n:
		for k in 4:
			var o0: Vector3 = ring[k]
			var o1: Vector3 = ring[(k + 1) % 4]
			var p0 := pts[i]
			var p1 := pts[i + 1]
			var nrm := (o0 + o1).normalized()
			st.set_normal(nrm)
			st.add_vertex(p0 + o0)
			st.add_vertex(p1 + o0)
			st.add_vertex(p1 + o1)
			st.add_vertex(p0 + o0)
			st.add_vertex(p1 + o1)
			st.add_vertex(p0 + o1)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = wire_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## A wooden utility pole with a crossarm and three insulators; returns the three wire points.
static func pole(p: Vector3) -> Array[Vector3]:
	var slug := "modular_electricity_poles"
	B.piece(s.geo, slug, "pole_large", Vector3(5.7, 0, 0), p)
	var arm_y := 6.55
	B.piece(s.geo, slug, "support_large_01", Vector3(2.7, 3.235, 0), p + Vector3(0, arm_y, 0), 90.0)
	var top := p + Vector3(0, arm_y + 0.2, 0)
	B.piece(s.geo, slug, "insulators_large", Vector3(2.705, 1.58, 0.25), top, 90.0)
	# A transformer can on every other pole.
	if r.randf() < 0.5:
		B.piece(s.geo, slug, "fuse_02", Vector3(-1.0, 4.85, 0.24), p + Vector3(0, 5.4, -0.28), 90.0)
	var out: Array[Vector3] = []
	for dz in [-0.42, 0.0, 0.42]:
		out.append(top + Vector3(0, 0.3, dz))
	return out


static func _power_lines() -> void:
	# A pole line along the south pavement, clear of the kerbside lamps; wires pole to pole,
	# and service drops across the street to the north facades.
	var xs := [-14.0, 4.0, 28.0, 52.0, 76.0, 100.0, 118.0, 142.0, 166.0]
	var prev: Array[Vector3] = []
	for i in xs.size():
		var p := Vector3(xs[i], 0, StreetBuild.SOUTH - 0.6)
		var tops := pole(p)
		if prev.size() == 3:
			for k in 3:
				wire(s.geo, prev[k], tops[k], 0.55 + r.randf_range(-0.08, 0.12))
		prev = tops
		if i % 2 == 0:
			var target := Vector3(xs[i] + r.randf_range(-4.0, 4.0), r.randf_range(6.0, 7.2), 0.15)
			wire(s.geo, tops[0] + Vector3(0, -0.25, 0), target, 0.9, 0.009)
			B.box(s.geo, Vector3(0.16, 0.1, 0.1), target + Vector3(0, -0.05, 0.05), wire_mat, false)
	# A few loose cables slung between the facades higher up.
	for x in [12.0, 37.0, 63.0, 94.0, 150.0]:
		wire(s.geo, Vector3(x, 8.6, 0.1), Vector3(x + r.randf_range(-3.0, 3.0), 8.2, StreetBuild.SOUTH - 0.1), 1.4, 0.008)
	# The line heads off east past the station.
	wire(s.geo, prev[1], prev[1] + Vector3(30.0, 0.2, 2.0), 0.6)


# ---------------------------------------------------------------- posters and flyers

static func _flyer(p: Vector3, rot_y: float, kind: int) -> void:
	var w := 0.42
	var h := 0.594
	var paper: Color = [Color(0.92, 0.9, 0.84), Color(0.95, 0.85, 0.2), Color(0.85, 0.2, 0.15), Color(0.15, 0.15, 0.18), Color(0.9, 0.9, 0.9)][kind % 5]
	var ink := Color(0.08, 0.08, 0.1) if kind % 5 != 3 else Color(0.9, 0.85, 0.75)
	var sheet := B.box(s.geo, Vector3(w, h, 0.002), p, B.color(paper.darkened(0.25), 0.95), false)
	sheet.rotation = Vector3(0, deg_to_rad(rot_y), r.randf_range(-0.05, 0.05))
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var texts := [
		"MISSING\n\nGRAY TABBY · 'PEPPER'\nlast seen Arbor St\nplease call\n(608) 555-0177",
		"THE HOLLOW PINES\nlive\nFRI · THE CELLAR\ndoors 9pm",
		"ROOM TO LET\nno smokers\nno pets\nask at no. 41",
		"DEAD AIR\n+ support\nSAT NOV 23\n$8 AT DOOR",
		"HAVE YOU SEEN\nTHIS MAN?\n\nArbor St / Halden St\n10–11pm, any night\nCALL POLICE",
	]
	var t := B.text(sheet, texts[kind % 5], Vector3(0, 0.03, 0.002), 0.03, 0.0, ink, Hud.font_bold, w * 0.9)
	t.modulate = Color(0.75, 0.75, 0.75)
	# Tear-off tabs along the bottom of the missing-cat flyer.
	if kind % 5 == 0:
		for i in 6:
			if r.randf() < 0.4:
				continue
			B.box(sheet, Vector3(0.05, 0.08, 0.001), Vector3(-0.17 + i * 0.068, -h * 0.5 - 0.035, 0), B.color(paper.darkened(0.3), 0.95), false)
	# Rain has got to some of them: a darker, slumped copy behind.
	if r.randf() < 0.5:
		var old := B.box(s.geo, Vector3(w, h, 0.001), p + Basis(Vector3.UP, deg_to_rad(rot_y)) * Vector3(r.randf_range(-0.15, 0.15), r.randf_range(-0.1, 0.1), -0.002), B.color(Color(0.45, 0.43, 0.4), 0.95), false)
		old.rotation = Vector3(0, deg_to_rad(rot_y), r.randf_range(-0.15, 0.15))


static func _posters() -> void:
	# North facades (z = 0, facing +z) and south facades (z = 18, facing -z), on piers between shops.
	var north := [3.0, 9.5, 21.0, 34.5, 47.0, 58.5, 71.0, 89.0, 104.5, 112.0, 145.0, 156.0]
	var south := [2.0, 14.0, 27.0, 39.0, 70.0, 86.0, 98.0, 133.0, 150.0]   # (x = 55 is the gap to the back lot: no wall)
	for i in north.size():
		_flyer(Vector3(north[i], 1.55 + r.randf_range(-0.1, 0.15), 0.0035), 0.0, i)
		if r.randf() < 0.4:
			_flyer(Vector3(north[i] + 0.47, 1.6, 0.0035), 0.0, i + 2)
	for i in south.size():
		_flyer(Vector3(south[i], 1.55 + r.randf_range(-0.1, 0.15), StreetBuild.SOUTH - 0.0035), 180.0, i + 1)
	# One on the bus shelter's side panel and two on the alley mouth.
	_flyer(Vector3(StreetBuild.ALLEY_X0 + 0.0035, 1.5, -2.5), 90.0, 4)
	_flyer(Vector3(StreetBuild.ALLEY_X1 - 0.0035, 1.45, -3.3), -90.0, 0)


# ---------------------------------------------------------------- litter

static func _scrap(p: Vector3, size: Vector2, col: Color) -> void:
	var q := B.box(s.geo, Vector3(size.x, 0.003, size.y), p + Vector3(0, 0.004, 0), B.color(col, 0.35), false)
	q.rotation.y = r.randf() * TAU
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _cig(p: Vector3) -> void:
	var c := B.cylinder(s.geo, 0.0045, 0.03, p + Vector3(0, 0.0045, 0), B.color(Color(0.85, 0.8, 0.7), 0.7), false, 6)
	c.rotation = Vector3(PI * 0.5, r.randf() * TAU, 0)
	c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.cylinder(c, 0.0047, 0.01, Vector3(0, 0.011, 0), B.color(Color(0.75, 0.45, 0.2), 0.7), false, 6)


static func _litter() -> void:
	# Wet paper, receipts and flattened cups along the kerbs and in doorways.
	var cols := [Color(0.55, 0.54, 0.5), Color(0.42, 0.4, 0.36), Color(0.6, 0.58, 0.55), Color(0.35, 0.12, 0.1), Color(0.2, 0.25, 0.35)]
	for i in 70:
		var x := r.randf_range(-20.0, 180.0)
		var z: float = [r.randf_range(0.2, 1.0), r.randf_range(3.3, 3.9), r.randf_range(14.1, 14.7), r.randf_range(17.0, 17.8)][r.randi_range(0, 3)]
		_scrap(Vector3(x, 0, z), Vector2(r.randf_range(0.06, 0.22), r.randf_range(0.08, 0.3)), cols[r.randi_range(0, cols.size() - 1)])
	for i in 40:
		_cig(Vector3(r.randf_range(-20.0, 180.0), 0, r.randf_range(0.2, 3.9) if r.randf() < 0.6 else r.randf_range(14.1, 17.8)))
	# Crushed cans in the gutters.
	for i in 8:
		var c := B.prop(s.geo, "can_rusted", Vector3(r.randf_range(-10.0, 170.0), -StreetBuild.ROAD_DROP, [StreetBuild.ROAD_N + 0.15, StreetBuild.ROAD_S - 0.15][i % 2]), r.randf() * 360.0, 0.9, false)
		c.rotation.x = PI * 0.5
		OfficeDressing.sit(c, -StreetBuild.ROAD_DROP)


# ---------------------------------------------------------------- the store, and across from it

static func _store_front() -> void:
	# A chalkboard by the door, a camera over it, and the staff's smoking spot by the back door.
	var cb := B.prop(s.geo, "standing_chalkboard_01", Vector3(StreetBuild.STORE_DOOR_X + 1.8, 0, 1.0), 180.0 + 15.0, 1.0, true)
	var chalk := B.text(cb, "OPEN 24 HRS\n\nhot coffee\n2 for $3\n\nlottery\nphone top-up", Vector3(0, 0.95, 0.17), 0.045, 0.0, Color(0.95, 0.95, 0.9), Hud.font_hand)
	chalk.rotation_degrees.x = -12
	chalk.modulate = Color(0.8, 0.8, 0.78)
	var cb2: Label3D = chalk.duplicate()
	cb.add_child(cb2)
	cb2.position = Vector3(0, 0.95, -0.17)
	cb2.rotation_degrees = Vector3(12, 180, 0)
	# On the shop front's corners, looking out along the sidewalk toward the door (the lens is the model's +Z).
	B.prop(s.geo, "security_camera_02", Vector3(StreetBuild.STORE_X0 + 0.4, 2.95, 0.02), 25.0, 1.0, false)
	B.prop(s.geo, "security_camera_02", Vector3(StreetBuild.STORE_X1 - 0.4, 2.95, 0.02), -25.0, 1.0, false)
	var bd := StreetBuild.BACK_DOOR
	B.prop(s.geo, "plastic_monobloc_chair_01", bd + Vector3(-3.6, 0, -0.7), 200.0, 1.0, false)
	B.prop(s.geo, "cigarette_pack", bd + Vector3(-3.45, 0.42, -0.62), 40.0, 1.0, false)
	B.prop(s.geo, "can_rusted", bd + Vector3(-3.0, 0, -0.4), 0.0, 1.0, false)
	for i in 14:
		_cig(bd + Vector3(-3.6 + r.randf_range(-0.6, 0.6), 0.0, -0.7 + r.randf_range(-0.6, 0.6)))
	B.prop(s.geo, "power_box_01", bd + Vector3(2.6, 1.5, -0.175), 180.0, 1.0, false)


static func _where_he_waited() -> void:
	# Across the street from the store, under the lamp: a tight cluster of butts, all the same
	# brand, the newest still unburnt at the end. He stood here a long time.
	var c := StreetBuild.ACROSS
	for i in 23:
		var a := r.randf() * TAU
		var d := r.randf_range(0.0, 0.45)
		_cig(c + Vector3(cos(a) * d, 0, sin(a) * d * 0.6))
	B.prop(s.geo, "cigarette_pack", c + Vector3(0.6, 0, 0.35), 110.0, 1.0, false).rotation.z = PI * 0.5


# ---------------------------------------------------------------- alley, bay, lot, Halden St

static func _alley() -> void:
	var x0 := StreetBuild.ALLEY_X0
	var x1 := StreetBuild.ALLEY_X1
	B.prop(s.geo, "spray_paint_bottles_02", Vector3(x0 + 0.35, 0, -19.4), 30.0, 1.0, false)
	B.prop(s.geo, "plastic_bottle_gallon", Vector3(x1 - 0.3, 0, -8.0), 120.0, 1.0, false)
	B.prop(s.geo, "can_rusted", Vector3(x0 + 0.6, 0, -11.0), 0.0, 1.0, false)
	B.prop(s.geo, "power_box_01", Vector3(x0 + 0.02, 1.6, -13.5), 90.0, 1.0, false)
	B.prop(s.geo, "power_box_01", Vector3(x1 - 0.02, 1.4, -22.0), -90.0, 1.0, false)
	B.prop(s.geo, "modular_airduct_circular_01", Vector3(x1 - 0.05, 4.4, -6.5), -90.0, 1.0, false)
	B.prop(s.geo, "industrial_wall_lamp", Vector3(x1 - 0.02, 2.8, -25.0), -90.0, 1.0, false)
	var l := B.omni(s.geo, Vector3(x1 - 0.35, 2.6, -25.0), Color(0.75, 0.85, 1.0), 0.35, 4.5, false)
	l.name = "AlleyWallLamp"
	for i in 10:
		_scrap(Vector3(r.randf_range(x0 + 0.2, x1 - 0.2), 0, r.randf_range(-28.0, -1.0)), Vector2(r.randf_range(0.08, 0.25), r.randf_range(0.1, 0.3)), Color(0.4, 0.38, 0.34))


static func _bay_and_lot() -> void:
	# Everything here sits against the walls, clear of the run from the back door to the fence gap.
	for p in [Vector3(101.0, 0, -36.5), Vector3(101.6, 0, -37.1), Vector3(101.0, 0, -37.7)]:
		B.prop(s.geo, "Barrel_02", p, r.randf() * 360.0, 1.0, false)
	var lad := B.prop(s.geo, "wooden_ladder", Vector3(118.0, 0, -43.6), 0.0, 1.0, false)
	lad.rotation.x = -0.25
	OfficeDressing.sit(lad, 0.0)
	B.prop(s.geo, "barrel_stove", Vector3(104.0, 0, -42.6), 0.0, 1.0, false)
	B.prop(s.geo, "rusted_wheel_rim_01", Vector3(155.5, 0.2, -43.6), 0.0, 1.0, false).rotation.x = -0.3
	for i in 4:
		B.prop(s.geo, "cement_bag", Vector3(142.0 + (i % 2) * 0.5, 0.18 * (i / 2), -43.2), 90.0 + r.randf_range(-8, 8), 1.0, false)
	B.prop(s.geo, "industrial_wall_lamp", Vector3(122.0, 3.2, -43.75), 0.0, 1.0, false)
	B.omni(s.geo, Vector3(122.0, 3.0, -43.4), Color(0.75, 0.85, 1.0), 0.45, 5.0).name = "BayWallLamp"
	B.prop(s.geo, "power_box_01", Vector3(131.0, 1.5, -43.8), 0.0, 1.0, false)
	B.prop(s.geo, "spray_paint_bottles_02", Vector3(179.5, 0, -43.0), 200.0, 1.0, false)
	var rim := B.prop(s.geo, "rusted_wheel_rim_01", Vector3(171.5, 0, -42.0), 0.0, 1.0, false)
	rim.rotation.x = PI * 0.5
	OfficeDressing.sit(rim, 0.0)
	for i in 14:
		_scrap(Vector3(r.randf_range(101.0, 158.0), 0.0, r.randf_range(-43.5, -40.0)), Vector2(r.randf_range(0.1, 0.4), r.randf_range(0.1, 0.4)), Color(0.35, 0.3, 0.25))


static func _halden() -> void:
	# The works on Halden St: barriers along the kerb, bags of cement under the scaffold.
	var hx := StreetBuild.HALDEN_X
	for z in [-17.0, -12.5, -3.5]:
		B.prop(s.geo, "concrete_road_barrier_02", Vector3(hx + 3.35, -StreetBuild.ROAD_DROP, z), 90.0, 1.0, false)
	B.prop(s.geo, "cement_bag", Vector3(hx + 0.4, 0, -15.5), 0.0, 1.0, false)
	B.prop(s.geo, "cement_bag", Vector3(hx + 0.4, 0.18, -15.4), 10.0, 1.0, false)
