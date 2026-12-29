class_name OfficeDressing
extends RefCounted
## Set dressing for Chapter 1: the small things that make Halvorsen & Pike feel like a real
## office someone left at six. None of it is interactive and almost none of it collides, so it
## never gets in the way of a beat. Called once from OfficeBuild._build().

static var o: OfficeBuild
static var r := RandomNumberGenerator.new()

const PAPER_TINTS := [Color(0.93, 0.93, 0.9), Color(0.95, 0.94, 0.86), Color(0.9, 0.91, 0.92)]
const BINDER_COLS := [Color(0.1, 0.18, 0.4), Color(0.45, 0.06, 0.06), Color(0.08, 0.08, 0.09), Color(0.12, 0.3, 0.16), Color(0.75, 0.75, 0.72), Color(0.55, 0.42, 0.1)]
const POSTIT_COLS := [Color(1.0, 0.92, 0.45), Color(1.0, 0.62, 0.72), Color(0.6, 0.9, 1.0), Color(0.7, 1.0, 0.6)]
const SCRAWL := ["call back\nMr. Ellison", "Q4!!", "ext 4410", "lunch?", "DON'T\nFORGET", "pw reset\nFri", "claim\n#88213", "dentist 3pm", "→ Dana", "ask IT"]


static func build(owner: OfficeBuild) -> void:
	o = owner
	r.seed = 1414
	_open_plan()
	_walls_and_safety()
	_ceiling()
	_kitchen()
	_meeting_rooms()
	_elevator_lobby()
	_corridor_12()
	_ground_lobby()
	_wear()


# ---------------------------------------------------------------- desks

## Called by OfficeBuild._desk for every cluttered desk. `p` is the desk centre on the floor;
## the person sits on the +row side.
## Desk centres (x, z) that get an open laptop beside the keyboard.
const LAPTOP_DESKS := [Vector2(30.155, 13.19), Vector2(9.845, 3.81)]


static func desk(owner: OfficeBuild, p: Vector3, row: int, monitor: Node3D = null, col := 1, right := 1.0) -> void:
	o = owner
	var top := p + Vector3(0, 0.75, 0)
	# The desk top is 1.6 x 0.8. "back" is the partition side, "front" the user's side. The monitor
	# takes the back middle (x within +-0.4), the keyboard and mouse the front middle (to x +-0.5 on
	# the mouse side). Things go in four corner slots, squared up to the desk with a little jitter,
	# sized so nothing overlaps, overhangs an edge or reaches into a partition.
	var back := -row * 0.22
	var front := row * 0.17
	var square := 0.0 if row < 0 else PI       # "upright" for a model whose front is local +Z
	var outer := float(col)
	var slots := [Vector3(outer * 0.6, 0, back), Vector3(-outer * 0.6, 0, back), Vector3(-right * 0.62, 0, front)]
	# The mouse side's front corner is free only beyond the mouse mat.
	slots.append(Vector3(right * 0.68, 0, front))
	# Now and then a desk lamp in the outer back corner, its head reaching over the desk.
	var lamp := r.randf() < 0.22
	if lamp:
		var at := top + Vector3(outer * 0.62, 0, -row * 0.27)
		var to := Vector3(-outer, 0, row * 0.6)     # toward the middle front of the desk
		var l := B.prop(o.geo, "desk_lamp_arm_01", at, rad_to_deg(atan2(to.x, to.z)), 0.75, false)
		l.name = "DeskLamp"
		sit(l, at.y)
		slots.remove_at(0)
	# Two desks have a laptop left open beside the keyboard, screen dark: it takes the front corner
	# away from the mouse.
	for lp in LAPTOP_DESKS:
		if Vector2(p.x, p.z).distance_to(lp) < 0.05:
			var at := top + Vector3(-right * 0.56, 0, row * 0.14)
			sit(B.prop(o.geo, "classic_laptop", at, 180.0 if row > 0 else 0.0, 0.6, false), at.y)
			slots.remove_at(slots.find(Vector3(-right * 0.62, 0, front)))
	slots.shuffle()
	var n := mini(r.randi_range(2, 4), slots.size())
	for i in n:
		var s: Vector3 = top + slots[i]
		var is_front_mouse_side: bool = slots[i].x * right > 0.65
		var jit := r.randf_range(-0.1, 0.1)
		var kind := r.randi_range(0, 9)
		if is_front_mouse_side and kind in [4, 5, 6]:
			kind = 7   # only small things fit past the mouse mat
		match kind:
			0: _pencil_cup(s)
			1: sit(B.prop(o.geo, "vintage_stapler", s, rad_to_deg(square + PI * 0.5 + jit * 3.0), 1.0, false), s.y)
			2: sit(B.prop(o.geo, "potted_plant_04", s, r.randf() * 360.0, r.randf_range(0.8, 1.0), false), s.y)
			3:
				# A photo frame turned toward the chair (its picture faces local +X).
				var face := -90.0 if row > 0 else 90.0
				sit(B.prop(o.geo, "standing_picture_frame_01", s, face - outer * r.randf_range(10, 30), 1.0, false), s.y)
			4, 5: _paper_stack(s, r.randi_range(3, 20), square)
			6: _binders(s, r.randi_range(1, 3), square)
			7: o._mug(s, [Color(0.85, 0.84, 0.8), Color(0.2, 0.25, 0.35), Color(0.6, 0.15, 0.12), Color(0.9, 0.9, 0.88)][r.randi_range(0, 3)])
			8: _water_bottle(s)
			9: notepad(o.geo, s, rad_to_deg(square + jit))
	# Sticky notes on the monitor bezel: children of the monitor, flat on its front, overlapping
	# the panel edge (the panel is 0.56 x 0.335, centred 0.36 up, front face at z = 0.0105).
	if monitor and r.randf() < 0.45:
		for k in r.randi_range(1, 3):
			var at: Vector3
			match r.randi_range(0, 2):
				0: at = Vector3(-0.255, r.randf_range(0.26, 0.47), 0)            # left edge
				1: at = Vector3(0.255, r.randf_range(0.26, 0.47), 0)             # right edge
				_: at = Vector3(r.randf_range(-0.2, 0.2), 0.215, 0)              # bottom edge
			at.z = 0.0115 + k * 0.0011   # a hair in front of the screen; later notes over earlier ones
			var pn := _postit(at, 0.0, "", monitor)
			pn.rotation.z = r.randf_range(-0.2, 0.2)
	# A bin under the desk.
	if r.randf() < 0.7:
		_bin(p + Vector3(-0.45, 0, row * 0.05))


## Moves a placed model up or down so the bottom of its meshes rests at height y.
static func sit(n: Node3D, y: float) -> Node3D:
	var lo := INF
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var a: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
		lo = minf(lo, a.position.y)
	if lo < INF:
		n.global_position.y += y - lo
	return n


## One pad from the notepad set (the model is a showcase of ten items laid out over a meter, some
## of them sheets with no thickness, so it is never used whole).
static func notepad(parent: Node3D, p: Vector3, rot_y: float, which := "") -> Node3D:
	var pick: String = which if which != "" else ["_yellow_pad", "_note_stack", "_sticky_stack", "_a4_stack"][r.randi_range(0, 3)]
	return sit(B.prop(parent, "office_notepads", p, rot_y, 1.0, false, "!" + pick + "$"), p.y + 0.0008)


static func _pencil_cup(p: Vector3) -> void:
	pencil_cup(o.geo, p)


## A pencil cup with a few pens and pencils standing in it, leaning against the rim. (The stationery
## model is a showcase with its pens laid out in a column, so only its cup is used.)
static func pencil_cup(parent: Node3D, p: Vector3) -> void:
	var cup := sit(B.prop(parent, "stationery_supplies", p, r.randf() * 360.0, 1.0, false, "!pencilcup"), p.y)
	var cols := [Color(0.1, 0.2, 0.6), Color(0.05, 0.05, 0.05), Color(0.75, 0.1, 0.1), Color(0.85, 0.65, 0.15), Color(0.85, 0.65, 0.15)]
	for k in r.randi_range(2, 4):
		var ang := r.randf() * TAU
		var pen := B.cylinder(parent, 0.0045, r.randf_range(0.13, 0.16), Vector3.ZERO, B.color(cols[r.randi_range(0, cols.size() - 1)], 0.4), false, 8)
		pen.global_position = Vector3(p.x + cos(ang) * 0.012, p.y + 0.075, p.z + sin(ang) * 0.012)
		pen.rotation = Vector3(sin(ang) * 0.22, 0, -cos(ang) * 0.22)   # leaning outward toward the rim
		pen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cup.name = "PencilCup"


static func _paper_stack(p: Vector3, count: int, square := -1.0) -> void:
	var tint: Color = PAPER_TINTS[r.randi_range(0, PAPER_TINTS.size() - 1)]
	var mat := B.color(tint, 0.85)
	# Squared up to the desk (with a small skew) when placed on one, else any angle.
	var rot := square + r.randf_range(-0.12, 0.12) if square >= 0.0 else r.randf() * TAU
	var h := 0.0
	var i := 0
	while i < count:
		var thick := 0.0012 * r.randi_range(1, 6)
		var sheet := B.box(o.geo, Vector3(0.21, thick, 0.297), p + Vector3(r.randf_range(-0.006, 0.006), h + thick * 0.5, r.randf_range(-0.006, 0.006)), mat, false)
		sheet.rotation.y = rot + r.randf_range(-0.06, 0.06)
		sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if i > 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		h += thick
		i += 4


static func _binders(p: Vector3, count: int, square := -1.0) -> void:
	var rot := square + r.randf_range(-0.08, 0.08) if square >= 0.0 else r.randf() * TAU
	for i in count:
		var c: Color = BINDER_COLS[r.randi_range(0, BINDER_COLS.size() - 1)]
		var b := B.box(o.geo, Vector3(0.24, 0.045, 0.3), p + Vector3(0, 0.0225 + i * 0.046, 0), B.color(c, 0.45), false)
		b.rotation.y = rot + r.randf_range(-0.04, 0.04)   # a neat stack, not a fan


static func _water_bottle(p: Vector3) -> void:
	var b := B.cylinder(o.geo, 0.035, 0.22, p + Vector3(0, 0.11, 0), B.glass_mat(Color(0.75, 0.85, 0.95, 0.35), 0.08), false, 14)
	B.cylinder(b, 0.017, 0.025, Vector3(0, 0.122, 0), B.color([Color(0.1, 0.3, 0.7), Color(0.9, 0.9, 0.9), Color(0.1, 0.5, 0.25)][r.randi_range(0, 2)], 0.4), false, 10)
	b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _postit(p: Vector3, rot_y: float, text := "", parent: Node3D = null) -> MeshInstance3D:
	var c: Color = POSTIT_COLS[r.randi_range(0, POSTIT_COLS.size() - 1)]
	var pn := B.box(parent if parent else o.geo, Vector3(0.065, 0.065, 0.001), p, B.color(c, 0.9), false)
	pn.rotation.y = deg_to_rad(rot_y)
	pn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var t: String = text if text != "" else (SCRAWL[r.randi_range(0, SCRAWL.size() - 1)] if r.randf() < 0.7 else "")
	if t != "":
		var l := B.text(pn, t, Vector3(0, 0, 0.0012), 0.008, 0.0, Color(0.1, 0.12, 0.3), Hud.font_hand)
		l.line_spacing = -5
	return pn


static func _bin(p: Vector3) -> void:
	var bin := B.cylinder(o.geo, 0.13, 0.3, p + Vector3(0, 0.15, 0), B.color(Color(0.12, 0.12, 0.13), 0.55), false, 16)
	B.cylinder(bin, 0.12, 0.005, Vector3(0, 0.1, 0), B.color(Color(0.02, 0.02, 0.02), 0.9), false, 16)
	if r.randf() < 0.6:
		for k in r.randi_range(1, 3):
			var ball := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.035
			sm.height = 0.06
			sm.radial_segments = 6
			sm.rings = 4
			ball.mesh = sm
			ball.material_override = B.color(Color(0.9, 0.9, 0.88), 0.9)
			bin.add_child(ball)
			ball.position = Vector3(r.randf_range(-0.05, 0.05), 0.12 + k * 0.02, r.randf_range(-0.05, 0.05))
			ball.rotation = Vector3(r.randf() * TAU, r.randf() * TAU, 0)


## Papers, a calendar and post-its pinned to the fabric partitions of a pod.
static func partition(owner: OfficeBuild, c: Vector2) -> void:
	o = owner
	for side in [-1, 1]:
		for i in r.randi_range(1, 3):
			# Either side of the centre spine, which crosses this partition at c.x.
			var x := c.x + r.randf_range(0.16, 1.45) * (1.0 if r.randf() < 0.5 else -1.0)
			var y := r.randf_range(0.95, 1.12)
			var z: float = c.y + side * 0.027
			var rot: float = 0.0 if side > 0 else 180.0
			if r.randf() < 0.75:
				var sheet := B.box(o.geo, Vector3(0.21, 0.297, 0.001), Vector3(x, y, z), B.color(PAPER_TINTS[r.randi_range(0, 2)], 0.9), false)
				sheet.rotation = Vector3(0, deg_to_rad(rot), r.randf_range(-0.08, 0.08))
				sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				# Lines of "text": thin grey bars.
				for k in r.randi_range(3, 8):
					var w := r.randf_range(0.08, 0.17)
					B.box(sheet, Vector3(w, 0.006, 0.0005), Vector3(-0.085 + w * 0.5, 0.11 - k * 0.022, 0.0008), B.color(Color(0.35, 0.35, 0.37), 0.9), false)
				# A pushpin.
				B.cylinder(sheet, 0.006, 0.008, Vector3(0, 0.13, 0.004), B.color([Color(0.8, 0.1, 0.1), Color(0.1, 0.3, 0.8), Color(0.9, 0.8, 0.1)][r.randi_range(0, 2)], 0.3), false, 8).rotation.x = PI * 0.5
			else:
				_postit(Vector3(x, y, z), rot)


# ---------------------------------------------------------------- open plan

static func _open_plan() -> void:
	# Tall plants by the columns, along the windows and by the meeting rooms.
	for spec in [[Vector3(16.0, 0, 9.15), "potted_plant_01"], [Vector3(24.0, 0, 7.85), "potted_plant_01"],
			[Vector3(6.6, 0, 0.75), "potted_plant_02"], [Vector3(33.4, 0, 0.75), "potted_plant_01"],
			[Vector3(14.6, 0, 16.45), "potted_plant_02"], [Vector3(31.4, 0, 16.45), "potted_plant_01"]]:
		B.prop(o.geo, spec[1], spec[0], r.randf() * 360.0, 1.0, true)
	# Filing cabinets and a shelf of binders on the west wall and by the copier room.
	B.prop(o.geo, "drawer_cabinet", Vector3(6.33, 0, 9.65), 90.0, 1.0, true)
	B.prop(o.geo, "drawer_cabinet", Vector3(6.33, 0, 15.15), 90.0, 1.0, true)
	B.prop(o.geo, "drawer_cabinet", Vector3(33.67, 0, 15.6), -90.0, 1.0, true)
	_binder_shelf(Vector3(6.35, 0, 13.85), 90.0)
	_binder_shelf(Vector3(33.65, 0, 11.0), -90.0)
	# Coats left on two chairs' backs: a dark shape that reads as a person at a glance.
	for p in [Vector3(20.0 + 0.82, 0, 4.25 - 1.2), Vector3(29.335 - 0.82, 0, 4.25 + 1.2)]:
		var coat := B.box(o.geo, Vector3(0.48, 0.5, 0.08), p + Vector3(0, 0.95, 0.28 * signf(p.z - 4.25)), B.mat("fabric_pattern_07", 2.0, Color(0.1, 0.1, 0.12)), false)
		coat.rotation.x = deg_to_rad(-8 * signf(p.z - 4.25))


static func _binder_shelf(p: Vector3, rot_y: float) -> void:
	var shelf := B.prop(o.geo, "steel_frame_shelves_02", p, rot_y, 1.0, true)
	# Binders standing in rows on the shelves (shelf heights measured off the model).
	for y in [0.08, 0.55, 1.02, 1.49]:
		var x := -0.26
		while x < 0.24:
			var w := r.randf_range(0.04, 0.075)
			var hh := r.randf_range(0.28, 0.32)
			var c: Color = BINDER_COLS[r.randi_range(0, BINDER_COLS.size() - 1)]
			if r.randf() < 0.12:
				x += w * 1.5
				continue
			var b := B.box(shelf, Vector3(w, hh, 0.28), Vector3(x + w * 0.5, y + hh * 0.5, -0.02), B.color(c, 0.5), false)
			b.rotation.z = r.randf_range(-0.03, 0.03)
			# White spine label.
			B.box(b, Vector3(w * 0.7, 0.05, 0.002), Vector3(0, 0.06, 0.141), B.color(Color(0.92, 0.92, 0.9), 0.8), false)
			x += w + 0.003


# ---------------------------------------------------------------- walls, safety signage

static func _exit_sign(p: Vector3, rot_y: float) -> void:
	var es := B.box(o.geo, Vector3(0.36, 0.15, 0.05), p, o.m.exit_sign, false)
	es.rotation.y = deg_to_rad(rot_y)
	var t := B.text(es, "EXIT", Vector3(-0.04, 0, 0.027), 0.075, 0.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	t.modulate = Color(1, 1, 1)
	# Running figure suggestion: a small arrow.
	B.text(es, "→", Vector3(0.12, 0, 0.027), 0.075, 0.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	var l := B.omni(o, p + Basis(Vector3.UP, deg_to_rad(rot_y)) * Vector3(0, -0.1, 0.25), Color(0.2, 1.0, 0.45), 0.05, 2.0)
	l.shadow_enabled = false


static func _extinguisher(p: Vector3, rot_y: float) -> void:
	var n := Node3D.new()
	o.geo.add_child(n)
	n.position = p
	n.rotation.y = deg_to_rad(rot_y)
	var red := B.color(Color(0.62, 0.04, 0.03), 0.3, 0.2)
	B.box(n, Vector3(0.12, 0.04, 0.03), Vector3(0, 0.62, 0.015), o.m.dark_metal, false)
	var body := B.cylinder(n, 0.075, 0.46, Vector3(0, 0.33, 0.1), red, false, 18)
	B.cylinder(body, 0.03, 0.06, Vector3(0, 0.26, 0), o.m.dark_metal, false, 10)
	B.box(body, Vector3(0.1, 0.015, 0.025), Vector3(0.02, 0.3, 0), o.m.black_plastic, false)
	var hose := B.cylinder(body, 0.011, 0.36, Vector3(0.07, 0.08, 0.02), o.m.black_plastic, false, 8)
	hose.rotation.z = 0.15
	B.box(body, Vector3(0.09, 0.12, 0.002), Vector3(0, 0.0, 0.076), B.color(Color(0.92, 0.9, 0.85), 0.7), false)
	# Sign above it.
	var sg := B.box(n, Vector3(0.2, 0.2, 0.005), Vector3(0, 1.05, 0.004), B.color(Color(0.75, 0.06, 0.05), 0.5), false)
	B.text(sg, "FIRE\nEXTINGUISHER", Vector3(0, 0, 0.004), 0.022, 0.0, Color(1, 1, 1), Hud.font_bold)


static func _switch_plate(p: Vector3, rot_y: float) -> void:
	var s := B.box(o.geo, Vector3(0.08, 0.12, 0.01), p, B.color(Color(0.88, 0.88, 0.86), 0.5), false)
	s.rotation.y = deg_to_rad(rot_y)
	B.box(s, Vector3(0.02, 0.035, 0.01), Vector3(0, 0, 0.007), B.color(Color(0.82, 0.82, 0.8), 0.5), false)


static func _socket(p: Vector3, rot_y: float) -> void:
	var s := B.box(o.geo, Vector3(0.14, 0.08, 0.01), p, B.color(Color(0.88, 0.88, 0.86), 0.5), false)
	s.rotation.y = deg_to_rad(rot_y)
	for x in [-0.035, 0.035]:
		B.box(s, Vector3(0.012, 0.02, 0.004), Vector3(x, 0, 0.006), B.color(Color(0.1, 0.1, 0.1), 0.6), false)


static func _walls_and_safety() -> void:
	# Fire stairs door (x = 6, z ≈ 6) and the way out to the lifts.
	_exit_sign(Vector3(6.06, 2.5, 6.0), 90.0)
	_exit_sign(Vector3(8.06, 2.55, 20.0), 90.0)
	_extinguisher(Vector3(6.1, 0.35, 7.45), 90.0)
	_evac_map(Vector3(6.081, 1.55, 10.9), 90.0)
	_notice(Vector3(33.924, 1.55, 12.5), -90.0, Vector2(0.21, 0.28), "CLEAR DESK POLICY", "Lock your screen when you\nleave your desk. Customer data\nmust never be left visible.\n\nWe're always looking out\nfor you.  - H&P Security")
	B.prop(o.geo, "fire_alarm", Vector3(6.1, 1.4, 4.75), 90.0, 1.0, false)
	_extinguisher(Vector3(33.925, 0.35, 16.6), -90.0)
	B.prop(o.geo, "fire_alarm", Vector3(33.9, 1.4, 14.2), -90.0, 1.0, false)
	# Switches and sockets: the things nobody looks at until they are missing.
	_switch_plate(Vector3(6.1, 1.25, 4.95), 90.0)
	_switch_plate(Vector3(33.92, 1.25, 12.2), -90.0)
	_socket(Vector3(6.1, 0.3, 2.0), 90.0)
	for z in [10.4, 14.5]:
		_socket(Vector3(6.08, 0.3, z), 90.0)
	# (The z = 17 side is glass meeting rooms and an open lobby: no sockets there.)
	# Cameras in the open plan, in corners, looking out across the room (the model looks along +Z).
	# You are always on someone's screen.
	B.prop(o.geo, "security_camera_02", Vector3(6.25, 2.78, 0.35), 45.0, 1.0, false)
	B.prop(o.geo, "security_camera_02", Vector3(33.75, 2.78, 16.75), -135.0, 1.0, false)
	# Reception walls: framed prints.
	B.prop(o.geo, "hanging_picture_frame_02", Vector3(13.92, 1.6, 20.0), -90.0, 1.0, false)
	B.prop(o.geo, "potted_plant_02", Vector3(13.4, 0, 23.35), 40.0, 1.0, true)
	B.prop(o.geo, "potted_plant_01", Vector3(8.6, 0, 23.35), 10.0, 1.0, true)


# ---------------------------------------------------------------- ceiling

## A printed notice on a wall: white sheet, a bold heading, small body text.
static func _notice(p: Vector3, rot_y: float, size: Vector2, head: String, body: String, head_col := Color(0.1, 0.1, 0.12)) -> MeshInstance3D:
	var sheet := B.box(o.geo, Vector3(size.x, size.y, 0.002), p, B.color(Color(0.93, 0.93, 0.9), 0.9), false)
	sheet.rotation.y = deg_to_rad(rot_y)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.text(sheet, head, Vector3(0, size.y * 0.3, 0.002), size.x * 0.055, 0.0, head_col, Hud.font_bold, size.x * 0.9)
	B.text(sheet, body, Vector3(0, -size.y * 0.08, 0.002), size.x * 0.04, 0.0, Color(0.15, 0.15, 0.17), Hud.font_regular, size.x * 0.88)
	return sheet


## The building's evacuation plan, with a red "you are here".
static func _evac_map(p: Vector3, rot_y: float) -> void:
	var frame := B.box(o.geo, Vector3(0.44, 0.32, 0.012), p, o.m.frame, false)
	frame.rotation.y = deg_to_rad(rot_y)
	var paper := B.box(frame, Vector3(0.41, 0.29, 0.002), Vector3(0, 0, 0.007), B.color(Color(0.94, 0.94, 0.91), 0.9), false)
	B.text(paper, "EVACUATION PLAN  -  LEVEL 14", Vector3(0, 0.12, 0.002), 0.014, 0.0, Color(0.1, 0.4, 0.15), Hud.font_bold)
	var line := B.color(Color(0.25, 0.25, 0.28), 0.9)
	# A floor plan: outline, the core, the desk pods.
	for spec in [[Vector3(0.3, 0.004, 0.001), Vector3(0, 0.08, 0.002)], [Vector3(0.3, 0.004, 0.001), Vector3(0, -0.1, 0.002)],
			[Vector3(0.004, 0.18, 0.001), Vector3(-0.15, -0.01, 0.002)], [Vector3(0.004, 0.18, 0.001), Vector3(0.15, -0.01, 0.002)],
			[Vector3(0.05, 0.06, 0.001), Vector3(-0.11, 0.0, 0.002)]]:
		B.box(paper, spec[0], spec[1], line, false)
	for k in 6:
		B.box(paper, Vector3(0.03, 0.018, 0.001), Vector3(-0.04 + (k % 3) * 0.06, 0.03 - int(k / 3) * 0.07, 0.002), B.color(Color(0.6, 0.62, 0.66), 0.9), false)
	var green := B.color(Color(0.1, 0.6, 0.25), 0.9)
	B.box(paper, Vector3(0.12, 0.006, 0.001), Vector3(-0.08, -0.07, 0.0025), green, false)
	B.box(paper, Vector3(0.006, 0.05, 0.001), Vector3(-0.14, -0.045, 0.0025), green, false)
	B.cylinder(paper, 0.008, 0.001, Vector3(-0.02, -0.07, 0.003), B.emissive(Color(0.9, 0.1, 0.08), 0.3), false, 12).rotation.x = PI * 0.5
	B.text(paper, "YOU ARE HERE", Vector3(0.03, -0.075, 0.002), 0.008, 0.0, Color(0.8, 0.1, 0.08), Hud.font_bold)


## Wet shoe prints across the lobby floor, larger than hers, drying out as they go. Someone
## came in from the rain tonight and walked straight to the lifts.
static func _wet_prints(from: Vector3, to: Vector3) -> void:
	var d := to - from
	var n := int(d.length() / 0.38)
	var fwd := d.normalized()
	var side := Vector3(-fwd.z, 0, fwd.x)
	var yaw := atan2(fwd.x, fwd.z)
	for i in n:
		var t := float(i) / float(n)
		var wet := 1.0 - t * 0.85
		if r.randf() > wet + 0.15:
			continue
		var p := from + fwd * (i * 0.38) + side * (0.11 if i % 2 == 0 else -0.11)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.03, 0.03, 0.035, 0.6 * wet + 0.15)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.roughness = 0.05
		mat.metallic_specular = 0.8
		var sole := B.box(o.geo, Vector3(0.11, 0.002, 0.2), p + Vector3(0, 0.003, 0) - fwd * 0.04, mat, false)
		sole.rotation.y = yaw + r.randf_range(-0.12, 0.12)
		sole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var heel := B.box(o.geo, Vector3(0.09, 0.002, 0.09), p + Vector3(0, 0.003, 0) - fwd * 0.21, mat, false)
		heel.rotation.y = sole.rotation.y
		heel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _ceiling() -> void:
	var grille := B.color(Color(0.78, 0.78, 0.77), 0.5, 0.3)
	var slot := B.color(Color(0.22, 0.22, 0.23), 0.9)
	var white := B.color(Color(0.9, 0.9, 0.88), 0.5)
	var cols := [[6.0, 15.33], [15.33, 24.67], [24.67, 34.0]]
	var rows := [[0.0, 8.5], [8.5, 17.0]]
	for c in cols:
		for rw in rows:
			var cx: float = (c[0] + c[1]) * 0.5
			var cz: float = (rw[0] + rw[1]) * 0.5
			# Air diffuser in the middle of each zone: a square plate with concentric slots.
			var d := B.box(o.geo, Vector3(0.6, 0.02, 0.6), Vector3(cx, OfficeBuild.H - 0.01, cz), grille, false)
			for k in 3:
				var e := 0.24 - k * 0.07
				for sgn in [-1.0, 1.0]:
					B.box(d, Vector3(e * 2.0, 0.004, 0.012), Vector3(0, -0.011, sgn * e), slot, false)
					B.box(d, Vector3(0.012, 0.004, e * 2.0), Vector3(sgn * e, -0.011, 0), slot, false)
			# Smoke detector and a sprinkler head.
			var sd := B.cylinder(o.geo, 0.065, 0.035, Vector3(c[0] + 1.6, OfficeBuild.H - 0.018, rw[0] + 1.6), white, false, 18)
			B.box(sd, Vector3(0.008, 0.004, 0.008), Vector3(0.03, -0.019, 0), B.emissive(Color(1.0, 0.1, 0.05), 2.0), false)
			for sp in [Vector3(cx - 2.2, 0, cz + 2.0), Vector3(cx + 2.4, 0, cz - 1.9)]:
				var sk := B.cylinder(o.geo, 0.025, 0.012, Vector3(sp.x, OfficeBuild.H - 0.006, sp.z), o.m.brushed, false, 10)
				B.cylinder(sk, 0.008, 0.04, Vector3(0, -0.026, 0), B.color(Color(0.7, 0.55, 0.25), 0.3, 0.9), false, 8)


# ---------------------------------------------------------------- kitchen

static func _kitchen() -> void:
	var ct := 0.92 # countertop height, the counter runs along x ≈ 0.44, z 8.8..14
	B.prop(o.geo, "bananas", Vector3(0.45, ct + 0.02, 10.35), 75.0, 0.9, false)
	B.prop(o.geo, "multi_cleaner_bottle", Vector3(0.28, ct, 12.85), 20.0, 1.0, false)
	for p in [Vector3(0.55, ct, 11.5), Vector3(0.4, ct, 11.62), Vector3(0.6, ct, 13.6)]:
		o._mug(p, [Color(0.9, 0.9, 0.88), Color(0.15, 0.2, 0.35), Color(0.75, 0.2, 0.15)][r.randi_range(0, 2)])
	# Paper towel roll on its stand.
	var roll := B.cylinder(o.geo, 0.06, 0.26, Vector3(0.3, ct + 0.13, 13.15), B.color(Color(0.95, 0.95, 0.93), 0.9), false, 16)
	B.cylinder(roll, 0.01, 0.3, Vector3(0, 0.02, 0), o.m.brushed, false, 8)
	# Notes on the fridge door (fridge front face at x = 0.80).
	_postit(Vector3(0.8012, 1.45, 14.45), 90.0, "milk!!")
	_postit(Vector3(0.8012, 1.32, 14.72), 90.0, "Friday\ncleanout")
	var takeout := B.box(o.geo, Vector3(0.002, 0.3, 0.21), Vector3(0.8015, 1.2, 14.55), B.color(Color(0.95, 0.94, 0.9), 0.9), false)
	B.text(takeout, "GOLDEN WOK\nopen late", Vector3(0.002, 0.08, 0), 0.016, 90.0, Color(0.6, 0.08, 0.05), Hud.font_bold)
	_notice(Vector3(0.8012, 1.62, 14.75), 90.0, Vector2(0.21, 0.28), "PLEASE LABEL\nYOUR FOOD", "Unlabelled items are thrown\nout every Friday at 6 PM.\nThis means YOU.\n\n- Facilities", Color(0.7, 0.1, 0.08))
	# Recycling and a bin by the door.
	B.cylinder(o.geo, 0.18, 0.55, Vector3(5.6, 0.275, 15.6), B.color(Color(0.1, 0.35, 0.65), 0.5), true, 18)
	B.cylinder(o.geo, 0.18, 0.55, Vector3(5.15, 0.275, 15.6), B.color(Color(0.2, 0.2, 0.21), 0.5), true, 18)


## Wear: water stains on a few ceiling tiles, a coffee drip down the kitchen cupboards and the
## darker carpet where everyone walks between the lifts, the kitchen and the desks.
static func _wear() -> void:
	var down := Vector3.DOWN
	for p in [Vector3(12.6, OfficeBuild.H, 3.4), Vector3(27.5, OfficeBuild.H, 11.2), Vector3(3.2, OfficeBuild.H, 12.4), Vector3(34.0, OfficeBuild.H, 2.2)]:
		B.decal(o.geo, ["leak_014a_rust", "leak_019a_grime", "leak_012a_rust"][r.randi_range(0, 2)], p, Vector3(r.randf_range(0.5, 0.9), 0.3, r.randf_range(0.5, 0.9)), down, Color(0.8, 0.75, 0.6, 0.55), r.randf() * TAU)
	B.decal(o.geo, "leak_017a_grime", Vector3(0.8, 0.55, 11.6), Vector3(0.5, 0.2, 0.7), Vector3.RIGHT, Color(0.45, 0.3, 0.18, 0.5))
	# Traffic paths in the carpet: broad, faint, darker.
	for seg in [[Vector3(4.0, 0, 17.0), Vector3(4.0, 0, 9.0)], [Vector3(4.0, 0, 7.5), Vector3(20.0, 0, 7.5)], [Vector3(8.0, 0, 18.5), Vector3(8.0, 0, 15.0)]]:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var mid := (a + b) * 0.5
		var length := a.distance_to(b)
		var dcl := B.decal(o.geo, "leak_013a_grime", mid + Vector3(0, 0.1, 0), Vector3(1.3, 0.4, length), Vector3.UP, Color(0.5, 0.5, 0.5, 0.22), atan2(b.x - a.x, b.z - a.z))
		dcl.upper_fade = 0.6


static func _meeting_rooms() -> void:
	for i in 3:
		var x0 := 14.0 + i * 6.0
		# A plant in the back corner and a water jug with glasses on the table.
		B.prop(o.geo, "potted_plant_02", Vector3(x0 + 5.45, 0, 23.4), r.randf() * 360.0, 0.85, true)
		var jug := B.cylinder(o.geo, 0.06, 0.24, Vector3(x0 + 3.0, 0.88, 20.8), B.glass_mat(Color(0.8, 0.88, 0.95, 0.3), 0.05), false, 16)
		jug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in 3:
			var g := B.cylinder(o.geo, 0.03, 0.09, Vector3(x0 + 3.2 + k * 0.09, 0.805, 20.95 - (k % 2) * 0.06), B.glass_mat(Color(0.85, 0.9, 0.95, 0.25), 0.05), false, 12)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Whiteboard on the side wall with the remains of a meeting.
		var wb := B.box(o.geo, Vector3(0.02, 0.9, 1.5), Vector3(x0 + 0.09, 1.45, 20.5), B.color(Color(0.92, 0.93, 0.93), 0.15), false)
		B.box(wb, Vector3(0.03, 0.03, 1.4), Vector3(0.01, -0.47, 0), o.m.brushed, false)
		var notes: String = ["Q4 targets\n- backlog < 200\n- turnaround 5d\n- ???", "ROTA\nMon  Ravi\nTue  Nora\nWed  Lena\nThu  Nora\nFri  Nora", "client: ELLISON\nwater damage\nroof?? → photos\nfollow up!!"][i]
		var t := B.text(wb, notes, Vector3(0.012, 0.05, 0), 0.04, 90.0, [Color(0.1, 0.2, 0.6), Color(0.1, 0.45, 0.2), Color(0.6, 0.1, 0.1)][i], Hud.font_hand)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT


static func _elevator_lobby() -> void:
	# x 0..8, z 16..24: lifts on the west wall, the staff board on the north wall.
	B.prop(o.geo, "potted_plant_01", Vector3(0.55, 0, 16.6), 0.0, 1.1, true)
	B.prop(o.geo, "potted_plant_01", Vector3(0.55, 0, 23.45), 120.0, 1.1, true)
	# A bench along the south wall and a print above it.
	var bench := B.box(o.geo, Vector3(1.6, 0.05, 0.42), Vector3(4.0, 0.45, 23.65), o.m.wood, true)
	for x in [-0.7, 0.7]:
		B.box(bench, Vector3(0.05, 0.45, 0.38), Vector3(x, -0.225, 0), o.m.dark_metal, false)
	B.prop(o.geo, "hanging_picture_frame_02", Vector3(4.0, 1.65, 23.9), 180.0, 1.2, false)
	# Sand bin between the lifts and a sign about it.
	var sb := B.cylinder(o.geo, 0.16, 0.62, Vector3(0.35, 0.31, 21.0), o.m.brushed, true, 20)
	B.cylinder(sb, 0.15, 0.005, Vector3(0, 0.31, 0), B.color(Color(0.55, 0.5, 0.42), 0.95), false, 20)
	_switch_plate(Vector3(7.92, 1.25, 17.2), -90.0)
	B.prop(o.geo, "security_camera_02", Vector3(7.7, 2.75, 16.3), -45.0, 1.0, false)


# ---------------------------------------------------------------- floor 12, ground lobby

static func _corridor_12() -> void:
	var c := OfficeBuild.CAR12
	var z0 := c.z - 1.2
	var z1 := c.z + 1.2
	# Framed prints between the doors and a plant at the far end, under the one light:
	# from the lift it reads, for half a second, like someone standing there.
	for i in 4:
		B.prop(o.geo, "hanging_picture_frame_02", Vector3(c.x + 5.5 + i * 4.0, 1.55, z0 + 0.08), 0.0, 0.85, false)
	B.prop(o.geo, "potted_plant_01", Vector3(c.x + 21.9, 0, c.z + 0.75), 30.0, 1.05, false)
	_extinguisher(Vector3(c.x + 1.6, 0.35, z1 - 0.08), 180.0)
	B.prop(o.geo, "fire_alarm", Vector3(c.x + 2.2, 1.4, z1 - 0.08), 180.0, 1.0, false)


static func _ground_lobby() -> void:
	var c := OfficeBuild.CARL
	var x0 := c.x
	var x1 := c.x + 21.0
	var z0 := c.z - 8.0
	var z1 := c.z + 8.0
	for z in [c.z - 6.6, c.z + 6.6, c.z - 2.6, c.z + 2.6]:
		B.prop(o.geo, "potted_plant_01", Vector3(x1 - 0.9, 0, z), r.randf() * 360.0, 1.5, true)
	# Big color-field canvases on the panelled walls, each washed by its own picture light.
	var seed := 3
	for x in [x0 + 4.5, x0 + 10.0, x0 + 15.5]:
		for side in [1, -1]:
			var zw: float = (z1 - 0.12) if side == 1 else (z0 + 0.12)
			B.painting(o.geo, Vector3(x, 2.25, zw), Vector2(1.6, 2.0), 180.0 if side == 1 else 0.0, seed)
			seed += 1
			# A recessed can in the ceiling (5 m), aimed down at the canvas.
			var cz: float = zw - side * 0.9
			B.cylinder(o.geo, 0.09, 0.02, Vector3(x, 4.99, cz), B.color(Color(0.12, 0.12, 0.12), 0.4), false, 16)
			B.cylinder(o.geo, 0.055, 0.01, Vector3(x, 4.975, cz), B.emissive(Color(1.0, 0.88, 0.72), 3.0), false, 16)
			var sp := B.spot(o, Vector3(x, 4.94, cz), Color(1.0, 0.88, 0.72), 4.5, 4.5, 32.0, false)
			sp.rotation_degrees.x = -72
			sp.rotation_degrees.y = 0.0 if side == 1 else 180.0
	# A seating island halfway along so the long room isn't an empty runway: a rug, two lounge
	# chairs and a sofa round a low table, a tall plant at the end.
	var ix := x0 + 9.5
	var iz := c.z - 3.6
	B.box(o.geo, Vector3(4.2, 0.012, 2.8), Vector3(ix, 0.006, iz), B.mat("quatrefoil_jacquard_fabric", 1.2, Color(0.4, 0.36, 0.33), 1.0), false)
	B.prop(o.geo, "sofa_03", Vector3(ix, 0, iz - 1.0), 0.0, 1.0, true)
	B.prop(o.geo, "mid_century_lounge_chair", Vector3(ix - 1.6, 0, iz + 0.6), 120.0, 1.0, true)
	B.prop(o.geo, "mid_century_lounge_chair", Vector3(ix + 1.6, 0, iz + 0.6), -120.0, 1.0, true)
	B.prop(o.geo, "modern_coffee_table_01", Vector3(ix, 0, iz + 0.15), 0.0, 1.0, true)
	B.prop(o.geo, "pachira_aquatica_01", Vector3(ix + 2.6, 0, iz - 1.1), 40.0, 1.2, true, "!_d$")   # one tree from the set
	# Tenant directory by the elevators: dark glass, white lettering.
	var dirp := Vector3(x0 + 0.14, 1.55, c.z + 2.4)
	B.box(o.geo, Vector3(0.04, 1.3, 0.9), dirp, B.color(Color(0.02, 0.02, 0.025), 0.12, 0.2), false)
	B.text(o.geo, "DIRECTORY\n\n14  Halvorsen & Pike Insurance\n12  Marlow Legal LLP\n11  Brightline Dental Group\n8   Arden Capital\n3   Building Management\nG   Security", dirp + Vector3(0.03, 0.05, 0.0), 0.045, 90.0, Color(0.9, 0.9, 0.88), Hud.font_light, 0.8)
	# Ceiling: deep coffers between dark beams, so the plaster isn't one flat slab.
	var beam := B.color(Color(0.14, 0.13, 0.12), 0.6)
	for k in 6:
		B.box(o.geo, Vector3(0.25, 0.35, z1 - z0), Vector3(x0 + 1.25 + k * 3.5, 5.0 - 0.175, c.z), beam, false)
	for k in 3:
		B.box(o.geo, Vector3(x1 - x0, 0.35, 0.25), Vector3((x0 + x1) * 0.5, 5.0 - 0.175, c.z - 5.3 + k * 5.3), beam, false)
	# Entrance mat, a coffee table between the armchairs, a directory stand.
	B.box(o.geo, Vector3(2.0, 0.012, 3.0), Vector3(x1 - 1.6, 0.006, c.z), B.color(Color(0.06, 0.06, 0.07), 0.95), false)
	var tb := B.box(o.geo, Vector3(0.9, 0.04, 0.5), Vector3(x0 + 6.7, 0.42, z0 + 2.0), B.mat("marble_tiles", 0.8, Color(0.25, 0.25, 0.26), 0.4), true)
	B.box(tb, Vector3(0.05, 0.4, 0.4), Vector3(0, -0.21, 0), o.m.dark_metal, false)
	B.prop(o.geo, "potted_plant_04", Vector3(x0 + 6.9, 0.44, z0 + 2.0), 0.0, 1.0, false)
	_exit_sign(Vector3(x1 - 0.2, 2.75, c.z), -90.0)
	# The insurer's slogan under the logo. Tonight it reads differently.
	var slogan := B.text(o.geo, "We're always looking out for you.", Vector3(x0 + 0.12, 3.0, c.z), 0.24, 90.0, Color(0.85, 0.82, 0.75), Hud.font_light)
	slogan.modulate = Color(0.8, 0.76, 0.7)
	_notice(Vector3(x0 + 0.1012, 1.6, z0 + 2.2), 90.0, Vector2(0.3, 0.4), "SMILE!", "You are on CCTV.\nImages are recorded for the\npurposes of crime prevention\nand public safety.", Color(0.75, 0.55, 0.05))
	_wet_prints(Vector3(x1 - 1.8, 0, c.z + 0.2), Vector3(x0 + 0.8, 0, c.z - 0.2))
	B.prop(o.geo, "security_camera_02", Vector3(x0 + 0.4, 4.6, z0 + 0.4), 45.0, 1.0, false)
