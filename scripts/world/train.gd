class_name Train
extends Node3D
## A Line 2 train built in code (DESIGN §7.3): stainless cars with a teal band, sliding doors,
## longitudinal moquette seats, grab poles, strip lights, LED next-stop displays and a window in
## each connecting door. The front of the train faces +X. Car 0 ("Car 1") is the front car.
## Local origin: centre of the train, at floor height (= platform height), on the track centre line.

const CAR_LEN := 16.0
const GAP := 0.8
const PITCH := CAR_LEN + GAP
const W := 2.8 # outside width
const ROOF := 2.55
const CEIL := 2.25
const SKIRT := -0.95
const DOOR_X := [-4.0, 4.0] # door centres along each car
const DOOR_W := 1.4
const DOOR_H := 2.0
const WINDOWS := [[-6.3, 2.2], [-1.35, 2.3], [1.35, 2.3], [6.3, 2.2]] # [centre, width] along a car
const WIN_Y0 := 0.95
const WIN_Y1 := 1.85
const COVE_TILT := 0.93
const LIGHT := Color(0.86, 0.95, 1.0)

## Advert cards for the cove panels (landscape, ~3.5:1). Set before Train.make().
static var ad_cards: Array[Texture2D] = []

var cars: Array[Node3D] = []
var car_count := 3
var leaves: Array = [] # [leaf, closed_x, open_x, side]
var end_doors := {} # "car:front"/"car:rear" -> Node3D sliding panel
var lamps: Array[OmniLight3D] = []
var strip_mat: StandardMaterial3D
var displays: Array[Label3D] = []
var dest_labels: Array[Label3D] = []
var doors_open := false
var lights_on := true
var _body: StandardMaterial3D
var _stripe: StandardMaterial3D
var _dark: StandardMaterial3D
var _grime: StandardMaterial3D
var _metal: StandardMaterial3D
var _glass: StandardMaterial3D
var _floor: Material
var _seat: Material
var _wall_in: StandardMaterial3D
var _plinth: StandardMaterial3D
var _ceil: StandardMaterial3D
var _frost: StandardMaterial3D
var _strap: StandardMaterial3D
var _alarm: StandardMaterial3D
var _alarm_yellow: StandardMaterial3D
var _newsprint: StandardMaterial3D
var _lamp_energy := 1.1


static func make(parent: Node3D, n := 3, destination := "Marlowe Park", interiors := true) -> Train:
	var t := Train.new()
	t.name = "Train"
	t.car_count = n
	parent.add_child(t)
	t._materials()
	for i in n:
		t._car(i, interiors)
	for i in n - 1:
		t._gangway(i)
	t._ends(destination)
	return t


static func car_x(i: int, n := 3) -> float:
	return ((n - 1) * 0.5 - i) * PITCH


func _materials() -> void:
	# Brushed stainless: fine horizontal grain in the roughness, so lights smear along the car.
	var grain := NoiseTexture2D.new()
	var gn := FastNoiseLite.new()
	gn.frequency = 0.08
	grain.noise = gn
	grain.seamless = true
	grain.width = 256
	grain.height = 256
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(0.62, 0.63, 0.65)
	body.metallic = 0.9
	body.roughness = 0.55
	body.roughness_texture = grain
	body.uv1_triplanar = true
	body.uv1_scale = Vector3(0.25, 14.0, 0.25)
	_body = body
	_stripe = B.color(Color(0.02, 0.36, 0.38), 0.4, 0.3)
	_dark = B.color(Color(0.03, 0.03, 0.035), 0.7, 0.2)
	var gg := Gradient.new()
	gg.set_color(0, Color(0.06, 0.05, 0.04, 0.0))
	gg.set_color(1, Color(0.06, 0.05, 0.04, 0.75))
	var gt := GradientTexture2D.new()
	gt.gradient = gg
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0, 1)
	gt.width = 4
	gt.height = 64
	_grime = StandardMaterial3D.new()
	_grime.albedo_texture = gt
	_grime.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_grime.roughness = 0.9
	_metal = B.color(Color(0.72, 0.73, 0.75), 0.22, 0.95)
	_glass = B.glass_mat(Color(0.25, 0.3, 0.32, 0.18), 0.04)
	_floor = B.mat("rubber_tiles", 0.9, Color(0.55, 0.55, 0.58), 1.0, true, false)
	var seat := ORMMaterial3D.new()
	seat.albedo_texture = load("res://assets/textures/moquette/moquette_albedo.png")
	seat.normal_enabled = true
	seat.normal_texture = load("res://assets/textures/fabric_pattern_07/fabric_pattern_07_normal.jpg")
	seat.normal_scale = 0.6
	seat.orm_texture = load("res://assets/textures/fabric_pattern_07/fabric_pattern_07_arm.jpg")
	seat.roughness = 1.0
	seat.albedo_color = Color(1.25, 1.25, 1.25)
	seat.uv1_triplanar = true
	seat.uv1_triplanar_sharpness = 6.0
	seat.uv1_scale = Vector3(4.2, 4.2, 4.2)
	seat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_seat = seat
	_ceil = B.color(Color(0.84, 0.85, 0.83), 0.5).duplicate()
	_ceil.emission_enabled = true
	_ceil.emission = Color(0.8, 0.86, 0.9)
	_ceil.emission_energy_multiplier = 0.18
	_plinth = B.color(Color(0.6, 0.61, 0.62), 0.38, 0.9)
	_frost = B.glass_mat(Color(0.8, 0.85, 0.86, 0.22), 0.25)
	_strap = B.color(Color(0.86, 0.84, 0.78), 0.45)
	_alarm = B.color(Color(0.72, 0.08, 0.06), 0.45)
	_alarm_yellow = B.color(Color(0.85, 0.65, 0.05), 0.6)
	_newsprint = B.color(Color(0.72, 0.71, 0.66), 0.9)
	_wall_in = B.color(Color(0.78, 0.79, 0.76), 0.45, 0.05)
	strip_mat = B.emissive(LIGHT, 2.0)


func _car(i: int, interiors: bool) -> void:
	var c := Node3D.new()
	c.name = "Car%d" % (i + 1)
	add_child(c)
	c.position.x = car_x(i, car_count)
	cars.append(c)
	var h := CAR_LEN * 0.5
	var hw := W * 0.5
	# Floor, roof, skirt and underframe.
	B.box(c, Vector3(CAR_LEN, 0.12, W - 0.1), Vector3(0, -0.06, 0), _floor, true)
	B.box(c, Vector3(CAR_LEN, 0.3, W), Vector3(0, ROOF - 0.15, 0), _body, false)
	B.box(c, Vector3(CAR_LEN - 0.4, 0.12, W - 0.3), Vector3(0, ROOF + 0.05, 0), B.color(Color(0.3, 0.31, 0.33), 0.5, 0.6), false)
	B.box(c, Vector3(CAR_LEN, absf(SKIRT) - 0.12, W - 0.06), Vector3(0, SKIRT * 0.5 - 0.06, 0), _dark, false)
	for bx in [-h + 2.6, h - 2.6]:
		_bogie(c, bx)
	# Sides: stainless with window and door openings, a teal band under the windows.
	for side in [-1.0, 1.0]:
		var z: float = side * (hw - 0.04)
		var openings := []
		for d in DOOR_X:
			openings.append([d + h, DOOR_W, -SKIRT + 0.0, -SKIRT + DOOR_H])
		for wnd in WINDOWS:
			openings.append([wnd[0] + h, wnd[1], -SKIRT + WIN_Y0, -SKIRT + WIN_Y1])
		B.wall(c, Vector2(-h, z), Vector2(h, z), SKIRT, ROOF - SKIRT - 0.3, 0.08, _body, openings)
		for wnd in WINDOWS:
			B.glass(c, Vector3(wnd[1], WIN_Y1 - WIN_Y0, 0.02), Vector3(wnd[0], (WIN_Y0 + WIN_Y1) * 0.5, z), 0.0, _glass, false)
			# rubber seals
			B.box(c, Vector3(wnd[1] + 0.06, 0.04, 0.1), Vector3(wnd[0], WIN_Y1 + 0.02, z), _dark, false)
			B.box(c, Vector3(wnd[1] + 0.06, 0.04, 0.1), Vector3(wnd[0], WIN_Y0 - 0.02, z), _dark, false)
		# teal band, interrupted by the doors
		var band_spans := [[-h, DOOR_X[0] - DOOR_W * 0.5], [DOOR_X[0] + DOOR_W * 0.5, DOOR_X[1] - DOOR_W * 0.5], [DOOR_X[1] + DOOR_W * 0.5, h]]
		for sp in band_spans:
			var w: float = sp[1] - sp[0]
			B.box(c, Vector3(w, 0.22, 0.02), Vector3((sp[0] + sp[1]) * 0.5, 0.55, z + side * 0.045), _stripe, false)
		B.box(c, Vector3(CAR_LEN, 0.05, 0.03), Vector3(0, -0.3, z + side * 0.045), _stripe, false)
		# Panel seams and a ribbed lower skirt on the stainless body.
		for sx in [-7.65, -4.95, -2.9, 0.0, 2.9, 4.95, 7.65]:
			B.box(c, Vector3(0.012, ROOF - SKIRT - 0.35, 0.005), Vector3(sx, (ROOF + SKIRT) * 0.5 - 0.15, z + side * 0.042), _dark, false)
		for ry in [-0.45, -0.6, -0.75]:
			B.box(c, Vector3(CAR_LEN - 0.2, 0.025, 0.012), Vector3(0, ry, z + side * 0.046), _body, false)
		B.box(c, Vector3(CAR_LEN, 0.04, 0.02), Vector3(0, ROOF - 0.32, z + side * 0.045), _dark, false)
		for d in DOOR_X:
			_door_pair(c, d, z, side)
		# Road grime thrown up from the track darkens the lower body, and the car number by the ends.
		for sp in band_spans:
			var gw: float = sp[1] - sp[0]
			var gm := B.box(c, Vector3(gw, -SKIRT + 0.35, 0.005), Vector3((sp[0] + sp[1]) * 0.5, (SKIRT + 0.35) * 0.5, z + side * 0.05), _grime, false)
			gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for ex in [-h + 0.9, h - 0.9]:
			B.text(c, "%d" % (3401 + i * 2 + (1 if ex > 0 else 0)), Vector3(ex, 0.95, z + side * 0.055), 0.06, 0.0 if side > 0 else 180.0, Color(0.1, 0.1, 0.1), Hud.font_bold)
	# Interior
	if interiors:
		_interior(c, i)


func _bogie(c: Node3D, x: float) -> void:
	B.box(c, Vector3(2.6, 0.45, 2.0), Vector3(x, -0.85, 0), _dark, false)
	var wheel := B.color(Color(0.12, 0.11, 0.1), 0.5, 0.8)
	for dx in [-0.9, 0.9]:
		for z in [-0.75, 0.75]:
			var w := B.cylinder(c, 0.38, 0.12, Vector3(x + dx, -0.92, z), wheel, false, 16)
			w.rotation.x = PI * 0.5


func _door_pair(c: Node3D, dx: float, z: float, side: float) -> void:
	for k in [-1.0, 1.0]:
		var leaf := Node3D.new()
		c.add_child(leaf)
		var closed_x: float = dx + k * DOOR_W * 0.25
		leaf.position = Vector3(closed_x, 0, z)
		var lw := DOOR_W * 0.5
		# leaf: frame around a tall window
		B.box(leaf, Vector3(lw, 0.95, 0.06), Vector3(0, 0.475, 0), _body, true)
		B.box(leaf, Vector3(lw, DOOR_H - 1.8, 0.06), Vector3(0, (1.8 + DOOR_H) * 0.5, 0), _body, false)
		B.box(leaf, Vector3(0.08, 0.85, 0.06), Vector3(-lw * 0.5 + 0.04, 1.375, 0), _body, false)
		B.box(leaf, Vector3(0.08, 0.85, 0.06), Vector3(lw * 0.5 - 0.04, 1.375, 0), _body, false)
		B.glass(leaf, Vector3(lw - 0.16, 0.85, 0.02), Vector3(0, 1.375, 0), 0.0, _glass, false)
		B.blocker(leaf, Vector3(lw, DOOR_H, 0.08), Vector3(0, DOOR_H * 0.5, 0))
		# yellow door-edge stripe inside, rubber nosing at the meeting edge
		B.box(leaf, Vector3(0.03, DOOR_H, 0.08), Vector3(-k * lw * 0.5, DOOR_H * 0.5, 0), _dark, false)
		B.box(leaf, Vector3(0.05, 0.6, 0.02), Vector3(0, 0.3, -side * 0.04), B.color(Color(0.85, 0.65, 0.05), 0.5), false)
		leaves.append([leaf, closed_x, closed_x + k * (lw - 0.04), side])


func _interior(c: Node3D, i: int) -> void:
	var h := CAR_LEN * 0.5
	var hw := W * 0.5 - 0.1
	# Ceiling, cove panels, light strips.
	B.box(c, Vector3(CAR_LEN - 0.1, 0.05, W - 0.2), Vector3(0, CEIL + 0.025, 0), _ceil, false)
	for z in [-0.48, 0.48]:
		B.cbox(c, Vector3(CAR_LEN - 0.5, 0.05, 0.26), Vector3(0, CEIL - 0.02, z), _metal, 0.012, false)
		B.box(c, Vector3(CAR_LEN - 0.6, 0.012, 0.18), Vector3(0, CEIL - 0.05, z), strip_mat, false)
	# Air-con return grilles down the middle.
	for gx in [-5.5, 0.0, 5.5]:
		B.cbox(c, Vector3(1.6, 0.02, 0.5), Vector3(gx, CEIL - 0.008, 0), _dark, 0.006, false)
		for k in 12:
			B.box(c, Vector3(0.02, 0.022, 0.46), Vector3(gx - 0.72 + k * 0.13, CEIL - 0.012, 0), _metal, false)
	# Cove panels: from the top of the side wall up and in to the ceiling.
	for side in [-1.0, 1.0]:
		var cove := B.box(c, Vector3(CAR_LEN - 0.1, 0.5, 0.025), Vector3(0, 2.1, side * (hw - 0.2)), _wall_in, false)
		cove.rotation.x = -COVE_TILT * side
	# Inside wall lining below the windows.
	for side in [-1.0, 1.0]:
		var z: float = side * (hw + 0.01)
		for sp in [[-h + 0.1, DOOR_X[0] - DOOR_W * 0.5], [DOOR_X[0] + DOOR_W * 0.5, DOOR_X[1] - DOOR_W * 0.5], [DOOR_X[1] + DOOR_W * 0.5, h - 0.1]]:
			var w: float = sp[1] - sp[0]
			B.box(c, Vector3(w, 0.94, 0.03), Vector3((sp[0] + sp[1]) * 0.5, 0.47, z), _wall_in, false)
	# Longitudinal seats between the doors and the car ends.
	for side in [-1.0, 1.0]:
		for sp in [[-h + 0.35, DOOR_X[0] - DOOR_W * 0.5 - 0.15], [DOOR_X[0] + DOOR_W * 0.5 + 0.15, DOOR_X[1] - DOOR_W * 0.5 - 0.15], [DOOR_X[1] + DOOR_W * 0.5 + 0.15, h - 0.35]]:
			_bench(c, sp[0], sp[1], side)
	# Poles by the doors, grab rails over the seats.
	for d in DOOR_X:
		for dx in [-DOOR_W * 0.5 - 0.12, DOOR_W * 0.5 + 0.12]:
			for side in [-1.0, 1.0]:
				B.cylinder(c, 0.018, CEIL, Vector3(d + dx, CEIL * 0.5, side * (hw - 0.55)), _metal, false, 10)
		B.cylinder(c, 0.02, CEIL, Vector3(d, CEIL * 0.5, 0), _metal, true, 10)
	for side in [-1.0, 1.0]:
		var rz: float = side * (hw - 0.42)
		var rail := B.cylinder(c, 0.016, CAR_LEN - 0.6, Vector3(0, 1.88, rz), _metal, false, 8)
		rail.rotation.z = PI * 0.5
		# Rail brackets down from the ceiling, and hanging grab straps over the seats.
		for bx in range(-7, 8, 2):
			B.cbox(c, Vector3(0.03, CEIL - 1.88, 0.03), Vector3(bx, (CEIL + 1.88) * 0.5, rz), _metal, 0.01, false)
		var sx := -h + 0.7
		while sx < h - 0.6:
			var by_door := absf(sx - DOOR_X[0]) < DOOR_W * 0.5 + 0.2 or absf(sx - DOOR_X[1]) < DOOR_W * 0.5 + 0.2
			if not by_door:
				_strap_at(c, Vector3(sx, 1.88, rz))
			sx += 0.62
	# Advert cards along both cove panels.
	if not ad_cards.is_empty():
		var k := i * 5
		for side in [-1.0, 1.0]:
			for ax in [-6.4, -2.0, 2.0, 6.4]:
				var tex: Texture2D = ad_cards[k % ad_cards.size()]
				k += 1
				var card := MeshInstance3D.new()
				var q := QuadMesh.new()
				q.size = Vector2(1.05, 0.3)
				card.mesh = q
				var am := StandardMaterial3D.new()
				am.albedo_texture = tex
				am.roughness = 0.35
				am.emission_enabled = true
				am.emission_texture = tex
				am.emission_energy_multiplier = 0.12
				card.material_override = am
				c.add_child(card)
				var bas := Basis(Vector3.RIGHT, -COVE_TILT * side)
				if side > 0:
					bas = bas * Basis(Vector3.UP, PI)
				card.basis = bas
				card.position = Vector3(ax, 2.1, side * (hw - 0.2)) + bas.z * 0.016
				card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				B.box(c, Vector3(1.09, 0.015, 0.02), card.position + card.basis.y * 0.155, _metal, false).basis = card.basis
				B.box(c, Vector3(1.09, 0.015, 0.02), card.position - card.basis.y * 0.155, _metal, false).basis = card.basis
	# By each door: emergency alarm panel, floor warning strip and a fire extinguisher at one end.
	for d in DOOR_X:
		for side in [-1.0, 1.0]:
			var z: float = side * (hw - 0.015)
			var ax: float = d + DOOR_W * 0.5 + 0.28
			B.cbox(c, Vector3(0.18, 0.26, 0.03), Vector3(ax, 1.45, z), _alarm, 0.01, false)
			B.cbox(c, Vector3(0.1, 0.06, 0.02), Vector3(ax, 1.42, z - side * 0.02), _dark, 0.008, false)
			var al := B.text(c, "ALARM", Vector3(ax, 1.53, z - side * 0.018), 0.016, 0.0, Color(1, 1, 1), Hud.font_bold)
			al.rotation.y = 0.0 if side < 0 else PI
			B.box(c, Vector3(DOOR_W, 0.004, 0.1), Vector3(d, 0.002, side * (hw - 0.05)), _alarm_yellow, false)
	B.extinguisher(c, Vector3(h - 0.35, 0.0, -0.95), 90.0, 0.85)
	# A little life: a free newspaper on a seat, litter under the benches (differs per car).
	var r := RandomNumberGenerator.new()
	r.seed = 4100 + i * 31
	B.prop(c, "can_rusted", Vector3(r.randf_range(-6.0, -1.0), 0.0, -(hw - 0.45)), r.randf_range(0, 360), 0.9, false)
	B.prop(c, "cigarette_pack", Vector3(r.randf_range(1.0, 6.0), 0.005, hw - 0.5), r.randf_range(0, 360), 1.0, false)
	var paper := B.cbox(c, Vector3(0.28, 0.012, 0.38), Vector3(r.randf_range(-7.0, -5.0), 0.485, hw - 0.3), _newsprint, 0.004, false)
	paper.rotation.y = r.randf_range(-0.3, 0.3)
	var paper2 := B.cbox(c, Vector3(0.42, 0.006, 0.3), Vector3(r.randf_range(0.8, 2.5), 0.004, -(hw - 0.75)), _newsprint, 0.002, false)
	paper2.rotation.y = r.randf_range(0, TAU)
	# End walls with a connecting door: front (+X) and rear (-X).
	for end in [1.0, -1.0]:
		var x: float = end * (h - 0.04)
		var key := "%d:%s" % [i, "front" if end > 0 else "rear"]
		_end_wall(c, x, key, end)
	# Next-stop displays over each door and a route map in the middle, on the cove panels.
	for side in [-1.0, 1.0]:
		var bas := Basis(Vector3.RIGHT, -COVE_TILT * side)
		if side > 0:
			bas = bas * Basis(Vector3.UP, PI)
		var base := Vector3(0, 2.1, side * (hw - 0.2))
		for d in DOOR_X:
			var box := B.cbox(c, Vector3(1.0, 0.16, 0.04), Vector3.ZERO, _dark, 0.01, false)
			box.basis = bas
			box.position = base + Vector3(d, 0, 0) + bas.z * 0.02
			var l := B.text(c, "", Vector3.ZERO, 0.07, 0.0, Color(1.0, 0.55, 0.12), Hud.font_bold, 0.0, true)
			l.basis = bas
			l.position = base + Vector3(d, 0, 0) + bas.z * 0.042
			displays.append(l)
		var strip := B.box(c, Vector3(2.5, 0.16, 0.01), Vector3.ZERO, B.color(Color(0.92, 0.92, 0.9), 0.6), false)
		strip.basis = bas
		strip.position = base + bas.z * 0.017
		var rl := B.text(c, "LINE 2   Halden St  •  Cardew Rd  •  Wick Lane  •  Marlowe Park  •  Ashby Lane", Vector3.ZERO, 0.026, 0.0, Color(0.02, 0.3, 0.32), Hud.font_bold)
		rl.basis = bas
		rl.position = base + bas.z * 0.024
	# Car number by each end door.
	for end in [1.0, -1.0]:
		var n := B.text(c, "%d" % (i + 1), Vector3(end * (h - 0.09), 2.0, 0.7), 0.12, 0.0, Color(0.1, 0.1, 0.1), Hud.font_bold)
		n.rotation.y = -PI * 0.5 * end
	# Light (two soft lamps per car; no shadows so nine cars stay cheap).
	for lx in [-4.0, 4.0]:
		var l := B.omni(c, Vector3(lx, CEIL - 0.25, 0), LIGHT, _lamp_energy, 7.5)
		l.omni_attenuation = 1.0
		lamps.append(l)


func _strap_at(c: Node3D, p: Vector3) -> void:
	B.cbox(c, Vector3(0.028, 0.17, 0.008), p + Vector3(0, -0.1, 0), _strap, 0.003, false)
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.048
	tm.outer_radius = 0.062
	tm.rings = 16
	tm.ring_segments = 6
	ring.mesh = tm
	ring.material_override = _strap
	c.add_child(ring)
	ring.position = p + Vector3(0, -0.24, 0)
	ring.rotation.z = PI * 0.5
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _bench(c: Node3D, x0: float, x1: float, side: float) -> void:
	var w := x1 - x0
	if w < 0.5:
		return
	var hw := W * 0.5 - 0.1
	var cx := (x0 + x1) * 0.5
	var rot := 0.0 if side > 0 else 180.0
	# Stainless plinth with a heater grille, set back under the seats.
	var plinth := Node3D.new()
	c.add_child(plinth)
	plinth.position = Vector3(cx, 0, 0)
	plinth.rotation.y = deg_to_rad(rot)
	B.cbox(plinth, Vector3(w, 0.36, 0.34), Vector3(0, 0.18, hw - 0.2), _plinth, 0.015, true)
	B.cbox(plinth, Vector3(w - 0.1, 0.07, 0.01), Vector3(0, 0.22, hw - 0.372), _dark, 0.003, false)
	for gx in range(int((w - 0.2) / 0.06)):
		B.box(plinth, Vector3(0.02, 0.06, 0.012), Vector3(-w * 0.5 + 0.13 + gx * 0.06, 0.22, hw - 0.374), _metal, false)
	# Individual contoured moquette seats.
	var n := maxi(1, int(round(w / 0.5)))
	var sw := w / n
	for k in n:
		var sx := x0 + sw * (k + 0.5)
		B.extrude(c, _seat_profile(hw), sw - 0.03, Vector3(sx, 0, 0), _seat, rot)
		# Thin dark seam between seats.
		if k > 0:
			var px := x0 + sw * k
			B.extrude(c, _seat_profile(hw, 0.012), 0.025, Vector3(px, 0, 0), _dark, rot)
	# One collider for the whole bench, so the player can't walk through.
	var col := B.blocker(c, Vector3(w, 0.47, 0.5), Vector3(cx, 0.235, side * (hw - 0.25)))
	col.name = "SeatBlock"
	# Armrests and glass draught screens at the bench ends.
	for ex in [x0 + 0.02, x1 - 0.02]:
		var arm := Node3D.new()
		c.add_child(arm)
		arm.position = Vector3(ex, 0, 0)
		arm.rotation.y = deg_to_rad(rot)
		B.cbox(arm, Vector3(0.05, 0.05, 0.46), Vector3(0, 0.66, hw - 0.27), _metal, 0.02, false)
		B.cbox(arm, Vector3(0.04, 0.2, 0.04), Vector3(0, 0.55, hw - 0.48), _metal, 0.015, false)
		# Screen: tubular frame, frosted glass, from the seat up to the grab rail.
		var near_door := absf(ex - DOOR_X[0]) < 1.5 or absf(ex - DOOR_X[1]) < 1.5
		if near_door:
			B.cbox(arm, Vector3(0.035, 1.25, 0.035), Vector3(0, 1.08, hw - 0.5), _metal, 0.015, false)
			B.cbox(arm, Vector3(0.035, 0.035, 0.48), Vector3(0, 1.7, hw - 0.26), _metal, 0.015, false)
			B.glass(arm, Vector3(0.012, 0.95, 0.44), Vector3(0, 1.2, hw - 0.27), 0.0, _frost, false)
	# Every third seat: a thin stainless divider rising to the seat back.
	for k in range(3, n, 3):
		var px := x0 + sw * k
		var dv := Node3D.new()
		c.add_child(dv)
		dv.position = Vector3(px, 0, 0)
		dv.rotation.y = deg_to_rad(rot)
		B.cbox(dv, Vector3(0.03, 0.04, 0.34), Vector3(0, 0.62, hw - 0.27), _metal, 0.012, false)
		B.cbox(dv, Vector3(0.03, 0.16, 0.03), Vector3(0, 0.55, hw - 0.43), _metal, 0.01, false)


## Cross-section (x = local Z, y = height) of one seat against the +Z wall. inset shrinks it
## slightly (used for the seams between seats).
func _seat_profile(hw: float, inset := 0.0) -> PackedVector2Array:
	var pts := [
		[0.50, 0.37], [0.53, 0.40], [0.54, 0.44], [0.52, 0.47], [0.46, 0.485], [0.30, 0.475],
		[0.16, 0.455], [0.11, 0.47], [0.09, 0.56], [0.07, 0.78], [0.055, 0.93], [0.045, 0.97],
		[0.02, 0.985], [0.0, 0.96], [0.0, 0.40], [0.10, 0.37],
	]
	var out := PackedVector2Array()
	for p in pts:
		var d: float = p[0]
		var y: float = p[1]
		if inset > 0.0:
			d = lerpf(d, 0.25, inset * 2.0)
			y = lerpf(y, 0.6, inset)
		out.append(Vector2(hw - d, y))
	return out


func _end_wall(c: Node3D, x: float, key: String, end: float) -> void:
	var hw := W * 0.5 - 0.1
	var dw := 0.8
	B.box(c, Vector3(0.06, CEIL, hw - dw * 0.5), Vector3(x, CEIL * 0.5, -(hw + dw * 0.5) * 0.5), _wall_in, true)
	B.box(c, Vector3(0.06, CEIL, hw - dw * 0.5), Vector3(x, CEIL * 0.5, (hw + dw * 0.5) * 0.5), _wall_in, true)
	B.box(c, Vector3(0.06, CEIL - 1.95, dw), Vector3(x, (CEIL + 1.95) * 0.5, 0), _wall_in, false)
	# The sliding connecting door (slides toward -Z into a pocket) with its window.
	var door := Node3D.new()
	c.add_child(door)
	door.position = Vector3(x - end * 0.07, 0, 0)
	var dc := B.color(Color(0.62, 0.63, 0.62), 0.35, 0.4)
	# A tall window: she has to be able to watch the next car through it.
	B.box(door, Vector3(0.04, 0.95, dw), Vector3(0, 0.475, 0), dc, false)
	B.box(door, Vector3(0.04, 0.05, dw), Vector3(0, 1.925, 0), dc, false)
	B.box(door, Vector3(0.04, 0.95, 0.09), Vector3(0, 1.425, -dw * 0.5 + 0.045), dc, false)
	B.box(door, Vector3(0.04, 0.95, 0.09), Vector3(0, 1.425, dw * 0.5 - 0.045), dc, false)
	B.glass(door, Vector3(0.015, 0.95, dw - 0.18), Vector3(0, 1.425, 0), 0.0, B.glass_mat(Color(0.5, 0.55, 0.58, 0.06), 0.02), false)
	B.box(door, Vector3(0.06, 0.04, 0.12), Vector3(0, 1.05, dw * 0.5 - 0.12), _metal, false)
	B.blocker(door, Vector3(0.06, 1.95, dw), Vector3(0, 0.975, 0))
	end_doors[key] = door


## Open or close a connecting door between cars ("car:front" / "car:rear").
func slide_end_door(key: String, open: bool, time := 0.6) -> void:
	if not end_doors.has(key):
		return
	var d: Node3D = end_doors[key]
	var tw := create_tween()
	tw.tween_property(d, "position:z", -0.78 if open else 0.0, time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _gangway(i: int) -> void:
	var x := (car_x(i, car_count) + car_x(i + 1, car_count)) * 0.5
	var g := Node3D.new()
	add_child(g)
	g.position.x = x
	var rubber := B.color(Color(0.035, 0.035, 0.04), 0.85)
	B.box(g, Vector3(GAP + 0.1, 0.1, 1.1), Vector3(0, -0.05, 0), _dark, true)
	for z in [-0.62, 0.62]:
		B.box(g, Vector3(GAP + 0.1, 2.05, 0.05), Vector3(0, 1.0, z), rubber, true)
		for k in 4:
			B.box(g, Vector3(0.05, 2.05, 0.09), Vector3(-0.3 + k * 0.2, 1.0, z), rubber, false)
	B.box(g, Vector3(GAP + 0.1, 0.05, 1.3), Vector3(0, 2.05, 0), rubber, false)


func _ends(destination: String) -> void:
	var n := car_count
	var hw := W * 0.5
	for front in [true, false]:
		var x := car_x(0, n) + CAR_LEN * 0.5 if front else car_x(n - 1, n) - CAR_LEN * 0.5
		var s := 1.0 if front else -1.0
		var cap := B.box(self, Vector3(0.12, ROOF - SKIRT - 0.2, W), Vector3(x + s * 0.06, (ROOF + SKIRT) * 0.5, 0), _body, true)
		cap.name = "Cab"
		# windscreen
		B.box(self, Vector3(0.03, 0.85, W - 0.6), Vector3(x + s * 0.125, 1.45, 0), B.color(Color(0.02, 0.025, 0.03), 0.05, 0.5), false)
		B.box(self, Vector3(0.03, 0.3, W), Vector3(x + s * 0.13, 0.55, 0), _stripe, false)
		for z in [-hw + 0.35, hw - 0.35]:
			var col := Color(1.0, 0.95, 0.85) if front else Color(1.0, 0.05, 0.03)
			B.box(self, Vector3(0.04, 0.12, 0.22), Vector3(x + s * 0.13, 0.2, z), B.emissive(col, 4.0 if front else 2.5), false)
		var dl := B.text(self, "2  " + destination, Vector3(x + s * 0.15, 2.12, 0), 0.07, 90.0 * s, Color(1.0, 0.6, 0.15), Hud.font_bold, 0.0, true)
		dest_labels.append(dl)
		B.box(self, Vector3(0.03, 0.16, 1.3), Vector3(x + s * 0.13, 2.12, 0), _dark, false)
		if front:
			var head := SpotLight3D.new()
			head.light_color = Color(1.0, 0.95, 0.85)
			head.light_energy = 6.0
			head.spot_range = 40.0
			head.spot_angle = 28.0
			head.shadow_enabled = false
			add_child(head)
			head.position = Vector3(x + 0.3, 0.3, 0)
			head.rotation_degrees = Vector3(0, -90, 0)


# ---------------------------------------------------------------- control

func set_destination(text: String) -> void:
	for l in dest_labels:
		l.text = "2  " + text


func set_display(text: String) -> void:
	for l in displays:
		l.text = text


func set_lights(on: bool) -> void:
	lights_on = on
	strip_mat.emission_energy_multiplier = 2.0 if on else 0.0
	_ceil.emission_energy_multiplier = 0.18 if on else 0.0
	for l in lamps:
		l.visible = on


## Doors on one side: -1 = -Z (north), +1 = +Z (south).
func open_doors(side := -1.0, sound := true) -> void:
	doors_open = true
	if sound:
		Audio.play_at("door_slide", global_position + Vector3(0, 1.2, side * 1.5), -2.0, 0.05, 30.0)
	for lf in leaves:
		if lf[3] != side:
			continue
		var tw := create_tween()
		tw.tween_property(lf[0], "position:x", lf[2], 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func close_doors(side := -1.0, sound := true) -> void:
	doors_open = false
	if sound:
		Audio.play_at("door_chime", global_position + Vector3(0, 2.0, 0), -4.0, 0.0, 40.0)
	await get_tree().create_timer(1.1 if sound else 0.0, false).timeout
	if sound:
		Audio.play_at("door_slide", global_position + Vector3(0, 1.2, side * 1.5), -2.0, 0.05, 30.0)
	for lf in leaves:
		if lf[3] != side:
			continue
		var tw := create_tween()
		tw.tween_property(lf[0], "position:x", lf[1], 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.85, false).timeout


## Slide along X from `from` to `to` over `time` (an arrival eases out, a departure eases in).
func run(from: float, to: float, time: float, arriving: bool) -> void:
	position.x = from
	var tw := create_tween()
	tw.tween_property(self, "position:x", to, time).set_trans(Tween.TRANS_QUAD if arriving else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if arriving else Tween.EASE_IN)
	await tw.finished
