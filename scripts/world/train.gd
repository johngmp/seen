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
const LIGHT := Color(0.86, 0.95, 1.0)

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
var _metal: StandardMaterial3D
var _glass: StandardMaterial3D
var _floor: Material
var _seat: Material
var _wall_in: StandardMaterial3D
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
	_body = B.color(Color(0.5, 0.52, 0.55), 0.48, 0.8)
	_stripe = B.color(Color(0.02, 0.36, 0.38), 0.4, 0.3)
	_dark = B.color(Color(0.03, 0.03, 0.035), 0.7, 0.2)
	_metal = B.color(Color(0.72, 0.73, 0.75), 0.22, 0.95)
	_glass = B.glass_mat(Color(0.25, 0.3, 0.32, 0.18), 0.04)
	_floor = B.mat("rubber_tiles", 0.9, Color(0.55, 0.55, 0.58), 1.0, true, false)
	_seat = B.mat("fabric_pattern_07", 2.2, Color(0.28, 0.42, 0.62), 1.0, true, false)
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
		for d in DOOR_X:
			_door_pair(c, d, z, side)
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
	B.box(c, Vector3(CAR_LEN - 0.1, 0.05, W - 0.2), Vector3(0, CEIL + 0.025, 0), _wall_in, false)
	for z in [-0.48, 0.48]:
		B.box(c, Vector3(CAR_LEN - 0.6, 0.03, 0.16), Vector3(0, CEIL - 0.015, z), strip_mat, false)
	for z in [-hw + 0.12, hw - 0.12]:
		var cove := B.box(c, Vector3(CAR_LEN - 0.1, 0.32, 0.03), Vector3(0, CEIL - 0.2, z * 0.86), _wall_in, false)
		cove.rotation.x = 0.55 * sign(z)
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
		var rail := B.cylinder(c, 0.016, CAR_LEN - 0.6, Vector3(0, 1.88, side * (hw - 0.42)), _metal, false, 8)
		rail.rotation.z = PI * 0.5
	# End walls with a connecting door: front (+X) and rear (-X).
	for end in [1.0, -1.0]:
		var x: float = end * (h - 0.04)
		var key := "%d:%s" % [i, "front" if end > 0 else "rear"]
		_end_wall(c, x, key, end)
	# Next-stop displays over each door, on both sides, and a route strip.
	for d in DOOR_X:
		for side in [-1.0, 1.0]:
			var z: float = side * (hw - 0.02)
			B.box(c, Vector3(1.0, 0.14, 0.04), Vector3(d, DOOR_H + 0.12, z), _dark, false)
			var l := B.text(c, "", Vector3(d, DOOR_H + 0.12, z - side * 0.025), 0.07, 0.0 if side > 0 else 180.0, Color(1.0, 0.55, 0.12), Hud.font_bold, 0.0, true)
			l.rotation.y = 0.0 if side < 0 else PI
			displays.append(l)
	for side in [-1.0, 1.0]:
		var z: float = side * (hw - 0.02)
		for wnd in [[-1.35, 4.8]]:
			B.box(c, Vector3(wnd[1], 0.12, 0.02), Vector3(wnd[0] + 1.35, WIN_Y1 + 0.16, z), B.color(Color(0.92, 0.92, 0.9), 0.6), false)
			var rl := B.text(c, "LINE 2   Halden St  •  Cardew Rd  •  Wick Lane  •  Marlowe Park  •  Ashby Lane", Vector3(wnd[0] + 1.35, WIN_Y1 + 0.16, z - side * 0.015), 0.028, 0.0, Color(0.02, 0.3, 0.32), Hud.font_bold)
			rl.rotation.y = 0.0 if side < 0 else PI
	# Car number by each end door.
	for end in [1.0, -1.0]:
		var n := B.text(c, "%d" % (i + 1), Vector3(end * (h - 0.09), 2.0, 0.7), 0.12, 0.0, Color(0.1, 0.1, 0.1), Hud.font_bold)
		n.rotation.y = -PI * 0.5 * end
	# Light (two soft lamps per car; no shadows so nine cars stay cheap).
	for lx in [-4.0, 4.0]:
		var l := B.omni(c, Vector3(lx, CEIL - 0.25, 0), LIGHT, _lamp_energy, 7.5)
		l.omni_attenuation = 1.0
		lamps.append(l)


func _bench(c: Node3D, x0: float, x1: float, side: float) -> void:
	var w := x1 - x0
	if w < 0.5:
		return
	var hw := W * 0.5 - 0.1
	var cx := (x0 + x1) * 0.5
	var z := side * (hw - 0.26)
	B.box(c, Vector3(w, 0.1, 0.48), Vector3(cx, 0.45, z), _seat, true)
	B.box(c, Vector3(w, 0.4, 0.45), Vector3(cx, 0.2, z + side * 0.02), _wall_in, true)
	var back := B.box(c, Vector3(w, 0.52, 0.08), Vector3(cx, 0.78, side * (hw - 0.03)), _seat, false)
	back.rotation.x = -0.12 * side
	# seat dividers every ~1.6 m
	var n := int(w / 1.6)
	for k in range(1, n + 1):
		var x := x0 + w * k / (n + 1)
		B.box(c, Vector3(0.04, 0.04, 0.4), Vector3(x, 0.72, z), _metal, false)
		B.box(c, Vector3(0.04, 0.25, 0.04), Vector3(x, 0.6, z - side * 0.18), _metal, false)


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
	await get_tree().create_timer(1.1 if sound else 0.0).timeout
	if sound:
		Audio.play_at("door_slide", global_position + Vector3(0, 1.2, side * 1.5), -2.0, 0.05, 30.0)
	for lf in leaves:
		if lf[3] != side:
			continue
		var tw := create_tween()
		tw.tween_property(lf[0], "position:x", lf[1], 0.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.85).timeout


## Slide along X from `from` to `to` over `time` (an arrival eases out, a departure eases in).
func run(from: float, to: float, time: float, arriving: bool) -> void:
	position.x = from
	var tw := create_tween()
	tw.tween_property(self, "position:x", to, time).set_trans(Tween.TRANS_QUAD if arriving else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if arriving else Tween.EASE_IN)
	await tw.finished
