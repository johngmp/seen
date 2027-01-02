class_name SubwayBuild
extends Level
## Chapter 3 geometry (DESIGN §7.3): Halden St station (ticket hall, escalators, two platforms
## across two tracks), the last train, and Marlowe Park, the older, darker station she gets off at.
## The story beats live in subway.gd.
##
## Halden St (world space): the ticket hall floor is y = 0 between z = 0 and z = -16. Escalators
## run down (north, -Z) to the platform level, y = -7. Platform 1 (hers) is z -36..-41; the tracks
## run east-west (X) beside it; Platform 2 is opposite, z -50..-55.
##
## The ride (RIDE, far to the north) is staged: the train stands still while the tunnel and the
## stations slide past its windows. Marlowe Park is built around the ride train and slides in when
## the train "arrives"; once it stops, it is a real place she can run through.

const HALL_Y := 0.0
const GATE_Z := -10.5
const GATE_XS := [-2.475, -0.825, 0.825, 2.475]
const ESC_TOP_Z := -17.2
const ESC_DROP := 7.0
const ESC_RUN := 12.12
const ESC_A_X := -2.3 # working, going down
const ESC_B_X := 2.3 # broken: a dead staircase
const LOW_Y := -7.0
const P1_Z0 := -36.0
const P1_Z1 := -41.0
const P2_Z0 := -50.0
const P2_Z1 := -55.0
const T1_Z := -42.5
const T2_Z := -48.5
const BED_Y := -8.5
const HALL_X := 45.0
const PLAT_CEIL := -2.0
const LANYARD := Vector3(-1.25, 0.0, -9.75)
const MAN_SPOT := Vector3(-9.0, LOW_Y, -54.45)
const P2_EXIT_X := 12.0

const RIDE := Vector3(0.0, -7.0, -420.0)
const SEAT := Vector3(-17.8, 0.0, 0.5) # her seat in Car 3, relative to RIDE (south bench, facing north)
const TUN_SEG := 12.0
const TUN_COUNT := 14
const AWAY := 3000.0

# Marlowe Park, in ride space (x = 0 when the train has stopped).
const M_PLAT_Z0 := -1.5
const M_PLAT_Z1 := -6.5
const M_ARCH_X0 := -27.0
const M_ARCH_X1 := -24.0
const M_GATE_Z := -19.5
const M_GATE_XS := [-26.6, -25.2, -23.8]
const M_JAM_X := -25.2
const M_ESC_X := -23.0 # the broken one she climbs
const M_ESC_SHUT_X := -27.0
const M_ESC_LO_Z := -24.0
const M_ESC_RISE := 7.0
const M_ESC_RUN := 12.12
const M_TOP_Y := 7.0
const M_KIOSK := Vector3(-18.0, 7.0, -42.0) # newsstand centre (3 x 3 m)
const M_HIDE := Vector3(-17.2, 7.0, -44.55)
const M_GATE_EXIT_X := -28.0 # north exit (scissor gate), centre
const M_EXIT_Z := -50.0
const M_STREET_Y := 10.4
const M_EAST_X := -12.0

var m := {}
var rng := RandomNumberGenerator.new()
var posters: Array[Texture2D] = []
var board_labels: Array[Label3D] = []
var gates: Array = [] # [blocker, flap_l, flap_r, interactable, led]
var lanyard_spot: EvidenceSpot
var esc_steps: Array[MeshInstance3D] = []
var esc_phase := 0.0
var flickers: Array = [] # [material, light(or null), base_energy, mode, t]
var train_p1: Train
var train_p2: Train
var wind_dust: GPUParticles3D
var p1_edge: StaticBody3D
var ride_root: Node3D
var ride_train: Train
var tunnel: Node3D
var tun_segs: Array[Node3D] = []
var tun_offset := 0.0
var tun_speed := 0.0
var stop_station: Node3D
var stop_labels: Array[Label3D] = []
var marlowe: Node3D
var m_jam: Interactable
var m_edge: Array[StaticBody3D] = [] # the Marlowe platform edge at the train's doors: open while it stands there
var m_gate_uses: Array[Interactable] = []
var m_hide: Interactable
var m_squeeze: Interactable
var m_rain: GPUParticles3D
var m_flats: Array[MeshInstance3D] = []
## Halden St's tunnel maintenance lamps along track 1, [mesh, light] nearest first:
## [0] the west tunnel, [1] the east (SCARE-PASS item 7).
var tunnel_lamps: Array = [[], []]


func _build() -> void:
	rng.seed = 3303
	_materials()
	_posters()
	_ad_cards()
	_halden_entrance()
	_ticket_hall()
	_escalators()
	_lower_concourse()
	_platform_hall()
	_tracks_and_tunnels()
	_platform_dressing()
	train_p1 = Train.make(geo, 3, "Marlowe Park")
	train_p1.position = Vector3(-AWAY, LOW_Y, T1_Z)
	train_p1.visible = false
	train_p2 = Train.make(geo, 3, "Halden St")
	train_p2.rotation.y = PI
	train_p2.position = Vector3(AWAY, LOW_Y, T2_Z)
	train_p2.visible = false
	train_p2.set_display("Not in service")
	_wind_particles()
	_ride()
	_stop_station()
	_marlowe()
	_environment_tweaks()


func _bake_nav() -> void:
	# Nothing chases her at Halden St; Marlowe Park bakes its own mesh once the train is in.
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.agent_radius = 0.4 # a whole number of cells (0.35 was ceiled to 0.4 anyway, with a warning)
	nm.agent_height = 1.8
	nm.agent_max_climb = 0.3
	nm.agent_max_slope = 40.0
	nm.cell_size = 0.1
	nm.cell_height = 0.1
	nm.filter_baking_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	nav.navigation_mesh = nm


## Bake the chase area around the ride (Marlowe Park, or a stop's platform) once it has arrived.
func bake_ride_nav(region: AABB) -> void:
	var nm: NavigationMesh = nav.navigation_mesh
	nm.filter_baking_aabb = AABB(RIDE + region.position, region.size)
	nav.bake_navigation_mesh(true)
	await nav.bake_finished


func _materials() -> void:
	m.tile = B.mat("long_white_tiles", 0.6, Color(0.9, 0.95, 0.92), 0.8)
	m.terrazzo = B.mat("terrazzo_tiles", 0.35, Color(0.66, 0.67, 0.68), 0.55)
	m.antiskid = B.mat("anti_skid_tiles", 0.7, Color(0.5, 0.5, 0.5), 0.9)
	m.tactile = B.mat("dashed_anti_skid_tiles", 1.4, Color(1.0, 0.82, 0.3), 0.9)
	m.ribbed = B.mat("ribbed_concrete_wall", 0.3, Color(0.42, 0.43, 0.44))
	m.ceiling_tiles = B.shader_mat("res://shaders/ceiling_tiles.gdshader", {
		"speckle": load("res://assets/textures/ceiling_interior/ceiling_interior_albedo.jpg"),
		"speckle_normal": load("res://assets/textures/ceiling_interior/ceiling_interior_normal.jpg")})
	m.concrete = B.mat("concrete_wall_006", 0.3, Color(0.5, 0.5, 0.5))
	m.bed = B.mat("rough_concrete", 0.4, Color(0.2, 0.2, 0.2), 1.0)
	m.old_floor = B.mat("worn_tile_floor", 0.45, Color(0.62, 0.62, 0.58))
	m.old_wall = B.mat("rounded_square_tiled_wall", 0.45, Color(0.86, 0.88, 0.7), 0.8)
	m.green_metal = B.mat("green_metal_rust", 0.45)
	m.shutter = B.mat("painted_metal_shutter", 0.6, Color(0.62, 0.64, 0.66))
	m.brick = B.mat("dark_brick_wall", 1.1, Color(0.75, 0.72, 0.7))
	m.pave = B.wet("concrete_pavers", 0.5, Color(0.6, 0.6, 0.62), 0.18, 8.0, 0.7)
	m.road = B.wet("asphalt_02", 0.22, Color(0.5, 0.5, 0.52), 0.3, 9.0, 0.7)
	m.soffit = B.mat("concrete_wall_008", 0.3, Color(0.5, 0.51, 0.52), 1.0)
	m.beam = B.mat("concrete_wall_006", 0.35, Color(0.42, 0.42, 0.43), 1.0)
	m.mat = B.mat("rubber_tiles", 1.2, Color(0.2, 0.2, 0.22), 1.0)
	m.steel = B.color(Color(0.62, 0.63, 0.65), 0.28, 0.9)
	m.stainless = B.color(Color(0.72, 0.73, 0.74), 0.3, 0.55)
	m.maroon_tile = B.mat("rounded_square_tiled_wall", 0.45, Color(0.45, 0.16, 0.15), 0.7, true, false)
	m.dado = B.mat("long_white_tiles", 0.6, Color(0.2, 0.33, 0.33), 0.7)
	m.brushed = B.color(Color(0.5, 0.51, 0.53), 0.4, 0.85)
	m.dark = B.color(Color(0.03, 0.03, 0.035), 0.7, 0.1)
	m.black = B.color(Color(0.005, 0.005, 0.006), 0.95)
	m.teal = B.color(Color(0.02, 0.36, 0.38), 0.45)
	m.red = B.color(Color(0.7, 0.06, 0.05), 0.45)
	m.maroon = B.color(Color(0.34, 0.05, 0.06), 0.5)
	m.rubber = B.color(Color(0.02, 0.02, 0.022), 0.8)
	m.yellow = B.color(Color(0.85, 0.65, 0.05), 0.5)
	m.white = B.color(Color(0.85, 0.85, 0.83), 0.5)
	m.housing = B.color(Color(0.13, 0.13, 0.14), 0.5, 0.4)
	m.glass = B.glass_mat(Color(0.65, 0.75, 0.75, 0.14))
	m.tube = B.emissive(Color(0.86, 0.96, 1.0), 4.0)
	m.tube_dead = B.color(Color(0.55, 0.57, 0.57), 0.3)
	m.sodium = B.emissive(Color(1.0, 0.8, 0.52), 3.2)
	m.red_lamp = B.emissive(Color(1.0, 0.06, 0.03), 5.0)
	m.green_lamp = B.emissive(Color(0.1, 1.0, 0.3), 3.0)
	# Things that move (the tunnel and the stations that slide past the train) need textures
	# projected in their own space, or the texture would stand still while the wall moves.
	m.tun_wall = B.mat("ribbed_concrete_wall", 0.3, Color(0.3, 0.3, 0.31), 1.0, true, false)
	m.tun_bed = B.mat("rough_concrete", 0.4, Color(0.18, 0.18, 0.18), 1.0, true, false)
	m.mv_tile = B.mat("long_white_tiles", 0.6, Color(0.88, 0.93, 0.9), 0.8, true, false)
	m.mv_terrazzo = B.mat("terrazzo_tiles", 0.35, Color(0.62, 0.63, 0.64), 0.55, true, false)
	m.mv_old_wall = B.mat("rounded_square_tiled_wall", 0.45, Color(0.84, 0.86, 0.68), 0.8, true, false)
	m.mv_old_floor = B.mat("worn_tile_floor", 0.45, Color(0.6, 0.6, 0.56), 1.0, true, false)
	m.mv_tactile = B.mat("dashed_anti_skid_tiles", 1.4, Color(1.0, 0.82, 0.3), 0.9, true, false)
	m.mv_ribbed = B.mat("ribbed_concrete_wall", 0.3, Color(0.4, 0.41, 0.42), 1.0, true, false)


# ---------------------------------------------------------------- shared pieces

## A box along a slope from `lo` to `hi` (any direction), `w` wide, `thick` tall. With `vertical`
## its sides stay plumb (a sheared box: walls, balustrades); otherwise it tilts with the slope
## (ceilings, rails). Its centre sits `up` above the line. Collision, if asked for, is a separate
## tilted blocker, since physics shapes can't be sheared.
func slope_box(parent: Node3D, lo: Vector3, hi: Vector3, w: float, thick: float, up: float, material: Material, collide := false, vertical := true) -> MeshInstance3D:
	var d := hi - lo
	var dn := d.normalized()
	var bs: Basis
	if vertical:
		var by := Vector3.UP
		var bx := by.cross(dn).normalized()
		bs = Basis(bx, by, dn)
	else:
		bs = Basis.looking_at(-dn, Vector3.UP)
	var mi := B.box(parent, Vector3(w, thick, d.length()), (lo + hi) * 0.5, material, false)
	mi.basis = bs
	mi.position = (lo + hi) * 0.5 + bs.y * up
	if collide:
		slope_blocker(parent, lo, hi, w, thick, up)
	return mi


func slope_blocker(parent: Node3D, lo: Vector3, hi: Vector3, w: float, thick: float, up: float) -> StaticBody3D:
	var d := hi - lo
	var bs := Basis.looking_at(-d.normalized(), Vector3.UP)
	var sb := B.blocker(parent, Vector3(w, thick, d.length()), (lo + hi) * 0.5)
	sb.basis = bs
	sb.position = (lo + hi) * 0.5 + bs.y * up
	return sb


## A ceiling light fitting: dark housing with a glowing diffuser. Returns the diffuser.
func fixture(parent: Node3D, pos: Vector3, length: float, rot_y: float, tube: Material) -> MeshInstance3D:
	var hb := B.box(parent, Vector3(length, 0.09, 0.26), pos, m.housing, false, "hard", rot_y)
	hb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var t := B.box(parent, Vector3(length - 0.08, 0.025, 0.18), pos + Vector3(0, -0.055, 0), tube, false, "hard", rot_y)
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return t


## Make a light (and its fitting) flicker. mode: "fault" = mostly on with stutters,
## "dying" = mostly off with weak sputters.
func add_flicker(tube: MeshInstance3D, light: Light3D, mode := "fault") -> void:
	var mat: StandardMaterial3D = (tube.material_override as StandardMaterial3D).duplicate()
	tube.material_override = mat
	flickers.append([mat, light, mat.emission_energy_multiplier, light.light_energy if light else 0.0, mode, rng.randf() * 10.0, 1.0])


func _tick_flickers(delta: float) -> void:
	for f in flickers:
		f[5] += delta
		var v := 1.0
		if f[4] == "fault":
			var tt: float = fmod(f[5], 7.0)
			if tt > 5.6:
				v = 1.0 if randf() > 0.5 else 0.05
			elif randf() < 0.004:
				v = 0.2
		else:
			v = 0.0
			if fmod(f[5], 5.0) > 4.3 and randf() > 0.45:
				v = randf_range(0.15, 0.6)
		var rate := 30.0
		if Game.settings.photosensitive:
			# A failing tube that hums at a steady, lower level instead of stuttering.
			v = 0.8 if f[4] == "fault" else 0.0
			rate = 2.0
		f[6] = lerp(float(f[6]), v, clamp(delta * rate, 0.0, 1.0))
		(f[0] as StandardMaterial3D).emission_energy_multiplier = f[2] * f[6]
		if f[1]:
			(f[1] as Light3D).light_energy = f[3] * f[6]


func name_sign(parent: Node3D, pos: Vector3, rot_y: float, text: String, band: Material, width := 2.8) -> Label3D:
	B.box(parent, Vector3(width, 0.44, 0.04), pos, band, false, "hard", rot_y)
	var f := Vector3(0, 0, 0.025).rotated(Vector3.UP, deg_to_rad(rot_y))
	return B.text(parent, text, pos + f, 0.22, rot_y, Color(1, 1, 1), Hud.font_bold, 0.0, false)


## A backlit advertising frame. `rot_y` turns it to face the viewer (0 = faces +Z).
func lightbox(parent: Node3D, pos: Vector3, rot_y: float, tex: Texture2D, energy := 0.55, size := Vector2(1.2, 1.8)) -> void:
	B.box(parent, Vector3(size.x + 0.12, size.y + 0.12, 0.08), pos, m.brushed, false, "hard", rot_y)
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.15
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = pos + Vector3(0, 0, 0.045).rotated(Vector3.UP, deg_to_rad(rot_y))
	mi.rotation.y = deg_to_rad(rot_y)


## A paper poster pasted flat on a wall.
func paper(parent: Node3D, pos: Vector3, rot_y: float, tex: Texture2D, size := Vector2(0.42, 0.6)) -> void:
	var mi := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = size
	mi.mesh = qm
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.85
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = pos + Vector3(0, 0, 0.012).rotated(Vector3.UP, deg_to_rad(rot_y))
	mi.rotation.y = deg_to_rad(rot_y)
	mi.rotation.z = rng.randf_range(-0.02, 0.02)


func bench(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	B.bench(parent, pos, rot_y, 1.0, true)


func bin(parent: Node3D, pos: Vector3, rusty := false) -> void:
	B.prop(parent, "metal_trash_can", pos, rng.randf_range(0, 360), 1.0, true, "!rust" if rusty else "rust")


# ---------------------------------------------------------------- dressing helpers

const DUCT := "modular_airduct_rectangular_01"
const PIPES := "modular_pipes"


## Building services along a ceiling from a to b (a straight, level run): an air duct on hangers,
## two pipes on clamps and a cable tray. `lat` shifts the bundle sideways (+ = right of a->b).
func services(parent: Node3D, a: Vector3, b: Vector3, ceil_y: float, kinds := "dpt", lat := 0.0) -> void:
	var dir := (b - a)
	var length := dir.length()
	dir = dir.normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var o := a + side * lat
	var hang := func(p: Vector3, top: float) -> void:
		var rod := B.box(parent, Vector3(0.012, ceil_y - top, 0.012), Vector3(p.x, (ceil_y + top) * 0.5, p.z), m.housing, false)
		rod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if "d" in kinds:
		var dy := ceil_y - 0.42
		var basis := B.z_along(dir)
		var dist := 0.0
		while dist < length - 0.05:
			var left := length - dist
			var nm := "_tripple_01" if left >= 1.8 else ("_double_01" if left >= 1.2 else "_single_01")
			var seg := 1.8 if left >= 1.8 else (1.2 if left >= 1.2 else 0.6)
			B.part(parent, DUCT, DUCT + nm, Transform3D(basis, o + dir * dist + Vector3(0, dy - a.y, 0)))
			for sx in [-0.3, 0.3]:
				hang.call(o + dir * (dist + 0.1) + side * sx + Vector3(0, dy - a.y, 0), dy + 0.25)
			dist += seg
		# A vent every so often.
		var vd := 2.7
		while vd < length - 1.0:
			B.part(parent, DUCT, DUCT + "_vent_01", Transform3D(Basis(dir, side, Vector3.DOWN), o + dir * vd + Vector3(0, dy - a.y - 0.26, 0)), false)
			vd += 5.4
	if "p" in kinds:
		var py := ceil_y - 0.16
		for k in 2:
			var off: float = 0.55 + k * 0.16
			var nm := "pipe_200cm_metal" if k == 0 else "pipe_200cm_pvc"
			var dist := 0.0
			while dist < length - 0.05:
				var p := o + side * off + dir * dist
				var pb := B.y_along(dir)
				pb.y *= minf(2.0, length - dist) / 2.0   # the last piece is cut to fit
				B.part(parent, PIPES, nm, Transform3D(pb, Vector3(p.x, py, p.z)), false)
				dist += 2.0
		var cd := 0.6
		while cd < length:
			var p := o + side * 0.63 + dir * cd
			var clamp := B.cbox(parent, Vector3(0.05, 0.03, 0.42), Vector3(p.x, py + 0.06, p.z), m.housing, 0.008, false)
			clamp.basis = B.z_along(side)
			hang.call(Vector3(p.x, 0, p.z), py + 0.07)
			cd += 2.0
	if "t" in kinds:
		var ty := ceil_y - 0.22
		var c := o - side * 0.62 + dir * length * 0.5
		var tb := B.z_along(dir)
		var tray := Node3D.new()
		parent.add_child(tray)
		tray.transform = Transform3D(tb, Vector3(c.x, ty, c.z))
		B.box(tray, Vector3(0.3, 0.01, length), Vector3.ZERO, m.steel, false)
		for sx in [-0.15, 0.15]:
			B.box(tray, Vector3(0.01, 0.06, length), Vector3(sx, 0.03, 0), m.steel, false)
		for k in 3:
			var cab := B.box(tray, Vector3(0.03, 0.03, length), Vector3(-0.08 + k * 0.07, 0.02, 0), [m.black, m.rubber, B.color(Color(0.5, 0.06, 0.04), 0.7)][k], false)
			cab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hd := 0.5
		while hd < length:
			var p := o - side * 0.62 + dir * hd
			hang.call(Vector3(p.x, 0, p.z), ty)
			hd += 1.5


## Chewing gum spots trodden into a floor area.
func gum(parent: Node3D, x0: float, z0: float, x1: float, z1: float, y: float, n: int) -> void:
	# Each decal is a patch of many spots; n is roughly spots, so use one patch per ~12.
	for i in maxi(1, n / 12):
		var p := Vector3(rng.randf_range(x0, x1), y, rng.randf_range(z0, z1))
		var sz := rng.randf_range(0.7, 1.3)
		var g := rng.randf_range(0.12, 0.22)
		B.decal(parent, "gum_00%d" % (1 + i % 2), p, Vector3(sz, 0.1, sz), Vector3.UP, Color(g, g, g * 0.95, rng.randf_range(0.6, 0.9)), rng.randf_range(0, TAU))


## A water leak or rust run down a wall from just under the ceiling.
func leak(parent: Node3D, top: Vector3, facing: Vector3, height := 2.2, width := 1.0, rust := false) -> void:
	var ids := ["012a", "013a", "014a", "016a", "017a", "019a"]
	var nm := "leak_%s_%s" % [ids[rng.randi() % ids.size()], "rust" if rust else "grime"]
	B.decal(parent, nm, top + Vector3(0, -height * 0.5, 0), Vector3(width, 0.3, height), facing, Color(1, 1, 1, 0.85))


## Grime where the floor meets a wall: a dark band, darkest at the bottom.
func skirting_grime(parent: Node3D, a: Vector3, b: Vector3, facing: Vector3) -> void:
	var length := a.distance_to(b)
	var c := (a + b) * 0.5
	var d := B.decal(parent, "leak_016a_grime", c + Vector3(0, 0.15, 0), Vector3(length, 0.4, 0.5), facing, Color(0.5, 0.5, 0.5, 0.7), PI)
	d.upper_fade = 0.5


## A tiled column with steel corner guards and a dark kick plate.
func column(parent: Node3D, p: Vector3, h: float, w := 0.7, mat: Material = null) -> void:
	B.box(parent, Vector3(w, h, w), p + Vector3(0, h * 0.5, 0), mat if mat else m.tile, true)
	B.box(parent, Vector3(w + 0.02, 0.18, w + 0.02), p + Vector3(0, 0.09, 0), m.housing, false)
	for cx in [-1, 1]:
		for cz in [-1, 1]:
			B.box(parent, Vector3(0.05, 1.6, 0.05), p + Vector3(cx * (w * 0.5 - 0.01), 0.98, cz * (w * 0.5 - 0.01)), m.steel, false)


# ---------------------------------------------------------------- posters

func _posters() -> void:
	var designs := [
		["HALVORSEN & PIKE", "We've got you covered.", "Home · Life · Travel insurance", Color(0.05, 0.1, 0.22), Color(0.95, 0.95, 0.92), Color(0.75, 0.62, 0.3)],
		["NOCTURNE", "Sleep like no one's watching.", "Mattresses made in the city", Color(0.12, 0.06, 0.18), Color(0.92, 0.86, 0.95), Color(0.55, 0.35, 0.7)],
		["THE GLASSHOUSE", "A new play. Now at the Corvid.", "\"Unbearably tense\" — Evening Post", Color(0.04, 0.04, 0.04), Color(0.95, 0.92, 0.9), Color(0.7, 0.06, 0.06)],
		["VEIL", "Be seen.", "Eau de Parfum", Color(0.08, 0.04, 0.06), Color(0.95, 0.88, 0.85), Color(0.55, 0.12, 0.25)],
		["TRAVELING LATE?", "Stay in the lit areas.", "Help points on every platform. Staff are here to help.", Color(0.02, 0.32, 0.34), Color(1, 1, 1), Color(0.95, 0.8, 0.2)],
		["CITY ZOO", "The night house is open.", "Meet the animals that never sleep", Color(0.08, 0.14, 0.08), Color(0.92, 0.95, 0.85), Color(0.4, 0.7, 0.3)],
	]
	for d in designs:
		posters.append(_render_poster(d))
	posters.append(_render_lost_cat())


func _render_poster(d: Array) -> Texture2D:
	return B.render_once(self, Vector2i(400, 600), func(vp: SubViewport):
		var root := Control.new()
		root.size = Vector2(400, 600)
		vp.add_child(root)
		var bg := ColorRect.new()
		bg.color = d[3]
		bg.size = root.size
		root.add_child(bg)
		var block := ColorRect.new()
		block.color = d[5]
		block.color.a = 0.75
		block.position = Vector2(40, 150)
		block.size = Vector2(320, 230)
		root.add_child(block)
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.25)
		shade.position = Vector2(40, 330)
		shade.size = Vector2(320, 50)
		root.add_child(shade)
		var items := [[d[0], 44, Hud.font_bold, 40.0, 110.0], [d[1], 26, Hud.font_regular, 405.0, 80.0], [d[2], 17, Hud.font_regular, 500.0, 80.0]]
		for it in items:
			var l := Label.new()
			l.text = it[0]
			l.add_theme_font_override("font", it[2])
			l.add_theme_font_size_override("font_size", it[1])
			l.add_theme_color_override("font_color", d[4])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.size = Vector2(360, it[4])
			l.position = Vector2(20, it[3])
			root.add_child(l))


## Landscape advert cards for the train's cove panels.
func _ad_cards() -> void:
	var designs := [
		["HALVORSEN & PIKE", "We've got you covered.", Color(0.05, 0.1, 0.22), Color(0.95, 0.95, 0.92), Color(0.75, 0.62, 0.3)],
		["NOCTURNE", "Sleep like no one's watching.", Color(0.12, 0.06, 0.18), Color(0.92, 0.86, 0.95), Color(0.55, 0.35, 0.7)],
		["LINE 2 SAFETY", "Someone is always looking out for you.", Color(0.02, 0.32, 0.34), Color(1, 1, 1), Color(0.95, 0.8, 0.2)],
		["BRIGHTSMILE DENTAL", "Late appointments. Gentle hands.", Color(0.92, 0.94, 0.95), Color(0.08, 0.2, 0.35), Color(0.3, 0.7, 0.85)],
		["THE GLASSHOUSE", "Now at the Corvid. Don't come alone.", Color(0.04, 0.04, 0.04), Color(0.95, 0.92, 0.9), Color(0.7, 0.06, 0.06)],
		["QUILLBY'S", "Fresh bread until midnight.", Color(0.85, 0.72, 0.5), Color(0.25, 0.12, 0.05), Color(0.6, 0.3, 0.1)],
		["LEARN A LANGUAGE", "12 weeks. Evenings. Ashby College.", Color(0.95, 0.85, 0.2), Color(0.1, 0.1, 0.1), Color(0.1, 0.1, 0.1)],
		["LOST AND FOUND", "Left something behind? We keep everything.", Color(0.2, 0.2, 0.22), Color(0.9, 0.9, 0.88), Color(0.85, 0.5, 0.1)],
	]
	var cards: Array[Texture2D] = []
	for d in designs:
		cards.append(B.render_once(self, Vector2i(700, 200), func(vp: SubViewport):
			var root := Control.new()
			root.size = Vector2(700, 200)
			vp.add_child(root)
			var bg := ColorRect.new()
			bg.color = d[2]
			bg.size = root.size
			root.add_child(bg)
			var bar := ColorRect.new()
			bar.color = d[4]
			bar.position = Vector2(0, 0)
			bar.size = Vector2(22, 200)
			root.add_child(bar)
			var dot := ColorRect.new()
			dot.color = d[4]
			dot.position = Vector2(560, 40)
			dot.size = Vector2(110, 110)
			root.add_child(dot)
			var items := [[d[0], 40, Hud.font_bold, 36.0], [d[1], 24, Hud.font_regular, 104.0]]
			for it in items:
				var l := Label.new()
				l.text = it[0]
				l.add_theme_font_override("font", it[2])
				l.add_theme_font_size_override("font_size", it[1])
				l.add_theme_color_override("font_color", d[3])
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.size = Vector2(500, 70)
				l.position = Vector2(50, it[3])
				root.add_child(l)))
	Train.ad_cards = cards


func _render_lost_cat() -> Texture2D:
	return B.render_once(self, Vector2i(300, 430), func(vp: SubViewport):
		var root := Control.new()
		root.size = Vector2(300, 430)
		vp.add_child(root)
		var bg := ColorRect.new()
		bg.color = Color(0.93, 0.92, 0.86)
		bg.size = root.size
		root.add_child(bg)
		var photo := ColorRect.new()
		photo.color = Color(0.45, 0.45, 0.47)
		photo.position = Vector2(50, 90)
		photo.size = Vector2(200, 150)
		root.add_child(photo)
		var cat := ColorRect.new()
		cat.color = Color(0.22, 0.22, 0.24)
		cat.position = Vector2(110, 140)
		cat.size = Vector2(80, 90)
		root.add_child(cat)
		var items := [["LOST CAT", 46, Hud.font_bold, 18.0], ["PEPPER", 30, Hud.font_bold, 250.0], ["Gray tabby, very shy.\nLast seen near Marlowe Park.\nPlease call — reward.", 17, Hud.font_regular, 300.0]]
		for it in items:
			var l := Label.new()
			l.text = it[0]
			l.add_theme_font_override("font", it[2])
			l.add_theme_font_size_override("font_size", it[1])
			l.add_theme_color_override("font_color", Color(0.1, 0.1, 0.1))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.size = Vector2(300, 100)
			l.position = Vector2(0, it[3])
			root.add_child(l)
		for i in 8:
			var tab := ColorRect.new()
			tab.color = Color(0.85, 0.84, 0.78)
			tab.position = Vector2(8 + i * 36, 395)
			tab.size = Vector2(28, 35)
			root.add_child(tab))


# ---------------------------------------------------------------- Halden St: entrance and ticket hall

func _halden_entrance() -> void:
	# The stairs she came down from Arbor Street, behind her at the start (rising south, +Z).
	var steps := 18
	var rise := 3.4
	var run := 8.0
	for i in steps:
		var z := 0.2 + run * (i + 0.5) / steps
		var ytop := rise * (i + 1) / steps
		B.box(geo, Vector3(4.0, 0.2, run / steps + 0.02), Vector3(0, ytop - 0.1, z), m.terrazzo, false)
	slope_blocker(geo, Vector3(0, 0, 0.2), Vector3(0, rise, run + 0.2), 4.0, 0.1, -0.05)
	for x in [-2.15, 2.15]:
		B.box(geo, Vector3(0.3, 7.0, run + 3.0), Vector3(x, 2.5, run * 0.5 + 1.0), m.tile, true)
		var rail := slope_box(geo, Vector3(x * 0.93, 0.9, 0.2), Vector3(x * 0.93, rise + 0.9, run + 0.2), 0.05, 0.05, 0.0, m.steel, false, false)
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slope_box(geo, Vector3(0, 3.1, 0.2), Vector3(0, rise + 3.1, run + 0.2), 4.0, 0.15, 0.0, m.ceiling_tiles, false, false)
	# The landing at the top turns away into the dark: wet footprints, the sound of rain.
	B.slab(geo, -2.0, run + 0.2, 2.0, run + 2.6, rise, 0.2, m.terrazzo)
	B.box(geo, Vector3(4.6, 4.0, 0.3), Vector3(0, rise + 2.0, run + 2.75), m.tile, true)
	B.blocker(geo, Vector3(4.0, 3.0, 0.3), Vector3(0, rise + 1.5, run + 1.0))
	var top := B.omni(geo, Vector3(-1.5, rise + 2.4, run + 1.6), Color(1.0, 0.62, 0.32), 1.4, 6.0)
	top.light_volumetric_fog_energy = 2.0
	for i in 3:
		B.box(geo, Vector3(1.0, 0.04, 0.2), Vector3(0, 3.0 + rise * (i + 0.5) / 3.0 - 0.1, 0.2 + run * (i + 0.5) / 3.0), m.tube, false)
	B.omni(geo, Vector3(0, 2.4, 3.0), Color(0.86, 0.96, 1.0), 0.9, 6.0)
	B.text(geo, "Exit  ·  Arbor Street", Vector3(0, 2.75, 0.02), 0.11, 180.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	B.box(geo, Vector3(2.4, 0.26, 0.05), Vector3(0, 2.75, 0.06), m.teal, false)


func _ticket_hall() -> void:
	var x0 := -10.0
	var x1 := 10.0
	var z0 := 0.0
	var z1 := -16.0
	var h := 3.8
	B.slab(geo, x0, z1, x1, z0, HALL_Y, 0.3, m.terrazzo)
	B.slab(geo, x0, z1, x1, z0, h + 0.15, 0.15, m.soffit, "hard", false)
	B.wall(geo, Vector2(x0, z0), Vector2(x1, z0), 0.0, h, 0.3, m.tile, [[10.0, 4.0, 0.0, 3.0]])
	B.wall(geo, Vector2(x0, z1), Vector2(x1, z1), 0.0, h, 0.3, m.tile, [[10.0, 6.8, 0.0, 3.3]])
	B.wall(geo, Vector2(x0, z0), Vector2(x0, z1), 0.0, h, 0.3, m.tile)
	B.wall(geo, Vector2(x1, z0), Vector2(x1, z1), 0.0, h, 0.3, m.tile)
	# A teal band round the hall, as on every platform of the line.
	for sp in [[Vector3(-10 + 0.17, 2.55, -8), 90.0, 16.0], [Vector3(10 - 0.17, 2.55, -8), -90.0, 16.0]]:
		B.box(geo, Vector3(sp[2], 0.12, 0.02), sp[0], m.teal, false, "hard", sp[1])
	for z in [-0.17, -15.83]:
		B.box(geo, Vector3(3.0, 0.12, 0.02), Vector3(-6.5, 2.55, z), m.teal, false)
		B.box(geo, Vector3(3.0, 0.12, 0.02), Vector3(6.5, 2.55, z), m.teal, false)
	# Ticket machines on the west wall.
	for z in [-3.6, -5.4, -7.2]:
		_ticket_machine(Vector3(x0 + 0.5, 0, z))
	lightbox(geo, Vector3(x0 + 0.2, 1.55, -1.6), 90.0, posters[4], 0.5)
	# Route map board.
	_route_map(Vector3(x0 + 0.17, 1.6, -9.0), 90.0)
	# The kiosk on the east side, shuttered.
	_kiosk(Vector3(8.0, 0, -5.2))
	# Help point, bins, CCTV.
	_help_point(Vector3(x1 - 0.18, 0, -12.5), -90.0)
	bin(geo, Vector3(-8.8, 0, -12.2))
	B.prop(geo, "security_camera_01", Vector3(9.6, 3.4, -0.5), -135.0, 1.0, false)
	B.prop(geo, "security_camera_01", Vector3(-9.6, 3.4, -15.5), 45.0, 1.0, false)
	B.prop(geo, "fire_alarm", Vector3(-9.83, 1.4, -14.6), 90.0, 1.0, false)
	B.extinguisher(geo, Vector3(-9.6, 0.0, -14.0), 90.0, 1.0)
	# Turnstiles across the hall.
	_turnstiles()
	# Lights: six fittings, two of them casting shadows; one by the kiosk is dying.
	var i := 0
	for z in [-3.0, -7.5, -13.0]:
		for x in [-5.0, 5.0]:
			var t := fixture(geo, Vector3(x, h - 0.05, z), 1.4, 90.0, m.tube)
			var l: Light3D
			if i == 1 or i == 4:
				l = B.spot(geo, Vector3(x, h - 0.2, z), Color(0.86, 0.96, 1.0), 2.6, 9.0, 75.0, true)
			else:
				l = B.omni(geo, Vector3(x, h - 0.3, z), Color(0.86, 0.96, 1.0), 1.2, 7.5)
			if i == 3:
				add_flicker(t, l, "fault")
			i += 1
	# Sign over the way down.
	B.box(geo, Vector3(5.2, 0.5, 0.08), Vector3(0, 3.55, -15.75), m.teal, false)
	B.text(geo, "Platforms 1 & 2   ·   Line 2   ↓", Vector3(0, 3.55, -15.70), 0.17, 0.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	B.omni(geo, Vector3(0, 3.0, -15.0), Color(0.86, 0.96, 1.0), 0.8, 5.0)
	_dress_ticket_hall()


func _dress_ticket_hall() -> void:
	var h := 3.8
	# Exposed structure: concrete beams across the hall, services running north under them.
	for z in [-2.0, -6.0, -10.0, -14.0]:
		B.box(geo, Vector3(19.7, 0.32, 0.42), Vector3(0, h - 0.16, z), m.beam, false)
	for x in [-2.6, 2.6]:
		services(geo, Vector3(x, 0, -0.3), Vector3(x, 0, -15.7), h - 0.3, "dpt" if x < 0 else "pt")
	services(geo, Vector3(9.7, 0, -0.5), Vector3(9.7, 0, -15.5), h - 0.05, "p", -0.75)
	# Columns between the free side and the gates.
	for p in [Vector3(-5.2, 0, -5.0), Vector3(5.2, 0, -5.0), Vector3(-5.6, 0, -13.4), Vector3(5.6, 0, -13.4)]:
		column(geo, p, h - 0.32)
	# Ticket office by the entrance, its window shuttered for the night.
	_ticket_office(Vector3(-6.6, 0, -0.15))
	# A glowing snack machine against the south wall (the warmest thing in the hall).
	_vending(Vector3(6.0, 0, -0.62), 180.0)
	_vending(Vector3(7.05, 0, -0.62), 180.0, true)
	# A tactile guide path from the stairs to the gates, and a map totem beside it.
	B.box(geo, Vector3(0.4, 0.01, 7.6), Vector3(0.9, 0.005, -6.4), m.tactile, false)
	_totem(Vector3(-3.4, 0, -7.6), 30.0)
	bin(geo, Vector3(3.4, 0, -8.8))
	# Entrance mat, rain trodden in, a wet-floor sign and the cleaner's abandoned cart.
	B.box(geo, Vector3(3.6, 0.012, 2.4), Vector3(0, 0.006, -1.3), m.mat, false)
	B.decal(geo, "leak_017a_grime", Vector3(0.3, 0.0, -3.2), Vector3(2.2, 0.2, 2.6), Vector3.UP, Color(0.35, 0.35, 0.35, 0.55), 0.4)
	B.prop(geo, "WetFloorSign_01", Vector3(1.6, 0, -2.6), -30.0, 1.0, true)
	B.prop(geo, "tool_cart", Vector3(8.7, 0, -10.0), -90.0, 1.0, true)
	B.prop(geo, "bleach_bottle", Vector3(8.62, 0.96, -10.25), 20.0, 1.0, false)
	B.prop(geo, "multi_cleaner_bottle", Vector3(8.78, 0.96, -9.8), -40.0, 1.0, false)
	var broom := B.prop(geo, "wooden_broom", Vector3(9.55, 0.0, -11.1), 90.0, 1.0, false)
	broom.rotation.z = 0.18
	OfficeDressing.sit(broom, 0.0)
	B.prop(geo, "dustpan", Vector3(9.3, 0, -11.5), 70.0, 1.0, false)
	B.prop(geo, "trashbag", Vector3(-9.3, 0, -13.0), 20.0, 1.0, true)
	# Signs: way out, CCTV, no smoking; a clock over the gates that is two minutes slow.
	# Each face reads for the people walking toward it (a label at rot_y reads from that side):
	# the way out for those leaving (walking +Z), the platforms for those coming in (walking -Z).
	_hanging_sign(Vector3(0, h - 0.55, -2.6), 180.0, "↑  Exit  ·  Arbor Street", "Platforms 1 & 2  ↑")
	_hanging_sign(Vector3(0, h - 0.55, -8.4), 0.0, "Platforms 1 & 2  ↑", "↑  Exit  ·  Arbor Street")
	_wall_sign(Vector3(-9.83, 2.2, -11.4), 90.0, "CCTV in operation\nfor your safety", Color(0.95, 0.8, 0.15))
	_wall_sign(Vector3(9.83, 2.2, -2.4), -90.0, "No smoking\nanywhere on the network", Color(0.85, 0.85, 0.83))
	B.prop(geo, "wall_clock", Vector3(4.2, 2.9, -15.83), 0.0, 1.6, false)
	# Wear: grime along the skirting, leaks under the beams, gum on the floor.
	skirting_grime(geo, Vector3(-9.84, 0, -1.0), Vector3(-9.84, 0, -15.0), Vector3.RIGHT)
	skirting_grime(geo, Vector3(9.84, 0, -8.5), Vector3(9.84, 0, -15.0), Vector3.LEFT)
	skirting_grime(geo, Vector3(-9.5, 0, -15.84), Vector3(-3.6, 0, -15.84), Vector3.BACK)
	skirting_grime(geo, Vector3(3.6, 0, -15.84), Vector3(9.5, 0, -15.84), Vector3.BACK)
	leak(geo, Vector3(-9.84, h - 0.3, -10.0), Vector3.RIGHT, 2.6, 1.2)
	leak(geo, Vector3(9.84, h - 0.3, -14.0), Vector3.LEFT, 3.0, 1.0, true)
	leak(geo, Vector3(-7.0, h - 0.3, -15.84), Vector3.BACK, 2.0, 0.9)
	gum(geo, -8.0, -9.5, 8.0, -0.8, 0.0, 70)
	gum(geo, -7.0, -15.5, 7.0, -11.5, 0.0, 30)
	B.decal(geo, "graffiti_%02d" % 7, Vector3(9.1, 1.1, -7.0), Vector3(1.4, 0.3, 0.7), Vector3.LEFT, Color(1, 1, 1, 0.8))


## A freestanding information totem: the line map on one face, station notices on the other.
func _totem(p: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	geo.add_child(root)
	root.position = p
	root.rotation.y = deg_to_rad(rot_y)
	B.cbox(root, Vector3(0.7, 2.3, 0.28), Vector3(0, 1.15, 0), m.teal, 0.03, true)
	B.cbox(root, Vector3(0.76, 0.1, 0.34), Vector3(0, 0.05, 0), m.housing, 0.02, false)
	B.cbox(root, Vector3(0.6, 0.18, 0.29), Vector3(0, 2.12, 0), m.white, 0.02, false)
	B.text(root, "i", Vector3(0, 2.12, 0.15), 0.14, 0.0, Color(0.02, 0.3, 0.32), Hud.font_bold)
	B.text(root, "i", Vector3(0, 2.12, -0.15), 0.14, 180.0, Color(0.02, 0.3, 0.32), Hud.font_bold)
	for face in [0.0, 180.0]:
		var f := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(face))
		var panel := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.58, 1.3) if face == 0.0 else Vector2(0.58, 0.8)
		panel.mesh = q
		var pm := StandardMaterial3D.new()
		pm.albedo_texture = posters[4] if face != 0.0 else posters[0]
		pm.emission_enabled = true
		pm.emission_texture = pm.albedo_texture
		pm.emission_energy_multiplier = 0.35
		panel.material_override = pm
		root.add_child(panel)
		panel.position = f * 0.142 + Vector3(0, 1.25, 0)
		panel.rotation.y = deg_to_rad(face)


## A suspended double-sided sign panel.
## A sign hung from the ceiling. txt reads on the side it faces (rot_y), back_txt on the other.
func _hanging_sign(p: Vector3, rot_y: float, txt: String, back_txt := "") -> void:
	B.cbox(geo, Vector3(2.6, 0.36, 0.08), p, m.teal, 0.015, false, rot_y)
	for dx in [-1.0, 1.0]:
		var off := Vector3(dx, 0, 0).rotated(Vector3.UP, deg_to_rad(rot_y))
		B.box(geo, Vector3(0.015, 0.4, 0.015), p + off + Vector3(0, 0.38, 0), m.housing, false)
	for face in [0.0, 180.0]:
		var f := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(rot_y + face))
		var t: String = back_txt if face > 0.0 and back_txt != "" else txt
		B.text(geo, t, p + f * 0.045, 0.1, rot_y + face, Color(1, 1, 1), Hud.font_bold, 0.0, true)


## A small enamel sign on a wall.
func _wall_sign(p: Vector3, rot_y: float, txt: String, bg: Color) -> void:
	B.cbox(geo, Vector3(0.62, 0.32, 0.015), p, B.color(bg, 0.4), 0.006, false, rot_y)
	var f := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(rot_y))
	B.text(geo, txt, p + f * 0.01, 0.045, rot_y, Color(0.06, 0.06, 0.06), Hud.font_bold)


## The ticket office: a recess in the wall with a counter, a shuttered window and a notice.
func _ticket_office(p: Vector3) -> void:
	var f := Vector3(0, 0, -1)
	B.box(geo, Vector3(3.2, 0.5, 0.25), p + Vector3(0, 2.75, -0.1), m.teal, false)
	B.text(geo, "TICKET OFFICE", p + Vector3(0, 2.75, -0.23), 0.12, 180.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	B.cbox(geo, Vector3(3.0, 1.05, 0.35), p + Vector3(0, 0.525, -0.18), m.brushed, 0.02, true)
	B.cbox(geo, Vector3(3.1, 0.05, 0.5), p + Vector3(0, 1.075, -0.25), m.steel, 0.012, false)
	for k in 3:
		var sx := -1.0 + k * 1.0
		B.prop(geo, "rollershutter_window_03", p + Vector3(sx, 1.1, -0.02), 180.0, 1.0, false, "!graffiti" if k != 1 else "graffiti")
	var note := B.render_once(self, Vector2i(260, 200), func(vp: SubViewport):
		var root := Control.new()
		root.size = Vector2(260, 200)
		vp.add_child(root)
		var bg := ColorRect.new()
		bg.color = Color(0.97, 0.97, 0.94)
		bg.size = root.size
		root.add_child(bg)
		var l := Label.new()
		l.text = "OFFICE CLOSED\n10 PM – 6 AM\nPlease use the\nticket machines"
		l.add_theme_font_override("font", Hud.font_bold)
		l.add_theme_font_size_override("font_size", 26)
		l.add_theme_color_override("font_color", Color(0.05, 0.25, 0.3))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = root.size
		l.position = Vector2(0, 14)
		root.add_child(l))
	paper(geo, p + Vector3(1.0, 1.75, -0.19), 180.0, note, Vector2(0.3, 0.23))
	B.omni(geo, p + Vector3(0, 2.4, -0.8), Color(0.86, 0.96, 1.0), 0.35, 3.0)
	B.decal(geo, "gum_001", p + Vector3(-0.7, 1.08, -0.3), Vector3(0.06, 0.1, 0.06))


## A snack machine with a lit front: rows of coloured packets behind glass.
func _vending(p: Vector3, rot_y: float, drinks := false) -> void:
	var root := Node3D.new()
	geo.add_child(root)
	root.position = p
	root.rotation.y = deg_to_rad(rot_y)
	var body := B.color(Color(0.42, 0.04, 0.05) if not drinks else Color(0.05, 0.12, 0.3), 0.35, 0.3)
	B.cbox(root, Vector3(0.98, 1.85, 0.8), Vector3(0, 0.925, 0), body, 0.03, true)
	B.cbox(root, Vector3(0.72, 1.35, 0.03), Vector3(-0.08, 1.05, 0.39), B.emissive(Color(0.9, 0.95, 1.0), 0.9), 0.01, false)
	var r := RandomNumberGenerator.new()
	r.seed = int(p.x * 100.0)
	var cols := [Color(0.9, 0.2, 0.1), Color(0.95, 0.75, 0.1), Color(0.1, 0.5, 0.85), Color(0.15, 0.6, 0.2), Color(0.6, 0.15, 0.55), Color(0.9, 0.45, 0.1)]
	for row in 5:
		B.box(root, Vector3(0.7, 0.012, 0.3), Vector3(-0.08, 0.5 + row * 0.25, 0.22), m.steel, false)
		for k in 5:
			if r.randf() < 0.18:
				continue # sold out
			var col: Color = cols[r.randi() % cols.size()]
			if drinks:
				B.cylinder(root, 0.03, 0.16, Vector3(-0.36 + k * 0.14, 0.59 + row * 0.25, 0.27), B.color(col, 0.3, 0.6), false, 10)
			else:
				B.box(root, Vector3(0.1, 0.15, 0.03), Vector3(-0.36 + k * 0.14, 0.585 + row * 0.25, 0.3), B.color(col, 0.5), false)
	B.glass(root, Vector3(0.74, 1.37, 0.01), Vector3(-0.08, 1.05, 0.405), 0.0, m.glass, false)
	B.cbox(root, Vector3(0.16, 0.5, 0.02), Vector3(0.38, 1.25, 0.4), m.dark, 0.006, false)
	B.box(root, Vector3(0.06, 0.02, 0.02), Vector3(0.38, 1.4, 0.412), m.green_lamp, false)
	B.cbox(root, Vector3(0.6, 0.18, 0.05), Vector3(-0.08, 0.2, 0.41), m.dark, 0.01, false)
	B.text(root, "SNACKS" if not drinks else "COLD DRINKS", Vector3(-0.08, 1.8, 0.405), 0.06, 0.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	var glow := B.omni(root, Vector3(0, 1.0, 0.9), Color(0.9, 0.95, 1.0) if drinks else Color(1.0, 0.85, 0.75), 0.45, 2.8)
	glow.light_volumetric_fog_energy = 0.0


func _ticket_machine(p: Vector3) -> void:
	B.box(geo, Vector3(0.6, 1.75, 0.8), p + Vector3(0, 0.875, 0), m.brushed, true)
	B.box(geo, Vector3(0.62, 0.14, 0.82), p + Vector3(0, 1.82, 0), m.teal, false)
	var scr := B.box(geo, Vector3(0.02, 0.36, 0.48), p + Vector3(0.31, 1.32, 0), B.emissive(Color(0.25, 0.5, 0.75), 1.4), false)
	scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.text(geo, "Touch to start", p + Vector3(0.325, 1.38, 0), 0.04, 90.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	B.text(geo, "Contactless · Cards", p + Vector3(0.325, 1.26, 0), 0.025, 90.0, Color(0.8, 0.9, 1.0), Hud.font_regular, 0.0, true)
	B.box(geo, Vector3(0.03, 0.12, 0.3), p + Vector3(0.31, 0.95, 0), m.dark, false)
	B.box(geo, Vector3(0.04, 0.1, 0.2), p + Vector3(0.3, 0.6, 0), m.dark, false)
	B.text(geo, "TICKETS", p + Vector3(0.315, 1.82, 0), 0.07, 90.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)


func _route_map(p: Vector3, rot_y: float) -> void:
	var tex := B.render_once(self, Vector2i(800, 420), func(vp: SubViewport):
		var root := Control.new()
		root.size = Vector2(800, 420)
		vp.add_child(root)
		var bg := ColorRect.new()
		bg.color = Color(0.95, 0.95, 0.93)
		bg.size = root.size
		root.add_child(bg)
		var title := Label.new()
		title.text = "LINE 2"
		title.add_theme_font_override("font", Hud.font_bold)
		title.add_theme_font_size_override("font_size", 40)
		title.add_theme_color_override("font_color", Color(0.02, 0.36, 0.38))
		title.position = Vector2(40, 30)
		root.add_child(title)
		var line := ColorRect.new()
		line.color = Color(0.02, 0.36, 0.38)
		line.position = Vector2(80, 212)
		line.size = Vector2(640, 14)
		root.add_child(line)
		var names := ["Halden St", "Cardew Rd", "Wick Lane", "Marlowe Park", "Ashby Lane"]
		for k in names.size():
			var x := 80.0 + k * 160.0
			var dot := ColorRect.new()
			dot.color = Color(1, 1, 1) if k != 0 else Color(0.85, 0.15, 0.1)
			dot.position = Vector2(x - 12, 207)
			dot.size = Vector2(24, 24)
			root.add_child(dot)
			var l := Label.new()
			l.text = names[k]
			l.add_theme_font_override("font", Hud.font_bold if k == 0 else Hud.font_regular)
			l.add_theme_font_size_override("font_size", 24)
			l.add_theme_color_override("font_color", Color(0.1, 0.1, 0.1))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.size = Vector2(160, 40)
			l.position = Vector2(x - 80, 250 if k % 2 == 0 else 160)
			root.add_child(l)
		var you := Label.new()
		you.text = "You are here"
		you.add_theme_font_override("font", Hud.font_regular)
		you.add_theme_font_size_override("font_size", 18)
		you.add_theme_color_override("font_color", Color(0.85, 0.15, 0.1))
		you.position = Vector2(30, 290)
		root.add_child(you)
		var foot := Label.new()
		foot.text = "Last train: about 11:10 PM"
		foot.add_theme_font_override("font", Hud.font_regular)
		foot.add_theme_font_size_override("font_size", 20)
		foot.add_theme_color_override("font_color", Color(0.3, 0.3, 0.3))
		foot.position = Vector2(40, 360)
		root.add_child(foot))
	lightbox(geo, p, rot_y, tex, 0.35, Vector2(2.0, 1.05))


func _kiosk(c: Vector3) -> void:
	# Halden News & Coffee: a box built into the east wall, its roller shutter down.
	var w := 3.6
	var d := 5.6
	var x0 := c.x - 1.6
	B.box(geo, Vector3(0.15, 3.0, d), Vector3(x0, 1.5, c.z), m.tile, true)
	B.box(geo, Vector3(0.06, 2.2, 3.2), Vector3(x0 - 0.1, 1.1, c.z), m.shutter, false, "hard", 0.0)
	for k in 12:
		B.box(geo, Vector3(0.07, 0.02, 3.2), Vector3(x0 - 0.13, 0.1 + k * 0.18, c.z), m.brushed, false)
	B.box(geo, Vector3(0.2, 0.55, d + 0.2), Vector3(x0 - 0.05, 2.5, c.z), m.dark, false)
	B.text(geo, "HALDEN NEWS & COFFEE", Vector3(x0 - 0.16, 2.5, c.z), 0.16, -90.0, Color(0.55, 0.52, 0.45), Hud.font_bold, 0.0, false)
	var note := B.render_once(self, Vector2i(220, 160), func(vp: SubViewport):
		var root := Control.new()
		root.size = Vector2(220, 160)
		vp.add_child(root)
		var bg := ColorRect.new()
		bg.color = Color(0.96, 0.95, 0.9)
		bg.size = root.size
		root.add_child(bg)
		var l := Label.new()
		l.text = "CLOSED\nback 6am\nsorry!"
		l.add_theme_font_override("font", Hud.font_bold)
		l.add_theme_font_size_override("font_size", 34)
		l.add_theme_color_override("font_color", Color(0.15, 0.15, 0.35))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = root.size
		l.position = Vector2(0, 10)
		root.add_child(l))
	paper(geo, Vector3(x0 - 0.14, 1.5, c.z - 0.6), -90.0, note, Vector2(0.3, 0.22))
	B.box(geo, Vector3(w, 0.02, d), Vector3(c.x + 0.2, 3.0, c.z), m.dark, false)
	B.box(geo, Vector3(0.6, 1.0, 0.5), Vector3(x0 - 0.5, 0.5, c.z + 2.1), m.brushed, true)
	B.text(geo, "Evening Post", Vector3(x0 - 0.81, 0.8, c.z + 2.1), 0.05, -90.0, Color(0.9, 0.9, 0.9), Hud.font_bold)


func _help_point(p: Vector3, rot_y: float) -> void:
	var f := Vector3(0, 0, 1).rotated(Vector3.UP, deg_to_rad(rot_y))
	B.box(geo, Vector3(0.36, 0.6, 0.12), p + Vector3(0, 1.35, 0), m.yellow, false, "hard", rot_y)
	B.box(geo, Vector3(0.12, 0.12, 0.02), p + Vector3(0, 1.45, 0) + f * 0.065, m.dark, false, "hard", rot_y)
	var led := B.box(geo, Vector3(0.05, 0.05, 0.02), p + Vector3(0.1, 1.22, 0) + f * 0.065, m.green_lamp, false, "hard", rot_y)
	led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.text(geo, "HELP", p + Vector3(0, 1.58, 0) + f * 0.065, 0.06, rot_y, Color(0.05, 0.05, 0.05), Hud.font_bold)


func _turnstiles() -> void:
	var z := GATE_Z
	# Barriers either side of the gate line: steel posts and glass panels.
	for sp in [[-10.0, -3.42], [3.42, 10.0]]:
		var w: float = sp[1] - sp[0]
		var cx: float = (sp[0] + sp[1]) * 0.5
		B.glass(geo, Vector3(w, 0.9, 0.02), Vector3(cx, 0.6, z), 0.0, m.glass, false)
		B.box(geo, Vector3(w, 0.05, 0.06), Vector3(cx, 1.08, z), m.steel, false)
		for k in int(w / 1.4) + 1:
			B.box(geo, Vector3(0.05, 1.1, 0.05), Vector3(sp[0] + k * w / int(w / 1.4), 0.55, z), m.steel, false)
		B.blocker(geo, Vector3(w, 2.4, 0.3), Vector3(cx, 1.2, z))
	# Five cabinets, four gates: brushed steel with rounded tops, smoked glass lids, card readers
	# and lane lights on the ends.
	var cab_prof := gate_profile()
	var lid := B.glass_mat(Color(0.05, 0.06, 0.07, 0.85), 0.05)
	for px in [-3.3, -1.65, 0.0, 1.65, 3.3]:
		var cab := B.extrude(geo, cab_prof, 1.5, Vector3(px, 0, z), m.stainless, 90.0)
		B.blocker(geo, Vector3(0.24, 1.04, 1.5), Vector3(px, 0.52, z))
		B.box(geo, Vector3(0.17, 0.012, 1.3), Vector3(px, 1.043, z), lid, false)
		B.cbox(geo, Vector3(0.26, 0.08, 1.52), Vector3(px, 0.04, z), m.rubber, 0.01, false)
		for end in [-1.0, 1.0]:
			B.cbox(geo, Vector3(0.25, 0.5, 0.03), Vector3(px, 0.62, z + end * 0.755), m.housing, 0.01, false)
		var reader := B.cbox(geo, Vector3(0.15, 0.025, 0.19), Vector3(px, 1.05, z + 0.45), B.emissive(Color(0.95, 0.72, 0.1), 1.1), 0.008, false)
		reader.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		B.cbox(geo, Vector3(0.1, 0.028, 0.13), Vector3(px, 1.052, z + 0.45), m.dark, 0.006, false)
		B.cbox(geo, Vector3(0.12, 0.08, 0.02), Vector3(px, 1.0, z - 0.6), m.dark, 0.006, false)
		cab.name = "GateCabinet"
	for gx in GATE_XS:
		var blocker := B.blocker(geo, Vector3(1.4, 2.4, 0.3), Vector3(gx, 1.2, z))
		B.box(geo, Vector3(1.4, 0.01, 1.5), Vector3(gx, 0.005, z), m.steel, false)
		var flaps := []
		for side in [-1.0, 1.0]:
			var pivot := Node3D.new()
			geo.add_child(pivot)
			pivot.position = Vector3(gx + side * 0.7, 0.0, z)
			var fl := B.glass(pivot, Vector3(0.6, 0.72, 0.02), Vector3(-side * 0.31, 0.72, 0), 0.0, B.glass_mat(Color(0.75, 0.85, 0.9, 0.2), 0.05), false)
			fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			B.box(pivot, Vector3(0.6, 0.03, 0.03), Vector3(-side * 0.31, 1.09, 0), m.rubber, false)
			B.box(pivot, Vector3(0.03, 0.72, 0.03), Vector3(-side * 0.6, 0.72, 0), m.rubber, false)
			flaps.append(pivot)
		var led_mat := B.emissive(Color(1.0, 0.1, 0.05), 3.0).duplicate() as StandardMaterial3D
		var led := B.box(geo, Vector3(0.07, 0.07, 0.02), Vector3(gx - 0.7 + 0.13, 0.85, z + 0.775), led_mat, false)
		var use := Interactable.create(geo, Vector3(1.4, 1.2, 0.9), Vector3(gx, 0.9, z + 0.55), "Tap your card")
		gates.append([blocker, flaps[0], flaps[1], use, led])


## Cross-section of a ticket-gate cabinet: square at the floor, rounded over the top.
func gate_profile(w := 0.24, h := 1.04) -> PackedVector2Array:
	var hw := w * 0.5
	return PackedVector2Array([Vector2(-hw, 0.0), Vector2(hw, 0.0), Vector2(hw, h - 0.1), Vector2(hw - 0.015, h - 0.05),
		Vector2(hw * 0.58, h - 0.015), Vector2(0.0, h), Vector2(-hw * 0.58, h - 0.015), Vector2(-hw + 0.015, h - 0.05), Vector2(-hw, h - 0.1)])


## Open one gate: flaps swing back, the light goes green; it shuts again once she is through.
func open_gate(i: int) -> void:
	var g: Array = gates[i]
	var blocker: StaticBody3D = g[0]
	var led: MeshInstance3D = g[4]
	(led.material_override as StandardMaterial3D).emission = Color(0.1, 1.0, 0.3)
	Audio.play_at("turnstile", blocker.global_position + Vector3(0, 1, 0), -4.0)
	blocker.position.y = -10.0
	for k in 2:
		var tw := create_tween()
		tw.tween_property(g[1 + k], "rotation:y", (-1.0 if k == 0 else 1.0) * deg_to_rad(80.0), 0.35)
	(g[3] as Interactable).enabled = false
	# It shuts once she is through. Not while she is still just past it with the lanyard
	# unphotographed, though: the shut gate's blocker is taller than the gate and hid the lanyard
	# from her camera, so walking through before the hint came made the clue impossible to get.
	while is_instance_valid(player):
		var pz := player.global_position.z
		if pz < GATE_Z - 4.0 or (pz < GATE_Z - 1.0 and Game.has_evidence("lanyard")):
			break
		await get_tree().physics_frame
	await get_tree().create_timer(0.6, false).timeout
	for k in 2:
		var tw := create_tween()
		tw.tween_property(g[1 + k], "rotation:y", 0.0, 0.3)
	blocker.position.y = 1.2
	(led.material_override as StandardMaterial3D).emission = Color(1.0, 0.1, 0.05)
	Audio.play_at("tick_relay", blocker.global_position + Vector3(0, 1, 0), -12.0)


# ---------------------------------------------------------------- escalators

func _escalators() -> void:
	var lo_z := ESC_TOP_Z - ESC_RUN
	# The shaft: tiled walls, a sloping ceiling, landings top and bottom.
	B.slab(geo, -3.4, ESC_TOP_Z, 3.4, -16.0, 0.0, 0.3, m.terrazzo)
	B.slab(geo, -3.4, lo_z - 1.3, 3.4, lo_z, LOW_Y, 0.3, m.terrazzo)
	for x in [-3.55, 3.55]:
		B.box(geo, Vector3(0.3, 4.0, 1.3), Vector3(x, 1.6, ESC_TOP_Z + 0.6), m.tile, true)
		slope_box(geo, Vector3(x, LOW_Y, lo_z), Vector3(x, 0.0, ESC_TOP_Z), 0.3, 4.2, 1.2, m.tile, true)
		B.box(geo, Vector3(0.3, 4.0, 1.4), Vector3(x, LOW_Y + 1.6, lo_z - 0.6), m.tile, true)
	slope_box(geo, Vector3(0, LOW_Y + 3.4, lo_z), Vector3(0, 3.4, ESC_TOP_Z), 7.4, 0.2, 0.0, m.ceiling_tiles, false, false)
	B.slab(geo, -3.4, ESC_TOP_Z, 3.4, -16.0, 3.5, 0.2, m.ceiling_tiles, "hard", false)
	B.slab(geo, -3.4, lo_z - 1.3, 3.4, lo_z, LOW_Y + 3.5, 0.2, m.ceiling_tiles, "hard", false)
	for x in [ESC_A_X, ESC_B_X]:
		_escalator(x, x == ESC_A_X)
	# The median between them: stainless, with uplighters on the working side only.
	var med_lo := Vector3(0, LOW_Y, lo_z)
	var med_hi := Vector3(0, 0.0, ESC_TOP_Z)
	slope_box(geo, med_lo, med_hi, 2.6, 0.9, 0.45, m.brushed, true)
	slope_box(geo, med_lo, med_hi, 2.62, 0.04, 0.92, m.dark, false, false)
	var n := 6
	for k in n:
		var t := (k + 0.5) / n
		var p := med_lo.lerp(med_hi, t) + Vector3(0, 0.95, 0)
		for side in [-1.0, 1.0]:
			var post := p + Vector3(side * 0.75, 0, 0)
			B.cylinder(geo, 0.03, 0.9, post + Vector3(0, 0.45, 0), m.steel, false, 8)
			var lit: bool = side < 0.0
			var head := B.cylinder(geo, 0.09, 0.14, post + Vector3(0, 0.95, 0), m.sodium if lit else m.tube_dead, false, 12)
			head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if lit:
				var l := B.omni(geo, post + Vector3(0, 1.3, 0), Color(1.0, 0.85, 0.62), 0.35, 4.0)
				l.omni_attenuation = 1.8
				if k == 3:
					l.shadow_enabled = true
	# Adverts up the shaft walls, the classic way.
	for k in 4:
		var t := (k + 0.6) / 4.5
		var p := med_lo.lerp(med_hi, t)
		lightbox(geo, Vector3(-3.38, p.y + 2.0, p.z), 90.0, posters[(k + 1) % 6], 0.45, Vector2(0.8, 1.2))
		lightbox(geo, Vector3(3.38, p.y + 2.0, p.z), -90.0, posters[(k + 3) % 6], 0.2, Vector2(0.8, 1.2))
	# The broken one: an A-frame sign at the top.
	_aframe(Vector3(ESC_B_X + 0.35, 0, ESC_TOP_Z + 1.7), 160.0, "OUT OF ORDER\nUse with care")


func _escalator(cx: float, working: bool) -> void:
	var lo := Vector3(cx, LOW_Y, ESC_TOP_Z - ESC_RUN)
	var hi := Vector3(cx, 0.0, ESC_TOP_Z)
	var w := 1.0
	# Collision: a ramp she walks on, sides she can't climb.
	slope_blocker(geo, lo, hi, w + 0.2, 0.2, -0.1)
	for side in [-1.0, 1.0]:
		var bx: float = cx + side * (w * 0.5 + 0.08)
		var blo := Vector3(bx, lo.y, lo.z)
		var bhi := Vector3(bx, hi.y, hi.z)
		slope_box(geo, blo, bhi, 0.1, 0.95, 0.5, m.brushed if side < 0 else m.dark, false)
		slope_box(geo, blo, bhi, 0.12, 0.08, 1.0, m.rubber, false, false)
		slope_blocker(geo, blo, bhi, 0.12, 2.4, 1.2)
		# flat runs at each end
		B.box(geo, Vector3(0.1, 0.95, 1.2), Vector3(bx, 0.48, hi.z + 0.6), m.brushed, true)
		B.box(geo, Vector3(0.12, 0.08, 1.2), Vector3(bx, 1.0, hi.z + 0.6), m.rubber, false)
		B.box(geo, Vector3(0.1, 0.95, 1.2), Vector3(bx, LOW_Y + 0.48, lo.z - 0.6), m.brushed, true)
		B.box(geo, Vector3(0.12, 0.08, 1.2), Vector3(bx, LOW_Y + 1.0, lo.z - 0.6), m.rubber, false)
	# comb plates
	B.box(geo, Vector3(w, 0.03, 0.5), Vector3(cx, 0.015, hi.z + 0.25), m.steel, false)
	B.box(geo, Vector3(w, 0.03, 0.5), Vector3(cx, LOW_Y + 0.015, lo.z - 0.25), m.steel, false)
	# Steps. The working escalator's steps are moved every frame by tick_escalator().
	var step_mat := B.color(Color(0.16, 0.16, 0.17), 0.5, 0.7)
	var count := 30
	for k in count:
		var t := (k + 0.5) / count
		var p := lo.lerp(hi, t)
		var s := B.box(geo, Vector3(w, 0.24, 0.42), p + Vector3(0, -0.1, 0.0), step_mat, false)
		var tread := B.box(s, Vector3(w, 0.01, 0.42), Vector3(0, 0.125, 0), m.yellow if k % 1 == 0 else step_mat, false)
		tread.scale = Vector3(1, 1, 0.06)
		tread.position.z = 0.2
		if working:
			esc_steps.append(s)


## Walking on the working escalator carries her down; called every physics frame.
func tick_escalator(delta: float) -> void:
	var lo := Vector3(ESC_A_X, LOW_Y, ESC_TOP_Z - ESC_RUN)
	var hi := Vector3(ESC_A_X, 0.0, ESC_TOP_Z)
	esc_phase = fmod(esc_phase + delta * 0.5 / (hi - lo).length(), 1.0)
	var n := esc_steps.size()
	for k in n:
		var t := fmod(float(k) / n + 1.0 - esc_phase, 1.0)
		esc_steps[k].position = lo.lerp(hi, t) + Vector3(0, -0.1, 0)
	if not is_instance_valid(player):
		return
	var p := player.global_position
	if absf(p.x - ESC_A_X) < 0.6 and p.z < ESC_TOP_Z + 0.2 and p.z > ESC_TOP_Z - ESC_RUN - 0.2 and player.is_on_floor():
		var d := (lo - hi).normalized()
		player.global_position += Vector3(0, 0, d.z) * 0.5 * delta


func _aframe(p: Vector3, rot_y: float, text: String) -> void:
	var n := Node3D.new()
	geo.add_child(n)
	n.position = p
	n.rotation.y = deg_to_rad(rot_y)
	for side in [-1.0, 1.0]:
		var b := B.box(n, Vector3(0.6, 0.9, 0.03), Vector3(0, 0.45, side * 0.18), m.yellow, false)
		b.rotation.x = side * 0.2
	var l := B.text(n, text, Vector3(0, 0.55, 0.28), 0.06, 0.0, Color(0.05, 0.05, 0.05), Hud.font_bold)
	l.rotation.x = -0.2
	B.blocker(n, Vector3(0.65, 1.0, 0.45), Vector3(0, 0.5, 0))


# ---------------------------------------------------------------- platforms

func _lower_concourse() -> void:
	var lo_z := ESC_TOP_Z - ESC_RUN
	var z0 := lo_z - 1.3
	var y := LOW_Y
	B.slab(geo, -6.0, P1_Z0, 6.0, z0, y, 0.3, m.terrazzo)
	B.slab(geo, -6.0, P1_Z0, 6.0, z0, y + 3.5, 0.2, m.ceiling_tiles, "hard", false)
	B.wall(geo, Vector2(-6.0, z0), Vector2(6.0, z0), y, 3.5, 0.3, m.tile, [[6.0, 6.8, 0.0, 3.5]])
	B.wall(geo, Vector2(-6.0, z0), Vector2(-6.0, P1_Z0), y, 3.5, 0.3, m.tile)
	B.wall(geo, Vector2(6.0, z0), Vector2(6.0, P1_Z0), y, 3.5, 0.3, m.tile)
	var t := fixture(geo, Vector3(0, y + 3.45, (z0 + P1_Z0) * 0.5), 1.6, 0.0, m.tube)
	B.omni(geo, Vector3(0, y + 3.2, (z0 + P1_Z0) * 0.5), Color(0.86, 0.96, 1.0), 1.4, 7.0)
	B.box(geo, Vector3(3.6, 0.36, 0.06), Vector3(0, y + 2.9, P1_Z0 + 0.2), m.teal, false)
	# On the passage side of its board, facing the people walking down to the platform.
	B.text(geo, "Platform 1   ·   Marlowe Park, Ashby Lane  →", Vector3(0, y + 2.9, P1_Z0 + 0.24), 0.11, 0.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	lightbox(geo, Vector3(-5.82, y + 1.5, (z0 + P1_Z0) * 0.5), 90.0, posters[1], 0.5)
	paper(geo, Vector3(5.83, y + 1.5, (z0 + P1_Z0) * 0.5 + 0.8), -90.0, posters[6])


func _platform_hall() -> void:
	var y := LOW_Y
	var x0 := -HALL_X
	var x1 := HALL_X
	# Platform 1 and 2 decks, the edge faces down to the track bed.
	B.slab(geo, x0, P1_Z1, x1, P1_Z0, y, 1.5, m.terrazzo)
	B.slab(geo, x0, P2_Z1, x1, P2_Z0, y, 1.5, m.terrazzo)
	for z in [P1_Z1 + 0.35, P2_Z0 - 0.35]:
		B.box(geo, Vector3(x1 - x0, 0.012, 0.7), Vector3(0, y + 0.006, z), m.tactile, false)
	for z in [P1_Z1 + 0.78, P2_Z0 - 0.78]:
		B.box(geo, Vector3(x1 - x0, 0.01, 0.08), Vector3(0, y + 0.005, z), m.white, false)
	for z in [P1_Z1, P2_Z0]:
		B.box(geo, Vector3(x1 - x0, 0.12, 0.25), Vector3(0, y - 0.06, z), m.antiskid, false)
	# She can't step down onto the track (nor can anyone else). The Platform 1 edge opens for boarding.
	p1_edge = B.blocker(geo, Vector3(x1 - x0, 2.5, 0.2), Vector3(0, y + 1.25, P1_Z1 - 0.1))
	B.blocker(geo, Vector3(x1 - x0, 2.5, 0.2), Vector3(0, y + 1.25, P2_Z0 + 0.1))
	# Back walls: Platform 1 has the arch from the concourse; Platform 2 its exit at the east.
	B.wall(geo, Vector2(x0, P1_Z0), Vector2(x1, P1_Z0), y, PLAT_CEIL - y, 0.3, m.tile, [[HALL_X, 6.0, 0.0, 3.5]])
	B.wall(geo, Vector2(x0, P2_Z1), Vector2(x1, P2_Z1), y, PLAT_CEIL - y, 0.3, m.tile, [[HALL_X + P2_EXIT_X + 1.5, 3.0, 0.0, 2.8]])
	# The Platform 2 exit: a passage into the dark and stairs going up.
	_p2_exit()
	# Ceiling: dark ribbed concrete with deep transverse beams.
	B.slab(geo, x0, P2_Z1, x1, P1_Z0, PLAT_CEIL + 0.3, 0.3, m.ribbed, "hard", false)
	var bx := x0 + 3.75
	while bx < x1:
		B.box(geo, Vector3(0.5, 0.6, P1_Z0 - P2_Z1), Vector3(bx, PLAT_CEIL - 0.3, (P1_Z0 + P2_Z1) * 0.5), m.concrete, false)
		bx += 7.5
	# Teal frieze with the station name; adverts in between.
	for plat in [[P1_Z0 + 0.16, 180.0], [P2_Z1 - 0.16, 0.0]]:
		var wz: float = plat[0]
		var face: float = plat[1]
		B.box(geo, Vector3(x1 - x0, 0.14, 0.02), Vector3(0, y + 2.75, wz), m.teal, false)
		B.box(geo, Vector3(x1 - x0, 0.06, 0.02), Vector3(0, y + 0.95, wz), m.teal, false)
		var k := 0
		var x := x0 + 6.0
		while x < x1 - 4.0:
			if (absf(x) < 4.0 and face == 180.0) or (face == 0.0 and absf(x - (x0 + HALL_X + P2_EXIT_X + 1.5)) < 2.8):
				x += 6.0
				continue
			if k % 2 == 0:
				name_sign(geo, Vector3(x, y + 2.75, wz), face, "HALDEN ST", m.teal)
			else:
				lightbox(geo, Vector3(x, y + 1.85, wz), face, posters[(k + (0 if face == 180.0 else 3)) % 6], 0.55)
			k += 1
			x += 6.0


func _p2_exit() -> void:
	var y := LOW_Y
	var x := P2_EXIT_X + 1.5
	var z0 := P2_Z1
	B.slab(geo, x - 1.5, z0 - 6.0, x + 1.5, z0, y, 0.3, m.terrazzo)
	B.slab(geo, x - 1.5, z0 - 6.0, x + 1.5, z0, y + 2.8, 0.2, m.ceiling_tiles, "hard", false)
	B.box(geo, Vector3(0.3, 2.8, 6.0), Vector3(x - 1.65, y + 1.4, z0 - 3.0), m.tile, true)
	B.box(geo, Vector3(0.3, 2.8, 6.0), Vector3(x + 1.65, y + 1.4, z0 - 3.0), m.tile, true)
	for i in 8:
		B.box(geo, Vector3(3.0, 0.2, 0.3), Vector3(x, y + 0.1 + i * 0.2, z0 - 3.2 - i * 0.3), m.terrazzo, true)
	B.box(geo, Vector3(3.3, 3.0, 0.3), Vector3(x, y + 1.5, z0 - 6.15), m.tile, true)
	B.box(geo, Vector3(2.6, 0.36, 0.06), Vector3(x, y + 3.15, z0 + 0.2), m.teal, false)
	B.text(geo, "Exit", Vector3(x, y + 3.15, z0 + 0.24), 0.12, 0.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	var t := fixture(geo, Vector3(x, y + 2.75, z0 - 2.0), 1.0, 0.0, m.tube_dead)
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _tracks_and_tunnels() -> void:
	var y := BED_Y
	var x0 := -HALL_X - 40.0
	var x1 := HALL_X + 40.0
	B.slab(geo, x0, P2_Z0, x1, P1_Z1, y, 0.3, m.bed, "hard", false)
	var rail_mat := B.color(Color(0.42, 0.4, 0.38), 0.25, 0.9)
	var sleeper := BoxMesh.new()
	sleeper.size = Vector3(0.24, 0.14, 2.4)
	for tz in [T1_Z, T2_Z]:
		for dz in [-0.72, 0.72]:
			var r := B.box(geo, Vector3(x1 - x0, 0.16, 0.07), Vector3(0, y + 0.22, tz + dz), rail_mat, false)
			r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = sleeper
		var count := int((x1 - x0) / 0.7)
		mm.instance_count = count
		for k in count:
			mm.set_instance_transform(k, Transform3D(Basis(), Vector3(x0 + k * 0.7, y + 0.07, tz)))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = B.color(Color(0.3, 0.3, 0.29), 0.9)
		geo.add_child(mmi)
	# The column line between the tracks, tiled like the walls.
	var cx := -HALL_X + 3.5
	while cx < HALL_X:
		B.box(geo, Vector3(0.7, PLAT_CEIL - y, 0.7), Vector3(cx, (PLAT_CEIL + y) * 0.5, (T1_Z + T2_Z) * 0.5), m.tile, true)
		cx += 7.0
	# End walls with the tunnel mouths, and the tunnels running on into the dark.
	for s in [-1.0, 1.0]:
		var ex: float = s * HALL_X
		B.box(geo, Vector3(0.4, PLAT_CEIL - LOW_Y, P1_Z0 - P1_Z1), Vector3(ex + s * 0.2, (PLAT_CEIL + LOW_Y) * 0.5, (P1_Z0 + P1_Z1) * 0.5), m.tile, true)
		B.box(geo, Vector3(0.4, PLAT_CEIL - LOW_Y, P2_Z0 - P2_Z1), Vector3(ex + s * 0.2, (PLAT_CEIL + LOW_Y) * 0.5, (P2_Z0 + P2_Z1) * 0.5), m.tile, true)
		B.box(geo, Vector3(0.4, PLAT_CEIL - (y + 4.6), P1_Z1 - P2_Z0), Vector3(ex + s * 0.2, (PLAT_CEIL + y + 4.6) * 0.5, (P1_Z1 + P2_Z0) * 0.5), m.tile, true)
		var tx0: float = ex + s * 0.4
		var tx1: float = ex + s * 40.0
		var tl := absf(tx1 - tx0)
		var tcx: float = (tx0 + tx1) * 0.5
		for wz in [P1_Z1 + 0.15, P2_Z0 - 0.15]:
			B.box(geo, Vector3(tl, 4.8, 0.3), Vector3(tcx, y + 2.4, wz), m.concrete, false)
		B.box(geo, Vector3(tl, 0.3, P1_Z1 - P2_Z0), Vector3(tcx, y + 4.75, (P1_Z1 + P2_Z0) * 0.5), m.concrete, false)
		B.box(geo, Vector3(0.3, 4.8, P1_Z1 - P2_Z0), Vector3(tx1, y + 2.4, (P1_Z1 + P2_Z0) * 0.5), m.black, false)
		# Dim tunnel lamps and a red signal at each mouth.
		for k in 3:
			var lx: float = ex + s * (10.0 + k * 11.0)
			var lamp := B.box(geo, Vector3(0.3, 0.15, 0.15), Vector3(lx, y + 3.4, P1_Z1 - 0.3), m.sodium, false)
			var ll := B.omni(geo, Vector3(lx, y + 3.2, P1_Z1 - 0.6), Color(1.0, 0.75, 0.45), 0.5, 4.0)
			tunnel_lamps[0 if s < 0.0 else 1].append([lamp, ll])
		for tz in [T1_Z, T2_Z]:
			var sig := Vector3(ex + s * 3.0, y + 3.0, tz + (1.9 if tz == T1_Z else -1.9))
			B.box(geo, Vector3(0.3, 0.7, 0.3), sig, m.dark, false)
			B.box(geo, Vector3(0.1, 0.14, 0.14), sig + Vector3(-s * 0.16, 0.15, 0), m.red_lamp, false)
			var rl := B.omni(geo, sig + Vector3(-s * 0.4, 0.15, 0), Color(1.0, 0.08, 0.04), 0.8, 3.5)
			rl.light_volumetric_fog_energy = 3.0
	# Platform ends: railings and a warning.
	for s in [-1.0, 1.0]:
		for zr in [[P1_Z0, P1_Z1], [P2_Z1, P2_Z0]]:
			var x: float = s * (HALL_X - 1.2)
			var cz: float = (zr[0] + zr[1]) * 0.5
			B.box(geo, Vector3(0.06, 1.1, absf(zr[1] - zr[0])), Vector3(x, LOW_Y + 0.55, cz), m.yellow, false)
			B.box(geo, Vector3(0.06, 0.06, absf(zr[1] - zr[0])), Vector3(x, LOW_Y + 1.1, cz), m.yellow, false)
			B.blocker(geo, Vector3(0.3, 2.5, absf(zr[1] - zr[0])), Vector3(x, LOW_Y + 1.25, cz))
			B.text(geo, "NO ENTRY BEYOND THIS POINT", Vector3(x - s * 0.04, LOW_Y + 0.8, cz), 0.06, -90.0 * s, Color(0.05, 0.05, 0.05), Hud.font_bold)


func _platform_dressing() -> void:
	var y := LOW_Y
	# Light troughs over each platform. Two fittings are dead, two are failing.
	var dead := [[1, 30.0], [2, -24.0], [2, 18.0]]
	var flick := [[1, -30.0, "fault"], [2, -12.0, "dying"]]
	for plat in [1, 2]:
		var lz: float = (P1_Z0 + P1_Z1) * 0.5 + 0.4 if plat == 1 else (P2_Z0 + P2_Z1) * 0.5 - 0.4
		var x := -42.0
		while x <= 42.0:
			var is_dead := false
			for d in dead:
				if d[0] == plat and absf(d[1] - x) < 1.0:
					is_dead = true
			var t := fixture(geo, Vector3(x, y + 3.4, lz), 2.6, 0.0, m.tube_dead if is_dead else m.tube)
			B.cylinder(geo, 0.012, PLAT_CEIL - (y + 3.4), Vector3(x - 1.0, (PLAT_CEIL + y + 3.4) * 0.5, lz), m.dark, false, 6)
			B.cylinder(geo, 0.012, PLAT_CEIL - (y + 3.4), Vector3(x + 1.0, (PLAT_CEIL + y + 3.4) * 0.5, lz), m.dark, false, 6)
			var l: Light3D = null
			var key := int(round(x + 42.0)) % 12 == 0
			var fmode := ""
			for f in flick:
				if f[0] == plat and absf(f[1] - x) < 1.0:
					fmode = f[2]
			if not is_dead and (key or fmode != ""):
				l = B.omni(geo, Vector3(x, y + 3.1, lz), Color(0.86, 0.96, 1.0), 1.7, 10.0)
				l.omni_attenuation = 1.2
			if fmode != "":
				add_flicker(t, l, fmode)
			x += 6.0
	# Two shadow-casting lights where she waits, and one over the far wall where he will stand.
	for sp in [Vector3(0.0, y + 3.3, -38.1), Vector3(6.0, y + 3.3, -38.1), Vector3(-6.0, y + 3.3, -52.9)]:   # under troughs
		var s := B.spot(geo, sp, Color(0.86, 0.96, 1.0), 2.2, 9.0, 70.0, true)
		s.light_volumetric_fog_energy = 1.5
	# Departure board hanging over Platform 1.
	_departure_board(Vector3(-6.0, y + 2.85, -38.3))
	# Benches, bins, help point, cameras, the odd bit of litter.
	for bx in [-20.0, -8.5, 14.0, 26.0]:
		bench(geo, Vector3(bx, y, P1_Z0 - 0.55), 180.0)
	for bx in [-14.0, 8.0, 22.0]:
		bench(geo, Vector3(bx, y, P2_Z1 + 0.55), 0.0)
	for bx in [-11.5, 17.0]:
		bin(geo, Vector3(bx, y, P1_Z0 - 0.55))
	bin(geo, Vector3(3.5, y, P2_Z1 + 0.55), true)
	_help_point(Vector3(4.0, y, P1_Z0 - 0.18), 180.0)
	for cx in [-25.0, 25.0]:
		B.prop(geo, "security_camera_01", Vector3(cx, y + 3.9, P1_Z0 - 0.44), 180.0 + (20.0 if cx < 0 else -20.0), 1.0, false)
	B.prop(geo, "security_camera_01", Vector3(-4.0, y + 3.9, P2_Z1 + 0.44), 15.0, 1.0, false)
	B.extinguisher(geo, Vector3(-4.8, y, P1_Z0 - 0.25), 180.0, 1.0)
	B.prop(geo, "WetFloorSign_01", Vector3(30.0, y, -38.3), 30.0, 1.0, false)
	# Speakers for the broken PA.
	for sx in [-30.0, -10.0, 10.0, 30.0]:
		B.box(geo, Vector3(0.3, 0.2, 0.2), Vector3(sx, y + 3.7, P1_Z0 - 0.2), m.housing, false)
		B.box(geo, Vector3(0.3, 0.2, 0.2), Vector3(sx, y + 3.7, P2_Z1 + 0.2), m.housing, false)
	# Litter on the platform and in the track bed.
	var lit_mat := B.color(Color(0.8, 0.78, 0.72), 0.9)
	for k in 26:
		var on_track := k % 3 == 0
		var p := Vector3(rng.randf_range(-40, 40), (BED_Y + 0.15) if on_track else (y + 0.01), rng.randf_range(P1_Z1 - 8.5, P1_Z1 - 0.5) if on_track else rng.randf_range(P1_Z0 - 4.0, P1_Z0 - 0.5))
		var lb := B.box(geo, Vector3(rng.randf_range(0.06, 0.2), 0.004, rng.randf_range(0.08, 0.25)), p, lit_mat, false, "hard", rng.randf_range(0, 180))
		lb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_platform_wear()
	# Platform numbers on the column line.
	for px in [-31.5, 10.5]:
		name_sign(geo, Vector3(px, y + 2.6, (T1_Z + T2_Z) * 0.5 + 0.37), 0.0, "1  ·  Marlowe Park", m.teal, 2.4)
		name_sign(geo, Vector3(px, y + 2.6, (T1_Z + T2_Z) * 0.5 - 0.37), 180.0, "2  ·  Not in service", m.teal, 2.4)


## Services, cabinets, painted warnings and the grime of a station that is cleaned at 5 am.
func _platform_wear() -> void:
	var y := LOW_Y
	var ceil_y := PLAT_CEIL - 0.6
	# A dark tiled dado along both back walls, under the teal line.
	B.box(geo, Vector3(42.0, 0.92, 0.03), Vector3(-24.0, y + 0.46, P1_Z0 - 0.165), m.dado, false)
	B.box(geo, Vector3(42.0, 0.92, 0.03), Vector3(24.0, y + 0.46, P1_Z0 - 0.165), m.dado, false)
	B.box(geo, Vector3(90.0, 0.92, 0.03), Vector3(0, y + 0.46, P2_Z1 + 0.165), m.dado, false)
	# Pipes and cable trays along both back walls, under the beams.
	services(geo, Vector3(-44.8, 0, P1_Z0 - 0.75), Vector3(44.8, 0, P1_Z0 - 0.75), ceil_y, "pt")
	services(geo, Vector3(44.8, 0, P2_Z1 + 0.75), Vector3(-44.8, 0, P2_Z1 + 0.75), ceil_y, "pt")
	# Equipment cabinets at the platform ends, a fire point and staff-only doors.
	for spot in [[Vector3(-41.0, y, P1_Z0 - 0.3), 180.0], [Vector3(41.4, y, P2_Z1 + 0.3), 0.0]]:
		_equipment_cabinet(spot[0], spot[1])
	_fire_point(Vector3(7.0, y, P1_Z0 - 0.17), 180.0)
	_fire_point(Vector3(30.0, y, P2_Z1 + 0.17), 0.0)
	_staff_door(Vector3(-36.0, y, P1_Z0 - 0.19), 180.0)
	_staff_door(Vector3(-30.0, y, P2_Z1 + 0.19), 0.0)
	# WATCH THE GAP painted along both edges.
	for z in [P1_Z1 + 0.95, P2_Z0 - 0.95]:
		var face := 0.0 if z > -45.0 else 180.0
		var x := -40.0
		while x < 41.0:
			var l := B.text(geo, "WATCH THE GAP", Vector3(x, y + 0.012, z), 0.22, 0.0, Color(0.92, 0.9, 0.85, 0.85), Hud.font_bold)
			l.basis = Basis(Vector3.UP, deg_to_rad(face)) * Basis(Vector3.RIGHT, -PI * 0.5)
			x += 10.0
	# Wear: grime along the skirting, leaks from the ceiling, gum everywhere people stand.
	skirting_grime(geo, Vector3(-44.5, y, P1_Z0 - 0.16), Vector3(-6.5, y, P1_Z0 - 0.16), Vector3.FORWARD)
	skirting_grime(geo, Vector3(6.5, y, P1_Z0 - 0.16), Vector3(44.5, y, P1_Z0 - 0.16), Vector3.FORWARD)
	skirting_grime(geo, Vector3(-44.5, y, P2_Z1 + 0.16), Vector3(44.5, y, P2_Z1 + 0.16), Vector3.BACK)
	for lx in [-39.0, -17.0, 4.5, 23.0, 37.0]:
		leak(geo, Vector3(lx, PLAT_CEIL - 0.2, P1_Z0 - 0.16), Vector3.FORWARD, rng.randf_range(2.0, 4.2), rng.randf_range(0.8, 1.6), rng.randf() < 0.4)
	for lx in [-33.0, -6.0, 15.0, 31.0, 42.0]:
		leak(geo, Vector3(lx, PLAT_CEIL - 0.2, P2_Z1 + 0.16), Vector3.BACK, rng.randf_range(2.0, 4.5), rng.randf_range(0.8, 1.8), rng.randf() < 0.5)
	gum(geo, -40.0, P1_Z1 + 0.9, 40.0, P1_Z0 - 0.4, y, 160)
	gum(geo, -40.0, P2_Z1 + 0.4, 40.0, P2_Z0 - 0.9, y, 110)
	# Platform 2 is the forgotten side: tags on the wall, an old poster half torn away.
	for k in 4:
		var gx: float = [-25.5, -12.0, 18.0, 35.0][k]
		B.decal(geo, "graffiti_%02d" % [2, 5, 9, 12][k], Vector3(gx, y + 1.3, P2_Z1 + 0.16), Vector3(rng.randf_range(1.2, 2.2), 0.3, rng.randf_range(0.6, 1.0)), Vector3.BACK, Color(1, 1, 1, 0.85))
	paper(geo, Vector3(-24.0, y + 1.4, P2_Z1 + 0.17), 0.0, posters[6])


func _equipment_cabinet(p: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	geo.add_child(root)
	root.position = p
	root.rotation.y = deg_to_rad(rot_y)
	var grey := B.color(Color(0.42, 0.45, 0.44), 0.55, 0.5)
	B.cbox(root, Vector3(1.6, 1.9, 0.5), Vector3(0, 0.95, 0.25), grey, 0.02, true)
	for dx in [-0.4, 0.4]:
		B.cbox(root, Vector3(0.76, 1.8, 0.02), Vector3(dx, 0.95, 0.51), grey, 0.008, false)
		B.cbox(root, Vector3(0.03, 0.18, 0.03), Vector3(dx + (0.3 if dx < 0 else -0.3), 1.0, 0.53), m.dark, 0.008, false)
		for k in 6:
			B.box(root, Vector3(0.5, 0.015, 0.01), Vector3(dx, 0.25 + k * 0.04, 0.525), m.dark, false)
	B.cbox(root, Vector3(0.3, 0.2, 0.01), Vector3(-0.4, 1.55, 0.525), m.yellow, 0.004, false)
	B.text(root, "DANGER\n600 V", Vector3(-0.4, 1.55, 0.532), 0.04, 0.0, Color(0.05, 0.05, 0.05), Hud.font_bold)
	B.text(root, "SIGNALLING EQUIPMENT · STAFF ONLY", Vector3(0.4, 1.7, 0.532), 0.025, 0.0, Color(0.9, 0.9, 0.88), Hud.font_bold)


func _fire_point(p: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	geo.add_child(root)
	root.position = p
	root.rotation.y = deg_to_rad(rot_y)
	B.cbox(root, Vector3(0.9, 0.36, 0.02), Vector3(0, 1.95, 0.01), m.red, 0.006, false)
	B.text(root, "FIRE EXTINGUISHER", Vector3(0, 1.95, 0.025), 0.045, 0.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	B.extinguisher(root, Vector3(-0.2, 0, 0.2), 0.0, 1.0)
	B.extinguisher(root, Vector3(0.2, 0, 0.2), 0.0, 1.0)
	B.prop(root, "fire_alarm", Vector3(0.0, 1.45, 0.02), 0.0, 1.4, false)


func _staff_door(p: Vector3, rot_y: float) -> void:
	var root := Node3D.new()
	geo.add_child(root)
	root.position = p
	root.rotation.y = deg_to_rad(rot_y)
	var paint := B.color(Color(0.18, 0.22, 0.24), 0.55, 0.3)
	B.cbox(root, Vector3(1.1, 2.15, 0.06), Vector3(0, 1.075, 0.0), m.housing, 0.01, false)
	B.cbox(root, Vector3(0.98, 2.05, 0.05), Vector3(0, 1.03, 0.02), paint, 0.008, false)
	B.cbox(root, Vector3(0.04, 0.2, 0.05), Vector3(0.38, 1.05, 0.06), m.steel, 0.01, false)
	B.cbox(root, Vector3(0.36, 0.12, 0.01), Vector3(0, 1.6, 0.05), m.white, 0.004, false)
	B.text(root, "STAFF ONLY", Vector3(0, 1.6, 0.057), 0.04, 0.0, Color(0.7, 0.05, 0.05), Hud.font_bold)
	B.cbox(root, Vector3(0.98, 0.25, 0.01), Vector3(0, 0.15, 0.048), m.brushed, 0.004, false)
	var lamp := B.prop(root, "industrial_wall_sconce", Vector3(0, 2.4, 0.0), 0.0, 1.0, false)
	lamp.name = "DoorLamp"
	var l := B.omni(root, Vector3(0, 2.35, 0.25), Color(1.0, 0.75, 0.45), 0.5, 3.0)
	l.light_volumetric_fog_energy = 0.5


func _departure_board(p: Vector3) -> void:
	for dx in [-1.0, 1.0]:
		B.cylinder(geo, 0.015, PLAT_CEIL - p.y, Vector3(p.x + dx, (PLAT_CEIL + p.y) * 0.5, p.z), m.dark, false, 6)
	B.box(geo, Vector3(2.6, 0.62, 0.14), p, m.housing, false)
	for face in [0.0, 180.0]:
		var f := Vector3(0, 0, 0.075).rotated(Vector3.UP, deg_to_rad(face))
		B.box(geo, Vector3(2.45, 0.5, 0.005), p + f, m.black, false, "hard", face)
		var c := Color(1.0, 0.6, 0.12)
		var r := Vector3(1, 0, 0).rotated(Vector3.UP, deg_to_rad(face))
		var l1 := B.text(geo, "1  Marlowe Park", p + f * 1.05 + Vector3(0, 0.1, 0) - r * 0.35, 0.12, face, c, Hud.font_bold, 0.0, true)
		var l2 := B.text(geo, "6 min", p + f * 1.05 + Vector3(0, 0.1, 0) + r * 0.85, 0.12, face, c, Hud.font_bold, 0.0, true)
		var l3 := B.text(geo, "Last train", p + f * 1.05 + Vector3(0, -0.12, 0) - r * 0.35, 0.09, face, c, Hud.font_regular, 0.0, true)
		board_labels.append_array([l1, l2, l3])
	var glow := B.omni(geo, p + Vector3(0, -0.4, 0.3), Color(1.0, 0.55, 0.15), 0.25, 2.5)
	glow.light_specular = 0.2


func set_board(line1: String, mins: String, line3: String) -> void:
	for k in range(0, board_labels.size(), 3):
		board_labels[k].text = line1
		board_labels[k + 1].text = mins
		board_labels[k + 2].text = line3


func _wind_particles() -> void:
	# Grit and paper lifted by the air a train pushes ahead of it.
	wind_dust = GPUParticles3D.new()
	wind_dust.amount = 70
	wind_dust.lifetime = 3.0
	wind_dust.emitting = false
	wind_dust.visibility_aabb = AABB(Vector3(-30, -3, -8), Vector3(60, 8, 16))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(20, 1.2, 4)
	pm.direction = Vector3(1, 0.15, 0)
	pm.spread = 25.0
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 5.0
	pm.gravity = Vector3(0, -0.6, 0)
	pm.angular_velocity_min = -200.0
	pm.angular_velocity_max = 200.0
	pm.scale_min = 0.4
	pm.scale_max = 1.2
	wind_dust.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	var qm := StandardMaterial3D.new()
	qm.albedo_color = Color(0.55, 0.53, 0.5)
	qm.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = qm
	wind_dust.draw_pass_1 = q
	geo.add_child(wind_dust)
	wind_dust.position = Vector3(0, LOW_Y + 0.6, (P1_Z0 + P1_Z1) * 0.5)


# ---------------------------------------------------------------- the ride

func _ride() -> void:
	ride_root = Node3D.new()
	ride_root.name = "Ride"
	geo.add_child(ride_root)
	ride_root.position = RIDE
	ride_train = Train.make(ride_root, 3, "Ashby Lane")
	ride_train.name = "RideTrain"
	# Rails under it (they don't need to move: nobody can see them from inside).
	var rail_mat := B.color(Color(0.42, 0.4, 0.38), 0.25, 0.9)
	for dz in [-0.72, 0.72]:
		B.box(ride_root, Vector3(200.0, 0.16, 0.07), Vector3(0, -1.28, dz), rail_mat, false)
	# The tunnel: segments that scroll past and wrap around.
	tunnel = Node3D.new()
	tunnel.name = "Tunnel"
	ride_root.add_child(tunnel)
	for i in TUN_COUNT:
		var s := _tunnel_segment(i)
		tun_segs.append(s)
	for x in [-TUN_SEG * TUN_COUNT * 0.5 - 0.2, TUN_SEG * TUN_COUNT * 0.5 + 0.2]:
		B.box(ride_root, Vector3(0.3, 6.0, 6.0), Vector3(x, 1.0, 0), m.black, false)
	place_tunnel()


func _tunnel_segment(i: int) -> Node3D:
	var s := Node3D.new()
	tunnel.add_child(s)
	var L := TUN_SEG
	for z in [-2.3, 2.3]:
		B.box(s, Vector3(L, 5.2, 0.3), Vector3(0, 0.8, z + sign(z) * 0.15), m.tun_wall, false)
		# cable runs along the wall
		for k in 3:
			var cab := B.box(s, Vector3(L, 0.045, 0.045), Vector3(0, 1.0 + k * 0.12, z - sign(z) * 0.05), m.rubber, false)
			cab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		B.box(s, Vector3(0.05, 0.4, 0.06), Vector3(-L * 0.25, 1.1, z - sign(z) * 0.03), m.dark, false)
		B.box(s, Vector3(0.05, 0.4, 0.06), Vector3(L * 0.25, 1.1, z - sign(z) * 0.03), m.dark, false)
	B.box(s, Vector3(L, 0.3, 5.2), Vector3(0, 3.35, 0), m.tun_wall, false)
	B.box(s, Vector3(L, 0.2, 4.6), Vector3(0, -1.55, 0), m.tun_bed, false)
	# Cast-iron lining rings every metre: they strobe past the windows and sell the speed.
	var rib := B.color(Color(0.07, 0.07, 0.075), 0.7, 0.3)
	for k in int(L):
		var rx := -L * 0.5 + k + 0.5
		for z in [-2.3, 2.3]:
			var rb := B.box(s, Vector3(0.12, 5.0, 0.1), Vector3(rx, 0.8, z - sign(z) * 0.01), rib, false)
			rb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var rt := B.box(s, Vector3(0.12, 0.1, 4.6), Vector3(rx, 3.19, 0), rib, false)
		rt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Water seeping through the lining, here and there.
	if i % 3 == 0:
		B.decal(s, "leak_016a_rust" if i % 2 == 0 else "leak_013a_grime", Vector3(L * 0.1, 1.4, -2.15), Vector3(1.6, 0.5, 3.2), Vector3.BACK, Color(1, 1, 1, 0.75))
	var sl := BoxMesh.new()
	sl.size = Vector3(0.24, 0.14, 2.4)
	for k in int(L / 0.7):
		var mi := MeshInstance3D.new()
		mi.mesh = sl
		mi.material_override = B.color(Color(0.26, 0.26, 0.25), 0.9)
		s.add_child(mi)
		mi.position = Vector3(-L * 0.5 + k * 0.7 + 0.35, -1.38, 0)
	# A lamp in a cage every segment, alternating sides; a refuge niche every fourth.
	var side := 1.0 if i % 2 == 0 else -1.0
	var lamp := B.box(s, Vector3(0.35, 0.16, 0.14), Vector3(0, 2.4, side * 2.12), m.sodium, false)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := B.omni(s, Vector3(0, 2.3, side * 1.9), Color(1.0, 0.72, 0.42), 1.1, 4.5)
	l.omni_attenuation = 1.6
	if i % 4 == 1:
		B.box(s, Vector3(1.4, 2.0, 0.05), Vector3(L * 0.3, 0.5, -side * 2.13), m.black, false)
		B.box(s, Vector3(0.5, 0.35, 0.03), Vector3(L * 0.3, 1.8, -side * 2.12), B.color(Color(0.95, 0.95, 0.95), 0.5), false)
	if i % 7 == 3:
		var sig := B.box(s, Vector3(0.12, 0.12, 0.1), Vector3(-L * 0.3, 2.0, side * 2.1), m.red_lamp, false)
		sig.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


## Place tunnel segments for the current scroll offset; hide any that overlap a station in view.
func place_tunnel() -> void:
	var total := TUN_SEG * TUN_COUNT
	var spans := []
	for st in [stop_station, marlowe]:
		if st and st.visible:
			spans.append([st.position.x - 36.0, st.position.x + 36.0])
	for i in TUN_COUNT:
		var x := fposmod(i * TUN_SEG - tun_offset + total * 0.5, total) - total * 0.5
		tun_segs[i].position.x = x
		var hide := false
		for sp in spans:
			if x + TUN_SEG * 0.5 > sp[0] and x - TUN_SEG * 0.5 < sp[1]:
				hide = true
		tun_segs[i].visible = not hide


## Advance the world past the train by `dist` metres (stations move with it).
func scroll(dist: float) -> void:
	tun_offset += dist
	for st in [stop_station, marlowe]:
		if st and st.visible:
			st.position.x -= dist
	place_tunnel()


## A plain station the train calls at (Cardew Rd, Wick Lane, Ashby Lane): a lit platform on the
## north side with its name every few metres. Slides in from +X like the tunnel.
func _stop_station() -> void:
	stop_station = Node3D.new()
	stop_station.name = "StopStation"
	ride_root.add_child(stop_station)
	var s := stop_station
	var L := 72.0
	var z0 := -1.5
	var z1 := -6.5
	B.box(s, Vector3(L, 1.5, z0 - z1), Vector3(0, -0.75, (z0 + z1) * 0.5), m.mv_terrazzo, true)
	B.box(s, Vector3(L, 0.012, 0.7), Vector3(0, 0.006, z0 - 0.35), m.mv_tactile, false)
	B.box(s, Vector3(L, 4.5, 0.3), Vector3(0, 2.25, z1 - 0.15), m.mv_tile, true)
	B.box(s, Vector3(L, 0.3, z0 - z1 + 4.0), Vector3(0, 4.15, (z0 + z1) * 0.5 + 2.0), m.mv_ribbed, false)
	B.box(s, Vector3(L, 5.4, 0.3), Vector3(0, 1.0, 2.45), m.mv_tile, false)
	B.box(s, Vector3(L, 0.2, 4.0), Vector3(0, -1.55, 0.3), m.tun_bed, false)
	for x in [-L * 0.5, L * 0.5]:
		B.box(s, Vector3(0.3, 4.5, z0 - z1), Vector3(x, 2.25, (z0 + z1) * 0.5), m.mv_tile, true)
	B.box(s, Vector3(L, 0.14, 0.02), Vector3(0, 2.7, z1 + 0.01), m.teal, false)
	var x := -30.0
	var k := 0
	while x <= 30.0:
		if k % 2 == 0:
			B.box(s, Vector3(2.8, 0.44, 0.04), Vector3(x, 2.7, z1 + 0.03), m.teal, false)
			var l := B.text(s, "CARDEW RD", Vector3(x, 2.7, z1 + 0.06), 0.22, 0.0, Color(1, 1, 1), Hud.font_bold)
			stop_labels.append(l)
		else:
			lightbox(s, Vector3(x, 1.85, z1 + 0.02), 0.0, posters[k % 6], 0.5)
		var t := fixture(s, Vector3(x, 3.4, -4.0), 2.6, 0.0, m.tube)
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if k % 2 == 0:
			B.omni(s, Vector3(x, 3.1, -3.6), Color(0.86, 0.96, 1.0), 1.8, 10.0)
		x += 7.5
		k += 1
	for bx in [-18.0, 3.0, 22.0]:
		B.bench(s, Vector3(bx, 0, z1 + 0.55), 0.0, 1.0, true)
	s.position.x = AWAY
	s.visible = false


func set_stop_name(n: String) -> void:
	for l in stop_labels:
		l.text = n.to_upper()


# ---------------------------------------------------------------- Marlowe Park

func _marlowe() -> void:
	marlowe = Node3D.new()
	marlowe.name = "Marlowe"
	ride_root.add_child(marlowe)
	var s := marlowe
	_m_platform(s)
	_m_passage_and_gates(s)
	_m_escalators(s)
	_m_concourse(s)
	_m_street(s)
	s.position.x = AWAY
	s.visible = false


func _m_platform(s: Node3D) -> void:
	var L := 64.0
	var z0 := M_PLAT_Z0
	var z1 := M_PLAT_Z1
	B.box(s, Vector3(L, 1.5, z0 - z1), Vector3(0, -0.75, (z0 + z1) * 0.5), m.mv_old_floor, true)
	# Nothing but dark below the edge: she can't step off it. The train (parked at x 0) covers
	# only 50 m of the 64 m platform, so the edge is shut everywhere but at its doors, and those
	# shut too once it has gone.
	var doors: Array[float] = []
	for ci in 3:
		for d in Train.DOOR_X:
			doors.append(((3 - 1) * 0.5 - ci) * Train.PITCH + float(d))
	doors.sort()
	var gap := Train.DOOR_W + 0.2
	var edge_x := -L * 0.5
	for dx in doors:
		B.blocker(s, Vector3(dx - gap * 0.5 - edge_x, 2.5, 0.2), Vector3((edge_x + dx - gap * 0.5) * 0.5, 1.25, z0 - 0.1))
		m_edge.append(B.blocker(s, Vector3(gap, 2.5, 0.2), Vector3(dx, -10.0, z0 - 0.1)))
		edge_x = dx + gap * 0.5
	B.blocker(s, Vector3(L * 0.5 - edge_x, 2.5, 0.2), Vector3((edge_x + L * 0.5) * 0.5, 1.25, z0 - 0.1))
	B.box(s, Vector3(L, 0.012, 0.5), Vector3(0, 0.006, z0 - 0.25), B.color(Color(0.75, 0.62, 0.25), 0.8), false)
	B.box(s, Vector3(L, 0.2, 4.0), Vector3(0, -1.55, 0.3), m.tun_bed, false)
	# Back wall with the exit arch; the track wall opposite; a low, oppressive ceiling.
	var arch_c := (M_ARCH_X0 + M_ARCH_X1) * 0.5 + L * 0.5
	B.wall(s, Vector2(-L * 0.5, z1), Vector2(L * 0.5, z1), 0.0, 4.2, 0.3, m.mv_old_wall, [[arch_c, M_ARCH_X1 - M_ARCH_X0, 0.0, 2.7]])
	B.box(s, Vector3(L, 5.6, 0.3), Vector3(0, 1.3, 2.45), m.mv_old_wall, false)
	B.box(s, Vector3(L, 0.3, z0 - z1 + 4.4), Vector3(0, 4.3, (z0 + z1) * 0.5 + 2.1), m.mv_ribbed, false)
	for x in [-L * 0.5, L * 0.5]:
		B.box(s, Vector3(0.3, 4.2, z0 - z1), Vector3(x, 2.1, (z0 + z1) * 0.5), m.mv_old_wall, true)
	# Maroon frieze, an older line's colour, and the name.
	B.box(s, Vector3(L, 0.16, 0.02), Vector3(0, 2.85, z1 + 0.01), m.maroon, false)
	B.box(s, Vector3(L, 0.3, 0.02), Vector3(0, 0.15, z1 + 0.01), m.maroon, false)
	var x := -22.0
	var k := 0
	while x <= 28.0:
		if k % 2 == 0:
			B.box(s, Vector3(3.0, 0.46, 0.04), Vector3(x, 2.85, z1 + 0.03), m.maroon, false)
			B.text(s, "MARLOWE PARK", Vector3(x, 2.85, z1 + 0.06), 0.22, 0.0, Color(0.95, 0.92, 0.85), Hud.font_bold)
		elif k == 3:
			paper(s, Vector3(x, 1.5, z1 + 0.01), 0.0, posters[6])
		else:
			lightbox(s, Vector3(x, 1.75, z1 + 0.02), 0.0, posters[[0, 3, 2, 5][k % 4]], 0.3)
		x += 6.25
		k += 1
	# Lights: warm, tired fittings, half of them out. One stutters by the arch.
	var lx := -28.0
	var n := 0
	while lx <= 28.0:
		var dead := n % 3 == 1
		var t := fixture(s, Vector3(lx, 3.6, -4.2), 2.4, 0.0, m.tube_dead if dead else m.sodium)
		if not dead:
			var l := B.omni(s, Vector3(lx, 3.3, -3.8), Color(1.0, 0.8, 0.55), 1.3, 8.0)
			l.omni_attenuation = 1.5
			if n == 0:
				add_flicker(t, l, "fault")
			if n == 6:
				l.shadow_enabled = true
		n += 1
		lx += 7.0
	for bx in [-12.0, 6.0, 20.0]:
		B.bench(s, Vector3(bx, 0, z1 + 0.55), 0.0, 1.0, true)
	B.prop(s, "metal_trash_can", Vector3(-17.0, 0, z1 + 0.45), 20.0, 1.0, true, "!rust")
	B.prop(s, "security_camera_01", Vector3(-20.0, 3.6, z1 + 0.3), 15.0, 1.0, false)
	B.text(s, "Exit  ↑", Vector3((M_ARCH_X0 + M_ARCH_X1) * 0.5, 3.1, z1 + 0.04), 0.13, 0.0, Color(0.95, 0.92, 0.85), Hud.font_bold)
	# Tunnel portals at both ends, so the track runs into darkness under a lintel.
	for ex in [-L * 0.5, L * 0.5]:
		B.box(s, Vector3(0.6, 1.2, 4.0), Vector3(ex, 3.6, z0 + 2.0), m.mv_old_wall, false)
		B.box(s, Vector3(0.7, 0.15, 4.0), Vector3(ex, 2.95, z0 + 2.0), m.maroon, false)
	# Old services along the back wall, rust from a century of drips, gum, tags.
	services(s, Vector3(-L * 0.5 + 0.2, 0, z1 + 0.7), Vector3(L * 0.5 - 0.2, 0, z1 + 0.7), 4.15, "pt", 0.0)
	for kx in [-25.0, -9.0, 3.5, 15.0, 26.0]:
		leak(s, Vector3(kx, 4.1, z1 + 0.16), Vector3.BACK, rng.randf_range(2.5, 3.8), rng.randf_range(0.9, 1.6), true)
	skirting_grime(s, Vector3(-L * 0.5 + 0.3, 0, z1 + 0.16), Vector3(M_ARCH_X0 - 0.2, 0, z1 + 0.16), Vector3.BACK)
	skirting_grime(s, Vector3(M_ARCH_X1 + 0.2, 0, z1 + 0.16), Vector3(L * 0.5 - 0.3, 0, z1 + 0.16), Vector3.BACK)
	gum(s, -30.0, z1 + 0.4, 30.0, z0 - 0.6, 0.0, 120)
	for t in 3:
		var gx: float = [-15.5, 9.5, 23.0][t]
		B.decal(s, "graffiti_%02d" % [4, 10, 14][t], Vector3(gx, 1.0, z1 + 0.16), Vector3(1.8, 0.3, 0.8), Vector3.BACK, Color(1, 1, 1, 0.8))
	# Maintenance clutter by the far end: barrels, crates, a rack and a lamp left on.
	var e := Vector3(27.5, 0, z1 + 0.5)
	B.prop(s, "Barrel_01", e + Vector3(0, 0, 0.1), 20.0, 1.0, true)
	B.prop(s, "Barrel_01", e + Vector3(0.65, 0, 0.0), 75.0, 1.0, true)
	B.prop(s, "worn_metal_rack", e + Vector3(2.2, 0, 0.05), 0.0, 1.0, true)
	B.prop(s, "plastic_crate_03", e + Vector3(2.2, 0.38, 0.1), 5.0, 1.0, false)
	B.prop(s, "cardboard_box_01", e + Vector3(2.0, 1.0, 0.05), 90.0, 1.0, false)
	B.prop(s, "plastic_crate_03", e + Vector3(1.3, 0, 0.8), -30.0, 1.0, true)
	B.prop(s, "plastic_crate_03", e + Vector3(1.3, 0.27, 0.8), -25.0, 1.0, false)
	B.prop(s, "industrial_caged_sconce", e + Vector3(1.0, 2.4, -0.33), 0.0, 1.0, false, "!sconce_a$")
	B.prop(s, "portable_generator", e + Vector3(-1.2, 0, 0.3), 15.0, 1.0, true)
	B.prop(s, "metal_toolbox", e + Vector3(0.3, 0.88, 0.05), 10.0, 1.0, false)
	var cl := B.omni(s, e + Vector3(1.0, 2.2, 0.2), Color(1.0, 0.72, 0.4), 0.7, 4.5)
	cl.light_volumetric_fog_energy = 0.6
	B.prop(s, "wall_clock", Vector3(-3.0, 3.25, z1 + 0.03), 0.0, 1.4, false)


func _m_passage_and_gates(s: Node3D) -> void:
	var x0 := M_ARCH_X0
	var x1 := M_ARCH_X1
	var z0 := M_PLAT_Z1
	var z1 := -15.0
	B.box(s, Vector3(x1 - x0, 0.3, z0 - z1), Vector3((x0 + x1) * 0.5, -0.15, (z0 + z1) * 0.5), m.mv_old_floor, true)
	B.box(s, Vector3(x1 - x0, 0.2, z0 - z1), Vector3((x0 + x1) * 0.5, 2.9, (z0 + z1) * 0.5), m.mv_ribbed, false)
	B.box(s, Vector3(0.3, 2.8, z0 - z1), Vector3(x0 - 0.15, 1.4, (z0 + z1) * 0.5), m.mv_old_wall, true)
	B.box(s, Vector3(0.3, 2.8, z0 - z1), Vector3(x1 + 0.15, 1.4, (z0 + z1) * 0.5), m.mv_old_wall, true)
	var cl := B.prop(s, "caged_hanging_light", Vector3((x0 + x1) * 0.5, 2.8, -9.0), 90.0, 0.8, false)
	cl.name = "PassageLamp"
	B.omni(s, Vector3((x0 + x1) * 0.5, 2.2, -9.0), Color(1.0, 0.8, 0.55), 1.0, 6.0)
	paper(s, Vector3(x0 + 0.01, 1.5, -11.0), 90.0, posters[6])
	# Maroon dado, a cable run, damp coming through the tiles.
	for wx in [x0 + 0.01, x1 - 0.01]:
		B.box(s, Vector3(0.02, 0.9, z0 - z1), Vector3(wx, 0.45, (z0 + z1) * 0.5), m.maroon_tile, false)
	services(s, Vector3(x1 - 0.45, 0, z0 - 0.2), Vector3(x1 - 0.45, 0, z1 + 0.2), 2.85, "t", 0.0)
	leak(s, Vector3(x0 + 0.01, 2.8, -10.0), Vector3.RIGHT, 2.2, 1.2, true)
	leak(s, Vector3(x1 - 0.01, 2.8, -12.5), Vector3.LEFT, 2.5, 1.0)
	skirting_grime(s, Vector3(x0 + 0.02, 0, z0 - 0.2), Vector3(x0 + 0.02, 0, z1 + 0.2), Vector3.RIGHT)
	skirting_grime(s, Vector3(x1 - 0.02, 0, z0 - 0.2), Vector3(x1 - 0.02, 0, z1 + 0.2), Vector3.LEFT)
	gum(s, x0 + 0.3, z1 + 0.3, x1 - 0.3, z0 - 0.3, 0.0, 40)
	# The exit hall with its ticket gates.
	var hx0 := -34.0
	var hx1 := -16.0
	var hz0 := z1
	var hz1 := M_ESC_LO_Z
	B.box(s, Vector3(hx1 - hx0, 0.3, hz0 - hz1), Vector3((hx0 + hx1) * 0.5, -0.15, (hz0 + hz1) * 0.5), m.mv_old_floor, true)
	B.box(s, Vector3(hx1 - hx0, 0.2, hz0 - hz1), Vector3((hx0 + hx1) * 0.5, 3.3, (hz0 + hz1) * 0.5), m.mv_ribbed, false)
	B.wall(s, Vector2(hx0, hz0), Vector2(hx1, hz0), 0.0, 3.2, 0.3, m.mv_old_wall, [[(x0 + x1) * 0.5 - hx0, x1 - x0, 0.0, 2.8]])
	B.box(s, Vector3(0.3, 3.2, hz0 - hz1), Vector3(hx0 - 0.15, 1.6, (hz0 + hz1) * 0.5), m.mv_old_wall, true)
	B.box(s, Vector3(0.3, 3.2, hz0 - hz1), Vector3(hx1 + 0.15, 1.6, (hz0 + hz1) * 0.5), m.mv_old_wall, true)
	B.wall(s, Vector2(hx0, hz1), Vector2(hx1, hz1), 0.0, 3.2, 0.3, m.mv_old_wall, [[-25.0 - hx0, 6.2, 0.0, 3.2]])
	var z := M_GATE_Z
	for sp in [[hx0, -27.4], [-23.2, hx1]]:
		var w: float = sp[1] - sp[0]
		var cx: float = (sp[0] + sp[1]) * 0.5
		B.box(s, Vector3(w, 1.0, 0.12), Vector3(cx, 0.5, z), m.green_metal, false)
		B.box(s, Vector3(w, 0.06, 0.16), Vector3(cx, 1.03, z), m.dark, false)
		B.blocker(s, Vector3(w, 2.4, 0.3), Vector3(cx, 1.2, z))
	for px in [-27.3, -25.9, -24.5, -23.1]:
		B.extrude(s, gate_profile(0.22, 1.02), 1.3, Vector3(px, 0, z), m.green_metal, 90.0)
		B.blocker(s, Vector3(0.22, 1.02, 1.3), Vector3(px, 0.51, z))
		B.cbox(s, Vector3(0.24, 0.08, 1.32), Vector3(px, 0.04, z), m.rubber, 0.01, false)
		B.cbox(s, Vector3(0.13, 0.025, 0.17), Vector3(px, 1.025, z + 0.38), B.color(Color(0.25, 0.22, 0.15), 0.4, 0.6), 0.006, false)
		B.cbox(s, Vector3(0.2, 0.3, 0.02), Vector3(px, 0.7, z + 0.655), m.dark, 0.006, false)
	for gx in M_GATE_XS:
		B.blocker(s, Vector3(1.2, 2.4, 0.3), Vector3(gx, 1.2, z))
		for side in [-1.0, 1.0]:
			var fl := B.box(s, Vector3(0.5, 0.06, 0.05), Vector3(gx + side * 0.32, 0.85, z), m.dark, false)
			fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var led := B.box(s, Vector3(0.05, 0.05, 0.02), Vector3(gx - 0.55, 0.9, z + 0.66), B.emissive(Color(1.0, 0.1, 0.05), 3.0), false)
		led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if gx == M_JAM_X:
			m_jam = Interactable.create(s, Vector3(1.2, 1.2, 0.9), Vector3(gx, 0.9, z + 0.55), "Climb over", 1.0)
			m_jam.enabled = false
		else:
			var u := Interactable.create(s, Vector3(1.2, 1.2, 0.9), Vector3(gx, 0.9, z + 0.55), "Tap your card")
			u.enabled = false
			m_gate_uses.append(u)
	var gl := fixture(s, Vector3(-25.0, 3.15, -17.0), 1.6, 90.0, m.sodium)
	var gll := B.omni(s, Vector3(-25.0, 2.9, -17.5), Color(1.0, 0.8, 0.55), 1.4, 8.0)
	gll.shadow_enabled = true
	add_flicker(gl, gll, "fault")
	B.box(s, Vector3(2.0, 0.36, 0.06), Vector3(-25.0, 2.75, hz0 - 0.2), m.maroon, false)
	B.text(s, "Exit  ·  Marlowe Court", Vector3(-25.0, 2.75, hz0 - 0.24), 0.1, 180.0, Color(0.95, 0.92, 0.85), Hud.font_bold)
	# The gate hall's wear: maroon dado, a pipe run, posters, leaks, a closed ticket window.
	for wz in [hz0 - 0.16, hz1 + 0.16]:
		B.box(s, Vector3(hx1 - hx0, 0.9, 0.02), Vector3((hx0 + hx1) * 0.5, 0.45, wz), m.maroon_tile, false)
	services(s, Vector3(hx0 + 0.3, 0, hz0 - 0.7), Vector3(hx1 - 0.3, 0, hz0 - 0.7), 3.2, "p", 0.0)
	lightbox(s, Vector3(-31.5, 1.7, hz0 - 0.17), 180.0, posters[2], 0.2)
	lightbox(s, Vector3(-18.5, 1.7, hz0 - 0.17), 180.0, posters[5], 0.0)
	paper(s, Vector3(-20.5, 1.5, hz0 - 0.17), 180.0, posters[6])
	for lp in [[Vector3(-29.0, 3.15, hz0 - 0.16), Vector3.FORWARD], [Vector3(-33.84, 3.15, -20.0), Vector3.RIGHT], [Vector3(-16.16, 3.15, -18.0), Vector3.LEFT]]:
		leak(s, lp[0], lp[1], rng.randf_range(2.2, 3.0), rng.randf_range(1.0, 1.6), true)
	B.decal(s, "graffiti_06", Vector3(-33.84, 1.3, -17.2), Vector3(1.7, 0.3, 0.8), Vector3.RIGHT, Color(1, 1, 1, 0.85))
	gum(s, hx0 + 0.4, hz1 + 0.4, hx1 - 0.4, hz0 - 0.4, 0.0, 80)
	skirting_grime(s, Vector3(hx0 + 0.3, 0, hz0 - 0.16), Vector3(-26.6, 0, hz0 - 0.16), Vector3.FORWARD)
	skirting_grime(s, Vector3(-23.4, 0, hz0 - 0.16), Vector3(hx1 - 0.3, 0, hz0 - 0.16), Vector3.FORWARD)
	# A ticket window on the west wall with its blind down.
	B.cbox(s, Vector3(0.1, 1.2, 1.6), Vector3(hx0 + 0.05, 1.6, -21.0), m.dark, 0.01, false)
	B.prop(s, "rollershutter_window_03", Vector3(hx0 + 0.1, 1.0, -21.0), 90.0, 1.0, false, "graffiti")
	B.cbox(s, Vector3(0.35, 0.06, 1.7), Vector3(hx0 + 0.18, 1.0, -21.0), m.green_metal, 0.012, false)
	B.cbox(s, Vector3(0.03, 0.3, 1.4), Vector3(hx0 + 0.02, 2.35, -21.0), m.maroon, 0.008, false)
	B.text(s, "TICKETS", Vector3(hx0 + 0.04, 2.35, -21.0), 0.1, 90.0, Color(0.95, 0.9, 0.75), Hud.font_bold)


func _m_escalators(s: Node3D) -> void:
	var lo_z := M_ESC_LO_Z
	var hi_z := M_ESC_LO_Z - M_ESC_RUN
	var y1 := M_ESC_RISE
	var shaft_x0 := -28.1
	var shaft_x1 := -21.9
	var cx := (shaft_x0 + shaft_x1) * 0.5
	for x in [shaft_x0 - 0.15, shaft_x1 + 0.15]:
		slope_box(s, Vector3(x, 0.0, lo_z), Vector3(x, y1, hi_z), 0.3, 4.4, 1.3, m.mv_old_wall, true)
	slope_box(s, Vector3(cx, 3.4, lo_z), Vector3(cx, y1 + 3.4, hi_z), shaft_x1 - shaft_x0 + 0.6, 0.2, 0.0, m.mv_ribbed, false, false)
	for ex in [M_ESC_X, M_ESC_SHUT_X]:
		var lo := Vector3(ex, 0.0, lo_z)
		var hi := Vector3(ex, y1, hi_z)
		var step_mat := B.color(Color(0.14, 0.14, 0.15), 0.6, 0.6)
		var count := 30
		for k in count:
			var p := lo.lerp(hi, (k + 0.5) / count)
			var st := B.box(s, Vector3(1.0, 0.24, 0.42), p + Vector3(0, -0.1, 0), step_mat, false)
			st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		slope_blocker(s, lo, hi, 1.2, 0.2, -0.1)
		for side in [-1.0, 1.0]:
			var bx: float = ex + side * 0.58
			slope_box(s, Vector3(bx, 0, lo_z), Vector3(bx, y1, hi_z), 0.1, 0.95, 0.5, m.mv_old_wall if side > 0 else m.green_metal, false)
			slope_box(s, Vector3(bx, 0, lo_z), Vector3(bx, y1, hi_z), 0.12, 0.08, 1.0, m.rubber, false, false)
			slope_blocker(s, Vector3(bx, 0, lo_z), Vector3(bx, y1, hi_z), 0.12, 2.4, 1.2)
	# The median: dead uplighters all the way up.
	slope_box(s, Vector3(cx, 0, lo_z), Vector3(cx, y1, hi_z), 2.8, 0.9, 0.45, m.green_metal, true)
	for k in 5:
		var p := Vector3(cx, 0, lo_z).lerp(Vector3(cx, y1, hi_z), (k + 0.5) / 5.0) + Vector3(0, 0.95, 0)
		B.cylinder(s, 0.03, 0.9, p + Vector3(0, 0.45, 0), m.dark, false, 8)
		B.cylinder(s, 0.09, 0.14, p + Vector3(0, 0.95, 0), m.tube_dead, false, 12)
	# The other escalator is closed off behind boards.
	B.box(s, Vector3(1.4, 2.0, 0.05), Vector3(M_ESC_SHUT_X, 1.0, lo_z + 0.4), B.mat("plywood", 0.6, Color(1, 1, 1), 1.0, true, false), true)
	B.text(s, "CLOSED FOR REPAIRS", Vector3(M_ESC_SHUT_X, 1.4, lo_z + 0.43), 0.07, 0.0, Color(0.1, 0.1, 0.1), Hud.font_bold)
	# Only emergency lights now: three red-orange bulkheads up the wall.
	for k in 3:
		var p := Vector3(shaft_x1, 0, lo_z).lerp(Vector3(shaft_x1, y1, hi_z), (k + 0.5) / 3.0) + Vector3(-0.05, 2.4, 0)
		var b := B.box(s, Vector3(0.1, 0.12, 0.3), p, B.emissive(Color(1.0, 0.35, 0.12), 2.5), false)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var l := B.omni(s, p + Vector3(-0.4, 0, 0), Color(1.0, 0.38, 0.15), 0.9, 6.0)
		if k == 1:
			l.shadow_enabled = true
	# Landings
	B.box(s, Vector3(shaft_x1 - shaft_x0, 0.3, 1.4), Vector3(cx, y1 - 0.15, hi_z - 0.7), m.mv_old_floor, true)
	B.box(s, Vector3(shaft_x1 - shaft_x0, 0.02, 0.4), Vector3(cx, y1 + 0.01, hi_z - 0.2), m.mv_old_floor, false)


func _m_concourse(s: Node3D) -> void:
	var y := M_TOP_Y
	var x0 := -36.0
	var x1 := M_EAST_X
	var z0 := M_ESC_LO_Z - M_ESC_RUN - 1.4
	var z1 := M_EXIT_Z
	B.box(s, Vector3(x1 - x0, 0.3, z0 - z1), Vector3((x0 + x1) * 0.5, y - 0.15, (z0 + z1) * 0.5), m.mv_old_floor, true)
	B.box(s, Vector3(x1 - x0, 0.25, z0 - z1 + 2.0), Vector3((x0 + x1) * 0.5, y + 3.5, (z0 + z1) * 0.5 + 1.0), m.mv_ribbed, false)
	# Walls: south (with the escalator mouth), north (with the exit), west, east (with the side way out).
	B.wall(s, Vector2(x0, z0), Vector2(x1, z0), y, 3.4, 0.3, m.mv_old_wall, [[-25.0 - x0, 6.2, 0.0, 3.4]])
	B.wall(s, Vector2(x0, z1), Vector2(x1, z1), y, 3.4, 0.3, m.mv_old_wall, [[M_GATE_EXIT_X - x0, 3.0, 0.0, 2.8]])
	B.box(s, Vector3(0.3, 3.4, z0 - z1), Vector3(x0 - 0.15, y + 1.7, (z0 + z1) * 0.5), m.mv_old_wall, true)
	B.wall(s, Vector2(x1, z0), Vector2(x1, z1), y, 3.4, 0.3, m.mv_old_wall, [[44.0 - (-z0), 4.0, 0.0, 2.8]])
	# The newsstand: shuttered, papers bundled behind it — her hiding place.
	var k := M_KIOSK
	# Body: green-painted steel on a plinth, a canopy with the sign, roller shutters on two faces.
	B.cbox(s, Vector3(3.0, 2.5, 3.0), k + Vector3(0, 1.25, 0), m.green_metal, 0.03, true)
	B.cbox(s, Vector3(3.08, 0.18, 3.08), k + Vector3(0, 0.09, 0), m.housing, 0.02, false)
	B.cbox(s, Vector3(3.5, 0.14, 3.5), k + Vector3(0, 2.57, 0), m.dark, 0.03, false)
	B.cbox(s, Vector3(3.3, 0.12, 3.3), k + Vector3(0, 2.68, 0), m.green_metal, 0.03, false)
	for sx in [-0.62, 0.62]:
		B.prop(s, "rollershutter_window_03", k + Vector3(sx * 1.4, 0.55, 1.5), 0.0, 1.0, false, "!graffiti" if sx < 0 else "graffiti")
		B.prop(s, "rollershutter_window_03", k + Vector3(-1.5, 0.55, sx * 1.4), -90.0, 1.0, false, "!graffiti")
	B.cbox(s, Vector3(3.0, 0.08, 0.3), k + Vector3(0, 0.95, 1.65), m.green_metal, 0.015, false)
	B.cbox(s, Vector3(0.3, 0.08, 3.0), k + Vector3(-1.65, 0.95, 0), m.green_metal, 0.015, false)
	B.cbox(s, Vector3(3.0, 0.4, 0.04), k + Vector3(0, 2.3, 1.53), m.maroon, 0.01, false)
	B.text(s, "NEWS  ·  TOBACCO  ·  CANDY", k + Vector3(0, 2.3, 1.56), 0.09, 0.0, Color(0.95, 0.9, 0.75), Hud.font_bold)
	B.cbox(s, Vector3(0.04, 0.4, 3.0), k + Vector3(-1.53, 2.3, 0), m.maroon, 0.01, false)
	B.text(s, "EVENING POST", k + Vector3(-1.56, 2.3, 0), 0.1, -90.0, Color(0.95, 0.9, 0.75), Hud.font_bold)
	# Folded magazine rack chained to the side, an A-board with yesterday's headline.
	B.cbox(s, Vector3(0.12, 1.4, 1.0), k + Vector3(1.6, 0.7, 0.6), m.dark, 0.02, true)
	for r in 4:
		B.box(s, Vector3(0.14, 0.02, 0.95), k + Vector3(1.62, 0.3 + r * 0.32, 0.6), m.steel, false)
	var head := B.render_once(self, Vector2i(240, 320), func(vp: SubViewport):
		var root := Control.new()
		root.size = Vector2(240, 320)
		vp.add_child(root)
		var bg := ColorRect.new()
		bg.color = Color(0.95, 0.94, 0.9)
		bg.size = root.size
		root.add_child(bg)
		var top := ColorRect.new()
		top.color = Color(0.6, 0.05, 0.05)
		top.size = Vector2(240, 56)
		root.add_child(top)
		var items := [["EVENING POST", 28, Color(1, 1, 1), 10.0], ["WOMAN\nFOLLOWED\nHOME FROM\nSTATION", 34, Color(0.05, 0.05, 0.05), 80.0], ["Police: 'no\nsign of entry'", 20, Color(0.2, 0.2, 0.2), 250.0]]
		for it in items:
			var l := Label.new()
			l.text = it[0]
			l.add_theme_font_override("font", Hud.font_bold)
			l.add_theme_font_size_override("font_size", it[1])
			l.add_theme_color_override("font_color", it[2])
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.size = Vector2(240, 160)
			l.position = Vector2(0, it[3])
			root.add_child(l))
	var aboard := Node3D.new()
	s.add_child(aboard)
	aboard.position = k + Vector3(-0.4, 0, 2.25)
	aboard.rotation.y = deg_to_rad(-12.0)
	for side in [-1.0, 1.0]:
		var leaf := Node3D.new()
		aboard.add_child(leaf)
		leaf.rotation.x = side * 0.17
		B.cbox(leaf, Vector3(0.62, 0.95, 0.03), Vector3(0, 0.5, side * 0.08), m.dark, 0.01, false)
		var face := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.52, 0.7)
		face.mesh = q
		var fm := StandardMaterial3D.new()
		fm.albedo_texture = head
		fm.roughness = 0.8
		face.material_override = fm
		leaf.add_child(face)
		face.position = Vector3(0, 0.52, side * 0.097)
		face.rotation.y = 0.0 if side > 0 else PI
	B.blocker(aboard, Vector3(0.65, 1.0, 0.4), Vector3(0, 0.5, 0))
	# The nook: newspaper bundles tied with plastic strap, and crates around the back corner.
	var paper_mat := B.color(Color(0.62, 0.6, 0.55), 0.95)
	var strap := B.color(Color(0.85, 0.7, 0.1), 0.5)
	for bp in [Vector3(-1.6, 0.21, -2.0), Vector3(-1.6, 0.63, -2.0), Vector3(1.75, 0.21, -1.4), Vector3(1.75, 0.21, -2.0), Vector3(1.75, 0.63, -1.7)]:
		var bb := B.cbox(s, Vector3(0.55, 0.42, 0.4), k + bp, paper_mat, 0.03, true, rng.randf_range(-12, 12))
		for sx in [-0.15, 0.15]:
			B.box(bb, Vector3(0.025, 0.43, 0.41), Vector3(sx, 0, 0), strap, false)
		B.box(bb, Vector3(0.5, 0.005, 0.36), Vector3(0, 0.212, 0), B.color(Color(0.3, 0.3, 0.32), 0.9), false)
	B.prop(s, "plastic_crate_01", k + Vector3(-0.9, 0, -2.35), 15.0, 1.0, true)
	B.prop(s, "plastic_crate_01", k + Vector3(-0.9, 0.3, -2.35), 25.0, 1.0, false)
	m_hide = Interactable.create(s, Vector3(1.2, 1.4, 0.9), M_HIDE + Vector3(0, 0.7, 0) - Vector3(0, y - M_TOP_Y, 0), "Hide behind the newsstand")
	m_hide.enabled = false
	# Lights: one working fitting over the escalator mouth, a flickering one by the exit, the rest dead.
	var a := fixture(s, Vector3(-25.0, y + 3.35, z0 - 1.5), 2.0, 90.0, m.sodium)
	var al := B.omni(s, Vector3(-25.0, y + 3.0, z0 - 1.5), Color(1.0, 0.8, 0.55), 1.6, 9.0)
	al.shadow_enabled = true
	var b := fixture(s, Vector3(M_GATE_EXIT_X, y + 3.35, z1 + 2.0), 2.0, 0.0, m.sodium)
	var bl := B.omni(s, Vector3(M_GATE_EXIT_X, y + 3.0, z1 + 2.2), Color(1.0, 0.8, 0.55), 1.4, 8.0)
	bl.shadow_enabled = true
	add_flicker(b, bl, "fault")
	for fp in [Vector3(-18.0, y + 3.35, z0 - 1.5), Vector3(-32.0, y + 3.35, -44.0), Vector3(-18.0, y + 3.35, -47.5)]:
		fixture(s, fp, 2.0, 90.0, m.tube_dead)
	var c := B.omni(s, Vector3(-14.0, y + 2.6, -46.5), Color(1.0, 0.78, 0.5), 0.6, 6.0)
	c.omni_attenuation = 2.0
	# Clutter: posters, a bin, a phone box shell, a pigeon-stained ledge.
	paper(s, Vector3(x0 + 0.01, y + 1.5, -42.0), 90.0, posters[6])
	paper(s, Vector3(x0 + 0.01, y + 1.55, -43.0), 90.0, posters[6])
	lightbox(s, Vector3(x0 + 0.02, y + 1.8, -46.5), 90.0, posters[3], 0.25)
	B.prop(s, "metal_trash_can", Vector3(-33.5, y, -48.8), 0.0, 1.0, true, "!rust")
	B.prop(s, "security_camera_01", Vector3(-35.6, y + 3.2, z0 - 0.4), 45.0, 1.0, false)
	B.box(s, Vector3(2.6, 0.36, 0.06), Vector3(M_GATE_EXIT_X, y + 3.05, z1 + 0.2), m.maroon, false)
	B.text(s, "Exit  ·  Marlowe Court", Vector3(M_GATE_EXIT_X, y + 3.05, z1 + 0.24), 0.1, 0.0, Color(0.95, 0.92, 0.85), Hud.font_bold)
	B.box(s, Vector3(0.06, 0.36, 2.4), Vector3(x1 - 0.2, y + 3.05, -44.0), m.maroon, false)
	B.text(s, "Ashby Lane  →", Vector3(x1 - 0.24, y + 3.05, -44.0), 0.1, -90.0, Color(0.95, 0.92, 0.85), Hud.font_bold)
	# The side way out (east): a corridor into the dark, closed off at its end.
	B.box(s, Vector3(12.0, 0.3, 4.0), Vector3(x1 + 6.0, y - 0.15, -44.0), m.mv_old_floor, true)
	B.box(s, Vector3(12.0, 0.2, 4.0), Vector3(x1 + 6.0, y + 2.9, -44.0), m.mv_ribbed, false)
	B.box(s, Vector3(12.0, 2.8, 0.3), Vector3(x1 + 6.0, y + 1.4, -41.85), m.mv_old_wall, true)
	B.box(s, Vector3(12.0, 2.8, 0.3), Vector3(x1 + 6.0, y + 1.4, -46.15), m.mv_old_wall, true)
	B.box(s, Vector3(0.3, 2.8, 4.0), Vector3(x1 + 12.0, y + 1.4, -44.0), m.shutter, true)
	# The north exit: a scissor gate pulled most of the way across.
	var gx := M_GATE_EXIT_X
	for k2 in 9:
		var bar := B.box(s, Vector3(0.03, 2.4, 0.03), Vector3(gx - 1.45 + k2 * 0.24, y + 1.2, z1 - 0.1), m.dark, false)
		bar.rotation.z = 0.25 if k2 % 2 == 0 else -0.25
	B.box(s, Vector3(2.4, 0.05, 0.05), Vector3(gx - 0.3, y + 2.4, z1 - 0.1), m.dark, false)
	# (The gap left between the gate and the wall is 0.75 m: at 0.6 m, her own width, she stuck in it.)
	B.blocker(s, Vector3(2.25, 2.8, 0.3), Vector3(gx - 0.375, y + 1.4, z1 - 0.1))
	m_squeeze = Interactable.create(s, Vector3(0.9, 1.6, 1.0), Vector3(gx + 1.1, y + 0.9, z1 + 0.4), "Squeeze through the gate", 2.0)
	m_squeeze.enabled = false
	var gap_block := B.blocker(s, Vector3(0.75, 2.8, 0.3), Vector3(gx + 1.125, y + 1.4, z1 - 0.1))
	gap_block.name = "SqueezeBlock"
	# Old station bones: cast-iron columns, pipes under the ceiling, rust, gum, rubbish, a puddle.
	B.box(s, Vector3(0.02, 0.9, z0 - z1 - 0.4), Vector3(x0 + 0.01, y + 0.45, (z0 + z1) * 0.5), m.maroon_tile, false)
	for seg in [[x0 + 0.2, M_GATE_EXIT_X - 1.6], [M_GATE_EXIT_X + 1.6, x1 - 0.2]]:
		B.box(s, Vector3(seg[1] - seg[0], 0.9, 0.02), Vector3((seg[0] + seg[1]) * 0.5, y + 0.45, z1 + 0.16), m.maroon_tile, false)
	for cp in [Vector3(-31.5, y, -41.0), Vector3(-31.5, y, -46.5)]:
		_iron_column(s, cp, 3.4)
	services(s, Vector3(x0 + 0.3, y, -38.6), Vector3(x1 - 0.3, y, -38.6), y + 3.35, "p", 0.0)
	services(s, Vector3(x0 + 0.6, y, z0 - 0.6), Vector3(x0 + 0.6, y, z1 + 0.6), y + 3.35, "t", 0.0)
	for lp in [[Vector3(-35.84, y + 3.3, -40.0), Vector3.RIGHT], [Vector3(-20.0, y + 3.3, z1 + 0.16), Vector3.BACK], [Vector3(-12.16, y + 3.3, -48.0), Vector3.LEFT], [Vector3(-31.0, y + 3.3, z0 - 0.16), Vector3.FORWARD]]:
		leak(s, lp[0], lp[1], rng.randf_range(2.4, 3.2), rng.randf_range(1.0, 1.8), true)
	skirting_grime(s, Vector3(x0 + 0.16, y, z0 - 0.3), Vector3(x0 + 0.16, y, z1 + 0.3), Vector3.RIGHT)
	skirting_grime(s, Vector3(x0 + 0.3, y, z1 + 0.16), Vector3(M_GATE_EXIT_X - 1.6, y, z1 + 0.16), Vector3.BACK)
	skirting_grime(s, Vector3(M_GATE_EXIT_X + 1.6, y, z1 + 0.16), Vector3(x1 - 0.3, y, z1 + 0.16), Vector3.BACK)
	gum(s, x0 + 0.5, z1 + 0.5, x1 - 0.5, z0 - 0.5, y, 140)
	B.decal(s, "graffiti_03", Vector3(-35.84, y + 1.2, -44.6), Vector3(1.6, 0.3, 0.8), Vector3.RIGHT, Color(1, 1, 1, 0.85))
	B.decal(s, "graffiti_11", Vector3(-15.0, y + 1.1, z1 + 0.16), Vector3(1.9, 0.3, 0.9), Vector3.BACK, Color(1, 1, 1, 0.85))
	B.prop(s, "trashbag", Vector3(-33.0, y, -49.3), 40.0, 1.0, true)
	B.prop(s, "trashbag", Vector3(-32.4, y, -49.5), -20.0, 0.9, true)
	B.prop(s, "cardboard_box_01", Vector3(-34.6, y, -49.2), 10.0, 1.0, true)
	B.prop(s, "can_rusted", Vector3(-27.0, y, -45.0), 60.0, 1.0, false)
	var puddle := B.box(s, Vector3(1.8, 0.004, 1.2), Vector3(-30.2, y + 0.002, -45.4), B.color(Color(0.05, 0.05, 0.05, 0.75), 0.03, 0.2), false, "hard", 20.0)
	puddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(puddle.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# Along the walls: two vending machines still humming in the dark, benches, a stack of
	# boxes left by the cleaners. The machines are the brightest thing in the hall.
	_vending(Vector3(-13.2, y, z0 - 0.58), 180.0, true)
	_vending(Vector3(-14.25, y, z0 - 0.58), 180.0)
	bench(s, Vector3(-17.0, y, z0 - 0.73), 180.0)
	bench(s, Vector3(-21.0, y, z1 + 0.55), 0.0)
	bin(s, Vector3(-19.0, y, z1 + 0.45), true)
	B.prop(s, "cardboard_box_01", Vector3(-12.7, y, -48.9), -15.0, 1.0, true)
	B.prop(s, "cardboard_box_01", Vector3(-12.75, y + 0.33, -48.85), 20.0, 0.85, false)
	B.prop(s, "plastic_crate_01", Vector3(-13.5, y, -49.4), 5.0, 1.0, true)
	B.decal(s, "graffiti_05", Vector3(-24.0, y + 1.3, z1 + 0.16), Vector3(1.4, 0.3, 0.7), Vector3.BACK, Color(1, 1, 1, 0.8))
	# A fitting hanging by one chain over the hall: it swings a little when trains pass below.
	var hang := Node3D.new()
	hang.name = "HangingFitting"
	s.add_child(hang)
	hang.position = Vector3(-22.0, y + 3.35, -40.2)
	hang.rotation.z = 0.5
	B.box(hang, Vector3(0.01, 0.6, 0.01), Vector3(0, -0.3, 0), m.dark, false)
	var hf := fixture(hang, Vector3(0.9, -0.62, 0), 1.8, 0.0, m.tube_dead)
	hf.rotation.z = -0.5


## An old cast-iron column: round shaft, flared base and capital, painted the line's green.
func _iron_column(parent: Node3D, p: Vector3, h: float) -> void:
	B.cylinder(parent, 0.16, h, p + Vector3(0, h * 0.5, 0), m.green_metal, true, 16)
	B.cylinder(parent, 0.26, 0.3, p + Vector3(0, 0.15, 0), m.green_metal, false, 16)
	B.cylinder(parent, 0.21, 0.08, p + Vector3(0, 0.34, 0), m.green_metal, false, 16)
	B.cylinder(parent, 0.3, 0.12, p + Vector3(0, h - 0.06, 0), m.green_metal, false, 16)
	B.cylinder(parent, 0.22, 0.2, p + Vector3(0, h - 0.22, 0), m.green_metal, false, 16)


func _m_street(s: Node3D) -> void:
	# Stairs up to Marlowe Court, the street, and her building across the road.
	var y0 := M_TOP_Y
	var y1 := M_STREET_Y
	var z0 := M_EXIT_Z - 0.5
	var run := 8.0
	var gx := M_GATE_EXIT_X
	B.box(s, Vector3(3.0, 0.3, 0.8), Vector3(gx, y0 - 0.15, z0 + 0.1), m.mv_old_floor, true)
	var steps := 18
	for i in steps:
		var z := z0 - run * (i + 0.5) / steps
		var yt := y0 + (y1 - y0) * (i + 1) / steps
		B.box(s, Vector3(3.0, 0.2, run / steps + 0.02), Vector3(gx, yt - 0.1, z), m.mv_old_floor, false)
	slope_blocker(s, Vector3(gx, y0, z0), Vector3(gx, y1, z0 - run), 3.0, 0.1, -0.05)
	for x in [gx - 1.65, gx + 1.65]:
		slope_box(s, Vector3(x, y0, z0), Vector3(x, y1, z0 - run), 0.3, 4.0, 1.2, m.mv_old_wall, true)
		slope_box(s, Vector3(x - sign(x - gx) * 0.12, y0 + 0.9, z0), Vector3(x - sign(x - gx) * 0.12, y1 + 0.9, z0 - run), 0.05, 0.05, 0.0, m.steel, false, false)
	slope_box(s, Vector3(gx, y0 + 3.0, z0), Vector3(gx, y1 + 3.0, z0 - run * 0.6), 3.3, 0.15, 0.0, m.mv_ribbed, false, false)
	var sl := B.omni(s, Vector3(gx, y0 + 2.4, z0 - 2.0), Color(1.0, 0.8, 0.55), 0.9, 6.0)
	sl.omni_attenuation = 1.6
	# Street level.
	var sz0 := z0 - run
	B.box(s, Vector3(60.0, 0.3, 4.5), Vector3(-25.0, y1 - 0.15, sz0 - 2.25), m.pave, true)
	B.box(s, Vector3(60.0, 0.3, 8.0), Vector3(-25.0, y1 - 0.27, sz0 - 8.5), m.road, true)
	B.box(s, Vector3(60.0, 0.3, 4.5), Vector3(-25.0, y1 - 0.15, sz0 - 14.75), m.pave, true)
	B.box(s, Vector3(60.0, 0.2, 0.25), Vector3(-25.0, y1 - 0.05, sz0 - 4.5), B.mat("rough_concrete", 0.6, Color(0.6, 0.6, 0.6), 0.7), false)
	# Railings round the stairwell and a station totem at the top.
	for x in [gx - 1.6, gx + 1.6]:
		B.box(s, Vector3(0.05, 1.0, 0.05), Vector3(x, y1 + 0.5, sz0 + 0.1), m.dark, false)
	var post := Vector3(gx + 2.2, y1, sz0 - 0.6)
	B.cylinder(s, 0.05, 2.3, post + Vector3(0, 1.15, 0), m.dark)
	B.box(s, Vector3(0.5, 0.9, 0.18), post + Vector3(0, 2.7, 0), B.emissive(Color(0.45, 0.06, 0.08), 1.4), false)
	for face in [0.0, 180.0]:
		var f := Vector3(0, 0, 0.1).rotated(Vector3.UP, deg_to_rad(face))
		B.text(s, "MARLOWE\nPARK", post + Vector3(0, 2.7, 0) + f, 0.09, face, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	# 31 Marlowe Court: brick, warm windows, a lit doorway.
	var bz := sz0 - 17.0
	var bx0 := -40.0
	var bx1 := -14.0
	# Four storeys, as in Chapter 4: the lobby floor and floors 2-4, with a parapet on top.
	B.box(s, Vector3(bx1 - bx0, 12.8, 0.6), Vector3((bx0 + bx1) * 0.5, y1 + 6.4, bz - 0.3), m.brick, true)
	B.box(s, Vector3(bx1 - bx0 + 0.3, 0.12, 0.8), Vector3((bx0 + bx1) * 0.5, y1 + 12.06, bz - 0.2), B.mat("rough_concrete", 0.6, Color(0.6, 0.6, 0.6), 0.7), false)
	var warms := [B.emissive(Color(1.0, 0.68, 0.38), 0.55), B.emissive(Color(0.95, 0.6, 0.32), 0.35), B.emissive(Color(1.0, 0.78, 0.5), 0.75)]
	var cold := B.emissive(Color(0.45, 0.55, 0.8), 0.3)
	var dark_win := B.color(Color(0.02, 0.025, 0.03), 0.1, 0.3)
	var wrng := RandomNumberGenerator.new()
	wrng.seed = 31
	for row in 3: # floors 2, 3 and 4
		for col in 8:
			var wx := bx0 + 2.0 + col * 3.15
			var wy := y1 + 4.6 + row * 3.0
			var r := wrng.randf()
			var mat: Material = warms[wrng.randi() % 3] if r < 0.3 else (cold if r < 0.38 else dark_win)
			# Her own flat, 4B: top floor, fourth from the left. Dark. It should be.
			if row == 2 and col == 3:
				mat = dark_win
			var w := B.box(s, Vector3(1.3, 1.6, 0.05), Vector3(wx, wy, bz + 0.02), mat, false)
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			B.box(s, Vector3(1.45, 0.08, 0.15), Vector3(wx, wy - 0.84, bz + 0.07), B.mat("rough_concrete", 0.6, Color(0.6, 0.6, 0.6), 0.7), false)
			m_flats.append(w)
	var door_x := -27.0
	# Ground floor: the lobby's windows either side of the door, and two ground-floor flats.
	for col in [0, 1, 2, 5, 6, 7]:
		var gx2: float = bx0 + 2.0 + col * 3.15
		var gmat: Material = warms[0] if col == 2 or col == 5 else (dark_win if col != 6 else cold)
		var gw := B.box(s, Vector3(1.3, 1.4, 0.05), Vector3(gx2, y1 + 1.7, bz + 0.02), gmat, false)
		gw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		B.box(s, Vector3(1.45, 0.08, 0.15), Vector3(gx2, y1 + 0.96, bz + 0.07), B.mat("rough_concrete", 0.6, Color(0.6, 0.6, 0.6), 0.7), false)
	B.box(s, Vector3(1.8, 2.4, 0.05), Vector3(door_x, y1 + 1.2, bz + 0.03), B.emissive(Color(1.0, 0.85, 0.6), 0.8), false)
	B.box(s, Vector3(2.6, 0.12, 1.2), Vector3(door_x, y1 + 2.7, bz + 0.6), m.dark, false)
	B.text(s, "31", Vector3(door_x, y1 + 3.0, bz + 0.05), 0.4, 0.0, Color(0.95, 0.9, 0.8), Hud.font_bold)
	B.text(s, "MARLOWE COURT", Vector3(door_x, y1 + 2.55, bz + 1.21), 0.08, 0.0, Color(0.95, 0.9, 0.8), Hud.font_bold)
	var dl := B.omni(s, Vector3(door_x, y1 + 2.4, bz + 1.0), Color(1.0, 0.78, 0.5), 1.4, 6.0)
	dl.light_volumetric_fog_energy = 2.0
	for lx in [-38.0, -20.0]:
		B.prop(s, "street_lamp_02", Vector3(lx, y1, sz0 - 4.0), 0.0, 1.0, true)
		var lamp := B.spot(s, Vector3(lx + 1.2, y1 + 5.6, sz0 - 4.5), Color(1.0, 0.7, 0.4), 3.0, 14.0, 60.0, lx > -30.0)
		lamp.light_volumetric_fog_energy = 2.5
	# Rain.
	m_rain = GPUParticles3D.new()
	m_rain.amount = 2500
	m_rain.lifetime = 1.0
	m_rain.visibility_aabb = AABB(Vector3(-20, -12, -20), Vector3(40, 14, 40))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(16, 0.5, 14)
	pm.direction = Vector3(0.05, -1, 0)
	pm.spread = 3.0
	pm.initial_velocity_min = 11.0
	pm.initial_velocity_max = 13.0
	pm.gravity = Vector3(0, -9.8, 0)
	m_rain.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.012, 0.35)
	var qm := StandardMaterial3D.new()
	qm.albedo_color = Color(0.7, 0.75, 0.8, 0.28)
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q.material = qm
	m_rain.draw_pass_1 = q
	s.add_child(m_rain)
	m_rain.position = Vector3(-25.0, y1 + 9.0, sz0 - 8.0)
	m_rain.emitting = false


# ---------------------------------------------------------------- per frame and environment

## Per-frame world motion (escalator steps, failing lights). Called from the chapter's _process.
func tick_world(delta: float) -> void:
	tick_escalator(delta)
	_tick_flickers(delta)


func _environment_tweaks() -> void:
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.6)
	env.ambient_light_energy = 0.05
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_density = 0.006
	env.fog_light_color = Color(0.1, 0.12, 0.11)
	env.fog_light_energy = 0.5
	# A stale, faintly green haze that the tubes glow through.
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.014
	env.volumetric_fog_albedo = Color(0.82, 0.9, 0.86)
	env.volumetric_fog_emission = Color(0.0, 0.0, 0.0)
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_length = 40.0
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.glow_intensity = 0.75
	env.glow_bloom = 0.05
	env.adjustment_saturation = 0.82
	env.adjustment_contrast = 1.08


## Marlowe Park and the street outside are colder, older, wetter.
func marlowe_mood() -> void:
	env.volumetric_fog_density = 0.02
	env.volumetric_fog_albedo = Color(0.9, 0.86, 0.78)
	env.ambient_light_energy = 0.035
	env.adjustment_saturation = 0.75


## Reflection probe seeds (the nav mesh only covers the ride): a grid over the ticket hall and
## both platforms, kept where there is a floor below and a ceiling above.
func probe_seeds() -> Array[Vector3]:
	var pts: Array[Vector3] = []
	var cand: Array[Vector3] = []
	for x in range(-14, 15, 4):
		for z in range(-18, 1, 4):
			cand.append(Vector3(x, HALL_Y, z))
	for x in range(-42, 43, 6):
		for z in [(P1_Z0 + P1_Z1) * 0.5, (P2_Z0 + P2_Z1) * 0.5]:
			cand.append(Vector3(x, LOW_Y, z))
	var space := get_world_3d().direct_space_state
	for c in cand:
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.0, 0), c + Vector3(0, -0.6, 0), 1))
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.0, 0), c + Vector3(0, 8.0, 0), 1 | Audio.AUDIO_LAYER))
		if not down.is_empty() and not up.is_empty():
			pts.append(down.position)
	return pts
