class_name StreetBuild
extends Level
## Chapter 2 geometry (DESIGN §7.2): Arbor Street at night in the rain, from the H&P tower to
## Halden Street station. The story beats live in street.gd.
##
## Axes: +X runs east along Arbor Street, +Z south. North buildings' fronts are at z = 0 and face
## the street; the north pavement is z 0..4, the road 4..14, the south pavement 14..18 and the
## south buildings' fronts are at z = 18. Behind block 3 lie the loading bay and the fenced lot,
## and Halden Street runs north from the east end.

const KIT := "modular_urban_apartments_facade"
const FACTORY := "modular_factory_facade"
const ROAD_N := 4.0
const ROAD_S := 14.0
const SOUTH := 18.0
const ROAD_DROP := 0.12 # the road is drawn a little below the kerb; its collision stays flat

const START := Vector3(-11.0, 0, 1.2)
const BRIDAL_X0 := 23.0 # bridal shop window, world x
const BRIDAL_X1 := 32.0
const SHELTER := Vector3(66.0, 0, 2.9)
const ALLEY_X0 := 82.0
const ALLEY_X1 := 85.0
const ALLEY_TURN_Z := -30.0
const STORE_X0 := 119.0
const STORE_X1 := 137.0
const STORE_DOOR_X := 123.75
const COUNTER := Vector3(121.6, 0, -3.2)
const STOCK_DOOR := Vector3(134.5, 0, -12.0)
const BACK_DOOR := Vector3(128.0, 0, -18.0)
const ACROSS := Vector3(128.5, 0, 16.3) # where he stands, under the lamp opposite the store
const WORKS_X := 140.0
const TRUCK := Vector3(128.0, 0, -27.5)
const FENCE_X := 160.0
const GATE_Z := -24.0
const GAP_Z := -38.5
const PASSAGE_X0 := 170.0
const PASSAGE_X1 := 173.0
const HALDEN_X := 185.0 # west kerb line of Halden St (west pavement 185..188)
const PLANKS := Vector3(186.6, 0, -7.0)
const STEPS_TOP_X := 183.0
const STEPS_BOTTOM_X := 176.0
const STEPS_Z0 := 0.7
const STEPS_Z1 := 3.3
const STEPS_DEPTH := 3.4

var m := {}
var rng := RandomNumberGenerator.new()
var lamps: Array[SpotLight3D] = []
var shelter_screen: MeshInstance3D
var ad_tex: Texture2D
var photo_tex: Texture2D
var bridal_mirror: Mirror
var store_door: Interactable
var stock_door: Door
var back_door: Door
var gate_chain: Interactable
var fence_gap: Interactable
var passage_shutter: Node3D
var passage_blocker: StaticBody3D
var planks: Node3D
var plank_use: Interactable
var plank_blocker: StaticBody3D
var plank_stand: StaticBody3D   # the stack standing (she walked through it before it fell)
var store_window_light: OmniLight3D
var store_lights: Array[Light3D] = []
var stock_light: OmniLight3D
var truck: Node3D
var bin_lid: MeshInstance3D
var rat: Node3D
var rain: GPUParticles3D
var steam: Array[GPUParticles3D] = []
var okafor: Npc
var station_trigger_z := 0.0
var parked_cars: Array[Dictionary] = [] # uncovered cars with a dome light (SCARE-PASS item 7)


func _build() -> void:
	rng.seed = 2207
	_materials()
	_ground()
	_tower()
	_north_side()
	_south_side()
	_ends_and_side_streets()
	_bridal_shop()
	_bus_shelter()
	_store()
	_alley()
	_loading_bay()
	_lot_and_passage()
	_halden_and_scaffold()
	_station()
	_street_lamps()
	_street_props()
	_parked_cars()
	StreetDressing.build(self)
	_city_backdrop()
	_rain_and_steam()
	_environment_tweaks()


func _bake_nav() -> void:
	# Only the chase area needs a navigation mesh: loading bay, lot, Halden St and the station corner.
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.agent_radius = 0.4
	nm.agent_height = 1.8
	nm.agent_max_climb = 0.3
	nm.cell_size = 0.1
	nm.cell_height = 0.1
	nm.filter_baking_aabb = AABB(Vector3(98, -1.0, -47), Vector3(104, 5.0, 53))
	nav.navigation_mesh = nm
	nav.bake_navigation_mesh(false)


func _materials() -> void:
	m.road = B.wet("asphalt_02", 0.22, Color(0.62, 0.62, 0.64), 0.34, 1.0)
	m.pave = B.wet("concrete_pavers", 0.5, Color(0.7, 0.7, 0.72), 0.22, 2.0)
	m.crossing = B.shader_mat("res://shaders/worn_paint.gdshader", {"wear": 0.36})
	m.kerb = B.mat("rough_concrete", 0.6, Color(0.6, 0.6, 0.6), 0.7)
	m.sill = B.mat("rough_concrete", 1.5, Color(0.72, 0.7, 0.66), 0.75)
	m.brick = B.mat("red_brick_03", 0.95, Color(0.8, 0.75, 0.72))
	m.dark_brick = B.mat("dark_brick_wall", 1.1, Color(0.8, 0.8, 0.82))
	m.concrete = B.mat("concrete_wall_008", 0.35, Color(0.75, 0.75, 0.76))
	m.bay_floor = B.mat("rough_concrete", 0.3, Color(0.5, 0.5, 0.52), 0.5)
	m.shutter = B.mat("painted_metal_shutter", 0.6, Color(0.7, 0.72, 0.75))
	m.rusty_shutter = B.mat("rusty_metal_02", 0.5, Color(0.7, 0.7, 0.7))
	m.corrugated = B.mat("rusty_corrugated_iron", 0.4)
	m.plywood = B.mat("plywood", 0.6)
	m.planks = B.mat("wood_planks_grey", 0.7)
	m.grate = B.mat("metal_grate_rusty", 1.0)
	m.tiles = B.mat("floor_tiles_06", 0.8, Color(0.85, 0.85, 0.85), 0.6)
	m.store_wall = B.mat("painted_plaster_wall", 0.5, Color(0.92, 0.92, 0.9))
	m.dark_metal = B.color(Color(0.05, 0.05, 0.055), 0.45, 0.6)
	m.frame = B.color(Color(0.09, 0.09, 0.1), 0.4, 0.3)
	m.black = B.color(Color(0.01, 0.01, 0.012), 0.9)
	m.puddle = B.shader_mat("res://shaders/puddle.gdshader", {})
	m.product = B.shader_mat("res://shaders/product.gdshader", {})
	m.glass = B.glass_mat(Color(0.6, 0.7, 0.78, 0.1))
	m.line = B.color(Color(0.75, 0.72, 0.6), 0.5)
	m.fascia = B.color(Color(0.07, 0.07, 0.08), 0.5)
	m.white_paint = B.color(Color(0.8, 0.8, 0.78), 0.6)
	m.yellow = B.color(Color(0.85, 0.65, 0.08), 0.5)


# ---------------------------------------------------------------- ground

func _ground() -> void:
	# Road: drawn slightly low, with flat invisible collision at pavement height.
	var x0 := -152.0
	var x1 := 330.0
	B.box(geo, Vector3(x1 - x0, 0.2, ROAD_S - ROAD_N), Vector3((x0 + x1) * 0.5, -ROAD_DROP - 0.1, (ROAD_N + ROAD_S) * 0.5), m.road, false)
	B.blocker(geo, Vector3(x1 - x0, 0.2, ROAD_S - ROAD_N), Vector3((x0 + x1) * 0.5, -0.1, (ROAD_N + ROAD_S) * 0.5), "wet")
	# Pavements (north one has the station stair cut out of it).
	_pave_rect(x0, 0.0, STEPS_BOTTOM_X, ROAD_N)
	_pave_rect(STEPS_TOP_X, 0.0, x1, ROAD_N)
	_pave_rect(STEPS_BOTTOM_X, 0.0, STEPS_TOP_X, STEPS_Z0)
	_pave_rect(STEPS_BOTTOM_X, STEPS_Z1, STEPS_TOP_X, ROAD_N)
	_pave_rect(x0, ROAD_S, x1, SOUTH)
	# Kerbs
	for z in [ROAD_N, ROAD_S]:
		B.box(geo, Vector3(x1 - x0, ROAD_DROP + 0.02, 0.18), Vector3((x0 + x1) * 0.5, -ROAD_DROP * 0.5, z + (0.09 if z == ROAD_N else -0.09)), m.kerb, false)
	# Lane markings: dashed centre line and edge lines, faded.
	var x := x0
	while x < x1:
		B.box(geo, Vector3(3.0, 0.01, 0.14), Vector3(x + 1.5, -ROAD_DROP + 0.005, 9.0), m.line, false)
		x += 9.0
	# Pedestrian crossing near the bus shelter.
	for i in 6:
		B.box(geo, Vector3(0.5, 0.01, 9.0), Vector3(71.0 + i, -ROAD_DROP + 0.006, 9.0), m.crossing, false)
	# Puddles on the road and pavements: glossy black, they pick up the street lights.
	for i in 70:
		var px := rng.randf_range(x0 + 2, x1 - 2)
		var pz := rng.randf_range(0.6, SOUTH - 0.6)
		var on_road := pz > ROAD_N + 0.3 and pz < ROAD_S - 0.3
		if not on_road and (pz > ROAD_N - 0.3 and pz < ROAD_S + 0.3):
			continue
		var y := (-ROAD_DROP if on_road else 0.0) + 0.004
		var pm := PlaneMesh.new()
		pm.size = Vector2(rng.randf_range(1.0, 3.4), rng.randf_range(0.8, 2.2))
		var p := MeshInstance3D.new()
		p.mesh = pm
		p.material_override = m.puddle
		p.set_instance_shader_parameter("seed", rng.randf() * 10.0)
		geo.add_child(p)
		p.position = Vector3(px, y, pz)
		p.rotation.y = rng.randf_range(-0.4, 0.4)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Manhole covers and drains
	for mp in [Vector3(12, 0, 9.5), Vector3(64, 0, 7.0), Vector3(97, 0, 11.0), Vector3(153.5, 0, 9.5), Vector3(193, 0, -12.0)]:
		B.prop(geo, "water_manhole_cover", mp + Vector3(0, -ROAD_DROP + 0.01, 0), 0.0, 1.0, false)


func _pave_rect(x0: float, z0: float, x1: float, z1: float) -> void:
	if x1 - x0 < 0.01 or z1 - z0 < 0.01:
		return
	B.slab(geo, x0, z0, x1, z1, 0.0, 0.2, m.pave, "wet")
	_litter(x0, z0, x1, z1)


## Old gum flattened into the paving, the odd cigarette end and a darker oil patch: a few per
## sidewalk rectangle, more where people stand.
func _litter(x0: float, z0: float, x1: float, z1: float) -> void:
	var area := (x1 - x0) * (z1 - z0)
	var lr := RandomNumberGenerator.new()
	lr.seed = int(x0 * 13.0 + z0 * 7.0 + x1)
	for i in int(area / 6.0):
		var p := Vector3(lr.randf_range(x0 + 0.2, x1 - 0.2), 0.05, lr.randf_range(z0 + 0.2, z1 - 0.2))
		var sz := lr.randf_range(0.05, 0.09)
		B.decal(geo, "gum_00%d" % (1 + i % 2), p, Vector3(sz, 0.1, sz), Vector3.UP, Color(0.55, 0.53, 0.5, 0.9), lr.randf() * TAU)
	var butt := B.color(Color(0.85, 0.8, 0.7), 0.8)
	var filt := B.color(Color(0.75, 0.5, 0.25), 0.8)
	for i in int(area / 25.0):
		var p := Vector3(lr.randf_range(x0 + 0.2, x1 - 0.2), 0.0055, lr.randf_range(z0 + 0.2, z1 - 0.2))
		var c := B.cylinder(geo, 0.0045, 0.03, p, butt, false, 6)
		c.rotation = Vector3(0, lr.randf() * TAU, PI * 0.5)
		var f := B.cylinder(c, 0.0047, 0.012, Vector3(0, 0.02, 0), filt, false, 6)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in int(area / 60.0):
		var p := Vector3(lr.randf_range(x0 + 0.5, x1 - 0.5), 0.1, lr.randf_range(z0 + 0.5, z1 - 0.5))
		B.decal(geo, "leak_016a_grime", p, Vector3(lr.randf_range(0.6, 1.2), 0.3, lr.randf_range(0.5, 1.0)), Vector3.UP, Color(0.3, 0.3, 0.32, 0.45), lr.randf() * TAU)


# ---------------------------------------------------------------- buildings

## A building whose front starts at `o` and runs `cols` × 3 m along its facing (rot_y: 0 faces +Z,
## 180 faces -Z, -90 faces -X). Ground floor kinds are listed per 3 m column; the floors above come
## from the apartment kit. Returns the building's local frame (x along the front, z out of it).
func building(o: Vector3, cols: int, storeys: int, rot_y: float, depth: float, style: String, ground: Array = [], sign_text := "", hollow_ground := false) -> Node3D:
	var b := Node3D.new()
	geo.add_child(b)
	b.position = o
	b.rotation.y = deg_to_rad(rot_y)
	var w := cols * 3.0
	var top := 3.0 + storeys * 3.0
	var wall_mat: Material = null
	match style:
		"brick":
			wall_mat = m.brick
		"dark":
			wall_mat = m.dark_brick
		"concrete":
			wall_mat = m.concrete
	# Mass behind the facade (collides). With a hollow ground floor it starts above the shop.
	var mass_mat: Material = wall_mat if wall_mat else m.concrete
	if hollow_ground:
		B.box(b, Vector3(w, top - 3.2, depth), Vector3(w * 0.5, 3.2 + (top - 3.2) * 0.5, -0.6 - depth * 0.5), mass_mat, false)
	else:
		B.box(b, Vector3(w, top, depth), Vector3(w * 0.5, top * 0.5, -0.6 - depth * 0.5), mass_mat, true, "hard")
	# Upper floors from the kit.
	var types := ["window_centered_large", "window_centered_small", "window_centered_double", "window_offset_small", "window_centered_large", "standard_standard"]
	var pattern: Array = []
	for c in cols:
		pattern.append(types[posmod(c * 7 + int(o.x * 3.0 + o.z), types.size() - 1)] if (c % 4 != 3 or cols < 4) else "standard_standard")
	for s in storeys:
		var suf := "0%d" % min(s + 1, 3)
		for c in cols:
			var t: String = pattern[c]
			var wall_name := "wall_%s_%s" % [t, suf] if t != "standard_standard" else "wall_standard_standard_01"
			var a := B.piece_aabb(KIT, wall_name)
			if a.size == Vector3.ZERO:
				wall_name = "wall_%s_01" % t
				a = B.piece_aabb(KIT, wall_name)
			var ref := Vector3(a.position.x, a.position.y, 0.0)
			var pos := Vector3(c * 3.0, 3.0 + s * 3.0, 0.0)
			var wp := B.piece(b, KIT, wall_name, ref, pos)
			if wp and wall_mat:
				wp.material_override = wall_mat
			if t != "standard_standard":
				var win_name := wall_name.substr(5) # "window_..._0N"
				B.piece(b, KIT, win_name, ref, pos)
				_window_interior(b, Vector3(c * 3.0 + 1.5, 3.0 + s * 3.0 + 1.3, -0.45))
				# A stone sill that sticks out and catches the light.
				var wa := B.piece_aabb(KIT, win_name)
				var sw: float = clampf(wa.size.x + 0.2, 1.0, 2.6) if wa.size != Vector3.ZERO else 1.7
				var sy: float = (wa.position.y - a.position.y) if wa.size != Vector3.ZERO else 0.5
				B.box(b, Vector3(sw, 0.07, 0.16), Vector3(c * 3.0 + 1.5, 3.0 + s * 3.0 + sy - 0.035, 0.08), m.sill, false)
		# A ledge between storeys.
		B.box(b, Vector3(w, 0.14, 0.1), Vector3(w * 0.5, 3.0 + s * 3.0, 0.05), m.sill, false)
	# Weather: dirty water runs down from sills and the cornice, darker at the base of the wall.
	var wr := RandomNumberGenerator.new()
	wr.seed = int(o.x * 31.0 + o.z * 17.0)
	var leaks := ["leak_012a_grime", "leak_013a_grime", "leak_014a_grime", "leak_016a_grime", "leak_017a_grime", "leak_019a_grime"]
	for s in storeys:
		for c in cols:
			if wr.randf() < 0.4:
				var lp := Vector3(c * 3.0 + 1.5 + wr.randf_range(-0.6, 0.6), 3.0 + s * 3.0 + 0.4, 0.1)
				var dcl := B.decal(b, leaks[wr.randi() % leaks.size()], lp, Vector3(wr.randf_range(0.8, 1.6), 0.6, wr.randf_range(1.4, 2.6)), Vector3.BACK, Color(1, 1, 1, wr.randf_range(0.45, 0.8)))
				dcl.cull_mask = 1
	B.decal(b, "leak_019a_grime", Vector3(w * 0.5, top - 0.6, 0.1), Vector3(w, 0.6, 1.6), Vector3.BACK, Color(1, 1, 1, 0.5))
	# Cornice over the shops and a crown at the roof line.
	for c in cols:
		var ca := B.piece_aabb(KIT, "cornice_standard_standard_01")
		var cp := B.piece(b, KIT, "cornice_standard_standard_01", Vector3(ca.position.x, ca.position.y, 0.0), Vector3(c * 3.0, 3.0, 0.0))
		if cp and wall_mat:
			cp.material_override = m.concrete
		var cr := B.piece_aabb(KIT, "crown_standard_standard_01")
		B.piece(b, KIT, "crown_standard_standard_01", Vector3(cr.position.x, cr.position.y, 0.0), Vector3(c * 3.0, top, 0.0))
	# Ground floor
	for c in min(cols, ground.size()):
		_ground_unit(b, c * 3.0, String(ground[c]))
	for c in range(ground.size(), cols):
		_ground_unit(b, c * 3.0, "wall")
	# A shop fascia across the ground floor, with the shop's name.
	if sign_text != "":
		B.box(b, Vector3(w - 0.4, 0.45, 0.18), Vector3(w * 0.5, 2.78, 0.08), m.fascia, false)
		B.text(b, sign_text, Vector3(w * 0.5, 2.78, 0.18), 0.26, 0.0, Color(0.75, 0.72, 0.65), Hud.font_bold)
	# Collision along the front so nothing walks into the facade detailing.
	if not hollow_ground:
		B.blocker(b, Vector3(w, 3.0, 0.3), Vector3(w * 0.5, 1.5, -0.15))
	return b


## One 3 m ground-floor bay in a building's local frame.
func _ground_unit(b: Node3D, x: float, kind: String) -> void:
	match kind:
		"shutter", "rusty":
			B.box(b, Vector3(2.7, 2.45, 0.08), Vector3(x + 1.5, 1.225, -0.12), m.shutter if kind == "shutter" else m.rusty_shutter, false)
			B.box(b, Vector3(2.9, 0.3, 0.3), Vector3(x + 1.5, 2.6, -0.05), m.dark_metal, false)
			_pier(b, x)
		"rollershutter":
			B.prop(b, "rollershutter_door", Vector3(x + 0.04, 0, -0.32), 0.0, 0.92, false, "graffiti" if rng.randf() < 0.6 else "!graffiti")
			_pier(b, x)
		"glass":
			B.box(b, Vector3(2.7, 2.2, 0.03), Vector3(x + 1.5, 1.3, -0.1), m.glass, false)
			B.box(b, Vector3(2.8, 0.2, 0.2), Vector3(x + 1.5, 0.1, -0.05), m.frame, false)
			B.box(b, Vector3(2.8, 0.12, 0.2), Vector3(x + 1.5, 2.45, -0.05), m.frame, false)
			# A dim shop interior behind the glass.
			B.box(b, Vector3(2.9, 2.6, 0.05), Vector3(x + 1.5, 1.3, -2.8), m.store_wall, false)
			B.box(b, Vector3(2.9, 0.05, 2.7), Vector3(x + 1.5, 0.02, -1.45), m.tiles, false)
			_pier(b, x)
		"door":
			B.box(b, Vector3(2.9, 3.0, 0.1), Vector3(x + 1.5, 1.5, -0.1), m.dark_brick, false)
			B.box(b, Vector3(1.1, 2.2, 0.08), Vector3(x + 1.5, 1.1, -0.06), B.color(Color(0.08, 0.05, 0.04), 0.5), false)
			B.box(b, Vector3(0.3, 0.15, 0.05), Vector3(x + 1.5, 2.4, -0.02), B.emissive(Color(1, 0.85, 0.6), 1.2), false)
		"none":
			pass
		"wall", _:
			B.box(b, Vector3(3.0, 3.0, 0.1), Vector3(x + 1.5, 1.5, -0.1), m.dark_brick, false)


func _pier(b: Node3D, x: float) -> void:
	B.box(b, Vector3(0.3, 3.0, 0.35), Vector3(x + 0.15, 1.5, -0.05), m.dark_brick, false)
	B.box(b, Vector3(0.3, 3.0, 0.35), Vector3(x + 2.85, 1.5, -0.05), m.dark_brick, false)


## Behind a window: a room, mostly dark, sometimes a warm lamp or a TV's blue flicker.
func _window_interior(b: Node3D, p: Vector3) -> void:
	var r := rng.randf()
	var lit := 1 if r < 0.2 else (2 if r < 0.25 else 0)
	B.window_room(b, Vector2(2.4, 2.2), p, lit, rng.randf() * 100.0)


func filler(o: Vector3, w: float, h: float, rot_y: float, depth: float) -> void:
	var b := Node3D.new()
	geo.add_child(b)
	b.position = o
	b.rotation.y = deg_to_rad(rot_y)
	B.box(b, Vector3(w, h, depth + 0.6), Vector3(w * 0.5, h * 0.5, -(depth + 0.6) * 0.5), m.dark_brick, true)
	downpipe(b, Vector3(w * 0.5, 0, 0.0), h - 0.3)


## A drainpipe down a facade whose face is at local z = p.z (+Z is the street): a hopper at the
## top, wall brackets, and a shoe at the bottom that kicks the water out onto the pavement.
func downpipe(parent: Node3D, p: Vector3, top: float) -> void:
	var r := 0.045
	var c := p + Vector3(0, 0, 0.09)            # pipe centre, a few cm off the wall
	var y0 := 0.22
	var y1 := top - 0.32
	var pipe := B.cylinder(parent, r, y1 - y0, c + Vector3(0, (y0 + y1) * 0.5, 0), m.dark_metal, false, 12)
	pipe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Hopper head under the roof line.
	B.box(parent, Vector3(0.26, 0.24, 0.18), c + Vector3(0, top - 0.2, 0.0), m.dark_metal, false)
	# Shoe: a short piece bent out toward the street.
	var shoe := B.cylinder(parent, r, 0.26, c + Vector3(0, 0.16, 0.09), m.dark_metal, false, 12)
	shoe.rotation.x = deg_to_rad(55.0)
	# Brackets every 1.8 m, from the wall face to the pipe.
	var y := 1.0
	while y < y1 - 0.4:
		B.box(parent, Vector3(0.12, 0.035, 0.012), c + Vector3(0, y, -r - 0.004), m.dark_metal, false)
		B.box(parent, Vector3(0.02, 0.035, 0.06), c + Vector3(0, y, -0.06), m.dark_metal, false)
		y += 1.8


func _tower() -> void:
	# The base of the H&P tower: the lobby Nora just left, glass and steel, very tall above.
	var x0 := -29.0
	var x1 := 1.0
	var tower := B.box(geo, Vector3(x1 - x0, 90.0, 24.0), Vector3((x0 + x1) * 0.5, 45.0 + 5.0, -12.6), B.shader_mat("res://shaders/city_building.gdshader", {"seed": 3.3, "lit_fraction": 0.12}), false)
	tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The glass wall's frame: a header and a sill, posts at the ends. (It used to be a solid 5 m
	# slab right behind the glass, so the lobby read as a grey wall.)
	B.box(geo, Vector3(x1 - x0, 0.6, 0.4), Vector3((x0 + x1) * 0.5, 4.7, -0.4), m.frame, false)
	B.box(geo, Vector3(x1 - x0, 0.1, 0.4), Vector3((x0 + x1) * 0.5, 0.05, -0.4), m.frame, false)
	for ex in [x0 + 0.15, x1 - 0.15]:
		B.box(geo, Vector3(0.3, 5.0, 0.4), Vector3(ex, 2.5, -0.4), m.frame, false)
		# Lobby side walls, so its ends are closed when seen at an angle through the glass.
		B.box(geo, Vector3(0.1, 5.0, 6.0), Vector3(ex, 2.5, -3.2), B.color(Color(0.42, 0.38, 0.34), 0.7), false)
	B.box(geo, Vector3(x1 - x0, 0.1, 6.4), Vector3((x0 + x1) * 0.5, 4.95, -3.2), B.color(Color(0.25, 0.23, 0.21), 0.8), false)   # lobby ceiling
	B.blocker(geo, Vector3(x1 - x0, 5.0, 0.6), Vector3((x0 + x1) * 0.5, 2.5, -0.3))
	# Lobby glass with the warm lobby behind it.
	for i in 10:
		var gx := x0 + 1.5 + i * 3.0
		B.box(geo, Vector3(2.8, 4.2, 0.03), Vector3(gx, 2.2, -0.05), m.glass, false)
		B.box(geo, Vector3(0.12, 4.6, 0.25), Vector3(gx + 1.5, 2.3, 0.0), m.frame, false)
	B.box(geo, Vector3(x1 - x0 - 1, 4.4, 0.05), Vector3((x0 + x1) * 0.5, 2.3, -6.0), B.mat("oak_wood_planks", 0.5, Color(0.6, 0.5, 0.42)), false)
	B.box(geo, Vector3(x1 - x0 - 1, 0.05, 6.0), Vector3((x0 + x1) * 0.5, 0.02, -3.0), B.mat("large_grey_tiles", 0.4), false)
	var pend_m := B.emissive(Color(1.0, 0.82, 0.6), 3.0)
	for lx in [-24.0, -16.0, -8.0]:
		# A drum pendant on a cord from the lobby ceiling (the tower's underside, 5 m).
		B.cylinder(geo, 0.006, 1.0, Vector3(lx, 4.5, -3.0), m.frame, false, 6)
		B.cylinder(geo, 0.32, 0.14, Vector3(lx, 3.95, -3.0), m.frame, false, 24)
		B.cylinder(geo, 0.29, 0.01, Vector3(lx, 3.875, -3.0), pend_m, false, 24)
		B.omni(geo, Vector3(lx, 3.75, -3.0), Color(1.0, 0.82, 0.6), 1.6, 9.0)
	# Revolving door Nora came out of.
	var door := B.cylinder(geo, 1.3, 2.6, Vector3(START.x, 1.3, -0.9), m.glass, false, 32)
	door.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# What the glass shows: a reception counter, the firm's name in brass, plants, a bench.
	var oak := B.mat("oak_wood_planks", 0.5, Color(0.5, 0.4, 0.33))
	var stone := B.mat("marble_tiles", 0.8, Color(0.3, 0.3, 0.31), 0.4)
	B.box(geo, Vector3(3.2, 1.05, 0.7), Vector3(-20.0, 0.525, -4.4), oak, false)
	B.box(geo, Vector3(3.3, 0.05, 0.8), Vector3(-20.0, 1.075, -4.4), stone, false)
	B.text(geo, "HALVORSEN & PIKE", Vector3(-20.0, 2.9, -5.97), 0.28, 0.0, Color(0.78, 0.62, 0.36), Hud.font_light)
	for px in [-27.6, -1.6]:
		B.prop(geo, "potted_plant_02", Vector3(px, 0.05, -5.3), px * 17.0, 1.8, false)
	B.box(geo, Vector3(2.4, 0.08, 0.5), Vector3(-4.5, 0.45, -5.5), oak, false)
	for bx in [-5.5, -3.5]:
		B.box(geo, Vector3(0.06, 0.41, 0.42), Vector3(bx, 0.205, -5.5), m.frame, false)
	B.box(geo, Vector3(2.8, 0.3, 2.8), Vector3(START.x, 2.75, -0.9), m.frame, false)
	B.text(geo, "HALVORSEN & PIKE", Vector3(-14.0, 4.6, 0.25), 0.5, 0.0, Color(0.85, 0.82, 0.75), Hud.font_light, 0.0, true)
	# A canopy over the entrance.
	B.box(geo, Vector3(8.0, 0.18, 2.6), Vector3(START.x, 3.3, 0.9), m.frame, false)
	B.cylinder(geo, 0.12, 0.012, Vector3(START.x, 3.205, 1.2), B.emissive(Color(1.0, 0.9, 0.75), 4.0), false, 16)   # downlight in the canopy
	B.spot(geo, Vector3(START.x, 3.15, 1.2), Color(1.0, 0.9, 0.75), 4.0, 6.0, 70.0, false)


func _north_side() -> void:
	building(Vector3(1, 0, 0), 6, 3, 0.0, 16.0, "plaster", ["shutter", "glass", "door", "shutter", "rusty", "shutter"], "KWAN'S DRY CLEANING")
	# 19..37: the bridal shop building (shop built separately in _bridal_shop).
	building(Vector3(19, 0, 0), 6, 4, 0.0, 16.0, "brick", ["door", "wall", "wall", "wall", "wall", "rollershutter"], "")
	building(Vector3(37, 0, 0), 3, 3, 0.0, 16.0, "dark", ["shutter", "shutter", "door"], "APEX PHARMACY")
	filler(Vector3(46, 0, 0), 2.0, 9.0, 0.0, 16.0)
	building(Vector3(58, 0, 0), 8, 4, 0.0, 17.4, "plaster", ["glass", "glass", "door", "rollershutter", "shutter", "shutter", "rusty", "door"], "")
	B.text(geo, "BEAN THERE  ·  CAFÉ", Vector3(61.0, 2.78, 0.2), 0.24, 0.0, Color(0.8, 0.75, 0.6), Hud.font_bold)
	building(Vector3(85, 0, 0), 8, 3, 0.0, 17.4, "brick", ["door", "shutter", "shutter", "shutter", "rollershutter", "rusty", "shutter", "door"], "GOLDLINE PAWN  ·  CASH FOR GOLD")
	# 119..137: Halden Mart 24 (hollow ground floor; the shop is built in _store).
	building(Vector3(STORE_X0, 0, 0), 6, 3, 0.0, 17.4, "dark", ["none", "none", "none", "none", "none", "none"], "", true)
	building(Vector3(137, 0, 0), 6, 4, 0.0, 17.4, "brick", ["shutter", "shutter", "door", "rusty", "shutter", "shutter"], "HENDRY HARDWARE")
	building(Vector3(155, 0, 0), 5, 3, 0.0, 19.4, "plaster", ["shutter", "door", "shutter", "rusty", "shutter"], "")
	building(Vector3(173, 0, 0), 4, 4, 0.0, 19.4, "dark", ["shutter", "door", "glass", "shutter"], "CORNER NEWS")
	# East of Halden St (faces west), and the corner building.
	building(Vector3(199, 0, 0), 6, 4, 0.0, 12.0, "brick", ["shutter", "rusty", "shutter", "door", "shutter", "shutter"], "")
	building(Vector3(199, 0, -47), 15, 3, -90.0, 12.0, "plaster", ["door", "shutter", "rusty", "shutter", "wall", "wall", "shutter", "door", "shutter", "wall", "wall", "rusty", "shutter", "shutter", "door"], "")


func _south_side() -> void:
	# Facing north (rot 180): `o` is each building's east end.
	var specs := [
		[-12, 6, 3, "brick", ["shutter", "door", "shutter", "shutter", "glass", "shutter"], ""],
		[6, 6, 4, "plaster", ["glass", "glass", "door", "shutter", "rusty", "shutter"], "SUDS 24 LAUNDROMAT"],
		[24, 6, 3, "dark", ["shutter", "shutter", "door", "rollershutter", "shutter", "shutter"], ""],
		[42, 6, 4, "brick", ["rusty", "shutter", "door", "shutter", "shutter", "glass"], "THE ANCHOR"],
		[48, 2, 3, "plaster", ["shutter", "door"], ""],
		[76, 6, 3, "plaster", ["shutter", "shutter", "door", "glass", "shutter", "shutter"], "MING GARDEN"],
		[94, 6, 4, "dark", ["rollershutter", "shutter", "rusty", "door", "shutter", "shutter"], ""],
		[109, 5, 3, "brick", ["shutter", "door", "shutter", "shutter", "rusty"], ""],
		[137, 6, 4, "plaster", ["shutter", "shutter", "door", "shutter", "shutter", "rusty"], "MORROW TAILORS"],
		[155, 6, 3, "brick", ["shutter", "rusty", "door", "shutter", "shutter", "shutter"], ""],
		[173, 6, 4, "dark", ["shutter", "door", "shutter", "rollershutter", "shutter", "shutter"], ""],
		[191, 6, 3, "plaster", ["shutter", "shutter", "door", "shutter", "rusty", "shutter"], ""],
		[215, 8, 4, "brick", ["shutter", "shutter", "door", "shutter", "shutter", "rusty", "shutter", "door"], ""],
	]
	for s in specs:
		building(Vector3(float(s[0]), 0, SOUTH), int(s[1]), int(s[2]), 180.0, 14.0, String(s[3]), s[4], String(s[5]))
	# The laundromat is lit: someone's washing turning at midnight.
	B.omni(geo, Vector3(1.5, 2.2, SOUTH + 1.2), Color(0.85, 0.92, 1.0), 1.4, 6.0)


func _ends_and_side_streets() -> void:
	# West: the street runs on past the tower into the rain, but the pavements are closed for
	# works and a line of barriers stops people walking into the traffic lane.
	for z in [0.6, 2.0, 3.4, 14.6, 16.0, 17.4]:
		B.prop(geo, "concrete_road_barrier", Vector3(-31.0, 0, z), 90.0, 1.0, false)
	for i in 9:
		var cone := B.cylinder(geo, 0.02, 0.6, Vector3(-31.0, 0.3 - ROAD_DROP, 4.6 + i * 1.1), B.color(Color(0.9, 0.35, 0.05), 0.5))
		(cone.mesh as CylinderMesh).bottom_radius = 0.16
	B.blocker(geo, Vector3(0.8, 3.0, SOUTH), Vector3(-31.0, 1.5, SOUTH * 0.5))
	B.text(geo, "SIDEWALK CLOSED", Vector3(-30.4, 1.0, 2.0), 0.14, 90.0, Color(0.8, 0.1, 0.05), Hud.font_bold)
	# Buildings west of the tower, fading into the fog.
	building(Vector3(-101, 0, 0), 8, 3, 0.0, 14.0, "dark", ["shutter", "shutter", "door", "shutter", "rusty", "shutter", "shutter", "door"], "")
	building(Vector3(-77, 0, 0), 8, 4, 0.0, 14.0, "brick", ["shutter", "door", "shutter", "shutter", "shutter", "rusty", "shutter", "shutter"], "")
	building(Vector3(-53, 0, 0), 8, 3, 0.0, 14.0, "plaster", ["glass", "shutter", "door", "shutter", "shutter", "shutter", "door", "shutter"], "")
	for east in [-30.0, -54.0, -78.0, -102.0]:
		building(Vector3(east, 0, SOUTH), 8, 3 + int(east) % 2, 180.0, 14.0, "brick" if int(east) % 4 == 0 else "dark", ["shutter", "door", "shutter", "rusty", "shutter", "shutter", "door", "shutter"], "")
	# East: past the Halden St junction the pavements are closed too; the road runs on.
	for z in [0.6, 2.0, 3.4, 14.6, 16.0, 17.4]:
		B.prop(geo, "concrete_road_barrier", Vector3(214.0, 0, z), 90.0, 1.0, false)
	B.blocker(geo, Vector3(0.8, 3.0, SOUTH), Vector3(214.0, 1.5, SOUTH * 0.5))
	building(Vector3(215, 0, 0), 8, 3, 0.0, 14.0, "dark", ["shutter", "door", "shutter", "rusty", "shutter", "shutter", "door", "shutter"], "")
	building(Vector3(239, 0, 0), 8, 4, 0.0, 14.0, "plaster", ["shutter", "shutter", "door", "shutter", "rusty", "shutter", "shutter", "door"], "")
	building(Vector3(239, 0, SOUTH), 8, 3, 180.0, 14.0, "dark", ["shutter", "door", "shutter", "shutter", "rusty", "shutter", "door", "shutter"], "")
	building(Vector3(263, 0, SOUTH), 8, 4, 180.0, 14.0, "brick", ["shutter", "shutter", "door", "shutter", "shutter", "rusty", "shutter", "door"], "")
	# Side streets: dark, fenced off a little way in.
	for xs in [[48.0, 58.0], [109.0, 119.0]]:
		var a: float = xs[0]
		var bx: float = xs[1]
		B.slab(geo, a, -18.0, bx, 0.0, 0.0, 0.2, m.road, "wet")
		B.slab(geo, a, SOUTH, bx, SOUTH + 16.0, 0.0, 0.2, m.road, "wet")
		_fence_line(Vector3(a, 0, -5.0 if a < 100.0 else -16.6), Vector3(bx, 0, -5.0 if a < 100.0 else -16.6))
		_fence_line(Vector3(a, 0, SOUTH + 6.0), Vector3(bx, 0, SOUTH + 6.0))
		B.prop(geo, "covered_car", Vector3(a + 2.5, 0, -11.0), 0.0, 1.0, true)
		B.prop(geo, "metal_trash_can", Vector3(bx - 1.0, 0, SOUTH + 3.5), -90.0, 1.0, true, "rust")
	# Road works across the whole street east of the store: you cannot walk on to the station.
	for z in [0.5, 2.5, 4.5, 6.5, 8.5, 14.5, 16.5]:
		B.prop(geo, "concrete_road_barrier", Vector3(WORKS_X - 0.8, 0, z + 0.5), 90.0, 1.0, false)
	_fence_line(Vector3(WORKS_X, 0, 0.2), Vector3(WORKS_X, 0, 9.4))
	_fence_line(Vector3(WORKS_X, 0, 14.0), Vector3(WORKS_X, 0, SOUTH - 0.2))
	_fence_line(Vector3(WORKS_X, 0, 9.4), Vector3(WORKS_X + 14.0, 0, 9.4))
	for i in 5:
		var cone := B.cylinder(geo, 0.02, 0.6, Vector3(WORKS_X - 0.8, 0.3 - ROAD_DROP, 9.9 + i * 0.95), B.color(Color(0.9, 0.35, 0.05), 0.5))
		(cone.mesh as CylinderMesh).bottom_radius = 0.16
	B.blocker(geo, Vector3(1.2, 3.0, SOUTH), Vector3(WORKS_X - 0.4, 1.5, SOUTH * 0.5))
	var sign := B.box(geo, Vector3(0.05, 0.8, 1.8), Vector3(WORKS_X - 1.4, 1.5, 2.0), m.white_paint, false)
	sign.rotation.y = 0.0
	B.text(geo, "SIDEWALK CLOSED", Vector3(WORKS_X - 1.43, 1.5, 2.0), 0.16, -90.0, Color(0.7, 0.08, 0.05), Hud.font_bold)
	B.text(geo, "ROAD WORK AHEAD · ONE LANE", Vector3(WORKS_X - 1.43, 1.5, 6.5), 0.14, -90.0, Color(0.9, 0.85, 0.8), Hud.font_bold, 0.0, true)
	for z in [3.0, 9.0, 15.0]:
		var lamp := B.box(geo, Vector3(0.18, 0.18, 0.18), Vector3(WORKS_X - 0.8, 1.0, z), B.emissive(Color(1, 0.6, 0.05), 6.0), false)
		lamp.set_meta("blink", true)
	B.omni(geo, Vector3(WORKS_X - 1.5, 1.2, 9.0), Color(1, 0.55, 0.1), 1.2, 7.0)
	# A dug-up trench and a covered digger beyond the fence.
	B.box(geo, Vector3(8, 0.3, 4.6), Vector3(WORKS_X + 6, -0.1, 6.6), B.mat("rough_concrete", 0.5, Color(0.35, 0.3, 0.25)), false)
	OfficeDressing.sit(B.prop(geo, "covered_car", Vector3(WORKS_X + 9, 0, 6.0), 90.0, 1.3, false), 0.05)


func _fence_line(a: Vector3, b: Vector3, h := 2.4) -> void:
	# Chain-link: posts every 2.5 m and a see-through mesh panel; one collider for the run.
	var d := b - a
	var length := d.length()
	var n := int(ceil(length / 2.5))
	var ang := atan2(-d.z, d.x)
	var post_m: Material = m.dark_metal
	var mesh_m := _chainlink_mat()
	for i in n + 1:
		var p := a + d * (float(i) / n)
		B.cylinder(geo, 0.035, h, p + Vector3(0, h * 0.5, 0), post_m)
	var panel := B.box(geo, Vector3(length, h - 0.1, 0.02), (a + b) * 0.5 + Vector3(0, h * 0.5, 0), mesh_m, false)
	panel.rotation.y = ang
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var rail := B.box(geo, Vector3(length, 0.04, 0.04), (a + b) * 0.5 + Vector3(0, h - 0.05, 0), post_m, false)
	rail.rotation.y = ang
	var col := B.blocker(geo, Vector3(length, h + 0.6, 0.2), (a + b) * 0.5 + Vector3(0, (h + 0.6) * 0.5, 0))
	col.rotation.y = ang


var _chain_mat: ShaderMaterial
func _chainlink_mat() -> ShaderMaterial:
	if _chain_mat:
		return _chain_mat
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 wire = vec3(0.32, 0.33, 0.34);
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = vec2(w.x + w.z, w.y) * 12.0;
	vec2 a = abs(fract(vec2(p.x + p.y, p.x - p.y) * 0.5) - 0.5);
	float line = 1.0 - smoothstep(0.03, 0.08, min(a.x, a.y));
	if (line < 0.5) discard;
	ALBEDO = wire;
	METALLIC = 0.7;
	ROUGHNESS = 0.4;
}
"""
	_chain_mat = ShaderMaterial.new()
	_chain_mat.shader = sh
	return _chain_mat


# ---------------------------------------------------------------- set pieces on Arbor St

func _bridal_shop() -> void:
	# "Ivory & Lace": a dim display window. In the glass, the street behind Nora (Mirror).
	var x0 := BRIDAL_X0
	var x1 := BRIDAL_X1
	var w := x1 - x0
	var cx := (x0 + x1) * 0.5
	B.box(geo, Vector3(w + 0.6, 0.5, 0.25), Vector3(cx, 2.75, 0.1), B.color(Color(0.86, 0.84, 0.8), 0.5), false)
	B.text(geo, "Ivory & Lace", Vector3(cx, 2.75, 0.24), 0.34, 0.0, Color(0.25, 0.2, 0.18), Hud.font_light)
	B.text(geo, "BRIDAL  ·  EVENING  ·  ALTERATIONS", Vector3(cx, 2.55, 0.24), 0.08, 0.0, Color(0.3, 0.25, 0.22), Hud.font_regular)
	B.box(geo, Vector3(w, 0.3, 0.3), Vector3(cx, 0.15, -0.05), B.color(Color(0.86, 0.84, 0.8), 0.5), false)
	# Interior: pale walls, a soft pink light and three dress forms.
	B.box(geo, Vector3(w, 2.6, 0.05), Vector3(cx, 1.6, -3.4), B.color(Color(0.55, 0.5, 0.5), 0.8), false)
	B.box(geo, Vector3(w, 0.05, 3.4), Vector3(cx, 0.3, -1.7), B.mat("oak_wood_planks", 0.6, Color(0.7, 0.66, 0.62)), false)
	for i in 3:
		var p := Vector3(x0 + 1.8 + i * 2.7, 0.3, -1.6 - (i % 2) * 0.6)
		_dress_form(p)
	B.omni(geo, Vector3(cx, 2.3, -1.6), Color(1.0, 0.8, 0.78), 0.55, 5.0)
	# Glass plus the reflection layer, and collision.
	B.box(geo, Vector3(w, 2.2, 0.03), Vector3(cx, 1.45, -0.06), m.glass, false)
	bridal_mirror = Mirror.make(geo, Vector3(cx, 1.45, -0.03), Vector2(w, 2.2))
	bridal_mirror.mat.set_shader_parameter("strength", 0.62)
	B.blocker(geo, Vector3(w, 3.0, 0.3), Vector3(cx, 1.5, -0.2))


func _dress_form(p: Vector3) -> void:
	var white := B.color(Color(0.92, 0.9, 0.86), 0.8)
	var skirt := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.16
	cm.bottom_radius = 0.55
	cm.height = 1.0
	skirt.mesh = cm
	skirt.material_override = white
	geo.add_child(skirt)
	skirt.position = p + Vector3(0, 0.5, 0)
	var bodice := B.cylinder(geo, 0.17, 0.5, p + Vector3(0, 1.25, 0), white)
	bodice.scale = Vector3(1.1, 1.0, 0.8)
	B.cylinder(geo, 0.02, 0.25, p + Vector3(0, 1.62, 0), m.dark_metal)
	B.cylinder(geo, 0.05, 0.08, p + Vector3(0, 1.75, 0), m.dark_metal)


func _bus_shelter() -> void:
	var p := SHELTER
	var roof := B.box(geo, Vector3(4.6, 0.1, 1.6), p + Vector3(0, 2.45, 0), m.frame, false)
	roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for x in [-2.2, 2.2]:
		B.box(geo, Vector3(0.08, 2.45, 0.08), p + Vector3(x, 1.22, -0.7), m.dark_metal, false)
		B.box(geo, Vector3(0.08, 2.45, 0.08), p + Vector3(x, 1.22, 0.7), m.dark_metal, false)
	B.box(geo, Vector3(4.4, 2.0, 0.02), p + Vector3(0, 1.2, -0.72), m.glass, true)
	B.bench(geo, p + Vector3(-0.3, 0, -0.35), 0.0, 0.85, true)
	B.text(geo, "ARBOR ST  ·  WESTBOUND", Vector3(p.x - 1.0, 2.32, p.z + 0.82), 0.09, 0.0, Color(0.8, 0.8, 0.8), Hud.font_bold, 0.0, true)
	# The advert panel at the west end, facing the way Nora comes.
	var panel := B.box(geo, Vector3(0.22, 2.0, 1.3), p + Vector3(-2.45, 1.25, 0), m.frame, true)
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	shelter_screen = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.15, 1.8)
	shelter_screen.mesh = q
	geo.add_child(shelter_screen)
	shelter_screen.position = p + Vector3(-2.565, 1.25, 0)
	shelter_screen.rotation.y = -PI * 0.5
	ad_tex = _render_ad()
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0)
	sm.emission_enabled = true
	sm.emission_texture = ad_tex
	sm.emission_energy_multiplier = 1.4
	sm.roughness = 0.15
	shelter_screen.material_override = sm
	var glow := B.omni(geo, p + Vector3(-3.0, 1.3, 0), Color(0.85, 0.65, 0.9), 0.7, 4.0)
	glow.name = "AdGlow"


func set_ad_image(tex: Texture2D) -> void:
	(shelter_screen.material_override as StandardMaterial3D).emission_texture = tex


## The perfume advert on the bus shelter: "VEIL. Be seen."
func _render_ad() -> Texture2D:
	return B.render_once(self, Vector2i(460, 720), func(vp: SubViewport):
		var root := Control.new()
		root.size = Vector2(460, 720)
		vp.add_child(root)
		var bg := ColorRect.new()
		bg.color = Color(0.08, 0.04, 0.06)
		bg.size = root.size
		root.add_child(bg)
		var glow := ColorRect.new()
		glow.color = Color(0.55, 0.12, 0.25, 0.55)
		glow.position = Vector2(60, 140)
		glow.size = Vector2(340, 340)
		root.add_child(glow)
		var bottle := ColorRect.new()
		bottle.color = Color(0.9, 0.75, 0.6, 0.9)
		bottle.position = Vector2(185, 240)
		bottle.size = Vector2(90, 150)
		root.add_child(bottle)
		var cap := ColorRect.new()
		cap.color = Color(0.1, 0.08, 0.08)
		cap.position = Vector2(205, 205)
		cap.size = Vector2(50, 38)
		root.add_child(cap)
		for t in [["VEIL", 96, Hud.font_light, 520.0], ["Eau de Parfum", 30, Hud.font_regular, 625.0], ["Be seen.", 34, Hud.font_bold, 60.0]]:
			var l := Label.new()
			l.text = t[0]
			l.add_theme_font_override("font", t[2])
			l.add_theme_font_size_override("font_size", t[1])
			l.add_theme_color_override("font_color", Color(0.95, 0.88, 0.85))
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.size = Vector2(460, 120)
			l.position = Vector2(0, t[3])
			root.add_child(l))


func _store() -> void:
	# Halden Mart 24: the only bright place on the street (the chapter's safe room).
	var x0 := STORE_X0 + 0.3
	var x1 := STORE_X1 - 0.3
	var cx := (x0 + x1) * 0.5
	var zb := -11.7
	B.slab(geo, x0, zb, x1, -0.2, 0.0, 0.2, m.tiles, "hard")
	B.slab(geo, x0, zb, x1, -0.2, 3.0, 0.2, B.shader_mat("res://shaders/ceiling_tiles.gdshader", {
		"speckle": load("res://assets/textures/ceiling_interior/ceiling_interior_albedo.jpg"),
		"speckle_normal": load("res://assets/textures/ceiling_interior/ceiling_interior_normal.jpg")}), "hard", false)
	B.box(geo, Vector3(0.3, 3.0, 12.0), Vector3(x0 - 0.15, 1.5, -6.0), m.store_wall, true)
	B.box(geo, Vector3(0.3, 3.0, 12.0), Vector3(x1 + 0.15, 1.5, -6.0), m.store_wall, true)
	# Back wall with the stockroom door.
	B.wall(geo, Vector2(x0, zb), Vector2(x1, zb), 0.0, 3.0, 0.25, m.store_wall, [[STOCK_DOOR.x - x0 + 0.45, 0.95, 0.0, 2.1]])
	stock_door = Door.create(geo, Vector3(STOCK_DOOR.x, 0, zb + 0.02), 0.9, 2.1, B.color(Color(0.55, 0.57, 0.6), 0.5, 0.2), 0.0, m.dark_metal)
	B.text(geo, "STAFF ONLY", Vector3(STOCK_DOOR.x + 0.45, 1.75, zb + 0.18), 0.07, 0.0, Color(0.6, 0.1, 0.08), Hud.font_bold)
	# Front: glass from the door to the east end, with a frame.
	var fz := 0.0
	B.box(geo, Vector3(x1 - x0, 0.35, 0.3), Vector3(cx, 2.85, fz - 0.1), m.frame, false)
	var door_w := 2.0
	var dx0 := STORE_DOOR_X - door_w * 0.5
	var dx1 := STORE_DOOR_X + door_w * 0.5
	# The base rail under the windows, either side of the doorway. (One rail ran across the doorway
	# too, a 40 cm kerb she walked straight through.) A flat threshold fills the gap between the
	# shop floor and the pavement, which was open to nothing.
	B.box(geo, Vector3(dx0 - x0, 0.4, 0.3), Vector3((x0 + dx0) * 0.5, 0.2, fz - 0.1), m.frame, false)
	B.box(geo, Vector3(x1 - dx1, 0.4, 0.3), Vector3((dx1 + x1) * 0.5, 0.2, fz - 0.1), m.frame, false)
	B.box(geo, Vector3(door_w, 0.2, 0.22), Vector3(STORE_DOOR_X, -0.095, fz - 0.1), m.frame, true)
	B.box(geo, Vector3(dx0 - x0, 2.3, 0.03), Vector3((x0 + dx0) * 0.5, 1.55, fz - 0.1), m.glass, false)
	B.blocker(geo, Vector3(dx0 - x0, 3.0, 0.3), Vector3((x0 + dx0) * 0.5, 1.5, fz - 0.1))
	B.box(geo, Vector3(x1 - dx1, 2.3, 0.03), Vector3((dx1 + x1) * 0.5, 1.55, fz - 0.1), m.glass, false)
	B.blocker(geo, Vector3(x1 - dx1, 3.0, 0.3), Vector3((dx1 + x1) * 0.5, 1.5, fz - 0.1))
	for x in [x0, dx0, dx1, x1, (dx1 + x1) * 0.5]:
		B.box(geo, Vector3(0.1, 3.0, 0.32), Vector3(x, 1.5, fz - 0.1), m.frame, false)
	B.box(geo, Vector3(door_w, 0.3, 0.32), Vector3(STORE_DOOR_X, 2.55, fz - 0.1), m.frame, false)
	# Sign: red and white, lit.
	B.box(geo, Vector3(x1 - x0, 0.75, 0.3), Vector3(cx, 3.42, 0.05), B.emissive(Color(0.85, 0.08, 0.06), 1.4), false)
	B.text(geo, "Halden Mart 24", Vector3(cx, 3.42, 0.22), 0.5, 0.0, Color(1, 1, 1), Hud.font_bold, 0.0, true)
	B.text(geo, "OPEN", Vector3(x1 - 1.2, 2.2, -0.06), 0.22, 0.0, Color(1.0, 0.25, 0.2), Hud.font_bold, 0.0, true)
	# The sign and the bright windows smear red and white across the wet road.
	streak(Vector3(cx - 4.0, -ROAD_DROP + 0.012, ROAD_N + 0.3), Color(1.0, 0.25, 0.2), 0.22, 10.0, 1.4)
	streak(Vector3(cx + 4.0, -ROAD_DROP + 0.012, ROAD_N + 0.3), Color(1.0, 0.25, 0.2), 0.22, 10.0, 1.4)
	streak(Vector3(cx, -ROAD_DROP + 0.012, ROAD_N + 0.3), Color(0.85, 0.92, 1.0), 0.16, 8.0, 2.2)
	store_door = Interactable.create(geo, Vector3(door_w, 2.4, 0.4), Vector3(STORE_DOOR_X, 1.2, 0.1), "")
	store_door.enabled = false
	# Lights: cold fluorescent panels.
	var panel_m := B.emissive(Color(0.92, 0.97, 1.0), 1.6)
	for z in [-2.5, -6.0, -9.5]:
		for x in [cx - 4.5, cx, cx + 4.5]:
			B.box(geo, Vector3(1.2, 0.04, 0.6), Vector3(x, 2.88, z), panel_m, false)
		# The middle row shadows the shelves; the back row is shadowed too, or it lit the stockroom
		# through the wall and washed out its dying tube.
		var l := B.omni(geo, Vector3(cx, 2.7, z), Color(0.92, 0.97, 1.0), 1.5, 9.0, z != -2.5)
		store_lights.append(l)
	store_window_light = B.omni(geo, Vector3(cx, 2.0, 1.2), Color(0.9, 0.95, 1.0), 2.0, 6.0)
	# Shelves with products, fridges, the counter and Mrs. Okafor.
	for i in 3:
		_shelf_run(Vector3(127.0 + i * 2.6, 0, -6.0), 6.0)
	for i in 4:
		var fx := x0 + 4.0 + i * 1.9
		B.box(geo, Vector3(1.8, 2.2, 0.75), Vector3(fx, 1.1, zb + 0.5), B.color(Color(0.85, 0.86, 0.88), 0.4, 0.3), true)
		B.box(geo, Vector3(1.6, 1.8, 0.03), Vector3(fx, 1.15, zb + 0.89), B.emissive(Color(0.75, 0.9, 1.0), 0.9), false)
		for r in 4:
			for k in 6:
				var bt := B.box(geo, Vector3(0.12, 0.28, 0.12), Vector3(fx - 0.62 + k * 0.25, 0.45 + r * 0.42, zb + 0.78), m.product, false)
				_stock(bt)
	Audio.loop_at("fridge", "hum_vending", Vector3(cx, 1.0, zb + 1.0), -5.0, 10.0)
	# Counter by the window, facing the door.
	B.box(geo, Vector3(1.0, 1.0, 3.2), COUNTER + Vector3(0.6, 0.5, 0.0), B.color(Color(0.75, 0.15, 0.12), 0.5), true)
	B.box(geo, Vector3(1.15, 0.05, 3.35), COUNTER + Vector3(0.6, 1.02, 0.0), B.color(Color(0.85, 0.85, 0.82), 0.3), false)
	B.prop(geo, "CashRegister_01", COUNTER + Vector3(0.6, 1.04, 0.6), -90.0, 1.0, false)
	B.box(geo, Vector3(0.3, 1.6, 2.4), Vector3(x0 + 0.2, 1.4, COUNTER.z), B.color(Color(0.2, 0.2, 0.22), 0.6), false) # cigarettes
	for r in 5:
		for k in 8:
			B.box(geo, Vector3(0.05, 0.1, 0.22), Vector3(x0 + 0.38, 0.78 + r * 0.28, COUNTER.z - 0.95 + k * 0.27), B.color(Color.from_hsv(rng.randf_range(0.0, 0.15), 0.4, 0.8), 0.5), false)
	okafor = Npc.make(geo, COUNTER + Vector3(-0.35, 0, 0.0), "clerk")
	okafor.face(Vector3(STORE_DOOR_X, 0, 0))
	okafor.play("Idle_Talking")
	# A radio behind the counter, playing jingles.
	Audio.loop_at("store_radio", "muzak", COUNTER + Vector3(-0.4, 1.4, 1.4), -16.0, 12.0)
	# Stockroom: boxes, a mop bucket, one buzzing tube.
	var sz0 := -18.0
	B.slab(geo, x0, sz0, x1, zb, 0.0, 0.2, B.mat("concrete_floor_worn_001", 0.4, Color(0.62, 0.62, 0.63), 0.7), "hard")
	B.slab(geo, x0, sz0, x1, zb, 3.0, 0.2, m.concrete, "hard", false)
	B.box(geo, Vector3(0.3, 3.0, 6.3), Vector3(x0 - 0.15, 1.5, (sz0 + zb) * 0.5), m.concrete, true)
	B.box(geo, Vector3(0.3, 3.0, 6.3), Vector3(x1 + 0.15, 1.5, (sz0 + zb) * 0.5), m.concrete, true)
	B.wall(geo, Vector2(x0, sz0), Vector2(x1, sz0), 0.0, 3.0, 0.25, m.concrete, [[BACK_DOOR.x - x0, 1.0, 0.0, 2.2]])
	back_door = Door.create(geo, Vector3(BACK_DOOR.x + 0.5, 0, sz0 - 0.02), 1.0, 2.2, B.color(Color(0.25, 0.3, 0.28), 0.5, 0.4), 180.0, m.dark_metal)
	B.text(geo, "FIRE EXIT", Vector3(BACK_DOOR.x, 2.4, sz0 + 0.15), 0.1, 0.0, Color(0.1, 0.7, 0.3), Hud.font_bold, 0.0, true)
	# Steel racking along the walls, stocked with cases of product; the diagonal from the staff
	# door to the fire exit stays clear.
	_rack(Vector3(x0 + 3.3, 0, zb - 0.35), 5.6, 0.0)
	_rack(Vector3(x0 + 3.3, 0, sz0 + 0.35), 5.6, 180.0)
	_rack(Vector3(x1 - 0.35, 0, -16.2), 3.4, 90.0)
	# A delivery pallet left half unpacked: shrink-wrapped cases on slats, one stack opened.
	var pal := Vector3(x0 + 4.0, 0, (sz0 + zb) * 0.5)
	var slat := B.mat("plywood", 0.8, Color(0.75, 0.62, 0.45), 1.0)
	for k in 5:
		B.box(geo, Vector3(1.2, 0.025, 0.1), pal + Vector3(0, 0.135, -0.45 + k * 0.225), slat, false)
	for k in 3:
		B.box(geo, Vector3(1.2, 0.1, 0.1), pal + Vector3(0, 0.07, -0.45 + k * 0.45), slat, false)
	B.blocker(geo, Vector3(1.25, 1.2, 1.05), pal + Vector3(0, 0.6, 0))
	for lx in 3:
		for lz in 2:
			for ly in (3 if lx < 2 else 1):
				B.prop(geo, "cardboard_box_01", pal + Vector3(-0.38 + lx * 0.38, 0.16 + ly * 0.33, -0.25 + lz * 0.5), (lx + lz) * 7.0, 1.55, false)
	B.prop(geo, "hand_truck", pal + Vector3(1.2, 0, 0.7), 60.0, 1.0, true)
	for i in 4:
		var bp := Vector3(x0 + 7.2 + rng.randf_range(-0.4, 0.4), 0, sz0 + 1.2 + i * 1.1)
		for k in rng.randi_range(1, 3):
			B.prop(geo, "cardboard_box_01", bp + Vector3(0, k * 0.33, 0), rng.randf_range(0, 360), 1.6, k == 0)
	# Cleaning corner by the fire exit: mop bucket, broom, bottles, the wet-floor sign out.
	var cc := Vector3(BACK_DOOR.x + 3.4, 0, sz0 + 0.5)
	var bucket := B.color(Color(0.85, 0.65, 0.05), 0.55)
	B.cylinder(geo, 0.2, 0.32, cc + Vector3(0, 0.2, 0), bucket, true, 20)
	B.cylinder(geo, 0.18, 0.02, cc + Vector3(0, 0.33, 0), B.color(Color(0.25, 0.3, 0.3), 0.15), false, 20)
	var mop := B.cylinder(geo, 0.012, 1.4, cc + Vector3(0.05, 0.9, 0.05), B.color(Color(0.6, 0.6, 0.62), 0.3, 0.8), false, 8)
	mop.rotation_degrees.z = 12.0
	OfficeDressing.sit(B.prop(geo, "wooden_broom", cc + Vector3(0.6, 0, -0.1), 10.0, 1.0, false), cc.y)
	B.prop(geo, "bleach_bottle", cc + Vector3(-0.45, 0, 0.0), 30.0, 1.0, false)
	B.prop(geo, "multi_cleaner_bottle", cc + Vector3(-0.6, 0, 0.15), -20.0, 1.0, false)
	B.prop(geo, "dustpan", cc + Vector3(0.9, 0, 0.1), 80.0, 1.0, false)
	B.prop(geo, "WetFloorSign_01", cc + Vector3(0.9, 0, 0.9), 30.0, 1.0, true)
	B.prop(geo, "plastic_crate_01", Vector3(x1 - 0.8, 0, zb - 0.6), 0.0, 1.6, true)
	B.prop(geo, "plastic_crate_02", Vector3(x1 - 0.8, 0.4, zb - 0.6), 15.0, 1.6, false)
	# Notices, a clipboard on a nail, the staff rota.
	var note_m := B.color(Color(0.92, 0.92, 0.88), 0.85)
	B.box(geo, Vector3(0.3, 0.42, 0.01), Vector3(STOCK_DOOR.x - 1.4, 1.5, zb - 0.13), note_m, false)
	B.text(geo, "EMPLOYEES\nMUST WASH\nHANDS", Vector3(STOCK_DOOR.x - 1.4, 1.55, zb - 0.136), 0.035, 180.0, Color(0.1, 0.2, 0.5), Hud.font_bold)
	B.box(geo, Vector3(0.22, 0.3, 0.01), Vector3(BACK_DOOR.x - 1.3, 1.6, sz0 + 0.13), note_m, false)
	B.text(geo, "NO SMOKING", Vector3(BACK_DOOR.x - 1.3, 1.65, sz0 + 0.136), 0.03, 0.0, Color(0.6, 0.08, 0.06), Hud.font_bold)
	B.prop(geo, "clipboard", Vector3(x1 - 0.21, 1.45, -13.4), -90.0, 1.0, false)
	# Damp: tide marks down the concrete and a dark wet patch spreading from under the racking.
	B.decal(geo, "leak_013a_grime", Vector3(x0 + 2.0, 1.6, sz0 + 0.12), Vector3(1.6, 0.4, 3.0), Vector3.BACK, Color(1, 1, 1, 0.8))
	B.decal(geo, "leak_017a_grime", Vector3(x1 - 0.12, 1.8, -13.0), Vector3(1.4, 0.4, 2.6), Vector3.LEFT, Color(1, 1, 1, 0.7))
	B.decal(geo, "leak_012a_grime", Vector3(x0 + 5.5, 0.0, zb - 1.0), Vector3(2.4, 0.4, 1.8), Vector3.UP, Color(0.6, 0.6, 0.6, 0.6), 0.6)
	# Two fluorescent fittings: one steady, one dying in the corner.
	stock_light = B.omni(geo, Vector3(cx + 2.0, 2.6, (sz0 + zb) * 0.5), Color(0.95, 1.0, 0.92), 1.4, 7.5, true)
	B.prop(geo, "mounted_fluorescent_lights", Vector3(cx + 2.0, 3.0, (sz0 + zb) * 0.5), 90.0, 1.0, false)
	B.box(geo, Vector3(1.2, 0.03, 0.08), Vector3(cx + 2.0, 2.9, (sz0 + zb) * 0.5), B.emissive(Color(0.95, 1.0, 0.92), 2.0), false)
	var dying := B.omni(geo, Vector3(x0 + 3.5, 2.6, (sz0 + zb) * 0.5), Color(0.9, 1.0, 0.95), 0.9, 6.0, true)
	dying.name = "DyingTube"
	B.prop(geo, "mounted_fluorescent_lights", Vector3(x0 + 3.5, 3.0, (sz0 + zb) * 0.5), 90.0, 1.0, false)
	var tube := B.box(geo, Vector3(1.2, 0.03, 0.08), Vector3(x0 + 3.5, 2.9, (sz0 + zb) * 0.5), B.emissive(Color(0.9, 1.0, 0.95), 1.6), false)
	_flicker(dying, tube)


## A failing fluorescent tube: long steady stretches, then a stutter of blinks.
func _flicker(l: OmniLight3D, tube: MeshInstance3D) -> void:
	var e := l.light_energy
	var tw := create_tween().set_loops()
	tw.tween_interval(2.6)
	for k in [0.0, 1.0, 0.0, 0.6, 0.0, 1.0, 0.15, 1.0]:
		tw.tween_callback(func():
			# Photosensitivity mode: a faint dip instead of the tube cutting out.
			var kk: float = lerpf(1.0, k, 0.25) if Game.settings.photosensitive else k
			l.light_energy = e * kk
			tube.visible = kk > 0.1)
		tw.tween_interval(0.05 + 0.04 * k)
	tw.tween_interval(4.1)


## A run of steel racking against a wall: four galvanised shelves of cased stock. `rot_y` 0
## puts its back to +Z.
func _rack(p: Vector3, length: float, rot_y: float) -> void:
	var root := Node3D.new()
	geo.add_child(root)
	root.position = p
	root.rotation_degrees.y = rot_y
	var post := B.color(Color(0.12, 0.25, 0.55), 0.45, 0.4)
	var shelf := B.mat("metal_plate", 0.8, Color(0.75, 0.76, 0.78), 0.7)
	var n := int(ceil(length / 1.4))
	for i in n + 1:
		var x := -length * 0.5 + i * (length / n)
		for dz in [-0.22, 0.22]:
			B.box(root, Vector3(0.05, 2.1, 0.05), Vector3(x, 1.05, dz), post, false)
	for r in 4:
		var y := 0.12 + r * 0.6
		B.box(root, Vector3(length, 0.03, 0.5), Vector3(0, y, 0), shelf, false)
		B.box(root, Vector3(length, 0.07, 0.03), Vector3(0, y - 0.03, -0.25), B.color(Color(0.9, 0.45, 0.05), 0.5), false)
		var x := -length * 0.5 + 0.08
		while x < length * 0.5 - 0.3:
			if rng.randf() < 0.15:
				x += rng.randf_range(0.2, 0.5) # a gap where stock has gone out
				continue
			var w := rng.randf_range(0.28, 0.5)
			var h := rng.randf_range(0.22, 0.42)
			var bx := B.box(root, Vector3(w, h, 0.4), Vector3(x + w * 0.5, y + 0.015 + h * 0.5, 0.02), m.product, false)
			_stock(bx)
			x += w + 0.03
	B.blocker(root, Vector3(length, 2.1, 0.55), Vector3(0, 1.05, 0))


## Packaging colours: a few brand-like hues, never candy-bright.
const STOCK_COLOURS := [Color(0.62, 0.1, 0.08), Color(0.75, 0.55, 0.1), Color(0.1, 0.2, 0.45), Color(0.85, 0.83, 0.78),
	Color(0.08, 0.08, 0.09), Color(0.15, 0.35, 0.18), Color(0.45, 0.12, 0.3), Color(0.9, 0.42, 0.1), Color(0.2, 0.45, 0.6)]


func _stock(box: MeshInstance3D) -> void:
	var c: Color = STOCK_COLOURS[rng.randi() % STOCK_COLOURS.size()]
	c = c.darkened(rng.randf_range(0.0, 0.25))
	box.set_instance_shader_parameter("tint", c)
	box.set_instance_shader_parameter("variant", float(rng.randi() % 7))
	box.set_instance_shader_parameter("box_size", (box.mesh as BoxMesh).size)
	box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _shelf_run(p: Vector3, length: float) -> void:
	var metal := B.color(Color(0.8, 0.8, 0.82), 0.4, 0.5)
	B.box(geo, Vector3(0.7, 1.6, length), p + Vector3(0, 0.8, 0), B.color(Color(0.92, 0.92, 0.92), 0.6), true)
	for side in [-1.0, 1.0]:
		for r in 4:
			B.box(geo, Vector3(0.3, 0.02, length), p + Vector3(side * 0.42, 0.25 + r * 0.4, 0), metal, false)
			var z := -length * 0.5 + 0.15
			while z < length * 0.5 - 0.1:
				var h := rng.randf_range(0.14, 0.3)
				var wdt := rng.randf_range(0.1, 0.22)
				var bx := B.box(geo, Vector3(0.22, h, wdt), p + Vector3(side * 0.42, 0.26 + r * 0.4 + h * 0.5, z + wdt * 0.5), m.product, false)
				_stock(bx)
				z += wdt + 0.02


# ---------------------------------------------------------------- behind the street

func _alley() -> void:
	# The shortcut: 3 m wide between buildings, then east to the loading bay. Barely lit.
	var floor_m := B.wet("asphalt_02", 0.3, Color(0.4, 0.4, 0.42), 0.4, 3.0)
	B.slab(geo, ALLEY_X0, ALLEY_TURN_Z - 3.0, ALLEY_X1, 0.0, 0.0, 0.2, floor_m, "wet")
	B.slab(geo, ALLEY_X1, ALLEY_TURN_Z - 3.0, 100.0, ALLEY_TURN_Z, 0.0, 0.2, floor_m, "wet")
	# Walls: the two buildings' sides go back 18 m, then yard walls.
	B.box(geo, Vector3(0.3, 4.0, 12.0), Vector3(ALLEY_X0 - 0.15, 2.0, -24.0), m.brick, true)
	B.box(geo, Vector3(0.3, 4.0, 12.0), Vector3(ALLEY_X1 + 0.15, 2.0, -24.0), m.brick, true)
	B.box(geo, Vector3(18.6, 4.0, 0.3), Vector3(ALLEY_X0 + 9.3 - 0.15, 2.0, ALLEY_TURN_Z - 3.15), m.brick, true)
	B.box(geo, Vector3(15.0, 4.0, 0.3), Vector3(ALLEY_X1 + 7.5, 2.0, ALLEY_TURN_Z + 0.15), m.brick, true)
	# Sign at the mouth, as Jess warned.
	var sp := Vector3(ALLEY_X0 - 0.8, 2.0, 0.06)
	B.box(geo, Vector3(1.3, 0.42, 0.03), sp, m.white_paint, false)
	B.text(geo, "HALDEN ST STATION  →\nshortcut", sp + Vector3(0, 0, 0.02), 0.085, 0.0, Color(0.1, 0.15, 0.4), Hud.font_bold)
	# Clutter: bins, bags, aircon units, a fire escape, a single bulb halfway.
	B.prop(geo, "metal_trash_can", Vector3(ALLEY_X0 + 0.55, 0, -6.0), 90.0, 0.9, true, "!rust")
	B.prop(geo, "trashbag", Vector3(ALLEY_X1 - 0.5, 0, -4.0), 20.0, 1.2, false)
	B.prop(geo, "trashbag", Vector3(ALLEY_X1 - 0.4, 0, -4.6), 80.0, 1.0, false)
	B.prop(geo, "exterior_aircon_unit", Vector3(ALLEY_X0 + 0.25, 2.6, -9.0), 90.0, 1.0, false, "rusted")
	B.prop(geo, "exterior_aircon_unit", Vector3(ALLEY_X1 - 0.25, 3.2, -14.0), -90.0, 1.0, false, "!rusted")
	B.prop(geo, "modular_fire_escape", Vector3(ALLEY_X1 - 0.75, 6.0, -11.0), -90.0, 1.0, false)
	B.prop(geo, "metal_trash_can", Vector3(ALLEY_X1 - 0.55, 0, -12.0), -90.0, 0.9, true, "!rust")
	bin_lid = B.box(geo, Vector3(0.9, 0.04, 0.55), Vector3(ALLEY_X1 - 0.55, 0.93, -12.0), B.color(Color(0.18, 0.2, 0.19), 0.5, 0.6), false)
	OfficeDressing.sit(B.prop(geo, "old_tyre", Vector3(ALLEY_X0 + 0.5, 0, -20.0), 0.0, 1.0, false), 0.0)
	B.prop(geo, "plastic_crate_02", Vector3(ALLEY_X0 + 0.5, 0, -21.0), 30.0, 1.0, false)
	# A bare bulb on a bracket off the west wall (the fitting hangs from the bracket's underside).
	B.box(geo, Vector3(1.56, 0.04, 0.04), Vector3(ALLEY_X0 + 0.78, 3.22, -16.0), m.dark_metal, false)
	B.box(geo, Vector3(0.02, 0.16, 0.12), Vector3(ALLEY_X0 + 0.01, 3.22, -16.0), m.dark_metal, false)
	B.prop(geo, "pull_chain_light_socket", Vector3(ALLEY_X0 + 1.5, 3.2, -16.0), 0.0, 1.0, false)
	B.omni(geo, Vector3(ALLEY_X0 + 1.5, 2.95, -16.0), Color(1.0, 0.75, 0.45), 0.5, 4.5, true)
	B.cylinder(geo, 0.03, 0.06, Vector3(ALLEY_X0 + 1.5, 3.0, -16.0), B.emissive(Color(1.0, 0.75, 0.45), 3.0))
	rat = B.prop(geo, "street_rat", Vector3(ALLEY_X0 + 0.4, 0.0, -18.0), 0.0, 2.2, false)
	rat.visible = false
	# The far end opens into the loading bay, with a security light.
	# On the passage's north wall (face at ALLEY_TURN_Z), lamp head into the passage.
	B.prop(geo, "security_light", Vector3(98.6, 3.4, ALLEY_TURN_Z - 0.035), 180.0, 1.0, false)


func _loading_bay() -> void:
	# x 100..160, z -44..-18: concrete, a truck, dumpsters, pallets; factory buildings on the north.
	B.slab(geo, 100.0, -44.0, FENCE_X, -18.0, 0.0, 0.2, m.bay_floor, "wet")
	# West wall with the alley opening.
	B.box(geo, Vector3(0.4, 5.0, 14.0), Vector3(99.8, 2.5, -40.0), m.concrete, true)
	B.box(geo, Vector3(0.4, 5.0, 9.0), Vector3(99.8, 2.5, -22.5), m.concrete, true)
	B.box(geo, Vector3(0.4, 5.0, 3.0), Vector3(99.8, 2.5, -28.5), m.concrete, true)
	# North: warehouses (factory kit), lot included, fronts at z = -44 facing south.
	_factory_row(Vector3(100.0, 0, -44.0), 29)
	# Truck: he waits behind it.
	truck = Node3D.new()
	geo.add_child(truck)
	truck.position = TRUCK
	var cargo_m := B.mat("painted_metal_shutter", 0.5, Color(0.8, 0.8, 0.78))
	B.box(truck, Vector3(6.0, 2.8, 2.4), Vector3(-0.8, 1.9, 0), cargo_m, true)
	B.text(truck, "FRESHWAY DISTRIBUTION", Vector3(-0.8, 2.3, 1.21), 0.22, 0.0, Color(0.1, 0.35, 0.2), Hud.font_bold)
	B.box(truck, Vector3(1.9, 2.0, 2.3), Vector3(3.1, 1.5, 0), B.color(Color(0.2, 0.32, 0.25), 0.35, 0.4), true)
	B.box(truck, Vector3(0.05, 0.8, 2.0), Vector3(4.06, 1.9, 0), B.color(Color(0.02, 0.02, 0.03), 0.05), false)
	for x in [-3.0, -1.6, 2.9]:
		for z in [-1.1, 1.1]:
			var wh := B.cylinder(truck, 0.48, 0.3, Vector3(x, 0.48, z), B.color(Color(0.03, 0.03, 0.03), 0.8))
			wh.rotation.x = PI * 0.5
	B.box(truck, Vector3(6.8, 0.25, 1.7), Vector3(0, 0.55, 0), m.dark_metal, false)
	# Dumpsters, pallets, crates, a hand truck.
	for dp in [Vector3(108.0, 0, -42.5), Vector3(113.0, 0, -42.5), Vector3(146.0, 0, -19.4)]:
		_dumpster(dp)
	for i in 6:
		var p := Vector3(rng.randf_range(103, 156), 0, rng.randf_range(-42, -33))
		for k in rng.randi_range(1, 4):
			B.prop(geo, "wooden_crate_01", p + Vector3(0, k * 0.35, 0), rng.randf_range(-8, 8), 1.6, k == 1)
	B.prop(geo, "hand_truck", BACK_DOOR + Vector3(2.4, 0, -0.6), 160.0, 1.0, true)
	B.prop(geo, "plastic_crate_01", BACK_DOOR + Vector3(-2.0, 0, -0.5), 0.0, 1.6, true)
	B.prop(geo, "plastic_crate_01", BACK_DOOR + Vector3(-2.0, 0.42, -0.5), 20.0, 1.6, false)
	B.prop(geo, "barrel_03", Vector3(151.0, 0, -42.8), 0.0, 1.0, true)
	B.prop(geo, "barrel_03", Vector3(152.0, 0, -42.6), 0.0, 1.0, true)
	# Lights: a bulb over the store's back door, cold security lights on the warehouses.
	B.prop(geo, "pull_chain_light_socket", BACK_DOOR + Vector3(0, 2.75, -0.35), 0.0, 1.0, false)
	B.omni(geo, BACK_DOOR + Vector3(0, 2.5, -0.6), Color(1.0, 0.78, 0.5), 0.9, 7.0, true)
	for x in [112.0, 136.0, 152.0]:
		# Mounted on the warehouse wall, the lamp head out over the bay (the model's plate is its back).
		B.prop(geo, "security_light", Vector3(x, 4.2, -43.965), 0.0, 1.0, false)   # warehouse fronts are at z = -44
		var l := B.spot(geo, Vector3(x, 3.9, -43.6), Color(0.8, 0.88, 1.0), 6.0, 14.0, 60.0, x == 136.0)
		l.rotation_degrees = Vector3(-55, 180, 0)   # down and out into the bay
	# Corrugated canopy on the store's back wall: rain drums on it.
	B.box(geo, Vector3(5.0, 0.06, 1.8), BACK_DOOR + Vector3(0, 3.1, -0.9), m.corrugated, false)
	Audio.loop_at("roof_rain", "rain_roof", BACK_DOOR + Vector3(0, 3.0, -1.0), -5.0, 14.0)


func _dumpster(p: Vector3) -> void:
	var g := B.color(Color(0.12, 0.25, 0.18), 0.6, 0.5)
	B.box(geo, Vector3(1.9, 1.2, 1.1), p + Vector3(0, 0.6, 0), g, true)
	var lid := B.box(geo, Vector3(1.95, 0.06, 1.15), p + Vector3(0, 1.24, -0.05), B.color(Color(0.05, 0.06, 0.06), 0.5, 0.3), false)
	lid.rotation.x = -0.08


func _factory_row(o: Vector3, cols: int) -> void:
	var b := Node3D.new()
	geo.add_child(b)
	b.position = o
	B.box(b, Vector3(cols * 3.0, 9.0, 14.0), Vector3(cols * 1.5, 4.5, -0.6 - 7.0), m.concrete, true)
	var c := 0
	var k := 0
	while c < cols:
		var choice := k % 5
		var ground := "wall_standard_standard_01"
		var door := ""
		var width := 1
		if choice == 1 and c + 2 <= cols:
			ground = "wall_door_garage_centered_01"
			door = "door_garage_centered_01"
			width = 2
		elif choice == 3:
			ground = "wall_door_recessed_small_01"
			door = "door_recessed_small_01"
		var a := B.piece_aabb(FACTORY, ground)
		var ref := Vector3(a.position.x, a.position.y, 0.0)
		B.piece(b, FACTORY, ground, ref, Vector3(c * 3.0, 0, 0))
		if door != "":
			B.piece(b, FACTORY, door, ref, Vector3(c * 3.0, 0, 0))
		for w in width:
			var up := "wall_window_centered_large_01" if (c + w) % 2 == 0 else "wall_window_centered_medium_01"
			var ua := B.piece_aabb(FACTORY, up)
			var uref := Vector3(ua.position.x, ua.position.y, 0.0)
			B.piece(b, FACTORY, up, uref, Vector3((c + w) * 3.0, 3.0, 0))
			var win := up.substr(5)
			B.piece(b, FACTORY, win, uref, Vector3((c + w) * 3.0, 3.0, 0))
			var cr := B.piece_aabb(FACTORY, "crown_standard_standard_01")
			B.piece(b, FACTORY, "crown_standard_standard_01", Vector3(cr.position.x, cr.position.y, 0.0), Vector3((c + w) * 3.0, 6.0, 0))
		c += width
		k += 1
	B.blocker(b, Vector3(cols * 3.0, 6.0, 0.6), Vector3(cols * 1.5, 3.0, -0.3))


func _lot_and_passage() -> void:
	# The fenced lot (x 160..185): gate chained shut, a gap low in the fence near the north end.
	B.slab(geo, FENCE_X, -44.0, HALDEN_X, -20.0, 0.0, 0.2, B.wet("asphalt_02", 0.25, Color(0.45, 0.45, 0.47), 0.4, 4.0), "wet")
	_fence_line(Vector3(FENCE_X, 0, -43.8), Vector3(FENCE_X, 0, GAP_Z - 0.7))
	_fence_line(Vector3(FENCE_X, 0, GAP_Z + 0.7), Vector3(FENCE_X, 0, GATE_Z - 1.0))
	_fence_line(Vector3(FENCE_X, 0, GATE_Z + 1.0), Vector3(FENCE_X, 0, -18.2))
	# The gap: the mesh is peeled up from the bottom; only crouching gets you through.
	var peel := B.box(geo, Vector3(0.02, 1.2, 1.4), Vector3(FENCE_X, 1.8, GAP_Z), _chainlink_mat(), false)
	peel.rotation.z = 0.25
	B.blocker(geo, Vector3(0.4, 2.0, 1.4), Vector3(FENCE_X, 2.3, GAP_Z))
	fence_gap = Interactable.create(geo, Vector3(0.6, 1.1, 1.4), Vector3(FENCE_X, 0.55, GAP_Z), "Squeeze through")
	fence_gap.enabled = false
	# The gate, chained.
	var gate := B.prop(geo, "large_iron_gate", Vector3(FENCE_X, 0, GATE_Z), 90.0, 0.7, false)
	gate.scale = Vector3(0.7, 0.8, 1.0)
	B.blocker(geo, Vector3(0.3, 2.6, 2.1), Vector3(FENCE_X, 1.3, GATE_Z))
	for i in 5:
		B.box(geo, Vector3(0.06, 0.06, 0.12), Vector3(FENCE_X + 0.08, 1.0 + i * 0.07, GATE_Z + 0.05 * (i % 2)), B.color(Color(0.5, 0.5, 0.52), 0.3, 0.9), false)
	B.box(geo, Vector3(0.1, 0.14, 0.1), Vector3(FENCE_X + 0.12, 0.92, GATE_Z), B.color(Color(0.6, 0.5, 0.2), 0.3, 0.9), false)
	gate_chain = Interactable.create(geo, Vector3(0.4, 2.2, 2.0), Vector3(FENCE_X - 0.2, 1.1, GATE_Z), "Open the gate")
	gate_chain.enabled = false
	# Lot clutter and a burning barrel someone left.
	B.prop(geo, "covered_car", Vector3(168.0, 0, -40.0), 90.0, 1.0, true)
	B.prop(geo, "covered_car", Vector3(176.0, 0, -40.5), 95.0, 1.0, true)
	OfficeDressing.sit(B.prop(geo, "old_tyre", Vector3(163.0, 0, -28.0), 0.0, 1.0, false), 0.0)
	B.prop(geo, "concrete_road_barrier", Vector3(180.0, 0, -30.0), 10.0, 1.0, true)
	B.prop(geo, "barrel_03", Vector3(165.0, 0, -32.0), 0.0, 1.0, true)
	var fire := B.omni(geo, Vector3(165.0, 1.7, -32.0), Color(1.0, 0.5, 0.15), 2.2, 8.0, true)
	fire.set_meta("flicker", true)
	var embers := B.box(geo, Vector3(0.45, 0.06, 0.45), Vector3(165.0, 0.95, -32.0), B.emissive(Color(1.0, 0.32, 0.05), 2.2), false)
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fire_particles(Vector3(165.0, 1.0, -32.0))
	B.prop(geo, "utility_box_01", Vector3(184.4, 0, -21.0), -90.0, 1.0, true)
	# The bike shop passage south to Arbor St: the quick way, until the shutter comes down.
	B.slab(geo, PASSAGE_X0, -20.0, PASSAGE_X1, 0.0, 0.0, 0.2, m.tiles, "hard")
	B.slab(geo, PASSAGE_X0, -20.0, PASSAGE_X1, 0.0, 3.0, 0.2, m.concrete, "hard", false)
	B.box(geo, Vector3(0.3, 3.0, 20.0), Vector3(PASSAGE_X0 - 0.15, 1.5, -10.0), m.store_wall, false)
	B.box(geo, Vector3(0.3, 3.0, 20.0), Vector3(PASSAGE_X1 + 0.15, 1.5, -10.0), m.store_wall, false)
	# On the passage's east wall, readable from inside the passage.
	B.text(geo, "SPOKES CYCLE REPAIR  →", Vector3(PASSAGE_X1 - 0.01, 2.0, -15.0), 0.12, -90.0, Color(0.2, 0.2, 0.25), Hud.font_bold)
	B.omni(geo, Vector3((PASSAGE_X0 + PASSAGE_X1) * 0.5, 2.6, -10.0), Color(0.9, 0.95, 1.0), 0.8, 6.0)
	B.box(geo, Vector3(3.2, 0.4, 0.4), Vector3((PASSAGE_X0 + PASSAGE_X1) * 0.5, 2.85, -19.6), m.dark_metal, false)
	passage_shutter = Node3D.new()
	geo.add_child(passage_shutter)
	passage_shutter.position = Vector3((PASSAGE_X0 + PASSAGE_X1) * 0.5, 2.7, -19.6)
	var slats := B.box(passage_shutter, Vector3(3.0, 2.7, 0.06), Vector3(0, 1.35, 0), m.shutter, false)
	slats.name = "Slats"
	passage_blocker = B.blocker(geo, Vector3(3.0, 3.0, 0.3), Vector3((PASSAGE_X0 + PASSAGE_X1) * 0.5, -10.0, -19.6))
	# The passage's Arbor St end is shuttered for the night anyway: it is the lot end that matters.
	B.box(geo, Vector3(3.0, 2.7, 0.06), Vector3((PASSAGE_X0 + PASSAGE_X1) * 0.5, 1.35, -0.2), m.shutter, true)


## Flames and sparks over the burning barrel.
func _fire_particles(p: Vector3) -> void:
	var f := GPUParticles3D.new()
	f.amount = 60
	f.lifetime = 0.9
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.18
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.1
	pm.gravity = Vector3(0, 0.6, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.75, 0.3, 0.9))
	grad.set_color(1, Color(0.8, 0.15, 0.02, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	f.process_material = pm
	var qm := QuadMesh.new()
	qm.size = Vector2(0.28, 0.4)
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	sm.vertex_color_use_as_albedo = true
	sm.albedo_texture = _soft_dot()
	qm.material = sm
	f.draw_pass_1 = qm
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geo.add_child(f)
	f.position = p


func set_passage_shutter(down: bool) -> void:
	passage_shutter.position.y = 0.0 if down else 2.7
	passage_blocker.position.y = 1.5 if down else -10.0


func _halden_and_scaffold() -> void:
	# Halden St: west pavement x 185..188 under scaffolding, road 188..199, from the lot to Arbor St.
	B.slab(geo, HALDEN_X, -47.0, HALDEN_X + 3.0, 0.0, 0.0, 0.2, m.pave, "wet")
	B.box(geo, Vector3(11.0, 0.2, 47.0), Vector3(193.5, -ROAD_DROP - 0.1, -23.5), m.road, false)
	B.blocker(geo, Vector3(11.0, 0.2, 47.0), Vector3(193.5, -0.1, -23.5), "wet")
	B.box(geo, Vector3(0.18, ROAD_DROP + 0.02, 47.0), Vector3(HALDEN_X + 3.09, -ROAD_DROP * 0.5, -23.5), m.kerb, false)
	_fence_line(Vector3(HALDEN_X, 0, -46.5), Vector3(199.0, 0, -46.5))
	# The lot's south side: back wall of the buildings on Arbor St.
	B.box(geo, Vector3(PASSAGE_X0 - FENCE_X, 4.0, 0.3), Vector3((FENCE_X + PASSAGE_X0) * 0.5, 2.0, -19.85), m.brick, true)
	B.box(geo, Vector3(HALDEN_X - PASSAGE_X1, 4.0, 0.3), Vector3((PASSAGE_X1 + HALDEN_X) * 0.5, 2.0, -19.85), m.brick, true)
	# Scaffolding along x = 185 from z -19 to 0: tubes, a deck at 2.6 m, mesh sheeting above.
	var tube := B.color(Color(0.45, 0.46, 0.48), 0.35, 0.8)
	var z := -19.0
	while z <= 0.01:
		for x in [HALDEN_X + 0.25, HALDEN_X + 2.75]:
			B.cylinder(geo, 0.03, 6.0, Vector3(x, 3.0, z), tube, x > HALDEN_X + 2.0, 8)
		var cross := B.box(geo, Vector3(2.6, 0.06, 0.06), Vector3(HALDEN_X + 1.5, 2.55, z), tube, false)
		cross.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		z += 2.5
	B.box(geo, Vector3(2.9, 0.08, 19.4), Vector3(HALDEN_X + 1.5, 2.65, -9.5), m.planks, false)
	var sheet_m := StandardMaterial3D.new()
	sheet_m.albedo_color = Color(0.15, 0.25, 0.3, 0.8)
	sheet_m.roughness = 0.8
	sheet_m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sheet_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	B.box(geo, Vector3(0.02, 3.2, 19.4), Vector3(HALDEN_X + 2.85, 4.3, -9.5), sheet_m, false)
	# Plywood hoarding on the building side.
	B.box(geo, Vector3(0.04, 2.4, 19.0), Vector3(HALDEN_X + 0.03, 1.2, -9.5), m.plywood, false)
	B.text(geo, "POST NO BILLS", Vector3(HALDEN_X + 0.06, 1.6, -12.0), 0.22, 90.0, Color(0.15, 0.15, 0.15), Hud.font_bold)
	# A stack of planks leaning on the scaffold: knock it down behind you.
	planks = Node3D.new()
	geo.add_child(planks)
	planks.position = PLANKS
	for i in 7:
		var pl := B.box(planks, Vector3(0.22, 2.4, 0.04), Vector3(-0.3 + i * 0.09, 1.19, 0.02 * i), m.planks, false)
		pl.rotation.z = 0.12
	plank_use = Interactable.create(planks, Vector3(1.0, 2.0, 0.8), Vector3(0, 1.0, 0), "Knock the planks down")
	plank_use.enabled = false
	plank_blocker = B.blocker(geo, Vector3(2.9, 0.6, 0.8), PLANKS + Vector3(-0.1, -10.0, 0))
	plank_stand = B.blocker(geo, Vector3(0.8, 2.3, 0.22), PLANKS + Vector3(-0.03, 1.15, 0.06))
	# Lamps on Halden St
	for hz in [-38.0, -16.0]:
		_lamp(Vector3(198.5, 0, hz), -90.0, false)


func knock_planks() -> void:
	plank_use.enabled = false
	Audio.play_at("plank_fall", PLANKS + Vector3(0, 1, 0), 2.0)
	var tw := create_tween().set_parallel()
	var i := 0
	for pl in planks.get_children():
		if pl is MeshInstance3D:
			var target_rot := Vector3(PI * 0.5 + randf_range(-0.2, 0.2), randf_range(-0.4, 0.4), 0.0)
			tw.tween_property(pl, "rotation", target_rot, 0.35 + i * 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(pl, "position:y", 0.05 + i * 0.05, 0.35 + i * 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			i += 1
	planks.rotation.y = PI * 0.5
	# The fallen pile, set back toward his side: centred on the planks it overlapped her where she
	# stood to push them, and shoved her.
	plank_blocker.position = PLANKS + Vector3(-0.1, 0.3, -0.25)
	plank_stand.position = PLANKS + Vector3(0, -10.0, 0)


func _station() -> void:
	# Halden St station: steps down from the north pavement of Arbor St, entrance from the east.
	var y0 := 0.0
	var y1 := -STEPS_DEPTH
	var run := STEPS_TOP_X - STEPS_BOTTOM_X
	var steps := 20
	var tile := B.mat("floor_tiles_06", 0.8, Color(0.8, 0.82, 0.8), 0.6)
	var wall_t := B.mat("large_grey_tiles", 0.6, Color(0.85, 0.9, 0.88))
	var w := STEPS_Z1 - STEPS_Z0
	var cz := (STEPS_Z0 + STEPS_Z1) * 0.5
	for i in steps:
		var x := STEPS_TOP_X - run * (i + 0.5) / steps
		var ytop := y0 + (y1 - y0) * (i + 1) / steps
		B.box(geo, Vector3(run / steps + 0.02, 0.18, w), Vector3(x, ytop - 0.09, cz), tile, false)
	var length := Vector2(run, STEPS_DEPTH).length()
	var ramp := B.blocker(geo, Vector3(length, 0.1, w), Vector3((STEPS_TOP_X + STEPS_BOTTOM_X) * 0.5, -STEPS_DEPTH * 0.5 - 0.06, cz), "hard")
	ramp.rotation.z = atan2(STEPS_DEPTH, run)
	# Side walls of the stair pit, tiled; rails along the top.
	for zz in [STEPS_Z0 - 0.15, STEPS_Z1 + 0.15]:
		B.box(geo, Vector3(run + 4.0, STEPS_DEPTH + 0.2, 0.3), Vector3(STEPS_BOTTOM_X + run * 0.5 - 2.0, -STEPS_DEPTH * 0.5 + 0.1, zz), wall_t, true)
		B.box(geo, Vector3(run, 0.05, 0.05), Vector3(STEPS_BOTTOM_X + run * 0.5, 1.0, zz), m.dark_metal, false)
		for k in 4:
			B.box(geo, Vector3(0.05, 1.0, 0.05), Vector3(STEPS_BOTTOM_X + 0.2 + k * (run - 0.4) / 3.0, 0.5, zz), m.dark_metal, false)
		B.blocker(geo, Vector3(run, 1.2, 0.2), Vector3(STEPS_BOTTOM_X + run * 0.5, 0.6, zz))
	B.box(geo, Vector3(0.05, 1.0, w + 0.3), Vector3(STEPS_BOTTOM_X, 0.5, cz), m.dark_metal, false)
	B.blocker(geo, Vector3(0.2, 1.2, w + 0.3), Vector3(STEPS_BOTTOM_X, 0.6, cz))
	# The landing below and the tunnel north under the buildings.
	B.slab(geo, STEPS_BOTTOM_X - 4.0, STEPS_Z0 - 4.0, STEPS_BOTTOM_X, STEPS_Z1, y1, 0.2, tile, "hard")
	B.slab(geo, STEPS_BOTTOM_X - 4.0, STEPS_Z0 - 4.0, STEPS_BOTTOM_X, STEPS_Z1, y1 + 2.8, 0.2, wall_t, "hard", false)
	B.box(geo, Vector3(0.3, 3.0, 7.0), Vector3(STEPS_BOTTOM_X - 4.15, y1 + 1.4, cz - 2.0), wall_t, true)
	B.box(geo, Vector3(4.0, 3.0, 0.3), Vector3(STEPS_BOTTOM_X - 2.0, y1 + 1.4, STEPS_Z0 - 4.15), wall_t, true)
	B.box(geo, Vector3(4.6, 2.0, 0.05), Vector3(STEPS_BOTTOM_X - 2.0, y1 + 1.2, STEPS_Z0 - 4.0), B.mat("large_grey_tiles", 0.6), false)
	B.text(geo, "Platforms 1 & 2  ↑", Vector3(STEPS_BOTTOM_X - 2.0, y1 + 2.2, STEPS_Z0 - 3.96), 0.16, 0.0, Color(0.95, 0.95, 0.9), Hud.font_bold, 0.0, true)
	B.box(geo, Vector3(2.4, 0.3, 0.05), Vector3(STEPS_BOTTOM_X - 2.0, y1 + 2.2, STEPS_Z0 - 3.98), B.color(Color(0.05, 0.2, 0.45), 0.5), false)
	B.omni(geo, Vector3(STEPS_BOTTOM_X - 2.5, y1 + 2.5, cz - 2.2), Color(0.9, 0.97, 1.0), 2.0, 8.0, true)
	for i in 3:
		B.box(geo, Vector3(1.2, 0.04, 0.2), Vector3(STEPS_BOTTOM_X - 2.0, y1 + 2.78, cz - 0.5 - i * 1.2), B.emissive(Color(0.9, 0.97, 1.0), 2.5), false)
	# Station sign at the top, on a post: the goal you can see from the corner. A lit teal totem.
	var post := Vector3(STEPS_TOP_X + 0.4, 0, STEPS_Z1 + 0.35)
	B.cylinder(geo, 0.05, 2.3, post + Vector3(0, 1.15, 0), m.dark_metal)
	B.box(geo, Vector3(0.18, 0.95, 0.5), post + Vector3(0, 2.75, 0), B.emissive(Color(0.05, 0.42, 0.42), 1.6), false)
	B.box(geo, Vector3(0.2, 0.08, 0.52), post + Vector3(0, 3.26, 0), m.dark_metal, false)
	for side in [1.0, -1.0]:
		var face := 90.0 if side > 0 else -90.0
		B.text(geo, "H", post + Vector3(0.1 * side, 2.98, 0), 0.3, face, Color(1, 1, 1), Hud.font_bold, 0.0, true)
		B.text(geo, "HALDEN ST", post + Vector3(0.1 * side, 2.62, 0), 0.075, face, Color(1, 1, 1), Hud.font_bold, 0.0, true)
		B.text(geo, "TRAINS", post + Vector3(0.1 * side, 2.46, 0), 0.06, face, Color(0.8, 1.0, 0.95), Hud.font_regular, 0.0, true)
	B.omni(geo, post + Vector3(0, 3.0, 0), Color(1.0, 0.4, 0.35), 1.0, 5.0)
	B.spot(geo, Vector3((STEPS_TOP_X + STEPS_BOTTOM_X) * 0.5, 3.0, cz), Color(0.9, 0.95, 1.0), 3.0, 8.0, 70.0, false)
	station_trigger_z = cz


# ---------------------------------------------------------------- lights, props, sky, rain

func _street_lamps() -> void:
	var north := [6.0, 30.0, 78.0, 102.0, 128.0, 152.0, 178.0]
	var south := [-6.0, 18.0, 42.0, 66.0, 90.0, ACROSS.x, 158.0, 194.0]
	for x in north:
		_lamp(Vector3(x, 0, ROAD_N - 0.35), 0.0, x in [30.0, 128.0, 178.0])
	for x in south:
		_lamp(Vector3(x, 0, ROAD_S + 0.35), 180.0, x == ACROSS.x or x == 18.0)


## A tall street light: a pole with the kit's lamp head, a sodium-orange pool of light.
func _lamp(p: Vector3, rot_y: float, shadow: bool) -> void:
	var pole_m: Material = m.dark_metal
	B.cylinder(geo, 0.07, 6.2, p + Vector3(0, 3.1, 0), pole_m, true, 10)
	B.cylinder(geo, 0.12, 0.6, p + Vector3(0, 0.3, 0), pole_m, false, 10)
	var head := B.prop(geo, "street_lamp_02", p + Vector3(0, 6.0, 0), rot_y, 1.0, false)
	var dir := Basis(Vector3.UP, deg_to_rad(rot_y)) * Vector3(0, 0, 1)
	var lp := p + Vector3(0, 6.0, 0) + dir * 0.75
	var bulb := B.box(geo, Vector3(0.3, 0.05, 0.4), lp + Vector3(0, -0.12, 0), B.emissive(Color(1.0, 0.62, 0.28), 8.0), false)
	bulb.rotation.y = deg_to_rad(rot_y)
	var l := B.spot(geo, lp + Vector3(0, -0.2, 0), Color(1.0, 0.6, 0.27), 12.0, 15.0, 62.0, shadow)
	l.spot_attenuation = 0.9
	l.light_volumetric_fog_energy = 1.6
	lamps.append(l)
	head.set_meta("lamp", true)
	streak(Vector3(lp.x, -ROAD_DROP + 0.012, lp.z), Color(1.0, 0.6, 0.27), 0.32, 9.0, 0.9)


var _streak_mesh: PlaneMesh
var _streak_mats := {}


## A wet-road reflection of a bright light, stretching towards the viewer.
func streak(pos: Vector3, col: Color, strength: float, length_m: float, width_m: float) -> MeshInstance3D:
	if _streak_mesh == null:
		_streak_mesh = PlaneMesh.new()
		_streak_mesh.size = Vector2(1, 1)
		_streak_mesh.subdivide_depth = 6
	var key := "%s_%.2f_%.1f_%.1f" % [col.to_html(), strength, length_m, width_m]
	if not _streak_mats.has(key):
		_streak_mats[key] = B.shader_mat("res://shaders/light_streak.gdshader", {"tint": col, "strength": strength, "length_m": length_m, "width_m": width_m})
	var mi := MeshInstance3D.new()
	mi.mesh = _streak_mesh
	mi.material_override = _streak_mats[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = length_m + 2.0
	mi.set_instance_shader_parameter("seed", randf() * 10.0)
	geo.add_child(mi)
	mi.position = pos
	return mi


func _street_props() -> void:
	# Bins, hydrants, utility boxes and parked covered cars along the kerbs.
	for x in [14.0, 61.0, 98.0, 160.0]:
		B.prop(geo, "metal_trash_can", Vector3(x, 0, 0.9), 0.0, 0.8, true, "rust")
	for x in [36.0, 88.0, 125.0]:
		B.prop(geo, "fire_hydrant", Vector3(x, 0, ROAD_N - 0.5), 0.0, 1.0, true, "aged" if x < 100.0 else "!aged")
	for x in [8.0, 104.0]:
		B.prop(geo, "utility_box_02", Vector3(x, 0, ROAD_S + 0.5), 180.0, 1.0, true)
	for spec in [[20.0, ROAD_S - 1.2, 90.0], [46.0, ROAD_S - 1.2, 92.0], [82.0, ROAD_N + 1.2, 88.0], [96.0, ROAD_S - 1.2, 90.0], [116.0, ROAD_N + 1.2, 271.0], [148.0, ROAD_S - 1.2, 90.0]]:
		B.prop(geo, "covered_car", Vector3(spec[0], -ROAD_DROP, spec[1]), spec[2], 1.0, true)
	# Gutters running down some facades.
	for x in [18.8, 57.8, 109.0]:
		downpipe(geo, Vector3(x, 0, 0.0), 11.7)


## Two parked cars across the road, uncovered, with a dome light that can come on by itself
## as she passes (SCARE-PASS item 7). Front faces +X when rot_y is 0.
func _parked_cars() -> void:
	parked_cars.append(parked_car(Vector3(52.6, -ROAD_DROP, ROAD_S - 0.8), 0.0, Color(0.1, 0.11, 0.13)))
	parked_cars.append(parked_car(Vector3(103.5, -ROAD_DROP, ROAD_S - 0.8), 0.0, Color(0.2, 0.06, 0.06)))


func parked_car(p: Vector3, rot_y: float, col: Color) -> Dictionary:
	var car := Node3D.new()
	car.name = "ParkedCar"
	geo.add_child(car)
	car.position = p
	car.rotation.y = deg_to_rad(rot_y)
	var paint := B.color(col, 0.22, 0.55)
	var trim := B.color(Color(0.03, 0.03, 0.035), 0.5)
	var tyre := B.color(Color(0.025, 0.025, 0.025), 0.85)
	var rim := B.color(Color(0.4, 0.4, 0.42), 0.3, 0.8)
	var glass := StandardMaterial3D.new()
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.albedo_color = Color(0.03, 0.035, 0.04, 0.6)
	glass.roughness = 0.04
	glass.metallic_specular = 1.0
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.78, 0.5)
	glass.emission_energy_multiplier = 0.0
	# Side profile (length along local Z, which faces +X once turned): body below the beltline,
	# then the glasshouse and a thin roof.
	var body := PackedVector2Array([Vector2(-2.2, 0.3), Vector2(2.2, 0.3), Vector2(2.26, 0.6), Vector2(2.1, 0.8),
		Vector2(0.95, 0.92), Vector2(-1.7, 0.95), Vector2(-2.18, 0.86), Vector2(-2.26, 0.56)])
	B.extrude(car, body, 1.76, Vector3.ZERO, paint, 90.0)
	var cabin := PackedVector2Array([Vector2(0.95, 0.92), Vector2(0.28, 1.36), Vector2(-1.12, 1.38), Vector2(-1.7, 0.95)])
	var gm := B.extrude(car, cabin, 1.56, Vector3.ZERO, glass, 90.0)
	gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var roof := PackedVector2Array([Vector2(0.3, 1.355), Vector2(-1.1, 1.375), Vector2(-1.08, 1.43), Vector2(0.24, 1.41)])
	B.extrude(car, roof, 1.5, Vector3.ZERO, paint, 90.0)
	# Pillars, bumpers and a sill line.
	for spec in [[Vector3(0.615, 1.14, 0), 0.99, 0.8], [Vector3(-1.41, 1.165, 0), -0.93, 0.72], [Vector3(-0.42, 1.16, 0), 0.0, 0.44]]:
		for z in [-0.77, 0.77]:
			var pil := B.box(car, Vector3(0.07, spec[2], 0.05), spec[0] + Vector3(0, 0, z), trim, false)
			pil.rotation.z = spec[1]
	for x in [2.24, -2.24]:
		B.box(car, Vector3(0.1, 0.16, 1.7), Vector3(x, 0.42, 0), trim, false)
	# Lamps, unlit: pale lenses at the front, dark red at the back.
	for z in [-0.6, 0.6]:
		B.box(car, Vector3(0.04, 0.11, 0.3), Vector3(2.22, 0.68, z), B.color(Color(0.55, 0.55, 0.52), 0.1, 0.2), false)
		B.box(car, Vector3(0.04, 0.12, 0.28), Vector3(-2.22, 0.72, z), B.color(Color(0.25, 0.02, 0.02), 0.2), false)
	for x in [-1.38, 1.38]:
		for z in [-0.8, 0.8]:
			var w := B.cylinder(car, 0.33, 0.22, Vector3(x, 0.33, z), tyre)
			w.rotation.x = PI * 0.5
			var h := B.cylinder(car, 0.2, 0.226, Vector3(x, 0.33, z), rim)
			h.rotation.x = PI * 0.5
	# Inside: two seat backs, a wheel, and the dome light in the headlining.
	var seat := B.color(Color(0.05, 0.05, 0.055), 0.9)
	for z in [-0.4, 0.4]:
		var sb := B.box(car, Vector3(0.14, 0.55, 0.5), Vector3(-0.2, 1.0, z), seat, false)
		sb.rotation.z = -0.2
	B.box(car, Vector3(1.0, 0.12, 1.4), Vector3(-1.05, 0.85, 0), seat, false)
	var wheel := B.cylinder(car, 0.17, 0.03, Vector3(0.5, 1.02, -0.38), trim)
	wheel.rotation.z = PI * 0.5 + 0.4
	var dome := B.box(car, Vector3(0.16, 0.02, 0.1), Vector3(-0.35, 1.355, 0), B.emissive(Color(1.0, 0.82, 0.55), 0.0), false)
	var light := B.omni(car, Vector3(-0.35, 1.22, 0), Color(1.0, 0.8, 0.55), 0.0, 2.2)
	light.visible = false
	B.blocker(car, Vector3(4.5, 1.4, 1.8), Vector3(0, 0.7, 0))
	return {"node": car, "light": light, "dome": dome, "glass": glass, "on": false}


## The car's dome light, as if a door had been opened on the far side, or someone inside had moved.
func set_car_light(car: Dictionary, on: bool) -> void:
	car.on = on
	(car.light as OmniLight3D).visible = on
	(car.light as OmniLight3D).light_energy = 1.1 if on else 0.0
	((car.dome as MeshInstance3D).material_override as StandardMaterial3D).emission_energy_multiplier = 4.0 if on else 0.0
	(car.glass as StandardMaterial3D).emission_energy_multiplier = 0.06 if on else 0.0


func _city_backdrop() -> void:
	# Towers far beyond the street in every direction, windows lit here and there.
	var r := RandomNumberGenerator.new()
	r.seed = 911
	for i in 46:
		var ang := r.randf_range(-PI, PI)
		var dist := r.randf_range(130.0, 320.0)
		var c := Vector3(90, 0, 0) + Vector3(cos(ang) * 1.6, 0, sin(ang)) * dist
		if c.x < -20.0 and absf(c.z - 9.0) < 50.0:
			continue # keep Arbor St clear where it runs west into the fog
		var hgt := r.randf_range(30.0, 120.0)
		var w := r.randf_range(18, 40)
		B.tower(geo, c, w, w * r.randf_range(0.7, 1.2), hgt, -2.0, r, r.randf_range(0.05, 0.2))


func _rain_and_steam() -> void:
	rain = B.rain(self, Vector3(18, 1, 18), 7000, 9.0)
	rain.position = START + Vector3(0, 9, 0)
	# Steam from two grates.
	for p in [Vector3(64, -ROAD_DROP, 7.0), Vector3(193, -ROAD_DROP, -12.0)]:
		var s := GPUParticles3D.new()
		s.amount = 40
		s.lifetime = 5.0
		var spm := ParticleProcessMaterial.new()
		spm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		spm.emission_sphere_radius = 0.3
		spm.direction = Vector3(0.1, 1, 0)
		spm.spread = 15.0
		spm.initial_velocity_min = 0.3
		spm.initial_velocity_max = 0.7
		spm.gravity = Vector3(0.15, 0.05, 0)
		spm.scale_min = 1.5
		spm.scale_max = 3.0
		var ramp := Gradient.new()
		ramp.set_color(0, Color(1, 1, 1, 0.0))
		ramp.add_point(0.2, Color(1, 1, 1, 0.12))
		ramp.set_color(ramp.get_point_count() - 1, Color(1, 1, 1, 0.0))
		var gt := GradientTexture1D.new()
		gt.gradient = ramp
		spm.color_ramp = gt
		s.process_material = spm
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		var qmat := StandardMaterial3D.new()
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		qmat.vertex_color_use_as_albedo = true
		qmat.albedo_color = Color(0.75, 0.75, 0.78)
		qmat.albedo_texture = _soft_dot()
		qmat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		q.material = qmat
		s.draw_pass_1 = q
		add_child(s)
		s.position = p
		steam.append(s)


func _soft_dot() -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _environment_tweaks() -> void:
	# Outdoors at night in rain: thicker, colder fog that the lamps glow through.
	env.fog_density = 0.012
	env.fog_light_color = Color(0.16, 0.13, 0.12)
	env.fog_light_energy = 0.8
	env.ambient_light_energy = 0.09
	# Wet air: a thin volumetric fog so the sodium lamps throw visible cones through the rain.
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.018
	env.volumetric_fog_albedo = Color(0.85, 0.85, 0.9)
	env.volumetric_fog_emission = Color(0.02, 0.018, 0.02)
	env.volumetric_fog_emission_energy = 0.4
	env.volumetric_fog_anisotropy = 0.45
	env.volumetric_fog_length = 48.0
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.1
	env.ssr_depth_tolerance = 0.3
	env.glow_intensity = 0.8
	env.glow_bloom = 0.06


## Keep the rain falling around the player (or on the street outside when she is indoors).
func rain_follow(indoor_center = null) -> void:
	if not is_instance_valid(player) or rain == null:
		return
	var c: Vector3 = player.global_position if indoor_center == null else indoor_center
	rain.global_position = Vector3(c.x, c.y + 9.0, c.z)

