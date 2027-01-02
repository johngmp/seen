class_name OfficeBuild
extends Level
## Chapter 1 geometry (DESIGN §7.1): Halvorsen & Pike, floor 14 (open plan with light zones
## A–F, kitchenette, meeting rooms, Dana's office, copier room, supply closet, elevator lobby),
## the fire stairs down to 13 (security desk and CCTV), and two elevator destinations built
## off to the side: the dark corridor on 12 and the ground-floor lobby.
## Coordinates: metres, x east, z south, floor 14 at y = 0.

const H := 2.9          # ceiling height
const F13 := -3.6       # floor 13 level
const CAR14 := Vector3(0, 0, 19.1)
const CAR12 := Vector3(-120, 0, 19.1)
const CARL := Vector3(-120, 0, 70.0)
const NORA_DESK := Vector3(19.2, 0.75, 4.67)
const NORA_CHAIR := Vector3(19.2, 0.0, 5.45)

var zones := {}                 # name -> LightZone
var m := {}                     # shared materials
var nora_laptop_vp: SubViewport
var laptop_ui := {}             # nodes in the laptop screen UI
var webcam_led: MeshInstance3D
var jess_photo: Node3D
var report_stack: Node3D
var nora_chair: Node3D
var zone_f_chair: Node3D
var printer_tray: Node3D
var printer_out: Node3D
var paper_ream: Node3D
var cars := {}                  # "14"/"12"/"L" -> dict
var stair_door_14: Door
var stair_door_13: Door
var dana_door: Door
var elevator_screen: Label3D
var cctv_cams: Array[Camera3D] = []
var cctv_vps: Array[SubViewport] = []
var cctv_screens: Array[MeshInstance3D] = []
var cctv_mat_static: ShaderMaterial
var guard_screen: MeshInstance3D
var coffee_steam: GPUParticles3D
var radio_pos := Vector3(0.45, 1.05, 10.2)
var photo_nora_tex: Texture2D
var photo_tower_tex: Texture2D
var meme_tex: Texture2D
var interact := {}              # named Interactables
var revolving_pos := Vector3(-99.0, 0, 70)


func _build() -> void:
	_materials()
	_shell_14()
	_zones_and_pods()
	_kitchenette()
	_lobby_and_reception()
	_meeting_rooms()
	_dana_copier_closet()
	_stairwell()
	_floor_13()
	_cars()
	_floor_12()
	_ground_lobby()
	OfficeDressing.build(self)
	_city()
	_renders()
	add_bounce_light(AABB(Vector3(-0.3, -0.2, -0.3), Vector3(40.6, H + 0.5, 24.6)), "office_14") # floor 14


# ---------------------------------------------------------------- materials

func _materials() -> void:
	m.carpet = B.mat("dirty_carpet", 0.45, Color(0.62, 0.6, 0.58))
	m.plaster = B.mat("painted_plaster_wall", 0.5, Color(0.86, 0.85, 0.83))
	m.plaster_dark = B.mat("painted_plaster_wall", 0.5, Color(0.45, 0.46, 0.48))
	m.ceiling = B.shader_mat("res://shaders/ceiling_tiles.gdshader", {
		"speckle": load("res://assets/textures/ceiling_interior/ceiling_interior_albedo.jpg"),
		"speckle_normal": load("res://assets/textures/ceiling_interior/ceiling_interior_normal.jpg")})
	m.tiles = B.mat("large_grey_tiles", 0.5)
	m.marble = B.mat("large_grey_tiles", 0.4, Color(0.78, 0.77, 0.75), 0.45)
	m.concrete_floor = B.mat("concrete_floor_worn_001", 0.4)
	m.concrete_wall = B.mat("concrete_wall_006", 0.35, Color(0.8, 0.8, 0.78))
	m.wood = B.mat("oak_wood_planks", 0.6)
	m.fabric = B.mat("fabric_pattern_07", 2.5, Color(0.3, 0.33, 0.37))
	m.leather = B.mat("fabric_leather_02", 1.5, Color(0.12, 0.12, 0.13))
	m.metal = B.mat("metal_plate", 0.8, Color(0.7, 0.72, 0.75))
	m.brushed = B.color(Color(0.62, 0.63, 0.64), 0.32, 0.9)
	m.dark_metal = B.color(Color(0.08, 0.08, 0.09), 0.4, 0.7)
	m.black_plastic = B.color(Color(0.02, 0.02, 0.022), 0.35)
	m.grey_plastic = B.color(Color(0.18, 0.18, 0.19), 0.5)
	m.white_laminate = B.color(Color(0.66, 0.65, 0.62), 0.45)
	m.laminate = B.mat("wood_table_001", 0.9, Color(0.92, 0.88, 0.8), 0.95)   # satin, not a mirror
	m.edge_band = B.color(Color(0.2, 0.2, 0.21), 0.4)
	m.drawer_front = B.color(Color(0.24, 0.24, 0.25), 0.42)
	m.keycap = B.color(Color(0.16, 0.16, 0.17), 0.55)
	m.frame = B.color(Color(0.12, 0.12, 0.13), 0.45, 0.7)
	m.paper = B.color(Color(0.93, 0.93, 0.9), 0.85)
	m.door = B.mat("oak_wood_planks", 0.9, Color(0.75, 0.68, 0.6))
	m.fire_door = B.color(Color(0.42, 0.06, 0.05), 0.55, 0.3)
	m.glass = B.glass_mat()
	m.frosted = B.glass_mat(Color(0.85, 0.88, 0.9, 0.55), 0.6)
	m.rain_glass = B.shader_mat("res://shaders/rain_glass.gdshader", {"drop_scale": 4.5, "refraction": 0.012})
	m.screen_off = B.color(Color(0.01, 0.012, 0.015), 0.08, 0.2)
	m.exit_sign = B.emissive(Color(0.1, 1.0, 0.35), 3.0)


# ---------------------------------------------------------------- floor 14 shell

func _shell_14() -> void:
	# Floor and ceiling. Carpet in the open plan; rooms get their own floors on top.
	# (The stairwell shaft, x 0..6 z 0..8, is left open.)
	B.slab(geo, 6, 0, 40, 24, 0.0, 0.3, m.carpet, "carpet")
	B.slab(geo, 0, 8, 6, 24, 0.0, 0.3, m.carpet, "carpet")
	B.slab(geo, 6, 0, 40, 24, H + 0.3, 0.3, m.ceiling)
	B.slab(geo, 0, 8, 6, 24, H + 0.3, 0.3, m.ceiling)
	# Exterior walls
	B.wall(geo, Vector2(0, 0), Vector2(0, 24), 0, H, 0.2, m.plaster, [[CAR14.z, 1.1, 0.0, 2.15], [22.4, 1.1, 0.0, 2.15]])
	B.wall(geo, Vector2(0, 24), Vector2(40, 24), 0, H, 0.2, m.plaster)
	B.wall(geo, Vector2(40, 10), Vector2(40, 24), 0, H, 0.2, m.plaster)
	B.wall(geo, Vector2(0, 0), Vector2(6, 0), 0, H, 0.2, m.plaster)
	# Window walls: north from x 6 to 40 and east from z 0 to 10. Floor-to-ceiling glass.
	_window_run(Vector2(6, 0), Vector2(40, 0))
	_window_run(Vector2(40, 0), Vector2(40, 10))
	# A low heating unit along the windows (and something to stop you walking into glass).
	B.box(geo, Vector3(34, 0.45, 0.25), Vector3(23, 0.225, 0.22), m.white_laminate)
	B.box(geo, Vector3(0.25, 0.45, 9.8), Vector3(39.78, 0.225, 5.0), m.white_laminate)
	# Concrete columns
	for x in [15.33, 24.67]:
		for z in [8.5]:
			B.box(geo, Vector3(0.6, H, 0.6), Vector3(x, H * 0.5, z), m.plaster)


func _window_run(a: Vector2, b: Vector2) -> void:
	var d := b - a
	var length := d.length()
	var n := d / length
	var ang := atan2(-n.y, n.x)
	var count := int(round(length / 1.7))
	var w := length / count
	for i in count:
		var c := a + n * (w * (i + 0.5))
		var g := B.glass(geo, Vector3(w - 0.06, H, 0.03), Vector3(c.x, H * 0.5, c.y), rad_to_deg(ang), m.rain_glass)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var p := a + n * (w * i)
		B.box(geo, Vector3(0.07, H, 0.14), Vector3(p.x, H * 0.5, p.y), m.frame, false, "hard", rad_to_deg(ang))
	B.box(geo, Vector3(length, 0.08, 0.16), Vector3((a.x + b.x) * 0.5, H - 0.04, (a.y + b.y) * 0.5), m.frame, false, "hard", rad_to_deg(ang))


# ---------------------------------------------------------------- open plan

func _zones_and_pods() -> void:
	var cols := [[6.0, 15.33], [15.33, 24.67], [24.67, 34.0]]
	var rows := [[0.0, 8.5], [8.5, 17.0]]
	var names := [["B", "C", "F"], ["A", "D", "E"]]
	for r in 2:
		for c in 3:
			var x0: float = cols[c][0]
			var x1: float = cols[c][1]
			var z0: float = rows[r][0]
			var z1: float = rows[r][1]
			var nm: String = names[r][c]
			var zone := LightZone.create(self, nm, Vector3((x0 + x1) * 0.5, H * 0.5, (z0 + z1) * 0.5), Vector3(x1 - x0, H, z1 - z0))
			zones[nm] = zone
			# 2 x 2 ceiling panels, each with a light.
			for i in 2:
				for j in 2:
					var px := lerpf(x0, x1, 0.28 + 0.44 * i)
					var pz := lerpf(z0, z1, 0.28 + 0.44 * j)
					var panel := B.box(geo, Vector3(1.2, 0.03, 0.6), Vector3(px, H - 0.015, pz), zone.panel_material, false)
					panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					var l := B.omni(self, Vector3(px, H - 0.25, pz), Color(0.9, 0.95, 1.0), 1.1, 6.5, i == 0 and j == 0)
					zone.add_light(l)
			_pod(Vector2((x0 + x1) * 0.5, (z0 + z1) * 0.5), nm)
	# Nora's desk details
	_nora_desk()


## A pod of four desks around a cross of fabric partitions. Desk rows face north and south.
func _pod(c: Vector2, zone: String) -> void:
	B.box(geo, Vector3(3.3, 1.2, 0.05), Vector3(c.x, 0.64, c.y), m.fabric, true)
	B.box(geo, Vector3(0.05, 1.2, 1.75), Vector3(c.x, 0.64, c.y), m.fabric, true)
	# Extruded aluminum cap and posts, a dark kick plate, and a seam where two panels meet.
	B.cbox(geo, Vector3(3.36, 0.035, 0.065), Vector3(c.x, 1.258, c.y), m.brushed, 0.015, false)
	B.cbox(geo, Vector3(0.065, 0.035, 1.8), Vector3(c.x, 1.258, c.y), m.brushed, 0.015, false)
	B.box(geo, Vector3(3.3, 0.04, 0.056), Vector3(c.x, 0.02, c.y), m.grey_plastic, false)
	B.box(geo, Vector3(0.056, 0.04, 1.75), Vector3(c.x, 0.02, c.y), m.grey_plastic, false)
	for px in [-1.665, -0.8, 0.8, 1.665]:
		B.box(geo, Vector3(0.03, 1.22, 0.062), Vector3(c.x + px, 0.63, c.y), m.brushed, false)
	for pz in [-0.89, 0.89]:
		B.box(geo, Vector3(0.062, 1.22, 0.03), Vector3(c.x, 0.63, c.y + pz), m.brushed, false)
	OfficeDressing.partition(self, c)
	for row in [-1, 1]:
		for col in [-1, 1]:
			var dx: float = c.x + col * 0.82
			var dz: float = c.y + row * 0.44
			var is_nora: bool = zone == "C" and row == 1 and col == -1
			_desk(Vector3(dx, 0, dz), row, not is_nora, col)
			if not is_nora:
				var chair := _office_chair(Vector3(dx + randf_range(-0.2, 0.2), 0, c.y + row * 1.2), 180.0 if row < 0 else 0.0)
				chair.rotation.y += deg_to_rad(randf_range(-30, 30))
				if zone == "C" and row == 1 and col == 1:
					# The one chair in the room turned to face hers. Every other chair faces a desk.
					var to_nora := NORA_CHAIR - chair.position
					chair.rotation.y = atan2(-to_nora.x, -to_nora.z)
				if zone == "F" and row == -1 and col == 1:
					zone_f_chair = chair


## row: -1 = the desk north of the partition (its user sits further north, facing south), +1 = south.
## col: which side of the pod's centre partition (+1 = east); the outer side is col's direction.
func _desk(p: Vector3, row: int, clutter: bool, col := 1) -> void:
	# Top
	B.cbox(geo, Vector3(1.6, 0.028, 0.8), p + Vector3(0, 0.736, 0), m.laminate, 0.006, true)
	B.box(geo, Vector3(1.602, 0.022, 0.802), p + Vector3(0, 0.735, 0), m.edge_band, false)
	# Legs (panel ends)
	for s in [-1, 1]:
		B.box(geo, Vector3(0.03, 0.72, 0.7), p + Vector3(s * 0.77, 0.36, 0), m.grey_plastic, false)
	B.box(geo, Vector3(1.5, 0.3, 0.02), p + Vector3(0, 0.5, -row * 0.32), m.grey_plastic, false)
	# Pedestal drawers: carcass, three fronts with a shadow gap, pulls, a lock.
	var ped := p + Vector3(0.5, 0, 0.05 * row)
	B.box(geo, Vector3(0.42, 0.58, 0.55), ped + Vector3(0, 0.29, 0), m.grey_plastic, true)
	var fz := ped.z + row * 0.278
	for k in 3:
		var fh: float = [0.13, 0.13, 0.27][k]
		var fy: float = [0.505, 0.365, 0.16][k]
		B.box(geo, Vector3(0.4, fh, 0.008), Vector3(ped.x, fy, fz), m.drawer_front, false)
		B.box(geo, Vector3(0.12, 0.012, 0.018), Vector3(ped.x, fy + fh * 0.5 - 0.03, fz + row * 0.008), m.brushed, false)
	B.cylinder(geo, 0.008, 0.01, Vector3(ped.x + 0.15, 0.555, fz + row * 0.006), m.brushed, false, 10).rotation.x = PI * 0.5
	if not clutter:
		return
	# The user sits on the side away from the partition (z = +row), facing it. The monitor stands at
	# the back of the desk against the partition with its screen toward the chair; the keyboard and
	# mouse are in front of it, on the user's side.
	var facing := 180.0 if row < 0 else 0.0   # the monitor's screen faces its local +Z
	var mon := _monitor(p + Vector3(randf_range(-0.1, 0.1), 0.75, -row * 0.2), facing)
	var kx := randf_range(-0.04, 0.04)
	_keyboard(p + Vector3(kx, 0.75, row * 0.1), 0.0 if row < 0 else 180.0)
	# A mouse on a mat, to the right of the keyboard as the user sees it.
	var right := -1.0 if row < 0 else 1.0     # the user's right, in world x
	var mpos := p + Vector3(kx + right * 0.33, 0.75, row * 0.1)
	B.box(geo, Vector3(0.22, 0.003, 0.18), mpos + Vector3(0, 0.0015, 0), B.color(Color(0.06, 0.06, 0.07), 0.9), false)
	var mouse := B.cbox(geo, Vector3(0.062, 0.032, 0.105), mpos + Vector3(randf_range(-0.03, 0.03), 0.019, randf_range(-0.02, 0.02)), m.black_plastic, 0.012, false)
	mouse.rotation.y = randf_range(-0.25, 0.25)
	OfficeDressing.desk(self, p, row, mon, col, right)


func _monitor(p: Vector3, facing: float) -> Node3D:
	var n := Node3D.new()
	geo.add_child(n)
	n.position = p
	n.rotation_degrees.y = facing
	B.cbox(n, Vector3(0.56, 0.335, 0.018), Vector3(0, 0.36, 0), m.black_plastic, 0.006, false)
	B.cbox(n, Vector3(0.3, 0.2, 0.03), Vector3(0, 0.34, -0.02), m.black_plastic, 0.01, false)
	var s := B.box(n, Vector3(0.545, 0.312, 0.002), Vector3(0, 0.366, 0.0095), m.screen_off, false)
	s.name = "Screen"
	B.box(n, Vector3(0.05, 0.26, 0.02), Vector3(0, 0.15, -0.045), m.brushed, false)
	B.cbox(n, Vector3(0.24, 0.01, 0.18), Vector3(0, 0.005, -0.03), m.brushed, 0.004, false)
	return n


## A low-profile keyboard: a dark tray with rows of lighter keycaps. Facing -Z before rot_y.
func _keyboard(p: Vector3, rot_y: float) -> Node3D:
	var n := Node3D.new()
	geo.add_child(n)
	n.position = p
	n.rotation_degrees.y = rot_y
	B.cbox(n, Vector3(0.44, 0.016, 0.14), Vector3(0, 0.008, 0), m.black_plastic, 0.004, false)
	var key: Material = m.keycap
	for r in 5:
		var count := 14 if r < 4 else 1
		for k in count:
			var w := 0.026 if r < 4 else 0.15
			var x := -0.19 + k * 0.0285 + (r % 2) * 0.006 if r < 4 else 0.0
			B.box(n, Vector3(w, 0.006, 0.022), Vector3(x, 0.019, 0.05 - r * 0.0265), key, false)
	return n


func _mug(p: Vector3, col := Color(0.85, 0.84, 0.8)) -> MeshInstance3D:
	var glaze := B.color(col, 0.18)
	var mug := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.041
	cm.bottom_radius = 0.037
	cm.height = 0.095
	cm.radial_segments = 28
	mug.mesh = cm
	mug.material_override = glaze
	geo.add_child(mug)
	mug.position = p + Vector3(0, 0.048, 0)
	B.cylinder(mug, 0.037, 0.004, Vector3(0, 0.046, 0), B.color(Color(0.92, 0.91, 0.88), 0.2), false, 28)
	B.cylinder(mug, 0.035, 0.004, Vector3(0, 0.032, 0), B.color(Color(0.1, 0.055, 0.03), 0.06), false, 28)
	var handle := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.019
	tm.outer_radius = 0.027
	tm.rings = 20
	tm.ring_segments = 10
	handle.mesh = tm
	handle.material_override = glaze
	mug.add_child(handle)
	handle.position = Vector3(0.044, 0.0, 0)
	handle.rotation.x = PI * 0.5
	return mug


func _office_chair(p: Vector3, facing: float) -> Node3D:
	var n := Node3D.new()
	geo.add_child(n)
	n.position = p
	n.rotation_degrees.y = facing
	# Star base
	for i in 5:
		var leg := B.box(n, Vector3(0.04, 0.03, 0.3), Vector3(0, 0.07, 0), m.dark_metal, false)
		leg.rotation.y = TAU * i / 5.0
		leg.position = Vector3(sin(TAU * i / 5.0), 0, cos(TAU * i / 5.0)) * 0.15 + Vector3(0, 0.07, 0)
		B.cylinder(n, 0.025, 0.05, Vector3(sin(TAU * i / 5.0) * 0.3, 0.025, cos(TAU * i / 5.0) * 0.3), m.black_plastic)
	B.cylinder(n, 0.025, 0.36, Vector3(0, 0.26, 0), m.brushed)
	B.box(n, Vector3(0.44, 0.03, 0.42), Vector3(0, 0.43, 0), m.black_plastic, false)
	B.cushion(n, Vector3(0.5, 0.09, 0.48), Vector3(0, 0.48, 0), m.fabric, 0.3)
	# A padded back on a curved plastic shell.
	var back := B.cushion(n, Vector3(0.46, 0.08, 0.6), Vector3(0, 0.86, 0.25), m.fabric, 0.35)
	back.rotation.x = deg_to_rad(90.0 - 8.0)
	var shell := B.cbox(n, Vector3(0.44, 0.56, 0.025), Vector3(0, 0.86, 0.29), m.black_plastic, 0.012, false)
	shell.rotation.x = deg_to_rad(-8)
	B.box(n, Vector3(0.05, 0.3, 0.03), Vector3(0, 0.58, 0.27), m.black_plastic, false)
	for s in [-1, 1]:
		B.box(n, Vector3(0.04, 0.03, 0.28), Vector3(s * 0.26, 0.68, 0.02), m.black_plastic, false)
		B.box(n, Vector3(0.03, 0.2, 0.03), Vector3(s * 0.26, 0.58, 0.1), m.black_plastic, false)
	var sb := B.blocker(n, Vector3(0.5, 0.9, 0.5), Vector3(0, 0.45, 0))
	sb.set_meta("surface", "hard")
	sb.name = "Blocker"
	return n


func _nora_desk() -> void:
	var d := NORA_DESK
	nora_chair = _office_chair(NORA_CHAIR, 0.0)
	# Laptop: base, keyboard, screen at 105 degrees, webcam LED.
	var lap := Node3D.new()
	geo.add_child(lap)
	lap.position = d + Vector3(0, 0.0, -0.05)
	B.box(lap, Vector3(0.33, 0.016, 0.23), Vector3(0, 0.008, 0), m.brushed, false)
	B.box(lap, Vector3(0.29, 0.002, 0.1), Vector3(0, 0.017, 0.02), m.black_plastic, false)
	var hinge := Node3D.new()
	lap.add_child(hinge)
	hinge.position = Vector3(0, 0.016, -0.112)
	hinge.rotation_degrees.x = 15.0
	B.box(hinge, Vector3(0.33, 0.22, 0.008), Vector3(0, 0.11, 0), m.brushed, false)
	nora_laptop_vp = SubViewport.new()
	nora_laptop_vp.size = Vector2i(960, 600)
	nora_laptop_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	nora_laptop_vp.disable_3d = true
	add_child(nora_laptop_vp)
	_build_laptop_ui()
	var scr := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.305, 0.19)
	scr.mesh = q
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0)
	sm.emission_enabled = true
	sm.emission_texture = nora_laptop_vp.get_texture()
	sm.emission = Color(1, 1, 1)
	sm.emission_energy_multiplier = 0.55
	sm.roughness = 0.15
	scr.mesh.material = sm
	hinge.add_child(scr)
	scr.position = Vector3(0, 0.115, 0.0045)
	webcam_led = B.box(hinge, Vector3(0.004, 0.004, 0.002), Vector3(0.012, 0.212, 0.005), B.emissive(Color(0.1, 1.0, 0.2), 0.0), false)
	B.box(hinge, Vector3(0.006, 0.006, 0.002), Vector3(0, 0.212, 0.005), m.black_plastic, false)
	var glow := B.omni(lap, Vector3(0, 0.25, 0.25), Color(0.7, 0.8, 1.0), 0.22, 2.2, true)
	glow.name = "Glow"
	# Sticky note on the laptop's palm rest (clue 1).
	var note := B.box(lap, Vector3(0.07, 0.001, 0.07), Vector3(0.105, 0.017, 0.07), B.color(Color(1.0, 0.92, 0.45), 0.9), false)
	note.rotation.y = deg_to_rad(-8)
	var t := B.text(note, "Ticket #4471\nresolved, all\ngood now! :)\n— E.", Vector3(0, 0.001, 0), 0.0095, 0.0, Color(0.1, 0.12, 0.35), Hud.font_hand)
	t.rotation_degrees = Vector3(-90, 0, 0)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	t.line_spacing = -6
	EvidenceSpot.create(self, "ticket_note", d + Vector3(0.105, 0.02, 0.02), 1.6)
	# Photo of Jess in a little standing frame.
	jess_photo = Node3D.new()
	geo.add_child(jess_photo)
	jess_photo.position = d + Vector3(-0.55, 0.0, -0.22)
	jess_photo.rotation_degrees.y = 20
	var fr := B.box(jess_photo, Vector3(0.13, 0.17, 0.012), Vector3(0, 0.085, 0), m.wood, false)
	fr.rotation_degrees.x = -12
	var pic := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(0.105, 0.145)
	pic.mesh = pq
	var pm := StandardMaterial3D.new()
	pm.albedo_texture = _jess_texture()
	pm.roughness = 0.3
	pic.material_override = pm
	fr.add_child(pic)
	pic.position = Vector3(0, 0, 0.0065)
	# Cold coffee, a pen, the Q4 report stack (appears after printing), a plant.
	_mug(d + Vector3(0.38, 0.0, 0.05), Color(0.25, 0.32, 0.45))
	OfficeDressing.sit(B.prop(geo, "vintage_stapler", d + Vector3(0.6, 0.0, -0.2), 30.0, 1.0, false), d.y)
	report_stack = Node3D.new()
	geo.add_child(report_stack)
	report_stack.position = d + Vector3(-0.35, 0.0, 0.12)
	for i in 6:
		var pg := B.box(report_stack, Vector3(0.21, 0.003, 0.297), Vector3(randf_range(-0.004, 0.004), 0.0015 + i * 0.003, 0), m.paper, false)
		pg.rotation.y = randf_range(-0.03, 0.03)
	B.text(report_stack, "Q4 CLAIMS REVIEW", Vector3(0, 0.02, -0.08), 0.014, 0.0, Color(0.1, 0.1, 0.1), Hud.font_bold).rotation_degrees.x = -90
	report_stack.visible = false
	B.prop(geo, "potted_plant_04", d + Vector3(0.7, 0.0, 0.25), 20.0, 1.0, false)
	# Interactables on the desk
	interact.laptop = Interactable.create(self, Vector3(0.4, 0.3, 0.3), d + Vector3(0, 0.15, -0.05), "Finish the report", 6.0)
	interact.laptop.enabled = false
	interact.jess = Interactable.create(self, Vector3(0.18, 0.22, 0.1), jess_photo.position + Vector3(0, 0.09, 0), "Look at photo")
	interact.jess.used.connect(func(_p): Hud.subtitle("Jess and me at the lake. Two summers ago.", 3.0, "Nora"))


func _build_laptop_ui() -> void:
	var root := Control.new()
	root.size = Vector2(960, 600)
	nora_laptop_vp.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.16, 0.2, 0.27)
	bg.size = root.size
	root.add_child(bg)
	laptop_ui.bg = bg
	var wall := TextureRect.new()
	wall.size = root.size
	wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wall.visible = false
	root.add_child(wall)
	laptop_ui.wallpaper = wall
	var win := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.96, 0.96, 0.97)
	sb.set_corner_radius_all(8)
	win.add_theme_stylebox_override("panel", sb)
	win.position = Vector2(80, 50)
	win.size = Vector2(800, 480)
	root.add_child(win)
	laptop_ui.window = win
	var title := _l("Q4 Claims Review — Final.docx", 22, Hud.font_bold, Color(0.15, 0.15, 0.2))
	title.position = Vector2(30, 20)
	win.add_child(title)
	var body := _l("Summary of open claims (Q4)\n\nTotal claims reviewed: 1,284\nPending adjuster sign-off: 37\nFlagged for fraud review: 6\n\nRecommendations ...", 18, Hud.font_regular, Color(0.25, 0.25, 0.3))
	body.position = Vector2(30, 70)
	win.add_child(body)
	var pb := ProgressBar.new()
	pb.position = Vector2(30, 400)
	pb.size = Vector2(740, 18)
	pb.value = 94
	pb.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.2, 0.45, 0.9)
	fill.set_corner_radius_all(4)
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.85, 0.86, 0.88)
	back.set_corner_radius_all(4)
	pb.add_theme_stylebox_override("fill", fill)
	pb.add_theme_stylebox_override("background", back)
	win.add_child(pb)
	laptop_ui.progress = pb
	var status := _l("94% complete", 18, Hud.font_regular, Color(0.35, 0.35, 0.4))
	status.position = Vector2(30, 428)
	win.add_child(status)
	laptop_ui.status = status
	# The remote-support popup (clue 2).
	var pop := Panel.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.1, 0.1, 0.12)
	psb.set_corner_radius_all(6)
	psb.border_color = Color(0.3, 0.8, 0.4)
	psb.set_border_width_all(2)
	pop.add_theme_stylebox_override("panel", psb)
	pop.position = Vector2(560, 440)
	pop.size = Vector2(380, 130)
	pop.visible = false
	root.add_child(pop)
	var pt := _l("●  Remote support session active", 20, Hud.font_bold, Color(0.5, 1.0, 0.6))
	pt.position = Vector2(18, 16)
	pop.add_child(pt)
	var ps := _l("Your screen is being viewed by\nH&P IT SUPPORT  ·  session 4471", 17, Hud.font_regular, Color(1, 1, 1, 0.75))
	ps.position = Vector2(18, 54)
	pop.add_child(ps)
	laptop_ui.popup = pop
	var clock := _l("9:58 PM", 16, Hud.font_bold, Color(1, 1, 1, 0.9))
	clock.position = Vector2(870, 6)
	root.add_child(clock)
	laptop_ui.clock = clock


func _l(t: String, size: int, font: Font, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


## Jess's photo: two silhouettes at a lake at sunset, drawn into an image.
func _jess_texture() -> Texture2D:
	var img := Image.create(105, 145, false, Image.FORMAT_RGB8)
	for y in 145:
		for x in 105:
			var t := y / 145.0
			var c := Color(0.95, 0.62, 0.4).lerp(Color(0.35, 0.45, 0.7), clamp(1.0 - t * 1.6, 0.0, 1.0))
			if y > 90:
				c = Color(0.15, 0.22, 0.32).lerp(Color(0.9, 0.55, 0.35), 0.25 * sin(x * 0.3 + y) * 0.5 + 0.2)
			for cx in [38, 66]:
				var dx: int = x - cx
				if (dx * dx + (y - 62) * (y - 62) < 60) or (abs(dx) < 11 and y > 70 and y < 120):
					c = Color(0.06, 0.05, 0.06)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- kitchenette (safe room)

func _kitchenette() -> void:
	B.slab(geo, 0.1, 8.1, 5.95, 15.95, 0.01, 0.01, m.tiles, "hard")
	B.wall(geo, Vector2(0, 8), Vector2(6, 8), 0, H, 0.15, m.plaster)
	B.wall(geo, Vector2(6, 8), Vector2(6, 16), 0, H, 0.15, m.plaster, [[4.0, 1.4, 0.0, 2.2]])
	B.wall(geo, Vector2(0, 16), Vector2(8, 16), 0, H, 0.15, m.plaster)
	# Counter, cabinets, sink, fridge, microwave, kettle
	B.box(geo, Vector3(0.65, 0.88, 5.2), Vector3(0.43, 0.44, 11.4), m.white_laminate)
	B.box(geo, Vector3(0.68, 0.04, 5.2), Vector3(0.44, 0.9, 11.4), B.mat("brushed_concrete", 1.0, Color(0.7, 0.7, 0.7)))
	B.box(geo, Vector3(0.38, 0.7, 5.2), Vector3(0.3, 2.05, 11.4), m.white_laminate, false)
	B.box(geo, Vector3(0.45, 0.02, 0.38), Vector3(0.45, 0.915, 12.4), m.brushed, false)
	B.box(geo, Vector3(0.7, 1.85, 0.72), Vector3(0.45, 0.925, 14.6), m.brushed)
	B.box(geo, Vector3(0.02, 1.2, 0.04), Vector3(0.81, 1.0, 14.3), m.dark_metal, false)
	B.box(geo, Vector3(0.38, 0.28, 0.48), Vector3(0.35, 1.06, 9.4), m.black_plastic, false)
	B.prop(geo, "vintage_electric_kettle", Vector3(0.45, 0.92, 10.9), 80.0, 1.0, false)
	B.prop(geo, "wall_clock", Vector3(0.12, 2.3, 13.3), 90.0, 1.0, false)
	# Table and chairs
	B.cylinder(geo, 0.45, 0.03, Vector3(3.3, 0.74, 12.0), m.wood, true)
	B.cylinder(geo, 0.04, 0.72, Vector3(3.3, 0.37, 12.0), m.dark_metal)
	for a in [0.0, 2.2, 4.0]:
		var cp := Vector3(3.3 + cos(a) * 0.8, 0, 12.0 + sin(a) * 0.8)
		var to_table := Vector3(3.3, 0, 12.0) - cp
		B.prop(geo, "dining_chair_02", cp, rad_to_deg(atan2(to_table.x, to_table.z)) + randf_range(-12, 12), 1.0, true)
	# The radio: warm, a little out of tune.
	var radio := B.box(geo, Vector3(0.26, 0.15, 0.12), radio_pos, B.color(Color(0.55, 0.15, 0.1), 0.45), false)
	B.box(radio, Vector3(0.12, 0.09, 0.005), Vector3(-0.05, 0.0, 0.062), B.color(Color(0.15, 0.13, 0.12), 0.9), false)
	B.box(radio, Vector3(0.06, 0.03, 0.005), Vector3(0.07, 0.03, 0.062), B.emissive(Color(1.0, 0.65, 0.25), 1.5), false)
	radio.rotation.y = deg_to_rad(90)
	interact.radio = Interactable.create(self, Vector3(0.3, 0.2, 0.2), radio_pos, "Turn radio off")
	# Warm pendant light
	# The model's origin is under its shade (mesh 0.22..1.17 up), so it hangs from the ceiling.
	var pendant := B.prop(geo, "modern_ceiling_lamp_01", Vector3(3.3, H - 1.17, 12.0), 0.0, 1.0, false)
	for g in pendant.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.omni(self, Vector3(3.3, H - 0.86, 12.0), Color(1.0, 0.72, 0.45), 1.6, 6.5, true)
	B.omni(self, Vector3(0.6, 1.6, 11.4), Color(1.0, 0.8, 0.55), 0.35, 3.0)
	var post := Node3D.new()
	add_child(post)
	# A cork board with notices
	B.box(geo, Vector3(0.02, 0.8, 1.2), Vector3(5.92, 1.5, 9.6), B.color(Color(0.55, 0.4, 0.25), 0.95), false)
	var n1 := B.text(geo, "PLEASE label your food!!\nThe fridge is cleaned\nevery Friday at 6 PM.", Vector3(5.9, 1.62, 9.4), 0.03, -90.0, Color(0.1, 0.1, 0.1), Hud.font_hand)
	n1.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	B.box(geo, Vector3(0.005, 0.3, 0.42), Vector3(5.905, 1.6, 9.5), m.paper, false)


# ---------------------------------------------------------------- lobby, reception

func _lobby_and_reception() -> void:
	B.slab(geo, 0.1, 16.1, 8.0, 23.9, 0.01, 0.01, m.marble, "hard")
	B.slab(geo, 8.0, 17.0, 14.0, 23.9, 0.01, 0.01, m.marble, "hard")
	B.wall(geo, Vector2(8, 16), Vector2(8, 24), 0, H, 0.15, m.plaster, [[4.0, 1.9, 0.0, 2.3]])
	B.wall(geo, Vector2(8, 16), Vector2(8.6, 16), 0, H, 0.15, m.plaster)
	B.wall(geo, Vector2(13.4, 16), Vector2(14, 16), 0, H, 0.15, m.plaster)
	# Glass doors into reception (open)
	B.glass(geo, Vector3(0.03, 2.3, 0.6), Vector3(8.0, 1.15, 19.35), 0.0, m.glass, true)
	B.glass(geo, Vector3(0.03, 2.3, 0.6), Vector3(8.0, 1.15, 20.65), 0.0, m.glass, true)
	# Elevator doors (landing side): brushed steel frames
	for z in [CAR14.z, 22.4]:
		B.box(geo, Vector3(0.12, 2.35, 1.35), Vector3(0.1, 1.175, z), m.brushed, false).visible = true
		var call := B.box(geo, Vector3(0.03, 0.18, 0.09), Vector3(0.11, 1.15, z + 0.85), m.brushed, false)
		B.box(call, Vector3(0.01, 0.04, 0.04), Vector3(0.018, 0.03, 0), B.emissive(Color(1, 1, 1), 0.6), false)
	# The out-of-order elevator (always closed)
	B.box(geo, Vector3(0.05, 2.12, 1.06), Vector3(0.16, 1.06, 22.4), m.brushed, true)
	# Display above the working elevator: "OUT OF SERVICE" until the end of wave 3.
	var disp := B.box(geo, Vector3(0.03, 0.2, 0.6), Vector3(0.12, 2.5, CAR14.z), m.black_plastic, false)
	elevator_screen = B.text(geo, "OUT OF SERVICE", Vector3(0.14, 2.5, CAR14.z), 0.06, 90.0, Color(1.0, 0.25, 0.2), Hud.font_bold, 0.0, true)
	elevator_screen.modulate = Color(1.0, 0.3, 0.2)
	# Staff photo board (clue 4) on the lobby's north wall, facing south.
	_staff_board(Vector3(4.0, 1.55, 16.09))
	# Floor directory next to the elevators (clue 3)
	B.box(geo, Vector3(0.02, 1.1, 0.7), Vector3(0.11, 1.5, 17.25), m.dark_metal, false)
	var dir := B.text(geo, "HALVORSEN & PIKE\n\n15  Executive\n14  Claims\n13  Claims Archive · Security\n12  IT Services\n11  Underwriting\nL   Lobby", Vector3(0.13, 1.5, 17.25), 0.028, 90.0, Color(0.9, 0.9, 0.9), Hud.font_regular, 0.6, true)
	dir.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	B.prop(geo, "WetFloorSign_01", Vector3(5.5, 0.0, 22.6), 30.0, 1.0, true)
	# Reception desk with a company logo wall behind
	B.box(geo, Vector3(3.2, 1.08, 0.7), Vector3(11.0, 0.54, 21.6), m.wood)
	B.box(geo, Vector3(3.3, 0.04, 0.85), Vector3(11.0, 1.1, 21.55), m.white_laminate, false)
	# The receptionist's side: a work surface behind the counter with the monitor facing her chair.
	B.box(geo, Vector3(3.0, 0.035, 0.55), Vector3(11.0, 0.7325, 22.25), m.white_laminate, false)
	B.box(geo, Vector3(3.0, 0.7, 0.03), Vector3(11.0, 0.35, 22.0), m.wood, false)
	_monitor(Vector3(10.4, 0.75, 22.12), 0.0)
	_keyboard(Vector3(10.4, 0.75, 22.36), 180.0)
	_office_chair(Vector3(10.5, 0, 22.95), 0.0).rotation.y += 0.35
	var logo := B.text(geo, "HALVORSEN & PIKE", Vector3(11.0, 2.05, 23.88), 0.2, 180.0, Color(0.85, 0.85, 0.85), Hud.font_light)
	logo.modulate = Color(0.75, 0.75, 0.78)
	B.text(geo, "INSURANCE  ·  SINCE 1961", Vector3(11.0, 1.78, 23.88), 0.06, 180.0, Color(0.6, 0.6, 0.62), Hud.font_regular)
	B.prop(geo, "modern_arm_chair_01", Vector3(9.2, 0, 17.8), 150.0, 1.0, true)
	B.prop(geo, "modern_arm_chair_01", Vector3(12.8, 0, 17.8), 210.0, 1.0, true)
	# Lobby lights (always on: not motion-sensor lights), soft downlights
	for p in [Vector3(4, H - 0.05, 18.5), Vector3(4, H - 0.05, 22), Vector3(11, H - 0.05, 19.5)]:
		B.cylinder(geo, 0.08, 0.02, p, B.emissive(Color(1, 0.95, 0.85), 4.0))
		B.spot(self, p - Vector3(0, 0.05, 0), Color(1.0, 0.92, 0.8), 2.2, 5.0, 55.0, false)
	# (The reception's camera is CAM 01, placed with the CCTV feeds.)


func _staff_board(p: Vector3) -> void:
	var board := Node3D.new()
	geo.add_child(board)
	board.position = p
	B.box(board, Vector3(2.4, 1.46, 0.03), Vector3(0, -0.08, 0), B.color(Color(0.92, 0.92, 0.9), 0.7), false)
	B.text(board, "OUR PEOPLE  ·  FLOORS 11–15", Vector3(0, 0.55, 0.02), 0.06, 0.0, Color(0.15, 0.15, 0.2), Hud.font_bold)
	var people := [
		["Dana Whitlock", "Claims Lead", Color(0.55, 0.42, 0.38)], ["Nora Vale", "Claims Analyst", Color(0.42, 0.36, 0.32)],
		["Ravi Mehta", "Claims Analyst", Color(0.35, 0.28, 0.22)], ["Lena Ortiz", "Underwriting", Color(0.6, 0.47, 0.37)],
		["Tom Becker", "Security", Color(0.5, 0.4, 0.35)], ["Marcus Hale", "Night Security", Color(0.28, 0.21, 0.17)],
		["Priya Shah", "IT Services", Color(0.45, 0.34, 0.27)], ["E. Marsh", "IT Services", Color(0.55, 0.45, 0.4)],
		["Owen Clarke", "IT Services", Color(0.58, 0.47, 0.4)], ["Mia Novak", "Executive", Color(0.62, 0.5, 0.42)],
	]
	for i in people.size():
		var col := i % 5
		var row := i / 5
		var c := Vector3(-0.92 + col * 0.46, 0.18 - row * 0.55, 0.02)
		var tile := B.box(board, Vector3(0.3, 0.36, 0.004), c, B.color(Color(0.72, 0.76, 0.8), 0.6), false)
		# A portrait suggestion: head and shoulders in skin tone over a blue backdrop.
		B.cylinder(tile, 0.055, 0.004, Vector3(0, 0.04, 0.004), B.color(people[i][2], 0.6), false, 20).rotation.x = PI * 0.5
		B.box(tile, Vector3(0.2, 0.09, 0.004), Vector3(0, -0.1, 0.004), B.color(Color(0.18, 0.2, 0.25), 0.6), false)
		B.text(board, people[i][0], c + Vector3(0, -0.23, 0.005), 0.032, 0.0, Color(0.1, 0.1, 0.12), Hud.font_bold)
		B.text(board, people[i][1], c + Vector3(0, -0.27, 0.005), 0.024, 0.0, Color(0.3, 0.3, 0.35), Hud.font_regular)
		if people[i][0] == "E. Marsh":
			# The face is scratched out with a pen, hard.
			for k in 9:
				var s := B.box(tile, Vector3(0.24, 0.006, 0.002), Vector3(randf_range(-0.02, 0.02), 0.04 + randf_range(-0.07, 0.07), 0.008), B.color(Color(0.04, 0.04, 0.1), 0.6), false)
				s.rotation.z = randf_range(-0.9, 0.9)
	EvidenceSpot.create(self, "staff_board", p + Vector3(0, -0.37, 0.04), 3.5)


# ---------------------------------------------------------------- meeting rooms

func _meeting_rooms() -> void:
	# Glass front at z = 17 with three doors; solid walls between rooms.
	for i in 3:
		var x0 := 14.0 + i * 6.0
		var door_x := x0 + 3.0
		for seg in [[x0, door_x - 0.5], [door_x + 0.5, x0 + 6.0]]:
			var w: float = seg[1] - seg[0]
			B.glass(geo, Vector3(w, H, 0.03), Vector3((seg[0] + seg[1]) * 0.5, H * 0.5, 17.0), 0.0, m.glass, true)
			# Frosted band at eye level
			B.box(geo, Vector3(w, 0.35, 0.035), Vector3((seg[0] + seg[1]) * 0.5, 1.3, 17.0), m.frosted, false)
		B.box(geo, Vector3(0.05, H, 0.08), Vector3(x0, H * 0.5, 17.0), m.frame, false)
		B.box(geo, Vector3(1.0, 0.6, 0.08), Vector3(door_x, H - 0.3, 17.0), m.frame, false)
		# Table and chairs
		B.box(geo, Vector3(3.2, 0.04, 1.2), Vector3(x0 + 3.0, 0.74, 20.8), m.wood, true)
		B.box(geo, Vector3(0.1, 0.72, 0.6), Vector3(x0 + 3.0, 0.36, 20.8), m.dark_metal, false)
		for k in 6:
			var cx := x0 + 1.9 + (k % 3) * 1.1
			var cz := 19.8 if k < 3 else 21.8
			var ch := _office_chair(Vector3(cx, 0, cz), 180.0 if k < 3 else 0.0)   # seats toward the table
			ch.rotation.y += randf_range(-0.3, 0.3)
		B.box(geo, Vector3(1.6, 0.9, 0.04), Vector3(x0 + 3.0, 1.5, 23.88), m.black_plastic, false)
		# Room name on the corridor side of the glass, readable from the corridor.
		B.text(geo, ["CEDAR", "BIRCH", "WILLOW"][i], Vector3(door_x + 0.8, 1.9, 16.975), 0.05, 180.0, Color(0.85, 0.85, 0.85), Hud.font_bold)
		var l := B.omni(self, Vector3(x0 + 3.0, H - 0.3, 20.8), Color(0.95, 0.97, 1.0), 0.0, 6.0)
		l.name = "MeetingLight%d" % i
	B.wall(geo, Vector2(20, 17), Vector2(20, 24), 0, H, 0.12, m.plaster)
	B.wall(geo, Vector2(26, 17), Vector2(26, 24), 0, H, 0.12, m.plaster)
	B.wall(geo, Vector2(14, 16), Vector2(14, 24), 0, H, 0.15, m.plaster)
	B.wall(geo, Vector2(32, 17), Vector2(32, 24), 0, H, 0.15, m.plaster)
	B.prop(geo, "projector_screen", Vector3(29.0, 0.0, 23.25), 180.0, 1.0, true)


# ---------------------------------------------------------------- Dana, copier, closet

func _dana_copier_closet() -> void:
	# Dana's corner office: glass wall with a door.
	B.wall(geo, Vector2(34, 0), Vector2(34, 10), 0, H, 0.12, m.glass, [[7.0, 0.95, 0.0, 2.2]])
	B.box(geo, Vector3(0.14, 0.7, 0.95), Vector3(34, H - 0.35, 7.0), m.frame, false)
	dana_door = Door.create(self, Vector3(34, 0, 6.525), 0.95, 2.2, B.glass_mat(Color(0.7, 0.75, 0.8, 0.2)), -90.0, m.brushed)
	B.wall(geo, Vector2(34, 10), Vector2(40, 10), 0, H, 0.15, m.plaster)
	B.prop(geo, "metal_office_desk", Vector3(37.4, 0, 4.0), 90.0, 1.0, true)
	B.prop(geo, "modern_arm_chair_01", Vector3(38.6, 0, 4.0), 270.0, 1.0, true)
	B.prop(geo, "hanging_picture_frame_01", Vector3(37.0, 1.6, 9.9), 180.0, 1.0, false)
	B.omni(self, Vector3(37, 2.3, 5), Color(1.0, 0.85, 0.65), 0.25, 5.0)
	var tray := B.box(geo, Vector3(0.32, 0.05, 0.25), Vector3(36.9, 0.82, 4.0), m.dark_metal, false)
	B.text(tray, "IN", Vector3(0, 0.03, 0.13), 0.03, 0.0, Color(0.8, 0.8, 0.8), Hud.font_bold)
	interact.dana_tray = Interactable.create(self, Vector3(0.5, 0.3, 0.5), Vector3(36.9, 0.9, 4.0), "Leave the report")
	interact.dana_tray.enabled = false

	# Copier room x 34..40, z 10..17
	B.slab(geo, 34.05, 10.05, 39.95, 16.95, 0.01, 0.01, m.tiles, "hard")
	B.wall(geo, Vector2(34, 10), Vector2(34, 17), 0, H, 0.15, m.plaster, [[3.5, 1.0, 0.0, 2.2]])
	B.wall(geo, Vector2(34, 17), Vector2(40, 17), 0, H, 0.15, m.plaster)
	var copier_door := Door.create(self, Vector3(34, 0, 13.0), 1.0, 2.2, m.door, -90.0, m.brushed)
	copier_door.set_open_instant(true, 95.0)
	B.prop(geo, "mounted_fluorescent_lights", Vector3(37.0, H - 0.02, 13.5), 0.0, 1.0, false)
	var cl := B.omni(self, Vector3(37.0, H - 0.3, 13.5), Color(0.92, 0.96, 1.0), 1.0, 6.0, true)
	cl.name = "CopierLight"
	# The printer: a big office multifunction printer.
	var pr := Node3D.new()
	geo.add_child(pr)
	pr.position = Vector3(39.35, 0, 13.5)
	pr.rotation_degrees.y = -90
	B.box(pr, Vector3(0.62, 0.65, 0.62), Vector3(0, 0.325, 0), B.color(Color(0.84, 0.84, 0.83), 0.45))
	B.box(pr, Vector3(0.64, 0.38, 0.6), Vector3(0, 0.84, 0), B.color(Color(0.9, 0.9, 0.89), 0.45))
	B.box(pr, Vector3(0.6, 0.06, 0.55), Vector3(0, 1.06, -0.02), B.color(Color(0.3, 0.3, 0.32), 0.5))
	B.box(pr, Vector3(0.18, 0.08, 0.004), Vector3(0.18, 1.0, 0.3), B.emissive(Color(0.4, 0.7, 1.0), 1.0), false)
	printer_tray = B.box(pr, Vector3(0.5, 0.12, 0.02), Vector3(0, 0.3, 0.31), B.color(Color(0.75, 0.75, 0.74), 0.5), false)
	printer_out = Node3D.new()
	pr.add_child(printer_out)
	printer_out.position = Vector3(0, 0.67, 0.05)
	interact.printer = Interactable.create(self, Vector3(0.7, 0.4, 0.7), Vector3(39.35, 0.85, 13.5), "Check the printer")
	interact.printer.enabled = false
	B.box(geo, Vector3(1.6, 0.9, 0.6), Vector3(36.0, 0.45, 16.6), m.white_laminate)
	B.prop(geo, "industrial_pastic_container", Vector3(35.0, 0, 10.6), 0.0, 1.0, true)
	B.prop(geo, "clipboard", Vector3(36.3, 0.9, 16.6), 20.0, 1.0, false)

	# Supply closet x 32..40, z 17..24 (door from the open plan at x = 33)
	B.slab(geo, 32.05, 17.05, 39.95, 23.95, 0.01, 0.01, m.concrete_floor, "concrete")
	B.wall(geo, Vector2(32, 17), Vector2(34, 17), 0, H, 0.15, m.plaster, [[1.0, 0.9, 0.0, 2.2]])
	var closet_door := Door.create(self, Vector3(32.55, 0, 17.0), 0.9, 2.2, m.door, 0.0, m.brushed)
	closet_door.name = "ClosetDoor"
	for i in 3:
		B.prop(geo, "steel_frame_shelves_01", Vector3(35.0 + i * 1.6, 0, 23.4), 0.0, 0.1, true)
	for i in 5:
		B.prop(geo, "cardboard_box_01", Vector3(38.5 + randf_range(-0.6, 0.6), 0.0 + (i % 2) * 0.0, 19.0 + i * 0.6), randf() * 360.0, 1.0, true)
	paper_ream = Node3D.new()
	geo.add_child(paper_ream)
	paper_ream.position = Vector3(35.0, 0.95, 23.3)
	B.box(paper_ream, Vector3(0.3, 0.06, 0.21), Vector3(0, 0.03, 0), B.color(Color(0.95, 0.95, 0.95), 0.8), false)
	B.box(paper_ream, Vector3(0.302, 0.02, 0.212), Vector3(0, 0.03, 0), B.color(Color(0.2, 0.45, 0.85), 0.6), false)
	B.box(paper_ream, Vector3(0.3, 0.06, 0.21), Vector3(0.02, 0.09, 0.01), B.color(Color(0.95, 0.95, 0.95), 0.8), false)
	interact.paper = Interactable.create(self, Vector3(0.5, 0.3, 0.4), paper_ream.position + Vector3(0, 0.08, 0), "Take paper")
	interact.paper.enabled = false
	var cbl := B.omni(self, Vector3(36, H - 0.3, 20.5), Color(1.0, 0.95, 0.85), 0.0, 6.0, true)
	cbl.name = "ClosetLight"
	B.box(geo, Vector3(0.1, 0.1, 0.05), Vector3(32.2, 1.3, 16.9), m.white_laminate, false)
	interact.closet_switch = Interactable.create(self, Vector3(0.2, 0.2, 0.2), Vector3(32.2, 1.3, 17.05), "Light switch")


# ---------------------------------------------------------------- fire stairs

func _stairwell() -> void:
	# Shaft from floor 13 to just above 14: x 0..6, z 0..8
	var y0 := F13 - 0.3
	var y1 := H + 1.6
	B.wall(geo, Vector2(0, 8), Vector2(6, 8), y0, y1 - y0, 0.2, m.concrete_wall)
	B.wall(geo, Vector2(0, 0), Vector2(0, 8), y0, y1 - y0, 0.2, m.concrete_wall)
	B.wall(geo, Vector2(0, 0), Vector2(6, 0), y0, y1 - y0, 0.2, m.concrete_wall)
	# The door wall, in two storeys: B.wall can't cut two openings stacked at the same place
	# along one wall (each fills the other's doorway with the wall below or above it).
	var ys := -0.7
	B.wall(geo, Vector2(6, 0), Vector2(6, 8), y0, ys - y0, 0.2, m.concrete_wall, [[5.5, 1.0, -y0 + F13, -y0 + F13 + 2.2]])
	B.wall(geo, Vector2(6, 0), Vector2(6, 8), ys, y1 - ys, 0.2, m.concrete_wall, [[5.5, 1.0, -ys, -ys + 2.2]])
	# Remove the carpet from inside the shaft area by covering it with concrete landings.
	# Upper landing at y = 0: x 4.3..5.85, z 0.15..7.85
	B.slab(geo, 4.3, 0.1, 5.9, 7.9, 0.02, 0.32, m.concrete_floor, "concrete")
	# Lower landing (floor 13)
	B.slab(geo, 4.3, 0.1, 5.9, 7.9, F13, 0.3, m.concrete_floor, "concrete")
	# Mid landing at F13 / 2: x 0.15..1.3, z 0.15..2.9
	var ym := F13 * 0.5
	B.slab(geo, 0.1, 0.1, 1.3, 2.95, ym, 0.25, m.concrete_floor, "concrete")
	# Flights: 1 (z 0.15..1.45) from x 4.3 down to 1.3; 2 (z 1.6..2.9) from 1.3 down to 4.3
	_flight(Vector3(4.3, 0.0, 0.8), Vector3(1.3, ym, 0.8), 1.25)
	_flight(Vector3(1.3, ym, 2.25), Vector3(4.3, F13, 2.25), 1.25)
	# The stairwell keeps going down into the dark, and up to 15 behind a locked gate.
	_flight(Vector3(4.3, F13, 6.95), Vector3(1.3, F13 - 1.8, 6.95), 1.2, false)
	_flight(Vector3(4.3, 0.0, 6.95), Vector3(1.3, 1.8, 6.95), 1.2, true)
	B.slab(geo, 0.1, 3.0, 4.3, 7.9, F13 - 0.0, 0.25, m.concrete_floor, "concrete").visible = false
	B.blocker(geo, Vector3(0.1, 2.2, 1.3), Vector3(4.25, 1.1, 6.95))
	B.blocker(geo, Vector3(0.1, 2.2, 1.3), Vector3(4.25, F13 + 1.1, 6.95))
	# Gates
	for y in [0.0, F13]:
		var gate := B.box(geo, Vector3(0.04, 1.05, 1.25), Vector3(4.25, y + 0.55, 6.95), m.dark_metal, false)
		for k in 8:
			B.box(gate, Vector3(0.05, 1.0, 0.015), Vector3(0, 0, -0.55 + k * 0.157), m.dark_metal, false)
		B.text(geo, "NO RE-ENTRY ABOVE 14 AFTER 9 PM" if y == 0.0 else "LOWER FLOORS: NO ACCESS", Vector3(4.28, y + 1.25, 6.95), 0.035, 90.0, Color(0.9, 0.85, 0.2), Hud.font_bold)
	# Railings around the open well
	B.box(geo, Vector3(0.04, 0.04, 4.9), Vector3(4.3, 0.98, 5.4), m.dark_metal, false)
	B.blocker(geo, Vector3(0.06, 1.2, 6.4), Vector3(4.3, 0.6, 4.7))
	B.box(geo, Vector3(0.04, 0.04, 4.9), Vector3(4.3, F13 + 0.98, 5.4), m.dark_metal, false)
	B.blocker(geo, Vector3(0.06, 1.2, 4.95), Vector3(4.3, F13 + 0.6, 5.425))
	B.blocker(geo, Vector3(0.06, 2.2, 1.45), Vector3(4.3, F13 + 1.1, 0.825))
	B.box(geo, Vector3(3.0, 0.04, 0.04), Vector3(2.8, ym + 0.98, 1.52), m.dark_metal, false)
	# ...and a solid one between the two flights: without it she can step off the upper
	# flight's open side and drop three metres onto the lower one.
	B.blocker(geo, Vector3(3.0, 1.2 - F13, 0.06), Vector3(2.8, (F13 + 1.2) * 0.5, 1.52))
	# ...and one along the open side of the lower flight and the half-landing, over the well:
	# without it she could step off the landing and drop to the 13th-floor level.
	var rz := 2.94
	B.blocker(geo, Vector3(4.2, ym + 1.2 - F13, 0.06), Vector3(2.2, (F13 + ym + 1.2) * 0.5, rz))
	B.box(geo, Vector3(1.2, 0.04, 0.04), Vector3(0.7, ym + 0.98, rz), m.dark_metal, false)
	B.box(geo, Vector3(1.2, 0.025, 0.025), Vector3(0.7, ym + 0.5, rz), m.dark_metal, false)
	var fl_len := Vector2(3.0, F13 - ym).length()
	var fl_ang := atan2(F13 - ym, 3.0)
	for ry in [0.98, 0.5]:
		var fr := B.box(geo, Vector3(fl_len, 0.04 if ry > 0.9 else 0.025, 0.04 if ry > 0.9 else 0.025), Vector3(2.8, (ym + F13) * 0.5 + ry, rz), m.dark_metal, false)
		fr.rotation.z = fl_ang
	for px in [0.15, 1.3, 2.3, 3.3, 4.25]:
		var py: float = ym if px <= 1.3 else ym + (F13 - ym) * (px - 1.3) / 3.0
		B.box(geo, Vector3(0.035, 1.0, 0.035), Vector3(px, py + 0.5, rz), m.dark_metal, false)
	# Ceiling over the top
	B.slab(geo, 0, 0, 6, 8, y1 + 0.3, 0.3, m.concrete_wall)
	# Floor numbers painted on the wall, exit signs, lights
	B.text(geo, "14", Vector3(5.88, 1.7, 3.0), 0.5, -90.0, Color(0.85, 0.85, 0.8), Hud.font_bold)
	B.text(geo, "13", Vector3(5.88, F13 + 1.7, 3.0), 0.5, -90.0, Color(0.85, 0.85, 0.8), Hud.font_bold)
	for y in [0.0, F13]:
		var es := B.box(geo, Vector3(0.05, 0.15, 0.35), Vector3(5.85, y + 2.45, 5.5), m.exit_sign, false)
		B.text(es, "EXIT", Vector3(-0.03, 0, 0), 0.08, -90.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
		B.omni(self, Vector3(5.6, y + 2.4, 5.5), Color(0.2, 1.0, 0.45), 0.35, 2.0, true)   # shadowed: not through the door
		B.prop(geo, "mounted_fluorescent_lights", Vector3(5.0, y + 2.85, 2.5), 90.0, 1.0, false)
		var l := B.omni(self, Vector3(5.0, y + 2.5, 2.5), Color(0.85, 0.95, 0.9), 0.55, 5.0, true)
		l.name = "StairLight14" if y == 0.0 else "StairLight13"
	# A caged bulkhead on the wall of the half-landing.
	B.box(geo, Vector3(0.09, 0.16, 0.3), Vector3(0.05, ym + 2.3, 1.5), m.dark_metal, false)
	B.box(geo, Vector3(0.02, 0.11, 0.24), Vector3(0.1, ym + 2.3, 1.5), B.emissive(Color(0.85, 0.95, 0.9), 2.0), false)
	B.omni(self, Vector3(0.35, ym + 2.3, 1.5), Color(0.85, 0.95, 0.9), 0.3, 4.0)
	# Doors (heavy fire doors)
	stair_door_14 = Door.create(self, Vector3(6, 0, 6.0), 1.0, 2.2, m.fire_door, 90.0, m.brushed)
	stair_door_14.open_sound = "door_open"
	stair_door_14.close_sound = "metal_slam_01"
	stair_door_13 = Door.create(self, Vector3(6, F13, 6.0), 1.0, 2.2, m.fire_door, 90.0, m.brushed)
	stair_door_13.open_sound = "door_open"
	stair_door_13.close_sound = "metal_slam_01"
	B.text(geo, "FIRE STAIRS", Vector3(6.12, 2.35, 5.5), 0.06, 90.0, Color(0.9, 0.9, 0.9), Hud.font_bold)
	var es14 := B.box(geo, Vector3(0.05, 0.15, 0.35), Vector3(6.15, 2.55, 5.5), m.exit_sign, false)
	B.text(es14, "EXIT", Vector3(0.03, 0, 0), 0.08, 90.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	B.prop(geo, "security_camera_01", Vector3(5.6, 2.9, 7.6), 225.0, 1.0, false)


## One flight of stairs with visible steps and an invisible ramp to walk on.
func _flight(top: Vector3, bottom: Vector3, width: float, collide := true) -> void:
	var run := bottom.x - top.x
	var rise := bottom.y - top.y
	var steps := int(round(abs(rise) / 0.17))
	var dx := run / steps
	var dy := rise / steps
	for i in steps:
		var x := top.x + dx * (i + 0.5)
		var ytop := top.y + dy * (i + 1) if rise < 0 else top.y + dy * (i + 1)
		var h := 0.17
		B.box(geo, Vector3(abs(dx) + 0.02, h, width), Vector3(x, ytop - h * 0.5 + (0.0 if rise < 0 else 0.0), top.z), m.concrete_floor, false)
	# Underside
	var length := Vector2(run, rise).length()
	var under := B.box(geo, Vector3(length, 0.18, width), Vector3((top.x + bottom.x) * 0.5, (top.y + bottom.y) * 0.5 - 0.2, top.z), m.concrete_wall, false)
	under.rotation.z = atan2(rise, run)
	if collide:
		# Its top runs 2.5 cm above the line of the step edges: flush with the 14th-floor landing
		# (whose concrete sits 2 cm up). An inch lower, that landing's edge caught her at the top.
		var ramp := B.blocker(geo, Vector3(length, 0.1, width), Vector3((top.x + bottom.x) * 0.5, (top.y + bottom.y) * 0.5 - 0.025, top.z), "concrete")
		ramp.rotation.z = atan2(rise, run)
	# Handrail
	var rail := B.box(geo, Vector3(length, 0.04, 0.04), Vector3((top.x + bottom.x) * 0.5, (top.y + bottom.y) * 0.5 + 0.9, top.z - width * 0.5 + 0.03), m.dark_metal, false)
	rail.rotation.z = atan2(rise, run)


# ---------------------------------------------------------------- floor 13: security

func _floor_13() -> void:
	var y := F13
	B.slab(geo, 6, 0, 15, 8, y, 0.3, B.mat("dirty_carpet", 0.45, Color(0.42, 0.42, 0.44)), "carpet")
	B.slab(geo, 6, 0, 15, 8, y + H + 0.3, 0.3, m.ceiling)
	B.wall(geo, Vector2(15, 0), Vector2(15, 8), y, H, 0.2, m.plaster, [[4.0, 1.0, 0.0, 2.2]])
	B.wall(geo, Vector2(6, 8), Vector2(15, 8), y, H, 0.2, m.plaster)
	_window_run_y(Vector2(6, 0), Vector2(15, 0), y)
	var archive := Door.create(self, Vector3(15, y, 3.5), 1.0, 2.2, m.door, -90.0, m.brushed)
	archive.locked = true
	archive.locked_message = "Claims Archive. Locked."
	B.text(geo, "CLAIMS ARCHIVE", Vector3(14.88, y + 2.35, 4.0), 0.06, -90.0, Color(0.2, 0.2, 0.2), Hud.font_bold)
	# Security desk with the CCTV wall behind it
	B.prop(geo, "metal_office_desk", Vector3(10.5, y, 6.2), 0.0, 1.0, true)
	var gchair := _office_chair(Vector3(10.5, y, 5.2), 180.0)
	gchair.rotation.y += 0.4
	# Marcus's jacket hung on the chair
	var jacket := B.box(gchair, Vector3(0.5, 0.55, 0.08), Vector3(0, 0.82, 0.31), B.color(Color(0.08, 0.09, 0.14), 0.85), false)
	jacket.rotation.x = deg_to_rad(-6)
	B.box(jacket, Vector3(0.12, 0.05, 0.005), Vector3(0.12, 0.15, -0.045), B.color(Color(0.75, 0.65, 0.2), 0.4, 0.8), false)
	B.text(jacket, "SECURITY", Vector3(0, 0.05, 0.045), 0.04, 180.0, Color(0.85, 0.85, 0.85), Hud.font_bold)
	# Warm coffee, still steaming
	var cup := _mug(Vector3(11.3, y + 0.79, 6.0), Color(0.9, 0.9, 0.88))
	coffee_steam = GPUParticles3D.new()
	coffee_steam.amount = 24
	coffee_steam.lifetime = 2.2
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 8.0
	pm.initial_velocity_min = 0.04
	pm.initial_velocity_max = 0.08
	pm.gravity = Vector3(0, 0.02, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.4
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.add_point(0.2, Color(1, 1, 1, 0.12))
	grad.set_color(grad.get_point_count() - 1, Color(1, 1, 1, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	coffee_steam.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.05, 0.05)
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = _soft_dot()
	qm.material = sm
	coffee_steam.draw_pass_1 = qm
	cup.add_child(coffee_steam)
	coffee_steam.position = Vector3(0, 0.06, 0)
	# Guard's monitor with the email (clue 5)
	var gm := _monitor(Vector3(10.0, y + 0.79, 6.45), 180.0)
	guard_screen = gm.get_node("Screen")
	var em := StandardMaterial3D.new()
	em.albedo_color = Color(0, 0, 0)
	em.emission_enabled = true
	em.emission = Color(0.95, 0.96, 1.0)
	em.emission_energy_multiplier = 0.9
	guard_screen.material_override = em
	var et := B.text(gm, "From: Facilities <it-admin@halvorsenpike.com>\nTo: Marcus Hale\nSubject: Tonight\n\nMarcus,\nYour shift tonight is canceled.\nNo cover needed. Go home.\n— Facilities", Vector3(0, 0.37, -0.012), 0.0145, 180.0, Color(0.1, 0.1, 0.15), Hud.font_regular, 0.5)
	et.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	EvidenceSpot.create(self, "shift_email", Vector3(10.0, y + 0.79 + 0.37, 6.44), 1.8)
	# CCTV wall: 2 rows of 3 monitors on the wall behind the desk
	_cctv(Vector3(10.5, y, 7.85))
	# Lights: one fluorescent, buzzing; a desk lamp
	B.prop(geo, "mounted_fluorescent_lights", Vector3(10.5, y + H - 0.02, 3.5), 0.0, 1.0, false)
	var fl := B.omni(self, Vector3(10.5, y + H - 0.4, 3.5), Color(0.85, 0.95, 1.0), 0.7, 7.0, true)
	fl.name = "SecurityLight"
	B.omni(self, Vector3(11.6, y + 1.2, 6.0), Color(1.0, 0.8, 0.55), 0.3, 2.5)
	# Lights in the room
	interact.cctv4 = Interactable.create(self, Vector3(0.85, 0.6, 0.2), Vector3(9.55, y + 1.42, 7.7), "Look closer at CAM 04")
	interact.cctv4.enabled = false


func _window_run_y(a: Vector2, b: Vector2, y: float) -> void:
	var length := (b - a).length()
	var count := int(round(length / 1.7))
	var w := length / count
	for i in count:
		var cx := a.x + w * (i + 0.5)
		B.glass(geo, Vector3(w - 0.06, H, 0.03), Vector3(cx, y + H * 0.5, a.y), 0.0, m.rain_glass)
		B.box(geo, Vector3(0.07, H, 0.14), Vector3(a.x + w * i, y + H * 0.5, a.y), m.frame, false)


func _soft_dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	return t


func _cctv(base: Vector3) -> void:
	var feeds := [
		["CAM 01  14F LOBBY", Vector3(7.6, 2.6, 23.5), Vector3(2.0, 1.0, 18.5)],
		["CAM 02  14F OPEN PLAN W", Vector3(6.4, 2.75, 16.6), Vector3(14.0, 0.8, 6.0)],
		["CAM 03  14F KITCHEN", Vector3(5.7, 2.7, 15.6), Vector3(2.0, 0.8, 10.5)],
		["CAM 04  14F OPEN PLAN C", Vector3(23.8, 2.75, 9.0), NORA_DESK + Vector3(0, -0.3, 0)],
		["CAM 05  STAIRS 14", Vector3(5.6, 2.8, 7.6), Vector3(3.0, 0.0, 1.0)],
		["CAM 06  LOBBY", Vector3(-102.0, 4.2, 77.0), Vector3(-112.0, 0.5, 70.0)],
	]
	cctv_mat_static = B.shader_mat("res://shaders/cctv.gdshader", {"static_amount": 1.0})
	B.box(geo, Vector3(2.95, 1.4, 0.1), base + Vector3(0, 1.75, 0.02), m.dark_metal, false)
	for i in feeds.size():
		var vp := SubViewport.new()
		vp.size = Vector2i(320, 240)
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.msaa_3d = Viewport.MSAA_DISABLED
		vp.positional_shadow_atlas_size = 0
		add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 78.0
		cam.cull_mask = 1 | 2
		vp.add_child(cam)
		cam.position = feeds[i][1]
		cam.look_at_from_position(feeds[i][1], feeds[i][2], Vector3.UP)
		var ca := CameraAttributesPractical.new()
		ca.exposure_multiplier = 3.0
		cam.attributes = ca
		cctv_cams.append(cam)
		cctv_vps.append(vp)
		var col := i % 3
		var row := i / 3
		var p := base + Vector3(-0.95 + col * 0.95, 2.08 - row * 0.66, -0.05)
		B.box(geo, Vector3(0.9, 0.62, 0.08), p + Vector3(0, 0, 0.03), m.black_plastic, false)
		var scr := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.84, 0.56)
		scr.mesh = q
		scr.material_override = B.shader_mat("res://shaders/cctv.gdshader", {"feed": vp.get_texture(), "static_amount": 0.0, "seed": float(i)})
		geo.add_child(scr)
		scr.position = p - Vector3(0, 0, 0.015)
		scr.rotation_degrees.y = 180.0
		cctv_screens.append(scr)
		var lbl := B.text(geo, feeds[i][0], p + Vector3(0.39, 0.25, -0.02), 0.022, 180.0, Color(1, 1, 1, 0.85), Hud.font_bold, 0.0, true)
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# The physical cameras on floor 14 (so the player notices them before seeing the feeds)
	for i in 4:
		# look_at turns -Z toward the target; the camera's lens is its +Z, so turn it round after.
		var cam := B.prop(geo, "security_camera_01", feeds[i][1], 0.0, 1.0, false)
		cam.look_at(feeds[i][2], Vector3.UP)
		cam.rotate_object_local(Vector3.UP, PI)


func set_cctv_active(on: bool) -> void:
	for vp in cctv_vps:
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


# ---------------------------------------------------------------- elevator cars

func _cars() -> void:
	cars["14"] = _car(CAR14, "14")
	cars["12"] = _car(CAR12, "12")
	cars["L"] = _car(CARL, "L")


## An elevator car whose door centre (on the floor) is at `o`; the car extends to -x.
func _car(o: Vector3, label: String) -> Dictionary:
	var c := {}
	var n := Node3D.new()
	geo.add_child(n)
	n.position = o
	c.node = n
	var wall := B.color(Color(0.55, 0.56, 0.57), 0.28, 0.9)
	var floor_m := B.mat("marble_tiles", 0.6, Color(0.35, 0.33, 0.32))
	B.slab(n, -2.05, -1.0, -0.05, 1.0, 0.0, 0.2, floor_m, "hard")
	B.slab(n, -2.05, -1.0, -0.05, 1.0, 2.5, 0.1, B.color(Color(0.85, 0.85, 0.85), 0.5))
	B.box(n, Vector3(0.05, 2.5, 2.0), Vector3(-2.075, 1.25, 0), wall)
	B.box(n, Vector3(2.0, 2.5, 0.05), Vector3(-1.05, 1.25, -1.025), wall)
	B.box(n, Vector3(2.0, 2.5, 0.05), Vector3(-1.05, 1.25, 1.025), wall)
	# Front wall with the door opening (1.0 wide)
	B.box(n, Vector3(0.08, 2.5, 0.5), Vector3(-0.08, 1.25, -0.75), wall)
	B.box(n, Vector3(0.08, 2.5, 0.5), Vector3(-0.08, 1.25, 0.75), wall)
	B.box(n, Vector3(0.08, 0.35, 1.0), Vector3(-0.08, 2.33, 0), wall)
	# Mirror on the back wall, handrail
	B.box(n, Vector3(0.01, 1.2, 1.6), Vector3(-2.045, 1.45, 0), B.color(Color(0.9, 0.9, 0.92), 0.02, 1.0), false)
	B.box(n, Vector3(0.04, 0.04, 1.8), Vector3(-2.0, 0.95, 0), m.brushed, false)
	# Ceiling light panel
	B.box(n, Vector3(1.4, 0.02, 1.4), Vector3(-1.05, 2.49, 0), B.emissive(Color(1.0, 0.96, 0.9), 2.5), false)
	var light := B.omni(n, Vector3(-1.05, 2.2, 0), Color(1.0, 0.95, 0.88), 1.0, 4.0, true)
	c.light = light
	# Sliding doors (two panels)
	var dl := B.box(n, Vector3(0.04, 2.15, 0.52), Vector3(-0.02, 1.075, -0.26), m.brushed)
	var dr := B.box(n, Vector3(0.04, 2.15, 0.52), Vector3(-0.02, 1.075, 0.26), m.brushed)
	c.doors = [dl, dr]
	# Button panel inside, right of the door
	var panel := B.box(n, Vector3(0.02, 0.55, 0.22), Vector3(-0.135, 1.25, 0.72), m.brushed, false)
	for i in 6:
		var lbl: String = ["15", "14", "13", "12", "11", "L"][i]
		B.cylinder(panel, 0.018, 0.006, Vector3(-0.012, 0.2 - i * 0.075, -0.04), B.emissive(Color(1, 0.95, 0.8), 0.3), false, 16).rotation.z = PI * 0.5
		B.text(panel, lbl, Vector3(-0.013, 0.2 - i * 0.075, 0.04), 0.03, -90.0, Color(0.15, 0.15, 0.15), Hud.font_bold)
	var bopen := B.text(panel, "◀ ▶    ▶ ◀", Vector3(-0.013, -0.25, 0.0), 0.022, -90.0, Color(0.15, 0.15, 0.15), Hud.font_bold)
	bopen.name = "OpenClose"
	c.button = Interactable.create(n, Vector3(0.3, 0.6, 0.35), Vector3(-0.2, 1.25, 0.72), "Press the L button")
	c.button.enabled = false
	# Floor display above the door, inside
	var disp := B.box(n, Vector3(0.02, 0.14, 0.3), Vector3(-0.13, 2.32, 0), m.black_plastic, false)
	c.display = B.text(n, label, Vector3(-0.142, 2.32, 0), 0.09, -90.0, Color(1.0, 0.55, 0.15), Hud.font_bold, 0.0, true)
	B.blocker(n, Vector3(0.1, 2.5, 2.0), Vector3(-2.1, 1.25, 0))
	return c


## Slide a car's doors open (true) or closed over `time`.
func car_doors(car: Dictionary, open: bool, time := 1.6) -> void:
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(car.doors[0], "position:z", -0.76 if open else -0.26, time)
	tw.tween_property(car.doors[1], "position:z", 0.76 if open else 0.26, time)
	Audio.play_at("elevator_door", car.node.global_position, -6.0)
	await tw.finished


# ---------------------------------------------------------------- floor 12 (the corridor)

func _floor_12() -> void:
	var o := CAR12
	# Corridor from the car door east, 22 m long, 2.4 m wide.
	var x0 := o.x
	var x1 := o.x + 22.5
	var z0 := o.z - 1.2
	var z1 := o.z + 1.2
	B.slab(geo, x0, z0, x1, z1, 0.0, 0.3, B.mat("dirty_carpet", 0.45, Color(0.35, 0.36, 0.4)), "carpet")
	B.slab(geo, x0, z0, x1, z1, 2.7 + 0.3, 0.3, m.ceiling)
	var doors := []
	for i in 5:
		doors.append([3.5 + i * 4.0, 1.0, 0.0, 2.2])
	B.wall(geo, Vector2(x0, z0), Vector2(x1, z0), 0, 2.7, 0.15, m.plaster_dark, doors)
	B.wall(geo, Vector2(x0, z1), Vector2(x1, z1), 0, 2.7, 0.15, m.plaster_dark, doors.slice(0, 3))
	B.wall(geo, Vector2(x1, z0), Vector2(x1, z1), 0, 2.7, 0.15, m.plaster_dark)
	B.wall(geo, Vector2(x0, z0), Vector2(x0, o.z - 0.5), 0, 2.7, 0.15, m.plaster_dark)
	B.wall(geo, Vector2(x0, o.z + 0.5), Vector2(x0, z1), 0, 2.7, 0.15, m.plaster_dark)
	for i in 5:
		var d := Door.create(self, Vector3(x0 + 3.0 + i * 4.0, 0, z0), 1.0, 2.2, m.door, 0.0, m.brushed)
		d.locked = true
		d.locked_message = "Locked."
	for i in 3:
		var d := Door.create(self, Vector3(x0 + 3.0 + i * 4.0, 0, z1), 1.0, 2.2, m.door, 0.0, m.brushed)
		d.locked = true
		d.locked_message = "Locked."
	B.text(geo, "IT SERVICES", Vector3(x0 + 1.2, 1.9, z0 + 0.09), 0.09, 0.0, Color(0.75, 0.75, 0.78), Hud.font_bold)
	B.text(geo, "Help Desk  ·  Ext. 4400", Vector3(x0 + 1.2, 1.75, z0 + 0.09), 0.04, 0.0, Color(0.6, 0.6, 0.62), Hud.font_regular)
	# The one light at the far end, on.
	B.box(geo, Vector3(0.6, 0.02, 0.6), Vector3(x1 - 1.5, 2.69, o.z), B.emissive(Color(0.9, 0.95, 1.0), 3.5), false)
	var l := B.spot(self, Vector3(x1 - 1.5, 2.6, o.z), Color(0.88, 0.94, 1.0), 4.0, 4.0, 50.0, true)
	l.name = "Corridor12Light"
	for i in 4:
		B.box(geo, Vector3(0.6, 0.02, 0.6), Vector3(x0 + 3.0 + i * 4.5, 2.69, o.z), B.color(Color(0.5, 0.5, 0.5), 0.5), false)
	# Exit sign glow near the car
	var es := B.box(geo, Vector3(0.35, 0.15, 0.05), Vector3(x0 + 0.8, 2.45, z1 - 0.1), m.exit_sign, false)
	B.text(es, "EXIT", Vector3(0, 0, -0.03), 0.08, 180.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	B.omni(self, Vector3(x0 + 0.8, 2.3, z1 - 0.4), Color(0.2, 1.0, 0.45), 0.06, 2.0)


# ---------------------------------------------------------------- ground lobby

func _ground_lobby() -> void:
	var o := CARL
	var x0 := o.x
	var x1 := o.x + 21.0
	var z0 := o.z - 8.0
	var z1 := o.z + 8.0
	var hh := 5.0
	B.slab(geo, x0, z0, x1, z1, 0.0, 0.3, B.mat("marble_01", 0.42, Color(0.86, 0.84, 0.8), 0.32), "hard")
	B.slab(geo, x0, z0, x1, z1, hh + 0.3, 0.3, B.mat("white_plaster_02", 0.3, Color(0.8, 0.8, 0.8)))
	B.wall(geo, Vector2(x0, z0), Vector2(x0, o.z - 0.5), 0, hh, 0.2, m.plaster)
	B.wall(geo, Vector2(x0, o.z + 0.5), Vector2(x0, z1), 0, hh, 0.2, m.plaster)
	B.box(geo, Vector3(0.2, hh - 2.5, 1.0), Vector3(x0, 2.5 + (hh - 2.5) * 0.5, o.z), m.plaster)
	var panel_m := B.mat("oak_wood_planks", 0.45, Color(0.55, 0.45, 0.36), 0.8)
	B.wall(geo, Vector2(x0, z0), Vector2(x1, z0), 0, hh, 0.2, panel_m)
	B.wall(geo, Vector2(x0, z1), Vector2(x1, z1), 0, hh, 0.2, panel_m)
	# Storefront glass at x1 with the revolving door in the middle
	for i in 8:
		var zc := z0 + 1.0 + i * 2.0
		if abs(zc - o.z) < 1.8:
			continue
		B.glass(geo, Vector3(0.04, hh, 1.95), Vector3(x1, hh * 0.5, zc), 0.0, m.rain_glass)
		B.box(geo, Vector3(0.12, hh, 0.08), Vector3(x1, hh * 0.5, zc - 1.0), m.frame, false)
	B.box(geo, Vector3(0.4, hh - 2.6, 3.6), Vector3(x1, 2.6 + (hh - 2.6) * 0.5, o.z), m.frame)
	# Revolving door drum
	var drum := Node3D.new()
	geo.add_child(drum)
	drum.position = Vector3(x1, 0, o.z)
	B.cylinder(drum, 1.5, 0.1, Vector3(0, 2.55, 0), m.frame, false, 32)
	for k in 4:
		var wing := B.box(drum, Vector3(1.4, 2.2, 0.03), Vector3(0, 1.15, 0), m.glass, false)
		wing.rotation.y = k * PI * 0.5 + PI * 0.25
		wing.position = Vector3(cos(-wing.rotation.y), 0, sin(-wing.rotation.y)) * 0.7 + Vector3(0, 1.15, 0)
	B.blocker(geo, Vector3(1.0, 2.5, 3.2), Vector3(x1 + 0.3, 1.25, o.z))
	interact.revolving = Interactable.create(self, Vector3(0.6, 2.2, 2.4), Vector3(x1 - 0.9, 1.1, o.z), "Go outside")
	interact.revolving.enabled = false
	revolving_pos = Vector3(x1 - 1.0, 0, o.z)
	# Security desk, unmanned tonight: a walnut front in vertical slats, a stone top, a lower work
	# surface behind with the CCTV monitors still glowing, a lamp left on, the guard's chair pushed back.
	var dx := x0 + 12.0
	var dz := o.z + 5.0
	var walnut := B.mat("wood_table_001", 0.7, Color(0.42, 0.28, 0.2), 0.8)
	B.box(geo, Vector3(0.9, 1.08, 4.0), Vector3(dx, 0.54, dz), walnut)
	for k in 26:
		B.box(geo, Vector3(0.03, 1.0, 0.07), Vector3(dx - 0.465, 0.52, dz - 1.9 + k * 0.152), walnut, false)
	B.box(geo, Vector3(0.9, 0.06, 4.0), Vector3(dx, 0.03, dz), B.color(Color(0.03, 0.03, 0.03), 0.5), false)
	var stone := B.mat("marble_tiles", 0.5, Color(0.2, 0.2, 0.21), 0.3)
	B.cbox(geo, Vector3(1.05, 0.05, 4.15), Vector3(dx - 0.05, 1.105, dz), stone, 0.012, false)
	B.cbox(geo, Vector3(0.6, 0.04, 3.8), Vector3(dx + 0.55, 0.74, dz), stone, 0.01, false)
	for k in 3:
		var mon := _monitor(Vector3(dx + 0.62, 0.76, dz - 1.1 + k * 0.85), 90.0)
		mon.rotation_degrees.y = 90.0 + (k - 1) * -14.0
	var glow := B.omni(self, Vector3(dx + 0.9, 1.0, dz), Color(0.55, 0.7, 1.0), 0.35, 2.5)
	glow.name = "DeskMonitorGlow"
	OfficeDressing.sit(B.prop(geo, "desk_lamp_arm_01", Vector3(dx + 0.6, 0.76, dz + 1.55), -120.0, 1.0, false), 0.76)
	B.omni(self, Vector3(dx + 0.75, 1.15, dz + 1.4), Color(1.0, 0.82, 0.6), 0.6, 2.2, true)   # in the lamp's head; the counter shades the visitors' side
	_office_chair(Vector3(dx + 1.35, 0, dz + 0.4), 115.0)
	OfficeDressing.notepad(geo, Vector3(dx - 0.2, 1.13, dz - 0.9), 85.0, "_yellow_pad")
	B.text(geo, "SECURITY", Vector3(dx - 0.53, 0.86, dz), 0.09, -90.0, Color(0.85, 0.8, 0.7), Hud.font_light)
	B.prop(geo, "modern_arm_chair_01", Vector3(x0 + 6.0, 0, z0 + 1.2), 0.0, 1.0, true)
	B.prop(geo, "modern_arm_chair_01", Vector3(x0 + 7.4, 0, z0 + 1.2), 0.0, 1.0, true)
	var logo := B.text(geo, "HALVORSEN & PIKE", Vector3(x0 + 0.12, 3.6, o.z), 0.35, 90.0, Color(0.85, 0.82, 0.75), Hud.font_light)
	logo.modulate = Color(0.9, 0.85, 0.75)
	# Lights: big warm downlights; the lobby is bright (false safety)
	for i in 3:
		for j in 2:
			var p := Vector3(x0 + 4.0 + i * 6.0, hh - 0.05, o.z - 4.0 + j * 8.0)
			B.cylinder(geo, 0.15, 0.03, p, B.emissive(Color(1, 0.92, 0.8), 5.0))
			B.spot(self, p - Vector3(0, 0.1, 0), Color(1.0, 0.9, 0.78), 7.0, 9.0, 65.0, i == 1)
	B.omni(self, Vector3(x0 + 10.0, 3.0, o.z), Color(1.0, 0.9, 0.8), 1.2, 16.0)
	# Outside: wet street, a streetlight, rain
	B.slab(geo, x1, z0 - 20, x1 + 30, z1 + 20, -0.15, 0.3, B.wet("concrete_pavers", 0.5, Color(0.55, 0.55, 0.57), 0.3, 7.0), "concrete")
	var street := B.spot(self, Vector3(x1 + 5.75, 5.8, o.z - 3.0), Color(1.0, 0.62, 0.3), 6.0, 16.0, 55.0, true)
	street.name = "Streetlamp"
	B.cylinder(geo, 0.08, 6.0, Vector3(x1 + 6.4, 3.0, o.z - 3.0), m.dark_metal)
	B.prop(geo, "street_lamp_02", Vector3(x1 + 6.4, 6.0, o.z - 3.0), -90.0, 1.0, false)   # head reaches toward the lobby
	B.box(geo, Vector3(0.4, 0.05, 0.3), Vector3(x1 + 5.75, 5.88, o.z - 3.0), B.emissive(Color(1.0, 0.62, 0.28), 8.0), false)
	var rain := _rain(Vector3(x1 + 11.5, 6.0, o.z), Vector3(10, 1, 22))
	rain.name = "LobbyRain"


func _rain(center: Vector3, extents: Vector3, splashes := true) -> GPUParticles3D:
	var p := B.rain(self, extents, 4000, center.y + 0.15, 1.0, splashes)
	p.position = center
	return p

# ---------------------------------------------------------------- the city outside

func _city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1461
	var ground := -46.0
	B.slab(geo, -400, -400, 440, 400, ground, 1.0, B.color(Color(0.02, 0.02, 0.025), 0.3), "hard", false)
	var placed := []
	for i in 70:
		var ang := rng.randf_range(-PI * 0.95, PI * 0.15)
		var dist := rng.randf_range(55.0, 380.0)
		var c := Vector3(20, 0, 12) + Vector3(cos(ang), 0, sin(ang)) * dist
		if c.z > -20 and c.x < 60:
			continue # keep the space behind the building (south-west) empty
		var hgt := rng.randf_range(25.0, 140.0) * (1.4 if dist > 200 else 1.0)
		var w := rng.randf_range(16, 40)
		var d := rng.randf_range(16, 40)
		var tr := RandomNumberGenerator.new()
		tr.seed = rng.randi()
		B.tower(geo, c, w, d, hgt, ground, tr, rng.randf_range(0.06, 0.26))
	# Rain just outside the north and east windows
	_rain(Vector3(23, 1.5, -4.0), Vector3(20, 4, 3), false)
	_rain(Vector3(44, 1.5, 6.0), Vector3(3, 4, 8), false)
	# The street far below: lines of sodium lights
	for i in 30:
		var x := -100.0 + i * 12.0
		B.box(geo, Vector3(0.6, 0.3, 0.6), Vector3(x, ground + 7.0, -30.0), B.emissive(Color(1.0, 0.6, 0.25), 6.0), false)
	for i in 14:
		B.box(geo, Vector3(0.6, 0.3, 0.6), Vector3(70.0, ground + 7.0, -120.0 + i * 12.0), B.emissive(Color(1.0, 0.6, 0.25), 6.0), false)


# ---------------------------------------------------------------- generated images

func _renders() -> void:
	photo_tower_tex = _render_tower_photo()
	photo_nora_tex = _render_nora_photo()
	meme_tex = _render_meme()


## The H&P tower from the street in the rain, one window on 14 circled in red (prologue).
func _render_tower_photo() -> Texture2D:
	var vp := SubViewport.new()
	vp.size = Vector2i(540, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.own_world_3d = true
	add_child(vp)
	var w := Node3D.new()
	vp.add_child(w)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.04, 0.04, 0.05)
	e.fog_enabled = true
	e.fog_light_color = Color(0.12, 0.1, 0.09)
	e.fog_density = 0.01
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = e
	w.add_child(we)
	var tower := B.box(w, Vector3(30, 70, 30), Vector3(0, 35, -40), B.shader_mat("res://shaders/city_building.gdshader", {"seed": 3.3, "lit_fraction": 0.05}), false)
	tower.name = "Tower"
	# Nora's window: one lit window on 14 (y ~ 46)
	var lit := B.box(w, Vector3(2.2, 2.4, 0.2), Vector3(-3.0, 46.5, -24.9), B.emissive(Color(0.8, 0.9, 1.0), 4.0), false)
	lit.name = "Lit"
	var cam := Camera3D.new()
	cam.fov = 62
	w.add_child(cam)
	cam.look_at_from_position(Vector3(4, 1.6, 6), Vector3(-2, 40, -25), Vector3.UP)
	B.omni(w, Vector3(3, 6, 2), Color(1.0, 0.6, 0.3), 3.0, 14.0)
	# Rain streak overlay and a red circle, drawn in 2D on top.
	var overlay := _CircleOverlay.new()
	overlay.size = Vector2(540, 720)
	vp.add_child(overlay)
	(func():
		await RenderingServer.frame_post_draw
		overlay.circle_at = cam.unproject_position(Vector3(-3.0, 46.5, -24.9))
		overlay.queue_redraw()
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE).call_deferred()
	return vp.get_texture()


class _CircleOverlay extends Control:
	var circle_at := Vector2(-100, -100)
	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 300:
			var x := rng.randf() * size.x
			var y := rng.randf() * size.y
			draw_line(Vector2(x, y), Vector2(x + 2, y + 26), Color(0.8, 0.85, 0.9, 0.12), 1.0)
		if circle_at.x > -50:
			draw_arc(circle_at, 34, 0, TAU, 48, Color(0.95, 0.1, 0.08), 4.0, true)
			draw_arc(circle_at + Vector2(2, -1), 37, 0.4, TAU + 0.2, 48, Color(0.9, 0.1, 0.08, 0.8), 3.0, true)


## Nora from behind at her desk, tonight, lit by her laptop. Rendered in the real level
## with a mannequin stand-in, from the dark open plan behind her.
func _render_nora_photo() -> Texture2D:
	var vp := SubViewport.new()
	vp.size = Vector2i(720, 960)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var cam := Camera3D.new()
	cam.fov = 55
	cam.cull_mask = 1 | 8
	var ca := CameraAttributesPractical.new()
	ca.exposure_multiplier = 2.2
	cam.attributes = ca
	vp.add_child(cam)
	cam.look_at_from_position(NORA_CHAIR + Vector3(-0.75, 1.6, 2.1), NORA_CHAIR + Vector3(0.05, 0.9, -0.45), Vector3.UP)
	var nora := NoraDouble.build(self, "Sitting_Idle", "nora_desk", 0.5)
	nora.position = NORA_CHAIR + Vector3(0, 0.02, 0.05)
	nora.rotation.y = PI
	_set_layer_rec(nora, 8)
	(func():
		for i in 4:
			await get_tree().process_frame
		nora_laptop_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		_photo_image = img
		img.save_png("user://photo_nora.png") # the street chapter's bus-shelter screen shows it again
		nora.queue_free()
		photo_ready = true).call_deferred()
	return vp.get_texture()


var photo_ready := false
var _photo_image: Image


func _set_layer_rec(n: Node, l: int) -> void:
	if n is VisualInstance3D:
		n.layers = l
	for c in n.get_children():
		_set_layer_rec(c, l)


func _render_meme() -> Texture2D:
	var img := Image.create(340, 440, false, Image.FORMAT_RGB8)
	img.fill(Color(0.95, 0.93, 0.9))
	# An orange cat loaf, drawn badly on purpose (Jess drew it).
	for y in 440:
		for x in 340:
			var dx := (x - 170) / 120.0
			var dy := (y - 250) / 80.0
			if dx * dx + dy * dy < 1.0:
				img.set_pixel(x, y, Color(0.92, 0.55, 0.2) if int((x + y * 0.3) / 14) % 2 == 0 else Color(0.85, 0.48, 0.15))
			var hx := (x - 120) / 55.0
			var hy := (y - 185) / 45.0
			if hx * hx + hy * hy < 1.0:
				img.set_pixel(x, y, Color(0.92, 0.55, 0.2))
	for e in [Vector2(105, 180), Vector2(135, 180)]:
		for y in range(-6, 7):
			for x in range(-4, 5):
				img.set_pixel(int(e.x) + x, int(e.y) + y, Color(0.05, 0.05, 0.05))
	return ImageTexture.create_from_image(img)
