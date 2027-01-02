class_name HomeBuild
extends Level
## Chapter 4 geometry (DESIGN §7.4, docs/CH4-SPEC.md): 31 Marlowe Court on a wet night. The street,
## the lobby, the stairwell, the 4th-floor corridor, Mr. Lindqvist's hallway (4C) and Nora's flat 4B,
## with its balcony and the fire escape. No story logic: home.gd drives the named handles below.
##
## Axes: +X runs east along the street, +Z points out of the building's front towards the street.
## Floors are 3 m apart and 4B's floor is at F = 9. Player yaw 0 faces -Z (into the building).

const F := 9.0
var _microwave_clock: Label3D


func _on_story_clock(t: String) -> void:
	if is_instance_valid(_microwave_clock):
		_microwave_clock.text = t.split(" ")[0]


const CEIL := 2.7
const ROAD_DROP := 0.12
const START := Vector3(-2.5, 0.05, 6.0) # on the street; yaw 0 faces the entrance
const APT_ENTRY := Vector3(4.4, F + 0.05, -9.2) # corridor, outside 4B
const ESCAPE_DOWN := Vector3(9.8, 0.05, 2.0) # where the fire escape's drop ladder lands
const CAM_LENS := [Vector3(3.6, F + 2.66, -2.0), Vector3(10.66, F + 0.78, -2.95), Vector3(0.06, F + 1.15, -2.4)]
const WARDROBE_INSIDE := Vector3(8.45, F, -8.0) # floor of the bedroom closet, between the clothes
const KIT := "modular_urban_apartments_facade"

## Window openings (x0, x1) on every upper floor. 4B's are the ones with x > 0 on floor F, where the
## last one is the balcony door instead.
const UPPER_WINDOWS := [[-8.0, -6.6], [-4.4, -3.0], [-1.8, -0.4], [1.0, 2.4], [3.6, 5.4], [6.9, 8.3], [9.0, 10.4]]
const WIN_4B := [[1.0, 2.4], [3.6, 5.4], [6.9, 8.3]]
const BALCONY_X := [8.9, 10.5]

# ---------------------------------------------------------------- the contract (docs/CH4-SPEC.md)

var rain: GPUParticles3D
var lobby_door: Door
var mailbox_use: Interactable
var stair_doors: Array[Door] = []
var door_4b: Door
var chain_on: Node3D
var chain_off: Node3D
var lock_uses: Array[Interactable] = []
var door_4c: Door
var light_4c: OmniLight3D
var fuse_door: Node3D
var keys_use: Interactable
var coat_use: Interactable
var lamp_uses: Array[Interactable] = [] # floor lamp, bedside lamp, kitchen light
var lamps: Array[Light3D] = []
var apt_lights: Array[Light3D] = []
var apt_emissives: Array[StandardMaterial3D] = []
var tv_standby: OmniLight3D
var kettle: Node3D
var mugs: Node3D
var mirror_fog: MeshInstance3D
var shower_wet: Node3D
var fridge_photo: MeshInstance3D
var cameras: Array[Node3D] = [] # smoke detector, alarm clock, USB charger
var camera_leds: Array[MeshInstance3D] = []
var camera_uses: Array[Interactable] = []
var laptop_screen: MeshInstance3D
var laptop_use: Interactable
var wardrobe_doors: Array[Node3D] = []
var wardrobe_use: Interactable
var biscuit: Node3D
var hide_spots := {}
var hall_closet_door: Door
var balcony_door: Node3D
var balcony_use: Interactable
var patrol_points: Array[Vector3] = []
var window_lights: Array[Light3D] = []

# ---------------------------------------------------------------- extras (documented in the report)

var lightning_lights: Array[Light3D] = [] # cold, shadowed, outside 4B's windows (and one bounce in the hall, meta "flash_scale"); energy 0 until home.gd flashes them
var lightning_energy := 9.0 # a good peak energy for those flashes
var bath_mirror: Mirror
var corridor_lights: Array[Light3D] = []
var corridor_emissives: Array[StandardMaterial3D] = []
var lobby_light: OmniLight3D # the buzzing fluorescent by the lift
var lobby_tube: MeshInstance3D
var tv_4c: OmniLight3D # Mr. Lindqvist's television, flickering blue at the back of 4C
var mail_note: Node3D # the folded note poking out of 4B's mailbox
var keys_in_bowl: Node3D # hidden until the keys go in the bowl
var coat_hung: Node3D # Nora's raincoat on the hook, hidden until hung up
# Scare pass (docs/SCARE-PASS.md): props home.gd swaps, moves or reveals.
var toothbrush2: Node3D # a second toothbrush, not hers, in her cup (hidden)
var toilet_seat: Node3D # pivot of the toilet seat ring (rotation.z 0 = down); see set_toilet_seat
var bed_made: Node3D # the duvet and her pillow as she left them
var bed_slept: Node3D # the duvet turned back on one side, a body's dent in the sheet and pillow (hidden)
var gown_hook: Node3D # her dressing gown on its hook by the bedroom door
var gown_chair: Node3D # the same gown, folded on the desk chair (hidden)
var hall_coat: Node3D # her long hooded coat on the hook nearest the front door
var fridge_door: Node3D # pivot of the fridge's upper door (rotation.y 0 = shut, negative opens)
var fridge_light: SpotLight3D # the fridge light spilling out when it's ajar (hidden)
var fridge_inner: MeshInstance3D # the lit inside of the fridge, seen through the gap (hidden)
var tv_screen: MeshInstance3D # a quad over the TV's glass; home.gd gives it a picture (hidden)
var tv_glow: OmniLight3D # the screen's light on the living room (hidden)
var street_lamps: Array[SpotLight3D] = []
var escape_path: Array[Vector3] = [] # balcony -> fire escape -> pavement, feet positions
var lamp_on: Array[bool] = [false, false, false]
var power_on := true
var _spill_colors: Array[Color] = []

var m := {}
var rng := RandomNumberGenerator.new()
var _base_energy := {} # emissive material -> its normal energy
var _lamp_shades: Array[StandardMaterial3D] = [] # same order as lamps
var _power_labels: Array[Label3D] = [] # clock displays that die with the power
var _photo_ok: Material
var _photo_defaced: Material
var _balcony_x0 := 0.0
var _streak_mesh: PlaneMesh
var _streak_mats := {}


func _build() -> void:
	rng.seed = 4402
	_materials()
	_street()
	_neighbours()
	_shell()
	_facade()
	_entrance()
	_lobby()
	_lobby_extra()
	_stairwell()
	_corridor()
	_flat_4c()
	_apartment_shell()
	_hall()
	_bathroom()
	_kitchen()
	_living()
	_bedroom()
	_wardrobe()
	_windows_4b()
	_balcony_and_fire_escape()
	_cameras()
	_biscuit()
	_hide_spots()
	_patrol()
	_make_rain()
	_environment_tweaks()
	add_bounce_light(AABB(Vector3(0.0, F - 0.2, -8.7), Vector3(11.3, CEIL + 0.5, 9.0)), "home_4b") # flat 4B
	for i in lamps.size():
		set_lamp(i, false)


# ---------------------------------------------------------------- API for home.gd

## Every light in 4B and the corridor off or on. The street, the window spill, the TV's standby LED,
## the exit sign and the light under 4C's door stay as they are.
func set_power(on: bool) -> void:
	if on != power_on:
		refresh_probes.call_deferred() # reflections follow the lights
	power_on = on
	for l in apt_lights:
		var li := lamps.find(l)
		l.visible = on and (li < 0 or lamp_on[li])
	for cl in corridor_lights:
		cl.visible = on
	for em in apt_emissives:
		var si := _lamp_shades.find(em)
		var lit := on and (si < 0 or lamp_on[si])
		em.emission_energy_multiplier = float(_base_energy.get(em, 1.0)) if lit else 0.0
	for cem in corridor_emissives:
		cem.emission_energy_multiplier = float(_base_energy.get(cem, 1.0)) if on else 0.0
	for lab in _power_labels:
		lab.visible = on
	# With the power gone only the street's cold spill, the TV's standby dot and lightning remain:
	# just enough to make out shapes. Colour, not energy, so home.gd's lightning pulses still work.
	if _spill_colors.is_empty():
		for wl in window_lights:
			_spill_colors.append(wl.light_color)
	for wi in window_lights.size():
		window_lights[wi].light_color = _spill_colors[wi] * (1.0 if on else 0.7) # the street lights stay on
	env.ambient_light_energy = 0.07 if on else 0.03


## Switch one of the three lamps (0 floor lamp, 1 bedside lamp, 2 kitchen light). A lamp switched on
## during a power cut stays dark until the power comes back.
func set_lamp(i: int, on: bool) -> void:
	lamp_on[i] = on
	lamps[i].visible = on and power_on
	var shade := _lamp_shades[i]
	shade.emission_energy_multiplier = float(_base_energy.get(shade, 1.0)) if (on and power_on) else 0.0


## The toilet seat ring: down on the bowl, or up against the lid.
func set_toilet_seat(up: bool) -> void:
	toilet_seat.rotation.z = (PI * 0.5 - 0.06) if up else 0.0


## The fridge's upper door ajar (its light spilling out over the kitchen floor) or shut.
func set_fridge_ajar(ajar: bool, time := 0.8) -> void:
	fridge_inner.visible = ajar or fridge_inner.visible
	fridge_light.visible = ajar or fridge_light.visible
	var tw := create_tween()
	tw.tween_property(fridge_door, "rotation:y", deg_to_rad(-26.0) if ajar else 0.0, maxf(time, 0.01)).set_trans(Tween.TRANS_SINE)
	if not ajar:
		tw.tween_callback(func():
			fridge_inner.visible = false
			fridge_light.visible = false)


func set_fridge_photo(defaced: bool) -> void:
	fridge_photo.material_override = _photo_defaced if defaced else _photo_ok


func open_wardrobe(time := 0.6) -> void:
	var tw := create_tween().set_parallel(true)
	tw.tween_property(wardrobe_doors[0], "rotation:y", deg_to_rad(-105.0), time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(wardrobe_doors[1], "rotation:y", deg_to_rad(105.0), time * 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func close_wardrobe(time := 0.6) -> void:
	var tw := create_tween().set_parallel(true)
	for d in wardrobe_doors:
		tw.tween_property(d, "rotation:y", 0.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


## The balcony door's sliding panel runs along +X behind the fixed one.
func slide_balcony(open: bool, time := 1.2) -> void:
	var tw := create_tween()
	tw.tween_property(balcony_door, "position:x", _balcony_x0 + (0.76 if open else 0.0), time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func room_of(p: Vector3) -> String:
	if p.y < F - 1.0 or p.y > F + 3.2:
		return "out"
	if p.x >= 8.5 and p.x <= 11.2 and p.z >= 0.0 and p.z <= 1.6:
		return "balcony"
	if p.x < 0.0 or p.x > 11.0 or p.z > 0.0 or p.z < -8.5:
		return "out"
	if p.x < 3.6 and p.z < -4.6:
		return "bath"
	if p.x >= 5.2 and p.x < 6.4 and p.z < -6.9:
		return "closet"
	if p.x >= 3.6 and p.x < 5.2 and p.z < -4.6:
		return "hall"
	if p.x >= 6.4:
		return "bed"
	return "living"


## Keep the rain falling in front of the building around the player (never inside it).
func rain_follow() -> void:
	if not is_instance_valid(player) or rain == null:
		return
	var c := player.global_position
	rain.global_position = Vector3(c.x, maxf(c.y, 0.0) + 9.0, 7.5)


# ---------------------------------------------------------------- materials and small helpers

func _materials() -> void:
	m.road = B.wet("asphalt_02", 0.22, Color(0.5, 0.5, 0.52), 0.34, 5.0)
	m.pave = B.wet("concrete_pavers", 0.5, Color(0.62, 0.62, 0.64), 0.22, 6.0)
	m.kerb = B.mat("rough_concrete", 0.6, Color(0.58, 0.58, 0.58), 0.7)
	m.brick = B.mat("red_brick_03", 0.95, Color(0.72, 0.62, 0.56))
	m.dark_brick = B.mat("dark_brick_wall", 1.1, Color(0.8, 0.8, 0.82))
	m.n_brick = B.mat("red_brick_03", 0.95, Color(0.36, 0.32, 0.31))
	m.stone = B.mat("concrete_wall_008", 0.5, Color(0.78, 0.76, 0.72))
	m.concrete = B.mat("concrete_wall_006", 0.4, Color(0.62, 0.62, 0.62))
	m.shutter = B.mat("painted_metal_shutter", 0.6, Color(0.6, 0.62, 0.65))
	m.terrazzo = B.mat("terrazzo_tiles", 0.7, Color(0.9, 0.88, 0.85), 0.8)
	m.lobby_wall = B.mat("painted_plaster_wall", 0.5, Color(0.8, 0.8, 0.7))
	m.green_tile = B.mat("rounded_square_tiled_wall", 1.2, Color(0.45, 0.6, 0.53), 0.6)
	m.stair = B.mat("concrete_floor_worn_001", 0.6, Color(0.66, 0.66, 0.66))
	m.stair_under = B.mat("painted_plaster_wall", 0.5, Color(0.6, 0.6, 0.57))
	m.stair_wall = B.mat("painted_plaster_wall", 0.5, Color(0.74, 0.74, 0.68))
	m.wallpaper = B.mat("decrepit_wallpaper", 0.55, Color(0.86, 0.8, 0.7))
	m.carpet = B.mat("dirty_carpet", 0.7, Color(0.55, 0.25, 0.23), 0.9)
	m.ceiling = B.mat("white_plaster_02", 0.4, Color(0.86, 0.86, 0.84))
	m.parquet = B.mat("herringbone_parquet", 0.7, Color(0.95, 0.88, 0.8))
	m.plaster = B.mat("plastered_wall_04", 0.4, Color(0.92, 0.9, 0.86))
	m.bed_wall = B.mat("plastered_wall_04", 0.4, Color(0.66, 0.71, 0.76))
	m.lind_wall = B.mat("decrepit_wallpaper", 0.7, Color(0.9, 0.72, 0.52))
	m.bath_floor = B.mat("tiled_floor_001", 0.9)
	m.bath_tile = B.mat("long_white_tiles", 0.8, Color(0.95, 0.96, 0.96), 0.6)
	m.splash = B.mat("long_white_tiles", 1.0, Color(0.82, 0.9, 0.88), 0.6)
	m.cabinet = B.mat("kitchen_wood", 1.0)
	m.counter = B.mat("marble_01", 0.6)
	m.wood = B.mat("wood_table_001", 1.0)
	m.oak = B.mat("oak_wood_planks", 0.8, Color(0.75, 0.62, 0.5))
	m.linen = B.mat("rough_linen", 2.0, Color(0.88, 0.88, 0.86))
	m.duvet = B.mat("rough_linen", 2.0, Color(0.74, 0.78, 0.82))
	m.jersey = B.mat("cotton_jersey", 2.0, Color(0.42, 0.42, 0.45))
	m.boucle = B.mat("wool_boucle", 2.0, Color(0.85, 0.82, 0.75))
	m.throw = B.mat("wool_boucle", 2.0, Color(0.72, 0.5, 0.2))
	m.terry = B.mat("terry_cloth", 2.0, Color(0.92, 0.9, 0.86))
	m.terry_blue = B.mat("terry_cloth", 2.0, Color(0.42, 0.52, 0.6))
	m.rug = B.mat("quatrefoil_jacquard_fabric", 1.2)
	m.velvet = B.mat("velour_velvet", 1.5, Color(0.25, 0.34, 0.36))
	m.velvet_head = B.mat("velour_velvet", 1.5, Color(0.42, 0.44, 0.5))
	m.door_paint = B.color(Color(0.14, 0.2, 0.19), 0.42)
	m.door_4b = B.color(Color(0.1, 0.12, 0.16), 0.4)
	m.fire_door = B.color(Color(0.4, 0.09, 0.07), 0.5)
	m.frame_white = B.color(Color(0.86, 0.86, 0.83), 0.45)
	m.trim = B.color(Color(0.9, 0.89, 0.86), 0.4)
	m.ceramic = B.color(Color(0.94, 0.94, 0.93), 0.08)
	m.chrome = B.color(Color(0.85, 0.86, 0.88), 0.1, 1.0)
	m.steel = B.color(Color(0.6, 0.61, 0.63), 0.3, 1.0)
	m.brass = B.color(Color(0.75, 0.57, 0.3), 0.28, 1.0)
	m.bronze = B.color(Color(0.16, 0.13, 0.1), 0.35, 0.7)
	m.iron = B.color(Color(0.045, 0.045, 0.05), 0.55, 0.6)
	m.rust = B.mat("rusty_metal_02", 1.0, Color(0.42, 0.36, 0.33))
	m.grate = B.mat("metal_grate_rusty", 1.4, Color(0.45, 0.42, 0.4))
	m.black = B.color(Color(0.015, 0.015, 0.018), 0.4)
	m.dark = B.color(Color(0.03, 0.03, 0.035), 0.7, 0.1)
	m.white_plastic = B.color(Color(0.88, 0.88, 0.86), 0.45)
	m.grey_plastic = B.color(Color(0.3, 0.31, 0.32), 0.5)
	m.screen_off = B.color(Color(0.01, 0.012, 0.015), 0.06, 0.3)
	m.paper = B.color(Color(0.9, 0.89, 0.85), 0.85)
	m.cork = B.color(Color(0.55, 0.4, 0.26), 0.9)
	m.coir = B.color(Color(0.3, 0.22, 0.14), 0.95)
	m.rubber = B.color(Color(0.05, 0.05, 0.05), 0.9)
	m.nosing = B.color(Color(0.12, 0.12, 0.12), 0.7, 0.2)
	m.line = B.color(Color(0.75, 0.72, 0.6), 0.5)
	m.fridge = B.color(Color(0.82, 0.83, 0.82), 0.28, 0.3)
	m.lens = B.color(Color(0.0, 0.0, 0.0), 0.05, 0.8)
	m.mirror = B.color(Color(0.8, 0.82, 0.84), 0.02, 1.0)
	m.glass = B.glass_mat(Color(0.6, 0.7, 0.78, 0.1))
	m.door_glass = B.glass_mat(Color(0.5, 0.56, 0.6, 0.16))
	m.wired = B.color(Color(0.08, 0.1, 0.1), 0.1, 0.3)
	m.rain_glass = B.shader_mat("res://shaders/rain_glass.gdshader", {"drop_scale": 4.5, "refraction": 0.012})
	m.puddle = B.shader_mat("res://shaders/puddle.gdshader", {})
	var sc := StandardMaterial3D.new()
	sc.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sc.albedo_color = Color(0.86, 0.9, 0.92, 0.62)
	sc.roughness = 0.35
	sc.cull_mode = BaseMaterial3D.CULL_DISABLED
	sc.rim_enabled = true
	sc.rim = 0.3
	m.shower = sc


## A material that glows: kept in a list so the power can cut it.
func _glow(c: Color, energy: float, list: Array[StandardMaterial3D]) -> StandardMaterial3D:
	var em := B.emissive(c, energy)
	em.albedo_color = c * 0.3
	list.append(em)
	_base_energy[em] = energy
	return em


## A light inside 4B (cut by set_power).
func _apt_light(pos: Vector3, col: Color, energy: float, rng_m: float, shadow := false) -> OmniLight3D:
	var l := B.omni(geo, pos, col, energy, rng_m, shadow)
	l.light_volumetric_fog_energy = 0.15
	apt_lights.append(l)
	return l


## A box whose local Z runs from a to b (beams, rails, stringers).
func _beam(parent: Node3D, a: Vector3, b: Vector3, w: float, h: float, mat: Material) -> MeshInstance3D:
	var d := b - a
	var mi := B.box(parent, Vector3(w, h, d.length()), (a + b) * 0.5, mat, false)
	mi.basis = _basis_along(d)
	return mi


func _basis_along(d: Vector3) -> Basis:
	var bz := d.normalized()
	var bx := Vector3.UP.cross(bz)
	if bx.length() < 0.001:
		bx = Vector3.RIGHT
	bx = bx.normalized()
	return Basis(bx, bz.cross(bx), bz)


## A rod (cylinder) from a to b.
func _rod(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material, segments := 10) -> MeshInstance3D:
	var mi := B.cylinder(parent, r, (b - a).length(), (a + b) * 0.5, mat, false, segments)
	mi.basis = B.y_along(b - a)
	return mi


## An invisible sloped walking surface from a to b (stairs), its top surface `raise` above the line.
func _ramp(a: Vector3, b: Vector3, w: float, raise := 0.0) -> StaticBody3D:
	var bs := _basis_along(b - a)
	var sb := B.blocker(geo, Vector3(w, 0.1, (b - a).length() + 0.04), Vector3.ZERO, "concrete")
	sb.basis = bs
	sb.position = (a + b) * 0.5 + bs.y * (raise - 0.05)
	return sb


func _sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = 16
	sm.rings = 8
	mi.mesh = sm
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = pos
	mi.scale = sc
	return mi


func _cone(parent: Node3D, r_top: float, r_bottom: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bottom
	cm.height = h
	cm.radial_segments = 20
	mi.mesh = cm
	mi.material_override = mat
	parent.add_child(mi)
	mi.position = pos
	return mi


## A curtain hanging from the rail line a -> b (both at rail height), `height` long, with folds.
func _curtain(parent: Node3D, a: Vector3, b: Vector3, height: float, folds: float, depth: float, mat: Material) -> MeshInstance3D:
	var along := b - a
	var length := along.length()
	var dir := along / length
	var nrm := Vector3(-dir.z, 0, dir.x)
	var nx := int(folds * 8.0) + 2
	var ny := 6
	var pt := func(t: float, s: float) -> Vector3:
		var wave := sin(t * folds * TAU) * depth * (0.55 + 0.45 * s)
		return a + dir * (t * length) + nrm * wave - Vector3(0, s * height, 0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ix in nx:
		for iy in ny:
			var t0 := float(ix) / nx
			var t1 := float(ix + 1) / nx
			var s0 := float(iy) / ny
			var s1 := float(iy + 1) / ny
			var quad := [[t0, s0], [t1, s0], [t1, s1], [t0, s0], [t1, s1], [t0, s1]]
			for q in quad:
				st.set_uv(Vector2(q[0] * length, q[1] * height))
				st.add_vertex(pt.call(q[0], q[1]))
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _cloth(base: Material) -> Material:
	var c: BaseMaterial3D = base.duplicate()
	c.cull_mode = BaseMaterial3D.CULL_DISABLED
	return c


## A panel radiator. `facing` is the direction its front faces (+X, -X, +Z or -Z as a yaw in degrees).
func _radiator(pos: Vector3, length: float, yaw: float) -> void:
	var r := Node3D.new()
	geo.add_child(r)
	r.position = pos
	r.rotation.y = deg_to_rad(yaw)
	var fins := int(length / 0.06)
	for i in fins:
		B.cbox(r, Vector3(0.045, 0.56, 0.07), Vector3(-length * 0.5 + 0.03 + i * 0.06, 0.38, 0.0), m.frame_white, 0.012, false)
	B.box(r, Vector3(length, 0.04, 0.05), Vector3(0, 0.66, 0), m.frame_white, false)
	B.box(r, Vector3(length, 0.04, 0.05), Vector3(0, 0.1, 0), m.frame_white, false)
	B.cylinder(r, 0.014, 0.05, Vector3(length * 0.5 + 0.02, 0.12, 0.0), m.chrome)
	for sx in [-0.42, 0.42]:
		B.box(r, Vector3(0.03, 0.1, 0.05), Vector3(length * sx, 0.06, -0.04), m.frame_white, false)


## A light switch plate on a wall facing `yaw`.
func _switch(pos: Vector3, yaw: float) -> void:
	var s := B.cbox(geo, Vector3(0.085, 0.085, 0.012), pos, m.white_plastic, 0.004, false, yaw)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sw := B.box(geo, Vector3(0.03, 0.04, 0.008), pos + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0, 0, 0.009), m.white_plastic, false, "hard", yaw)
	sw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A wall socket facing `yaw`.
func _socket(pos: Vector3, yaw: float) -> void:
	var s := B.cbox(geo, Vector3(0.14, 0.085, 0.012), pos, m.white_plastic, 0.004, false, yaw)
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A 9 cm skirting board along a wall face from (x0, z0) to (x1, z1).
func _skirt(x0: float, z0: float, x1: float, z1: float, y: float, mat: Material) -> void:
	var sb := B.box(geo, Vector3(maxf(absf(x1 - x0), 0.016), 0.09, maxf(absf(z1 - z0), 0.016)), Vector3((x0 + x1) * 0.5, y + 0.045, (z0 + z1) * 0.5), mat, false)
	sb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A flat framed picture or print on a wall, made of a frame and a coloured inset.
func _print(pos: Vector3, w: float, h: float, yaw: float, inset: Color, frame: Material) -> void:
	var r := Node3D.new()
	geo.add_child(r)
	r.position = pos
	r.rotation.y = deg_to_rad(yaw)
	B.cbox(r, Vector3(w, h, 0.025), Vector3.ZERO, frame, 0.006, false)
	B.box(r, Vector3(w - 0.08, h - 0.08, 0.004), Vector3(0, 0, 0.0125), m.paper, false)
	B.box(r, Vector3(w - 0.16, h - 0.16, 0.004), Vector3(0, 0, 0.014), B.color(inset, 0.8), false)


# ---------------------------------------------------------------- street

func _street() -> void:
	# Pavement (top y 0), the road drawn a kerb lower but walked flat, and the far pavement.
	B.slab(geo, -40.0, -0.1, 45.0, 3.0, 0.0, 0.3, m.pave, "wet")
	B.box(geo, Vector3(85, 0.2, 7.0), Vector3(2.5, -ROAD_DROP - 0.1, 6.5), m.road, false)
	B.blocker(geo, Vector3(85, 0.2, 7.0), Vector3(2.5, -0.1, 6.5), "wet")
	B.slab(geo, -40.0, 10.0, 45.0, 13.4, 0.0, 0.3, m.pave, "wet")
	for kz in [3.0, 10.0]:
		B.box(geo, Vector3(85, 0.16, 0.2), Vector3(2.5, -0.065, kz), m.kerb, false)
	# Dashed centre line and a faded crossing by the entrance.
	for i in 21:
		B.box(geo, Vector3(2.0, 0.01, 0.12), Vector3(-38.0 + i * 4.0, -ROAD_DROP + 0.005, 6.5), m.line, false)
	for j in 6:
		B.box(geo, Vector3(0.5, 0.01, 6.6), Vector3(-7.5 + j * 1.0, -ROAD_DROP + 0.005, 6.5), B.color(Color(0.55, 0.54, 0.5), 0.6), false)
	# Ends of the walkable street.
	for bx in [-32.0, 36.0]:
		B.blocker(geo, Vector3(0.4, 4.0, 14.0), Vector3(bx, 2.0, 6.5))
	# And the back of each pavement past the last building, where she could step off the edge of
	# the world between the building's corner and the end wall.
	# A site hoarding fills each gap, so the wall she bumps into is one she can see.
	var hoard := B.color(Color(0.1, 0.12, 0.11), 0.85)
	var post := B.color(Color(0.07, 0.07, 0.07), 0.7)
	for seg in [[-40.0, -30.0, -0.3], [33.8, 45.0, -0.3], [-40.0, -30.0, 13.6], [36.0, 45.0, 13.6]]:
		var sx: float = seg[0]
		var ex: float = seg[1]
		var sz: float = seg[2]
		B.box(geo, Vector3(ex - sx, 2.4, 0.06), Vector3((sx + ex) * 0.5, 1.2, sz), hoard, true)
		var n := int((ex - sx) / 2.4)
		for k in n + 1:
			var px := sx + (ex - sx) * k / float(n)
			B.box(geo, Vector3(0.09, 2.45, 0.12), Vector3(px, 1.22, sz + (0.08 if sz < 5.0 else -0.08)), post, false)
	# The road is closed at both ends (road works): barriers across it, hoarding over the pavements.
	for bx in [-32.0, 36.0]:
		var inward := 1.0 if bx < 0.0 else -1.0
		for bz in [4.25, 6.5, 8.75]:
			B.prop(geo, "concrete_road_barrier_02", Vector3(bx + inward * 0.45, -ROAD_DROP, bz), 90.0, 1.0, false)
		for pz in [[-0.3, 3.0], [10.0, 13.6]]:
			B.box(geo, Vector3(0.06, 2.4, pz[1] - pz[0]), Vector3(bx + inward * 0.23, 1.2, (pz[0] + pz[1]) * 0.5), hoard, false)
	# Puddles on the pavements and in the gutters.
	var pm := PlaneMesh.new()
	pm.size = Vector2(1, 1)
	for i2 in 26:
		var px := rng.randf_range(-28.0, 32.0)
		var pz: float = [rng.randf_range(0.6, 2.6), rng.randf_range(3.3, 4.2), rng.randf_range(8.8, 9.8), rng.randf_range(10.4, 12.6)][i2 % 4]
		var py := 0.006 if (pz < 3.0 or pz > 10.0) else -ROAD_DROP + 0.006
		var p := MeshInstance3D.new()
		p.mesh = pm
		p.scale = Vector3(rng.randf_range(0.8, 2.6), 1, rng.randf_range(0.5, 1.4))
		p.material_override = m.puddle
		p.set_instance_shader_parameter("seed", rng.randf() * 10.0)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		geo.add_child(p)
		p.position = Vector3(px, py, pz)
		p.rotation.y = rng.randf_range(-0.4, 0.4)
	for mp in [Vector3(-12, 0, 6.0), Vector3(14, 0, 7.5), Vector3(1.0, 0, 4.2)]:
		B.prop(geo, "water_manhole_cover", mp + Vector3(0, -ROAD_DROP + 0.01, 0), 0.0, 1.0, false)
	# Street lamps: two on this side (the second lights the fire escape), two across the road.
	_lamp(Vector3(-4.0, 0, 2.6), 0.0, false)
	_lamp(Vector3(7.0, 0, 2.6), 0.0, true)
	_lamp(Vector3(-15.0, 0, 10.4), 180.0, false)
	_lamp(Vector3(18.0, 0, 10.4), 180.0, false)
	# Kerbside clutter.
	B.prop(geo, "metal_trash_can", Vector3(-6.6, 0, 0.75), 0.0, 0.8, true, "rust")
	B.prop(geo, "metal_trash_can", Vector3(-7.4, 0, 0.7), 20.0, 0.8, true, "rust")
	B.prop(geo, "trashbag", Vector3(-8.2, 0, 0.6), 40.0, 1.0, true)
	B.prop(geo, "trashbag", Vector3(-7.8, 0, 1.25), -70.0, 0.9, true)
	B.prop(geo, "fire_hydrant", Vector3(2.6, 0, 2.55), 0.0, 1.0, true, "aged")
	B.prop(geo, "utility_box_02", Vector3(-13.0, 0, 11.0), 180.0, 1.0, true)
	for car in [[-17.0, 4.3, 88.0], [-9.5, 4.25, 91.0], [16.0, 8.8, 271.0], [26.0, 4.3, 89.0], [-24.0, 8.8, 268.0]]:
		B.prop(geo, "covered_car", Vector3(car[0], -ROAD_DROP, car[1]), car[2], 1.0, true)
	# Far towers beyond the street, windows lit here and there.
	var r := RandomNumberGenerator.new()
	r.seed = 3131
	for i3 in 30:
		var ang := r.randf_range(-PI, PI)
		var dist := r.randf_range(90.0, 260.0)
		var c := Vector3(cos(ang), 0, sin(ang)) * dist
		var hgt := r.randf_range(25.0, 95.0)
		var w := r.randf_range(16, 36)
		B.tower(geo, c, w, w * r.randf_range(0.7, 1.2), hgt, -2.0, r, r.randf_range(0.05, 0.2))


func _lamp(p: Vector3, rot_y: float, shadow: bool) -> void:
	B.cylinder(geo, 0.07, 6.2, p + Vector3(0, 3.1, 0), m.iron, true, 10)
	B.cylinder(geo, 0.12, 0.6, p + Vector3(0, 0.3, 0), m.iron, false, 10)
	var head := B.prop(geo, "street_lamp_02", p + Vector3(0, 6.0, 0), rot_y, 1.0, false)
	head.set_meta("lamp", true)
	var dir := Basis(Vector3.UP, deg_to_rad(rot_y)) * Vector3(0, 0, 1)
	var lp := p + Vector3(0, 6.0, 0) + dir * 0.75
	var bulb := B.box(geo, Vector3(0.3, 0.05, 0.4), lp + Vector3(0, -0.12, 0), B.emissive(Color(1.0, 0.62, 0.28), 8.0), false)
	bulb.rotation.y = deg_to_rad(rot_y)
	var l := B.spot(geo, lp + Vector3(0, -0.2, 0), Color(1.0, 0.6, 0.27), 12.0, 15.0, 62.0, shadow)
	l.spot_attenuation = 0.9
	l.light_volumetric_fog_energy = 1.6
	street_lamps.append(l)
	_streak(Vector3(lp.x, -ROAD_DROP + 0.012, lp.z), Color(1.0, 0.6, 0.27), 0.32, 9.0, 0.9)


## A wet-road reflection of a bright light (same shader as the Chapter 2 street).
func _streak(pos: Vector3, col: Color, strength: float, length_m: float, width_m: float) -> void:
	if _streak_mesh == null:
		_streak_mesh = PlaneMesh.new()
		_streak_mesh.size = Vector2(1, 1)
		_streak_mesh.subdivide_depth = 6
	var key := "%s_%.2f" % [col.to_html(), strength]
	if not _streak_mats.has(key):
		_streak_mats[key] = B.shader_mat("res://shaders/light_streak.gdshader", {"tint": col, "strength": strength, "length_m": length_m, "width_m": width_m})
	var mi := MeshInstance3D.new()
	mi.mesh = _streak_mesh
	mi.material_override = _streak_mats[key]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = length_m + 2.0
	mi.set_instance_shader_parameter("seed", rng.randf() * 10.0)
	geo.add_child(mi)
	mi.position = pos


# ---------------------------------------------------------------- the buildings around

func _neighbours() -> void:
	# Either side of number 31 (an alley between it and the east neighbour), and across the road.
	_kit_building(Vector3(-30.0, 0, 0.0), 7, 4, 0.0, 18.0, m.dark_brick, ["shutter", "glass", "door", "wall", "shutter", "wall", "glass"])
	_kit_building(Vector3(12.8, 0, 0.0), 7, 3, 0.0, 18.0, m.n_brick, ["door", "glass", "glass", "rollershutter", "wall", "shutter", "wall"])
	_kit_building(Vector3(36.0, 0, 13.0), 12, 4, 180.0, 16.0, m.brick, ["glass", "glass", "door", "shutter", "wall", "glass", "door", "wall", "shutter", "rollershutter", "wall", "glass"])
	_kit_building(Vector3(0.0, 0, 13.0), 10, 5, 180.0, 16.0, m.dark_brick, ["wall", "door", "glass", "glass", "shutter", "wall", "door", "wall", "shutter", "glass"])
	# The alley between 31 and its east neighbour: a gate across its mouth and a lamp deep inside.
	B.box(geo, Vector3(1.5, 15.0, 0.3), Vector3(12.05, 7.5, -18.3), m.n_brick, false)
	B.slab(geo, 11.3, -18.0, 12.8, -0.1, 0.0, 0.3, m.concrete, "wet")
	for gx in 8:
		B.box(geo, Vector3(0.02, 1.9, 0.02), Vector3(11.4 + gx * 0.19, 0.95, 0.1), m.iron, false)
	B.box(geo, Vector3(1.5, 0.05, 0.04), Vector3(12.05, 1.85, 0.1), m.iron, false)
	B.box(geo, Vector3(1.5, 0.05, 0.04), Vector3(12.05, 0.2, 0.1), m.iron, false)
	B.blocker(geo, Vector3(1.5, 2.0, 0.1), Vector3(12.05, 1.0, 0.1))
	var al := B.omni(geo, Vector3(12.05, 4.0, -9.0), Color(0.55, 0.62, 0.8), 0.7, 7.0)
	al.light_volumetric_fog_energy = 0.6
	B.prop(geo, "industrial_caged_sconce", Vector3(12.7, 4.2, -9.0), -90.0, 1.0, false, "!sconce_a$")


## A street building from the facade kit (as in Chapter 2): its front starts at `o` and runs
## `cols` x 3 m along its facing (rot_y 0 faces +Z, 180 faces -Z).
func _kit_building(o: Vector3, cols: int, storeys: int, rot_y: float, depth: float, wall_mat: Material, ground: Array) -> void:
	var b := Node3D.new()
	geo.add_child(b)
	b.position = o
	b.rotation.y = deg_to_rad(rot_y)
	var w := cols * 3.0
	var top := 3.0 + storeys * 3.0
	B.box(b, Vector3(w, top, depth), Vector3(w * 0.5, top * 0.5, -0.6 - depth * 0.5), wall_mat, true, "hard")
	var types := ["window_centered_large", "window_centered_small", "window_centered_double", "window_offset_small", "window_centered_large", "standard_standard"]
	var pattern: Array = []
	for c in cols:
		pattern.append(types[posmod(c * 7 + int(o.x * 3.0 + o.z), types.size() - 1)] if c % 4 != 3 else "standard_standard")
	for s in storeys:
		var suf := "0%d" % mini(s + 1, 3)
		for c2 in cols:
			var t: String = pattern[c2]
			var wall_name := "wall_%s_%s" % [t, suf] if t != "standard_standard" else "wall_standard_standard_01"
			var a := B.piece_aabb(KIT, wall_name)
			if a.size == Vector3.ZERO:
				wall_name = "wall_%s_01" % t
				a = B.piece_aabb(KIT, wall_name)
			var ref := Vector3(a.position.x, a.position.y, 0.0)
			var pos := Vector3(c2 * 3.0, 3.0 + s * 3.0, 0.0)
			var wp := B.piece(b, KIT, wall_name, ref, pos)
			if wp:
				wp.material_override = wall_mat
			if t != "standard_standard":
				B.piece(b, KIT, wall_name.substr(5), ref, pos)
				_kit_window_interior(b, Vector3(c2 * 3.0 + 1.5, 3.0 + s * 3.0 + 1.3, -0.45))
	for c3 in cols:
		var ca := B.piece_aabb(KIT, "cornice_standard_standard_01")
		var cp := B.piece(b, KIT, "cornice_standard_standard_01", Vector3(ca.position.x, ca.position.y, 0.0), Vector3(c3 * 3.0, 3.0, 0.0))
		if cp:
			cp.material_override = m.stone
		var cr := B.piece_aabb(KIT, "crown_standard_standard_01")
		B.piece(b, KIT, "crown_standard_standard_01", Vector3(cr.position.x, cr.position.y, 0.0), Vector3(c3 * 3.0, top, 0.0))
	for c4 in cols:
		var kind: String = ground[c4] if c4 < ground.size() else "wall"
		_kit_ground_unit(b, c4 * 3.0, kind)
	B.blocker(b, Vector3(w, 3.0, 0.3), Vector3(w * 0.5, 1.5, -0.15))


func _kit_window_interior(b: Node3D, p: Vector3) -> void:
	var r := rng.randf()
	var mat: Material
	if r < 0.3:
		mat = B.emissive(Color(1.0, 0.72, 0.42).lerp(Color(1, 0.9, 0.75), rng.randf()), rng.randf_range(0.35, 0.9))
	elif r < 0.36:
		mat = B.emissive(Color(0.45, 0.6, 1.0), 0.45)
	else:
		mat = B.color(Color(0.012, 0.012, 0.014), 0.9)
	var q := B.box(b, Vector3(2.4, 2.2, 0.02), p, mat, false)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _kit_ground_unit(b: Node3D, x: float, kind: String) -> void:
	match kind:
		"shutter":
			B.box(b, Vector3(2.7, 2.45, 0.08), Vector3(x + 1.5, 1.225, -0.12), m.shutter, false)
			B.box(b, Vector3(2.9, 0.3, 0.3), Vector3(x + 1.5, 2.6, -0.05), m.iron, false)
			_kit_pier(b, x)
		"rollershutter":
			B.prop(b, "rollershutter_door", Vector3(x + 0.04, 0, -0.32), 0.0, 0.92, false, "graffiti" if rng.randf() < 0.5 else "!graffiti")
			_kit_pier(b, x)
		"glass":
			B.box(b, Vector3(2.7, 2.2, 0.03), Vector3(x + 1.5, 1.3, -0.1), m.glass, false)
			B.box(b, Vector3(2.8, 0.2, 0.2), Vector3(x + 1.5, 0.1, -0.05), m.iron, false)
			B.box(b, Vector3(2.8, 0.12, 0.2), Vector3(x + 1.5, 2.45, -0.05), m.iron, false)
			var lit := rng.randf() < 0.4
			B.box(b, Vector3(2.9, 2.6, 0.05), Vector3(x + 1.5, 1.3, -2.8), B.emissive(Color(0.9, 0.8, 0.62), 0.25) if lit else m.dark, false)
			B.box(b, Vector3(2.9, 0.05, 2.7), Vector3(x + 1.5, 0.02, -1.45), m.dark, false)
			_kit_pier(b, x)
		"door":
			B.box(b, Vector3(2.9, 3.0, 0.1), Vector3(x + 1.5, 1.5, -0.1), m.dark_brick, false)
			B.box(b, Vector3(1.1, 2.2, 0.08), Vector3(x + 1.5, 1.1, -0.06), B.color(Color(0.08, 0.05, 0.04), 0.5), false)
			B.box(b, Vector3(0.3, 0.15, 0.05), Vector3(x + 1.5, 2.4, -0.02), B.emissive(Color(1, 0.85, 0.6), 1.2), false)
		_:
			B.box(b, Vector3(3.0, 3.0, 0.1), Vector3(x + 1.5, 1.5, -0.1), m.dark_brick, false)


func _kit_pier(b: Node3D, x: float) -> void:
	B.box(b, Vector3(0.3, 3.0, 0.35), Vector3(x + 0.15, 1.5, -0.05), m.dark_brick, false)
	B.box(b, Vector3(0.3, 3.0, 0.35), Vector3(x + 2.85, 1.5, -0.05), m.dark_brick, false)


# ---------------------------------------------------------------- number 31: shell and facade

func _shell() -> void:
	var hb := 12.0 # four storeys: the lobby floor and floors 2-4; 4B is on the top floor
	for k in 4:
		var y0 := 3.0 * k
		# West outer wall, with a small window at each stairwell half-landing.
		var w_ops := [[4.8, 0.7, 1.9, 2.85]] if k < 3 else []
		B.wall(geo, Vector2(-9.15, -18.3), Vector2(-9.15, 0.15), y0, 3.0, 0.3, m.brick, w_ops)
		# East outer wall, with the corridor's end window on 4B's floor.
		var e_ops := [[9.05, 0.6, 1.0, 2.2]] if k == 3 else []
		B.wall(geo, Vector2(11.15, -18.3), Vector2(11.15, 0.15), y0, 3.0, 0.3, m.brick, e_ops)
	B.box(geo, Vector3(20.6, hb, 0.3), Vector3(1.0, hb * 0.5, -18.15), m.brick)
	B.box(geo, Vector3(20.6, 0.4, 18.6), Vector3(1.0, hb + 0.2, -8.85), m.concrete, false)
	# The stairwell windows from outside: rain glass with a dark frame.
	for k2 in 3:
		var wy := 3.0 * k2 + 2.375
		var g := B.box(geo, Vector3(0.02, 0.9, 0.66), Vector3(-9.15, wy, -13.5), m.rain_glass, false)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		B.box(geo, Vector3(0.08, 0.05, 0.7), Vector3(-9.15, wy, -13.5), m.iron, false)


func _facade() -> void:
	# Brick front, four storeys, with a stone string course at each floor and a cornice.
	for k in 4:
		var y0 := 3.0 * k
		var ops := []
		if k == 0:
			for gw in [[-8.0, -6.6, 1.0, 2.4], [-4.6, -3.6, 1.0, 2.4], [-3.1, -1.5, 0.0, 2.6], [-0.8, 1.4, 1.0, 2.4], [3.0, 4.4, 1.0, 2.4], [6.0, 7.4, 1.0, 2.4], [9.0, 10.4, 1.0, 2.4]]:
				ops.append([(gw[0] + gw[1]) * 0.5 + 9.3, gw[1] - gw[0], gw[2], gw[3]])
		else:
			for uw in UPPER_WINDOWS:
				if k == 3 and uw[0] > 8.5:
					ops.append([(BALCONY_X[0] + BALCONY_X[1]) * 0.5 + 9.3, BALCONY_X[1] - BALCONY_X[0], 0.0, 2.2])
				else:
					ops.append([(uw[0] + uw[1]) * 0.5 + 9.3, uw[1] - uw[0], 0.9, 2.3])
		B.wall(geo, Vector2(-9.3, 0.0), Vector2(11.3, 0.0), y0, 3.0, 0.3, m.brick, ops)
		if k > 0:
			B.box(geo, Vector3(20.6, 0.14, 0.1), Vector3(1.0, y0 + 0.02, 0.2), m.stone, false)
	# Plinth either side of the entrance.
	B.box(geo, Vector3(5.85, 0.5, 0.08), Vector3(-6.225, 0.25, 0.19), m.stone, false)
	B.box(geo, Vector3(12.8, 0.5, 0.08), Vector3(4.9, 0.25, 0.19), m.stone, false)
	# Cornice, parapet and coping.
	var prof := PackedVector2Array([Vector2(0.0, 11.45), Vector2(0.2, 11.45), Vector2(0.26, 11.55), Vector2(0.26, 11.7), Vector2(0.38, 11.82), Vector2(0.38, 11.98), Vector2(0.46, 12.05), Vector2(0.46, 12.22), Vector2(0.0, 12.22)])
	B.extrude(geo, prof, 20.9, Vector3(1.0, 0, 0), m.stone)
	B.box(geo, Vector3(20.6, 0.8, 0.28), Vector3(1.0, 12.6, 0.0), m.brick, false)
	B.box(geo, Vector3(20.8, 0.08, 0.4), Vector3(1.0, 13.04, 0.0), m.stone, false)
	# Drainpipes.
	for dx in [-9.05, 0.3]:
		B.cylinder(geo, 0.05, 12.2, Vector3(dx, 6.1, 0.24), m.iron, false, 10)
		B.box(geo, Vector3(0.18, 0.14, 0.2), Vector3(dx, 12.0, 0.26), m.iron, false)
		for by in [3.0, 6.0, 9.0]:
			B.box(geo, Vector3(0.14, 0.05, 0.1), Vector3(dx, by + 0.5, 0.19), m.iron, false)
	# Windows: ground floor.
	_window_unit(-8.0, -6.6, 1.0, 2.4, "blind")
	_window_unit(-4.6, -3.6, 1.0, 2.4, "lobby")
	_window_unit(-0.8, 1.4, 1.0, 2.4, "lobby")
	_window_unit(3.0, 4.4, 1.0, 2.4, "dark")
	_window_unit(6.0, 7.4, 1.0, 2.4, "blind_lit")
	_window_unit(9.0, 10.4, 1.0, 2.4, "blind")
	# Upper floors (4B's windows are dressed from inside in _windows_4b).
	var kinds := ["dark", "lit", "dark", "blind", "tv", "dark", "blind_lit", "dark", "lit", "dark"]
	var ki := 0
	for k2 in range(1, 4):
		for uw2 in UPPER_WINDOWS:
			var y0b := 3.0 * k2
			if k2 == 3 and uw2[0] > 0.0:
				if uw2[0] < 8.5:
					_window_unit(uw2[0], uw2[1], y0b + 0.9, y0b + 2.3, "4b")
				continue
			_window_unit(uw2[0], uw2[1], y0b + 0.9, y0b + 2.3, kinds[ki % kinds.size()])
			ki += 1


## One window in the front wall: stone sill and lintel, a white painted sash frame and glass. Other
## flats get a backdrop behind the glass (dark, lit with curtains, blinds, or a TV's glow).
func _window_unit(x0: float, x1: float, ys: float, yt: float, kind: String) -> void:
	var w := x1 - x0
	var h := yt - ys
	var cx := (x0 + x1) * 0.5
	var cy := (ys + yt) * 0.5
	B.cbox(geo, Vector3(w + 0.24, 0.08, 0.26), Vector3(cx, ys - 0.04, 0.19), m.stone, 0.015, false)
	B.box(geo, Vector3(w + 0.3, 0.24, 0.06), Vector3(cx, yt + 0.12, 0.165), m.stone, false)
	var fz := 0.02
	for sx in [x0 + 0.035, x1 - 0.035]:
		B.box(geo, Vector3(0.07, h, 0.1), Vector3(sx, cy, fz), m.frame_white, false)
	B.box(geo, Vector3(w, 0.07, 0.1), Vector3(cx, yt - 0.035, fz), m.frame_white, false)
	B.box(geo, Vector3(w, 0.08, 0.12), Vector3(cx, ys + 0.04, fz), m.frame_white, false)
	B.box(geo, Vector3(w - 0.1, 0.06, 0.08), Vector3(cx, cy + h * 0.06, fz + 0.025), m.frame_white, false)
	if w > 1.6:
		B.box(geo, Vector3(0.05, h - 0.1, 0.07), Vector3(cx, cy, fz), m.frame_white, false)
	var g := B.box(geo, Vector3(w - 0.1, h - 0.1, 0.012), Vector3(cx, cy, fz), m.rain_glass if kind in ["4b", "lobby"] else m.glass, false)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind in ["4b", "lobby"]:
		return
	var back: Material
	match kind:
		"lit":
			back = B.emissive(Color(1.0, 0.74, 0.46).lerp(Color(1, 0.88, 0.7), rng.randf()), rng.randf_range(0.4, 0.8))
		"blind_lit":
			back = B.emissive(Color(1.0, 0.82, 0.6), 0.5)
		"tv":
			back = B.emissive(Color(0.35, 0.45, 0.85), 0.35)
		_:
			back = B.color(Color(0.012, 0.012, 0.014), 0.9)
	var bd := B.box(geo, Vector3(w + 0.1, h + 0.1, 0.02), Vector3(cx, cy, -0.42), back, false)
	bd.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if kind == "lit":
		for side in [-1.0, 1.0]:
			B.box(geo, Vector3(w * 0.28, h + 0.05, 0.03), Vector3(cx + side * w * 0.36, cy, -0.3), B.color(Color(0.3, 0.12, 0.08), 0.9), false)
	elif kind.begins_with("blind"):
		var slats := int(h / 0.055)
		var smat := B.color(Color(0.75, 0.72, 0.66), 0.7)
		for i in slats:
			if kind == "blind" or i < slats - 7:
				B.box(geo, Vector3(w - 0.12, 0.04, 0.006), Vector3(cx, yt - 0.08 - i * 0.055, -0.08), smat, false, "hard").rotation.x = 0.5


func _entrance() -> void:
	# Bronze-framed glass door (x -3.0..-2.0) with a fixed side light and a transom with the number.
	var fr: Material = m.bronze
	for sx in [-3.06, -2.0, -1.54]:
		B.box(geo, Vector3(0.08, 2.6, 0.14), Vector3(sx, 1.3, 0.0), fr, true)
	B.box(geo, Vector3(1.6, 0.08, 0.14), Vector3(-2.3, 2.32, 0.0), fr, false)
	B.box(geo, Vector3(1.6, 0.06, 0.14), Vector3(-2.3, 2.57, 0.0), fr, false)
	var side := B.glass(geo, Vector3(0.42, 2.24, 0.012), Vector3(-1.77, 1.16, 0.0), 0.0, m.rain_glass)
	side.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.box(geo, Vector3(0.44, 0.12, 0.1), Vector3(-1.77, 0.06, 0.0), fr, false)
	var tr := B.glass(geo, Vector3(1.48, 0.17, 0.012), Vector3(-2.3, 2.445, 0.0), 0.0, m.glass, false)
	tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.text(geo, "31", Vector3(-2.5, 2.42, 0.012), 0.14, 0.0, Color(0.92, 0.9, 0.84), Hud.font_bold)
	lobby_door = Door.create(self, Vector3(-3.0, 0.0, 0.0), 0.98, 2.27, m.door_glass, 0.0, m.chrome)
	var panel := lobby_door.body.get_child(0) as MeshInstance3D
	panel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for st in [0.03, 0.95]:
		B.box(lobby_door.body, Vector3(0.06, 2.25, 0.06), Vector3(st, 1.135, 0), fr, false)
	B.box(lobby_door.body, Vector3(0.98, 0.2, 0.06), Vector3(0.49, 0.11, 0), fr, false)
	B.box(lobby_door.body, Vector3(0.98, 0.06, 0.06), Vector3(0.49, 2.24, 0), fr, false)
	for pz in [-0.06, 0.06]:
		_rod(lobby_door.body, Vector3(0.12, 1.0, pz), Vector3(0.86, 1.0, pz), 0.016, m.chrome)
	B.text(lobby_door.body, "PUSH", Vector3(0.49, 1.25, 0.032), 0.03, 0.0, Color(0.9, 0.9, 0.9), Hud.font_bold)
	# Threshold, canopy and a lantern under it.
	B.box(geo, Vector3(1.6, 0.02, 0.5), Vector3(-2.3, 0.01, 0.0), fr, false)
	B.cbox(geo, Vector3(2.8, 0.14, 1.15), Vector3(-2.3, 2.98, 0.72), m.stone, 0.03, false)
	for cx in [-3.55, -1.05]:
		_beam(geo, Vector3(cx, 2.4, 0.16), Vector3(cx, 2.9, 1.0), 0.05, 0.05, m.iron)
	B.box(geo, Vector3(0.16, 0.24, 0.16), Vector3(-3.55, 2.2, 0.26), m.iron, false)
	B.box(geo, Vector3(0.12, 0.18, 0.12), Vector3(-3.55, 2.2, 0.26), B.emissive(Color(1.0, 0.78, 0.5), 3.0), false)
	var lantern := B.omni(geo, Vector3(-3.4, 2.1, 0.6), Color(1.0, 0.74, 0.46), 1.4, 5.0, true)
	lantern.light_volumetric_fog_energy = 1.2
	# House number and the intercom (16 buttons, a speaker and a small camera of its own).
	B.text(geo, "31", Vector3(-4.1, 2.25, 0.16), 0.28, 0.0, Color(0.75, 0.57, 0.3), Hud.font_bold)
	B.text(geo, "MARLOWE COURT", Vector3(-2.3, 3.13, 1.3), 0.11, 0.0, Color(0.85, 0.82, 0.75), Hud.font_bold)
	B.cbox(geo, Vector3(0.2, 0.42, 0.025), Vector3(-1.2, 1.4, 0.16), m.steel, 0.006, false)
	for row in 8:
		for col in 2:
			B.cylinder(geo, 0.009, 0.01, Vector3(-1.25 + col * 0.1, 1.56 - row * 0.034, 0.175), m.chrome).rotation.x = PI * 0.5
			B.box(geo, Vector3(0.05, 0.018, 0.002), Vector3(-1.22 + col * 0.1, 1.56 - row * 0.034, 0.174), m.paper, false)
	for gy in 4:
		B.box(geo, Vector3(0.1, 0.006, 0.002), Vector3(-1.2, 1.25 - gy * 0.015, 0.174), m.black, false)
	_sphere(geo, 0.008, Vector3(-1.2, 1.59, 0.175), m.lens)
	# A doormat inside, and wet prints where people have come in from the rain.
	B.box(geo, Vector3(1.2, 0.015, 0.6), Vector3(-2.5, 0.0075, -0.55), m.coir, false)
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.5, 0.35)
	for wp in [Vector3(-2.3, 0.004, -1.2), Vector3(-2.0, 0.004, -1.9), Vector3(-1.7, 0.004, -2.6)]:
		var p := MeshInstance3D.new()
		p.mesh = pm
		p.material_override = m.puddle
		p.set_instance_shader_parameter("seed", rng.randf() * 10.0)
		geo.add_child(p)
		p.position = wp


# ---------------------------------------------------------------- lobby

func _lobby() -> void:
	B.slab(geo, -5.0, -10.0, 2.0, -0.15, 0.0, 0.3, m.terrazzo)
	B.wall(geo, Vector2(-5.1, -8.5), Vector2(-5.1, -0.15), 0.0, CEIL, 0.2, m.lobby_wall)
	B.wall(geo, Vector2(-5.0, -10.1), Vector2(2.0, -10.1), 0.0, CEIL, 0.2, m.lobby_wall, [[4.0, 1.2, 0.0, 2.2]])
	B.wall(geo, Vector2(2.1, -10.0), Vector2(2.1, -0.15), 0.0, CEIL, 0.2, m.lobby_wall)
	B.slab(geo, -5.2, -10.2, 2.2, -0.15, CEIL + 0.3, 0.3, m.ceiling, "hard", false)
	# Old green tiles to dado height, a wooden rail, skirting.
	B.box(geo, Vector3(0.012, 1.1, 8.35), Vector3(-4.994, 0.55, -4.325), m.green_tile, false)
	B.box(geo, Vector3(0.012, 1.1, 9.85), Vector3(1.994, 0.55, -5.075), m.green_tile, false)
	for seg in [[-5.0, -1.6], [-0.4, 2.0]]:
		B.box(geo, Vector3(seg[1] - seg[0], 1.1, 0.012), Vector3((seg[0] + seg[1]) * 0.5, 0.55, -9.994), m.green_tile, false)
		B.box(geo, Vector3(seg[1] - seg[0], 0.05, 0.03), Vector3((seg[0] + seg[1]) * 0.5, 1.12, -9.985), m.oak, false)
	B.box(geo, Vector3(0.03, 0.05, 8.35), Vector3(-4.985, 1.12, -4.325), m.oak, false)
	B.box(geo, Vector3(0.03, 0.05, 9.85), Vector3(1.985, 1.12, -5.075), m.oak, false)
	# Two fluorescent fittings; the one by the lift buzzes and stutters (home.gd drives it).
	var t1 := _fluoro(geo, Vector3(-2.6, CEIL - 0.045, -2.8), 1.25, 0.0, B.emissive(Color(0.95, 0.97, 0.9), 2.2))
	t1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l1 := B.omni(geo, Vector3(-2.6, CEIL - 0.35, -2.8), Color(0.92, 0.96, 0.88), 1.1, 6.5, true)
	l1.light_volumetric_fog_energy = 0.3
	lobby_tube = _fluoro(geo, Vector3(-1.2, CEIL - 0.045, -7.4), 1.25, 0.0, B.emissive(Color(0.9, 0.97, 0.92), 2.0))
	lobby_light = B.omni(geo, Vector3(-1.2, CEIL - 0.35, -7.4), Color(0.86, 0.96, 0.9), 1.2, 6.5, true)
	lobby_light.light_volumetric_fog_energy = 0.3
	# Mailboxes: a 4 x 4 bank on the west wall, floors 1 to 4 bottom to top, A to D left to right.
	B.cbox(geo, Vector3(0.12, 1.08, 1.4), Vector3(-4.94, 0.92, -5.16), m.steel, 0.01, true)
	var door_mat := B.color(Color(0.55, 0.56, 0.58), 0.35, 0.9)
	for fl in 4:
		for col in 4:
			var ry := 0.55 + fl * 0.25
			var cz := -4.68 - col * 0.32
			B.box(geo, Vector3(0.008, 0.215, 0.29), Vector3(-4.876, ry, cz), door_mat, false)
			B.box(geo, Vector3(0.004, 0.012, 0.15), Vector3(-4.871, ry + 0.065, cz), m.black, false)
			B.box(geo, Vector3(0.004, 0.022, 0.012), Vector3(-4.871, ry - 0.02, cz - 0.11), m.brass, false)
			var label := "%d%s" % [fl + 1, ["A", "B", "C", "D"][col]]
			B.text(geo, label, Vector3(-4.869, ry - 0.06, cz + 0.06), 0.03, 90.0, Color(0.1, 0.1, 0.1), Hud.font_bold)
	B.text(geo, "VALE", Vector3(-4.869, 1.24, -4.94), 0.018, 90.0, Color(0.15, 0.15, 0.15), Hud.font_regular)
	mail_note = Node3D.new()
	geo.add_child(mail_note)
	mail_note.position = Vector3(-4.86, 1.365, -5.0)
	var note := B.box(mail_note, Vector3(0.05, 0.004, 0.11), Vector3(0.02, 0, 0), m.paper, false)
	note.rotation.z = -0.25
	mailbox_use = Interactable.create(geo, Vector3(0.3, 0.32, 0.4), Vector3(-4.78, 1.3, -5.0), "Check the mailbox")
	mailbox_use.enabled = false
	# A shelf of parcels and junk mail under the bank.
	B.box(geo, Vector3(0.3, 0.03, 1.4), Vector3(-4.85, 0.3, -5.16), m.oak, false)
	B.prop(geo, "cardboard_box_01", Vector3(-4.76, 0.315, -5.5), 80.0, 0.45, false)
	for fy in 5:
		var fl2 := B.box(geo, Vector3(0.21, 0.004, 0.15), Vector3(-4.82, 0.32 + fy * 0.005, -4.85 + rng.randf_range(-0.04, 0.04)), m.paper, false)
		fl2.rotation.y = rng.randf_range(-0.4, 0.4)
	# Noticeboard.
	B.cbox(geo, Vector3(0.03, 0.82, 1.32), Vector3(-4.985, 1.55, -3.25), m.oak, 0.008, false)
	B.box(geo, Vector3(0.012, 0.74, 1.24), Vector3(-4.966, 1.55, -3.25), m.cork, false)
	var notes := [
		[Vector3(0, 1.75, -3.6), Vector2(0.24, 0.3), "ELEVATOR OUT OF ORDER\n\nRepair scheduled for Monday. Please use the stairs.\n\n- Management", Hud.font_bold, 0.016],
		[Vector3(0, 1.72, -3.12), Vector2(0.2, 0.16), "TRASH OUT\nTHURSDAY\nNIGHT", Hud.font_bold, 0.022],
		[Vector3(0, 1.38, -3.55), Vector2(0.21, 0.24), "FIRE DOORS MUST BE KEPT CLOSED AT ALL TIMES", Hud.font_bold, 0.018],
		[Vector3(0, 1.4, -3.05), Vector2(0.2, 0.24), "Has anyone else heard someone on the stairs late at night?\n- 2C", Hud.font_hand, 0.026],
		[Vector3(0, 1.73, -2.78), Vector2(0.15, 0.2), "PIANO LESSONS\nbeginners welcome\nask for Ines, 1D", Hud.font_regular, 0.016],
	]
	for n in notes:
		var np: Vector3 = n[0]
		var ns: Vector2 = n[1]
		var paper := B.box(geo, Vector3(0.003, ns.y, ns.x), Vector3(-4.958, np.y, np.z), m.paper, false)
		paper.rotation.x = rng.randf_range(-0.04, 0.04)
		B.text(geo, n[2], Vector3(-4.955, np.y + ns.y * 0.5 - 0.03, np.z), n[4], 90.0, Color(0.1, 0.1, 0.12), n[3], ns.x - 0.03).vertical_alignment = VERTICAL_ALIGNMENT_TOP
		_sphere(geo, 0.006, Vector3(-4.954, np.y + ns.y * 0.5 - 0.015, np.z), B.color(Color(0.8, 0.1, 0.1), 0.4))
	# The lift: closed doors, dead indicator, a taped sign.
	_elevator(-1.0, 0.0, -10.0)
	_radiator(Vector3(1.94, 0.0, -4.2), 1.0, -90.0)
	_no_shadow(B.prop(geo, "potted_plant_01", Vector3(1.55, 0, -1.0), 30.0, 1.0, true))
	B.extinguisher(geo, Vector3(1.88, 0, -8.6), -90.0)
	# Over the stair door, on the stairwell wall's hall face (x = -4.8).
	B.text(geo, "STAIRS  FLOORS 2 - 4", Vector3(-4.789, 2.6, -9.25), 0.05, 90.0, Color(0.1, 0.1, 0.1), Hud.font_bold)
	_skirt(-4.99, -8.5, -4.99, -0.2, 0.0, m.oak)
	_skirt(1.99, -10.0, 1.99, -0.2, 0.0, m.oak)
	_switch(Vector3(-4.99, 1.25, -1.0), 90.0)


## A fluorescent fitting: housing and a glowing diffuser (returned).
func _fluoro(parent: Node3D, pos: Vector3, length: float, rot_y: float, tube: Material) -> MeshInstance3D:
	var hb := B.box(parent, Vector3(length, 0.08, 0.24), pos, m.white_plastic, false, "hard", rot_y)
	hb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var t := B.box(parent, Vector3(length - 0.06, 0.025, 0.17), pos + Vector3(0, -0.05, 0), tube, false, "hard", rot_y)
	t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return t


## Lift doors in a wall facing +Z, centred at cx, floor y, wall face zf.
func _elevator(cx: float, y: float, zf: float) -> void:
	B.box(geo, Vector3(1.4, 2.4, 0.05), Vector3(cx, y + 1.2, zf - 0.5), m.dark, false)
	for side in [-1.0, 1.0]:
		B.box(geo, Vector3(0.5, 2.12, 0.04), Vector3(cx + side * 0.252, y + 1.06, zf - 0.09), m.steel, false)
		B.cbox(geo, Vector3(0.1, 2.3, 0.06), Vector3(cx + side * 0.6, y + 1.15, zf + 0.02), m.steel, 0.01, false)
	B.blocker(geo, Vector3(1.1, 2.2, 0.1), Vector3(cx, y + 1.1, zf - 0.1))
	B.cbox(geo, Vector3(1.3, 0.12, 0.06), Vector3(cx, y + 2.24, zf + 0.02), m.steel, 0.01, false)
	B.box(geo, Vector3(0.4, 0.12, 0.02), Vector3(cx, y + 2.45, zf + 0.01), m.black, false)
	B.cbox(geo, Vector3(0.1, 0.24, 0.015), Vector3(cx + 0.88, y + 1.12, zf + 0.008), m.steel, 0.004, false)
	for by in [0.05, -0.05]:
		B.cylinder(geo, 0.018, 0.012, Vector3(cx + 0.88, y + 1.12 + by, zf + 0.02), m.grey_plastic).rotation.x = PI * 0.5
	var sign_root := Node3D.new()
	geo.add_child(sign_root)
	sign_root.position = Vector3(cx - 0.05, y + 1.5, zf - 0.066)
	sign_root.rotation.z = 0.04
	B.box(sign_root, Vector3(0.3, 0.4, 0.002), Vector3.ZERO, m.paper, false)
	B.text(sign_root, "OUT OF\nORDER", Vector3(0, 0.08, 0.002), 0.05, 0.0, Color(0.6, 0.05, 0.04), Hud.font_bold)
	B.text(sign_root, "Repair scheduled.\nSorry for any\ninconvenience.", Vector3(0, -0.09, 0.002), 0.018, 0.0, Color(0.1, 0.1, 0.1), Hud.font_regular)
	for tx in [-0.13, 0.13]:
		B.box(sign_root, Vector3(0.07, 0.025, 0.003), Vector3(tx, 0.2, 0.001), B.color(Color(0.85, 0.8, 0.6), 0.3), false)


# ---------------------------------------------------------------- stairwell

func _stairwell() -> void:
	B.slab(geo, -9.0, -14.0, -5.0, -8.0, 0.0, 0.3, m.stair, "concrete")
	var labels := ["1", "2", "3", "4"]
	for k in 4:
		var y := 3.0 * k
		if k > 0:
			B.slab(geo, -9.0, -10.5, -5.0, -8.0, y, 0.22, m.stair, "concrete")
		var h := CEIL if k == 3 else 3.0
		B.wall(geo, Vector2(-4.9, -14.2), Vector2(-4.9, -7.9), y, h, 0.2, m.stair_wall, [[4.95, 1.5, 0.0, 2.4 if k == 0 else 2.2]])
		B.wall(geo, Vector2(-8.99, -14.0), Vector2(-8.99, -8.0), y, h, 0.02, m.stair_wall, [[0.5, 0.7, 1.9, 2.85]] if k < 3 else [])
		B.box(geo, Vector3(4.0, h, 0.2), Vector3(-7.0, y + h * 0.5, -14.1), m.stair_wall)
		B.box(geo, Vector3(4.0, h, 0.2), Vector3(-7.0, y + h * 0.5, -7.9), m.stair_wall)
		# A dark painted band at the bottom of the landing walls.
		B.box(geo, Vector3(0.012, 1.0, 2.5), Vector3(-8.98, y + 0.5, -9.25), B.color(Color(0.3, 0.36, 0.38), 0.55), false)
		B.box(geo, Vector3(4.0, 1.0, 0.012), Vector3(-7.0, y + 0.5, -7.995), B.color(Color(0.3, 0.36, 0.38), 0.55), false)
		B.text(geo, labels[k], Vector3(-6.2, y + 1.75, -7.993), 0.55, 180.0, Color(0.85, 0.82, 0.74), Hud.font_bold)
		# Landing light: a caged bulkhead on the south wall.
		var lx: float = -8.0 if k % 2 == 0 else -6.6
		var lamp := B.prop(geo, "industrial_caged_sconce", Vector3(lx, y + 2.25, -8.09), 180.0, 1.0, false, "!sconce_a$")
		lamp.name = "StairLamp%d" % k
		var sl := B.omni(geo, Vector3(lx, y + 2.1, -8.35), Color(1.0, 0.84, 0.6), 0.9 if k != 2 else 0.35, 6.0, true)
		sl.light_volumetric_fog_energy = 0.4
		sl.distance_fade_enabled = true   # one stairwell at a time: far landings cost nothing
		sl.distance_fade_begin = 16.0
		sl.distance_fade_shadow = 9.0
		sl.distance_fade_length = 4.0
		if k < 3:
			# Flights up to the next floor, the half-landing between them and its little window.
			_stair_flight(Vector3(-8.0, y, -10.5), Vector3(-8.0, y + 1.5, -13.0), 1.9, 9)
			B.slab(geo, -9.0, -14.0, -5.0, -13.0, y + 1.5, 0.22, m.stair, "concrete")
			_stair_flight(Vector3(-6.0, y + 1.5, -13.0), Vector3(-6.0, y + 3.0, -10.5), 1.9, 9)
			var wy := y + 2.375
			B.box(geo, Vector3(0.06, 0.06, 0.72), Vector3(-8.97, wy - 0.47, -13.5), m.stair_wall, false)
			# Frosted glass: the window faces the brick of the building next door, a hand's width away
			# (it was an open hole onto that brick). The glass glows faintly with the light well's
			# cold light, and that light falls in from the pane.
			var pane := B.box(geo, Vector3(0.012, 0.95, 0.7), Vector3(-8.995, wy, -13.5), B.emissive(Color(0.42, 0.47, 0.56), 0.2), false)
			pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# A painted steel frame: sides, head, a middle rail and the upright.
			for fz in [-13.84, -13.16]:
				B.box(geo, Vector3(0.04, 0.95, 0.035), Vector3(-8.97, wy, fz), m.iron, false)
			for fy in [0.46, 0.0]:
				B.box(geo, Vector3(0.04, 0.035, 0.7), Vector3(-8.97, wy + fy, -13.5), m.iron, false)
			B.box(geo, Vector3(0.03, 0.95, 0.025), Vector3(-8.975, wy, -13.5), m.iron, false)
			var wl := B.spot(geo, Vector3(-8.93, wy, -13.5), Color(0.55, 0.62, 0.8), 0.5, 2.6, 55.0, false)
			wl.rotation_degrees = Vector3(-8, -90, 0)
			wl.light_volumetric_fog_energy = 0.0
			# Solid balustrade between the flights, with a wooden handrail on top.
			var by := 0.0 if k == 0 else y - 0.3
			B.extrude(geo, PackedVector2Array([Vector2(-10.5, by), Vector2(-13.0, by if k == 0 else y + 1.2), Vector2(-13.0, y + 2.45), Vector2(-10.5, y + 0.95)]), 0.12, Vector3(-7.0, 0, 0), m.stair_wall, 0.0, true)
			B.extrude(geo, PackedVector2Array([Vector2(-13.0, y + 1.2), Vector2(-10.5, y + 2.7), Vector2(-10.5, y + 3.95), Vector2(-13.0, y + 2.45)]), 0.12, Vector3(-7.0, 0, 0), m.stair_wall, 0.0, true)
			_beam(geo, Vector3(-7.0, y + 0.99, -10.45), Vector3(-7.0, y + 2.49, -13.0), 0.16, 0.05, m.oak)
			_beam(geo, Vector3(-7.0, y + 2.49, -13.0), Vector3(-7.0, y + 3.99, -10.5), 0.16, 0.05, m.oak)
			# Wall rails.
			_rod(geo, Vector3(-8.93, y + 0.9, -10.6), Vector3(-8.93, y + 2.4, -13.0), 0.02, m.iron)
			_rod(geo, Vector3(-5.07, y + 2.4, -13.0), Vector3(-5.07, y + 3.9, -10.6), 0.02, m.iron)
			# Half-landing light, except on the second flight where it has died.
			if k != 1:
				var ml := B.omni(geo, Vector3(-7.0, y + 3.6, -13.6), Color(1.0, 0.84, 0.6), 0.6, 5.0, true)
				ml.distance_fade_enabled = true
				ml.distance_fade_begin = 16.0
				ml.distance_fade_shadow = 9.0
				ml.distance_fade_length = 4.0
				ml.light_volumetric_fog_energy = 0.3
			var hl := B.prop(geo, "industrial_caged_sconce", Vector3(-7.0, y + 3.75, -13.91), 0.0, 1.0, false, "!sconce_a$")
			if k == 1:
				_unlit(hl)   # the dead one: a cold bulb
			B.decal(geo, "leak_013a_grime", Vector3(-8.95, y + 2.6, -11.5), Vector3(1.2, 0.3, 1.6), Vector3.RIGHT, Color(1, 1, 1, 0.6))
	# The top landing: a guard wall over the drop to the half-landing below, and the ceiling.
	B.box(geo, Vector3(2.0, 1.0, 0.12), Vector3(-8.0, F + 0.5, -10.56), m.stair_wall)
	B.box(geo, Vector3(2.04, 0.05, 0.16), Vector3(-8.0, F + 1.02, -10.56), m.oak, false)
	B.slab(geo, -9.2, -14.2, -4.8, -7.8, F + CEIL + 0.3, 0.3, m.ceiling, "hard", false)
	# Under the first flight: a fenced-off corner with bikes' worth of junk.
	B.blocker(geo, Vector3(1.9, 1.4, 3.5), Vector3(-6.0, 0.7, -12.25))
	B.prop(geo, "cardboard_box_01", Vector3(-6.3, 0, -12.9), 10.0, 0.8, false)
	B.prop(geo, "wooden_crate_01", Vector3(-5.6, 0, -13.4), -20.0, 0.7, false)
	B.prop(geo, "plastic_crate_02", Vector3(-6.4, 0, -11.9), 75.0, 0.8, false)
	OfficeDressing.sit(B.prop(geo, "wooden_broom", Vector3(-5.3, 0, -12.2), 0.0, 1.0, false), 0.0)
	B.prop(geo, "trashbag", Vector3(-5.6, 0, -11.2), 120.0, 0.8, false)
	# Fire doors: floors 2 and 3 locked, the 4th floor's wedged open.
	for k2: int in [1, 2, 3]:
		var fy := 3.0 * k2
		B.box(geo, Vector3(0.06, 2.2, 0.5), Vector3(-4.9, fy + 1.1, -8.75), m.fire_door)
		B.box(geo, Vector3(0.07, 0.9, 0.34), Vector3(-4.9, fy + 1.45, -8.75), m.wired, false)
		B.box(geo, Vector3(0.08, 0.1, 1.5), Vector3(-4.9, fy + 2.2, -9.25), m.fire_door, false)
		B.text(geo, labels[k2], Vector3(-5.02, fy + 2.5, -9.25), 0.3, -90.0, Color(0.85, 0.82, 0.74), Hud.font_bold)
		if k2 < 3:
			var d := Door.create(geo, Vector3(-4.9, fy, -10.0), 1.0, 2.15, m.fire_door, -90.0, m.steel)
			d.locked = true
			d.locked_message = "Not my floor."
			B.box(d.body, Vector3(0.22, 0.55, 0.055), Vector3(0.5, 1.45, 0), m.wired, false)
			_fire_sign(d.body, Vector3(0.5, 1.05, 0.026), 0.0)
			stair_doors.append(d)
		else:
			# Propped open against the corridor wall with a rubber wedge.
			var leaf := Node3D.new()
			geo.add_child(leaf)
			leaf.position = Vector3(-4.9, fy, -10.0)
			leaf.rotation.y = deg_to_rad(-90.0 + 92.0)
			B.box(leaf, Vector3(0.98, 2.13, 0.045), Vector3(0.5, 1.075, 0.06), m.fire_door, true)
			B.box(leaf, Vector3(0.22, 0.55, 0.055), Vector3(0.5, 1.45, 0.06), m.wired, false)
			_fire_sign(leaf, Vector3(0.5, 1.05, 0.087), 0.0)
			B.box(geo, Vector3(0.1, 0.04, 0.14), Vector3(-3.9, fy + 0.02, -9.85), m.rubber, false).rotation.z = 0.2


func _fire_sign(parent: Node3D, pos: Vector3, yaw: float) -> void:
	var s := B.cylinder(parent, 0.08, 0.004, pos, B.color(Color(0.1, 0.25, 0.6), 0.4))
	s.rotation = Vector3(PI * 0.5, deg_to_rad(yaw), 0)
	B.text(parent, "FIRE DOOR\nKEEP CLOSED", pos + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0, 0, 0.004), 0.017, yaw, Color(0.95, 0.95, 0.95), Hud.font_bold)


## One flight of solid concrete stairs from `bottom` to `top` (axis-aligned run), with its sloped
## underside and an invisible ramp to walk on.
func _stair_flight(bottom: Vector3, top: Vector3, width: float, n: int) -> void:
	var d := Vector3(top.x - bottom.x, 0, top.z - bottom.z)
	var run := d.length()
	var dir := d / run
	var rise := top.y - bottom.y
	var yaw := rad_to_deg(atan2(dir.x, dir.z))
	var tread := run / n
	var riser := rise / n
	for i in n:
		var c := bottom + dir * (tread * (i + 0.5))
		var ytop := bottom.y + riser * (i + 1)
		var hgt := riser + 0.12
		B.box(geo, Vector3(width, hgt, tread + 0.01), Vector3(c.x, ytop - hgt * 0.5, c.z), m.stair, false, "concrete", yaw)
		var nose := bottom + dir * (tread * i + 0.03)
		B.box(geo, Vector3(width - 0.06, 0.008, 0.06), Vector3(nose.x, ytop + 0.004, nose.z), m.nosing, false, "hard", yaw)
	var slope := top - bottom
	var bs := _basis_along(slope)
	var under := B.box(geo, Vector3(width, 0.2, slope.length()), (bottom + top) * 0.5 - bs.y * 0.22, m.stair_under, false)
	under.basis = bs
	_ramp(bottom, top, width, riser * 0.5)


# ---------------------------------------------------------------- 4th-floor corridor

func _corridor() -> void:
	var cy := F + 2.6
	B.slab(geo, -5.0, -10.0, 11.0, -8.5, F, 0.3, m.carpet, "carpet")
	B.slab(geo, -5.0, -10.2, 11.0, -8.4, cy + 0.3, 0.3, m.ceiling, "hard", false)
	B.wall(geo, Vector2(-4.8, -8.5), Vector2(11.0, -8.5), F, 3.0, 0.2, m.wallpaper, [[2.8, 1.0, 0.0, 2.17], [9.2, 1.0, 0.0, 2.17]])
	B.wall(geo, Vector2(-4.8, -10.1), Vector2(11.0, -10.1), F, 3.0, 0.2, m.wallpaper, [[3.8, 1.2, 0.0, 2.2], [9.2, 1.0, 0.0, 2.17], [13.3, 1.0, 0.0, 2.17]])
	B.wall(geo, Vector2(10.99, -10.0), Vector2(10.99, -8.6), F, 2.6, 0.02, m.wallpaper, [[0.75, 0.6, 1.0, 2.2]])
	# Painted panelling to dado height, rails and skirting.
	var pan := B.color(Color(0.2, 0.26, 0.24), 0.5)
	for zr in [[-8.6, -1.0, [[-5.0, -2.5], [-1.5, 3.9], [4.9, 11.0]]], [-10.0, 1.0, [[-5.0, -1.6], [-0.4, 3.9], [4.9, 8.0], [9.0, 11.0]]]]:
		var zf: float = zr[0]
		var sg: float = zr[1]
		for seg in zr[2]:
			var x0: float = seg[0]
			var x1: float = seg[1]
			B.box(geo, Vector3(x1 - x0, 0.9, 0.014), Vector3((x0 + x1) * 0.5, F + 0.45, zf + sg * 0.007), pan, false)
			B.box(geo, Vector3(x1 - x0, 0.05, 0.03), Vector3((x0 + x1) * 0.5, F + 0.92, zf + sg * 0.015), m.oak, false)
			B.box(geo, Vector3(x1 - x0, 0.03, 0.02), Vector3((x0 + x1) * 0.5, F + 2.25, zf + sg * 0.01), m.oak, false)
			_skirt(x0, zf + sg * 0.02, x1, zf + sg * 0.02, F, m.oak)
	# Doors: 4A and 4B on the south side, 4C and 4D on the north. Only 4B's is outside `geo`.
	var d4a := Door.create(geo, Vector3(-2.45, F, -8.5), 0.9, 2.15, m.door_paint, 0.0, m.brass)
	d4a.locked = true
	_apt_door(d4a, "4A", -1.0)
	door_4b = Door.create(self, Vector3(3.95, F, -8.5), 0.9, 2.15, m.door_4b, 0.0, m.brass)
	for stx: float in [3.915, 4.885]:
		B.box(geo, Vector3(0.075, 2.17, 0.03), Vector3(stx, F + 1.085, -8.545), m.oak, false)
	B.box(geo, Vector3(1.05, 0.05, 0.03), Vector3(4.4, F + 2.17, -8.545), m.oak, false)
	door_4b._swing_sign = -1.0 # opens into the flat by default
	door_4b.open_sound = "door_unlock"
	_apt_door(door_4b, "4B", -1.0)
	door_4c = Door.create(geo, Vector3(3.95, F, -10.1), 0.9, 2.15, m.door_paint, 0.0, m.brass)
	door_4c.locked = true
	_apt_door(door_4c, "4C", 1.0)
	var d4d := Door.create(geo, Vector3(8.05, F, -10.1), 0.9, 2.15, m.door_paint, 0.0, m.brass)
	d4d.locked = true
	_apt_door(d4d, "4D", 1.0)
	for frame in [[-2.0, -8.61], [4.4, -8.61], [4.4, -9.99], [8.5, -9.99]]:
		_architrave(frame[0], frame[1])
	# Mats, a pile of flyers at 4D (nobody home), a print, the lift.
	B.box(geo, Vector3(0.8, 0.012, 0.5), Vector3(4.4, F + 0.006, -9.0), m.coir, false)
	B.box(geo, Vector3(0.8, 0.012, 0.5), Vector3(4.4, F + 0.006, -9.55), B.color(Color(0.3, 0.12, 0.1), 0.95), false)
	B.text(geo, "WELCOME", Vector3(4.4, F + 0.013, -9.55), 0.07, 0.0, Color(0.75, 0.62, 0.4), Hud.font_bold).rotation.x = -PI * 0.5
	for fy in 6:
		var fl := B.box(geo, Vector3(0.21, 0.004, 0.15), Vector3(8.5 + rng.randf_range(-0.15, 0.15), F + 0.003 + fy * 0.004, -9.7 + rng.randf_range(-0.1, 0.1)), m.paper, false)
		fl.rotation.y = rng.randf_range(-1.0, 1.0)
	_print(Vector3(1.4, F + 1.6, -9.985), 0.5, 0.65, 0.0, Color(0.35, 0.42, 0.36), m.oak)
	_print(Vector3(7.0, F + 1.6, -8.615), 0.6, 0.45, 180.0, Color(0.5, 0.38, 0.3), m.oak)
	_elevator(-1.0, F, -10.0)
	_radiator(Vector3(-4.0, F, -8.64), 0.9, 180.0)
	B.extinguisher(geo, Vector3(-4.5, F, -9.75), 0.0)
	# The light under 4C's door, and the strip of it showing in the gap.
	# Shadowed, so the closed door holds it in (it lit the door panel from behind, as if the door
	# were paper); when the door opens in the ending it pours out through the doorway.
	light_4c = B.omni(geo, Vector3(4.4, F + 0.12, -10.45), Color(1.0, 0.72, 0.42), 0.9, 1.9, true)
	light_4c.light_volumetric_fog_energy = 0.0
	# What gets out under the door: a low fan of light across the hall floor, aimed away from it.
	var spill := B.spot(geo, Vector3(4.4, F + 0.03, -10.07), Color(1.0, 0.72, 0.42), 0.5, 1.3, 75.0, false)
	spill.rotation_degrees = Vector3(-28, 180, 0)
	spill.light_volumetric_fog_energy = 0.0
	var gap := B.box(geo, Vector3(0.84, 0.012, 0.03), Vector3(4.4, F + 0.006, -10.12), B.emissive(Color(1.0, 0.7, 0.4), 1.6), false)
	gap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Ceiling lights on 4B's circuit, the exit sign on its battery, timer buttons by the doors.
	for lx in [-2.5, 3.0, 8.6]:
		var shade := _glow(Color(1.0, 0.86, 0.66), 2.2, corridor_emissives)
		var fit := B.cylinder(geo, 0.17, 0.05, Vector3(lx, cy - 0.025, -9.25), m.white_plastic)
		fit.scale = Vector3(1.0, 1.0, 0.7)
		var bulb := B.cylinder(geo, 0.14, 0.02, Vector3(lx, cy - 0.055, -9.25), shade)
		bulb.scale = Vector3(1.0, 1.0, 0.7)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# All three shadowed: the one by the stair door lit the stairwell through the wall.
		var cl := B.omni(geo, Vector3(lx, cy - 0.3, -9.25), Color(1.0, 0.82, 0.6), 0.9, 5.5, true)
		cl.light_volumetric_fog_energy = 0.2
		corridor_lights.append(cl)
	B.box(geo, Vector3(0.04, 0.16, 0.36), Vector3(-4.78, F + 2.32, -9.25), B.emissive(Color(0.1, 0.9, 0.35), 1.6), false)
	B.text(geo, "EXIT", Vector3(-4.755, F + 2.32, -9.25), 0.08, 90.0, Color(0.95, 1.0, 0.95), Hud.font_bold, 0.0, true)
	# The sign's glow, aimed into the corridor: as a bare point it also lit the stairwell behind the
	# wall, a green glow there with no sign.
	var ex := B.spot(geo, Vector3(-4.7, F + 2.2, -9.25), Color(0.2, 1.0, 0.45), 0.25, 2.5, 70.0, false)
	ex.rotation_degrees = Vector3(-25, -90, 0)
	ex.light_volumetric_fog_energy = 0.0
	for tb in [[-1.35, -8.6, 180.0], [5.05, -8.6, 180.0], [5.05, -10.0, 0.0]]:
		var bz: float = tb[1] + (0.01 if tb[2] == 0.0 else -0.01)
		B.cbox(geo, Vector3(0.07, 0.07, 0.015), Vector3(tb[0], F + 1.25, bz), m.white_plastic, 0.004, false, tb[2])
		var dot := B.box(geo, Vector3(0.025, 0.025, 0.012), Vector3(tb[0], F + 1.25, bz + (0.008 if tb[2] == 0.0 else -0.008)), _glow(Color(1.0, 0.45, 0.1), 1.5, corridor_emissives), false)
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The end window (rain glass onto the alley) and a cold light out there.
	var g := B.box(geo, Vector3(0.012, 1.1, 0.5), Vector3(11.1, F + 1.6, -9.25), m.rain_glass, false)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for wz in [-9.52, -8.98]:
		B.box(geo, Vector3(0.1, 1.2, 0.06), Vector3(11.05, F + 1.6, wz), m.frame_white, false)
	B.box(geo, Vector3(0.12, 0.06, 0.6), Vector3(11.05, F + 1.6, -9.25), m.frame_white, false)
	B.box(geo, Vector3(0.18, 0.05, 0.64), Vector3(10.92, F + 1.0, -9.25), m.frame_white, false)
	B.cylinder(geo, 0.065, 0.035, Vector3(1.0, cy - 0.0175, -9.25), m.white_plastic)


## Panels, number, peephole and kick plate on a flat's front door. `corridor_side` is the side of
## the door (its local z) that faces the corridor.
func _apt_door(d: Door, label: String, corridor_side: float) -> void:
	var panel := d.body.get_child(0) as MeshInstance3D
	var mat := panel.material_override
	for sd in [-1.0, 1.0]:
		B.cbox(d.body, Vector3(0.62, 0.92, 0.012), Vector3(0.45, 1.5, sd * 0.026), mat, 0.006, false)
		B.cbox(d.body, Vector3(0.62, 0.72, 0.012), Vector3(0.45, 0.55, sd * 0.026), mat, 0.006, false)
	B.text(d.body, label, Vector3(0.45, 1.86, corridor_side * 0.034), 0.09, 0.0 if corridor_side > 0.0 else 180.0, Color(0.8, 0.62, 0.32), Hud.font_bold)
	var ph := B.cylinder(d.body, 0.011, 0.07, Vector3(0.45, 1.56, 0), m.brass)
	ph.rotation.x = PI * 0.5
	B.box(d.body, Vector3(0.8, 0.18, 0.003), Vector3(0.45, 0.12, corridor_side * 0.024), m.brass, false)
	for ky in [1.08, 1.42]:
		B.cylinder(d.body, 0.022, 0.01, Vector3(0.8, ky, corridor_side * 0.026), m.brass).rotation.x = PI * 0.5


func _architrave(x: float, z: float) -> void:
	for sx in [x - 0.52, x + 0.52]:
		B.box(geo, Vector3(0.08, 2.24, 0.02), Vector3(sx, F + 1.12, z), m.oak, false)
	B.box(geo, Vector3(1.12, 0.08, 0.02), Vector3(x, F + 2.21, z), m.oak, false)


# ---------------------------------------------------------------- 4C: Mr. Lindqvist's hallway

func _flat_4c() -> void:
	B.slab(geo, 3.4, -11.6, 5.4, -10.15, F, 0.3, m.oak)
	B.slab(geo, 3.4, -11.6, 5.4, -10.15, F + 2.6 + 0.3, 0.3, m.ceiling, "hard", false)
	B.wall(geo, Vector2(3.55, -11.6), Vector2(3.55, -10.2), F, 2.6, 0.1, m.lind_wall)
	B.wall(geo, Vector2(5.25, -11.6), Vector2(5.25, -10.2), F, 2.6, 0.1, m.lind_wall)
	B.wall(geo, Vector2(3.5, -11.6), Vector2(5.3, -11.6), F, 2.6, 0.1, m.lind_wall, [[1.0, 0.8, 0.0, 2.05]])
	B.box(geo, Vector3(0.6, 0.01, 1.2), Vector3(4.4, F + 0.005, -10.9), m.rug, false)
	# Coat stand with his coat and hat, an umbrella stand, a little table and its lamp.
	B.cylinder(geo, 0.015, 1.75, Vector3(3.8, F + 0.875, -10.5), m.oak)
	B.cylinder(geo, 0.15, 0.02, Vector3(3.8, F + 0.01, -10.5), m.oak)
	_coat(geo, Vector3(3.86, F + 1.68, -10.5), 0.44, 1.0, B.mat("wool_boucle", 2.0, Color(0.3, 0.27, 0.22)), 0.0, 0.16)
	# His felt hat on the top peg: crown, pinched top, ribbon band, a soft brim.
	var felt := B.mat("velour_velvet", 3.0, Color(0.16, 0.14, 0.12), 1.3)
	var hat := Node3D.new()
	geo.add_child(hat)
	hat.position = Vector3(3.8, F + 1.76, -10.5)
	hat.rotation = Vector3(0.12, 0.4, -0.08)
	var crown := _soft_cyl(hat, 0.075, 0.088, 0.11, Vector3(0, 0.07, 0), felt)
	crown.scale = Vector3(1.0, 1.0, 1.15)
	B.cushion(hat, Vector3(0.15, 0.03, 0.18), Vector3(0, 0.122, 0), felt, 0.6)
	var band := _soft_cyl(hat, 0.089, 0.09, 0.025, Vector3(0, 0.028, 0), B.color(Color(0.05, 0.045, 0.04), 0.5))
	band.scale = Vector3(1.0, 1.0, 1.15)
	B.cushion(hat, Vector3(0.34, 0.012, 0.38), Vector3(0, 0.012, 0), felt, 0.9)
	B.cylinder(geo, 0.09, 0.45, Vector3(5.0, F + 0.225, -10.5), m.brass)
	_rod(geo, Vector3(4.98, F + 0.1, -10.5), Vector3(5.05, F + 0.85, -10.45), 0.012, m.black)
	B.cbox(geo, Vector3(0.32, 0.03, 0.5), Vector3(5.02, F + 0.78, -11.2), m.oak, 0.008, false)
	for lx in [4.9, 5.14]:
		for lz in [-11.42, -10.98]:
			B.box(geo, Vector3(0.025, 0.78, 0.025), Vector3(lx, F + 0.39, lz), m.oak, false)
	B.cylinder(geo, 0.05, 0.22, Vector3(5.02, F + 0.9, -11.25), m.ceramic)
	var shade_m := B.emissive(Color(1.0, 0.78, 0.5), 1.4)
	shade_m.albedo_color = Color(0.9, 0.75, 0.55)
	_cone(geo, 0.08, 0.13, 0.16, Vector3(5.02, F + 1.08, -11.25), shade_m)
	var vl := B.omni(geo, Vector3(5.0, F + 1.2, -11.1), Color(1.0, 0.74, 0.46), 0.9, 3.0, true)
	vl.light_volumetric_fog_energy = 0.0
	_print(Vector3(3.61, F + 1.55, -10.9), 0.35, 0.45, 90.0, Color(0.45, 0.4, 0.3), m.brass)
	# The room beyond: an armchair facing an old television whose light flickers on the walls.
	B.slab(geo, 2.6, -14.6, 6.6, -11.6, F, 0.3, m.oak)
	B.slab(geo, 2.6, -14.6, 6.6, -11.6, F + 2.6 + 0.3, 0.3, m.ceiling, "hard", false)
	B.box(geo, Vector3(4.0, 2.6, 0.1), Vector3(4.6, F + 1.3, -14.6), m.lind_wall)
	B.box(geo, Vector3(0.1, 2.6, 3.0), Vector3(2.6, F + 1.3, -13.1), m.lind_wall)
	B.box(geo, Vector3(0.1, 2.6, 3.0), Vector3(6.6, F + 1.3, -13.1), m.lind_wall)
	B.prop(geo, "modern_arm_chair_01", Vector3(4.2, F, -12.6), 200.0, 1.0, false)
	B.prop(geo, "Television_01", Vector3(4.9, F + 0.5, -14.2), 20.0, 1.0, false)
	B.cbox(geo, Vector3(0.7, 0.5, 0.45), Vector3(4.9, F + 0.25, -14.3), m.oak, 0.01, false)
	tv_4c = B.omni(geo, Vector3(4.8, F + 0.9, -13.8), Color(0.5, 0.62, 1.0), 0.7, 4.0)
	tv_4c.light_volumetric_fog_energy = 0.0


# ---------------------------------------------------------------- 4B: Nora's flat

## A disabled Interactable at a world position (home.gd enables and wires it).
func _use(pos: Vector3, size: Vector3, prompt_text: String, hold := 0.0) -> Interactable:
	var i := Interactable.create(self, size, pos, prompt_text, hold)
	i.enabled = false
	return i


## The top of a prop, in world y (for setting things on tables).
## Turns off shadow casting on everything under `n` (leaves near lights throw huge shapes).
## Turns off the glow of a fixture's bulb (a dead lamp).
func _unlit(n: Node3D) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var g := mi as MeshInstance3D
		for i in g.get_surface_override_material_count():
			var mat := g.get_active_material(i)
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).emission_enabled:
				var off := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
				off.emission_enabled = false
				off.albedo_color = off.albedo_color.darkened(0.3)
				g.set_surface_override_material(i, off)


func _no_shadow(n: Node3D) -> Node3D:
	for c in n.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n


func _top_of(n: Node3D) -> float:
	var a := B.local_aabb(n)
	return n.position.y + (a.position.y + a.size.y) * n.scale.y


## A coat on a hanger or hook: a shaped cloth silhouette, `width` across, hanging from `top`.
## `yaw` is the direction its front faces.
func _coat(parent: Node3D, top: Vector3, width: float, length: float, mat: Material, yaw := 90.0, thick := 0.14) -> Node3D:
	var r := B.garment(parent, top, width, length, thick, mat, yaw - 90.0, int(top.z * 100.0))
	# The hanging loop and the button line down the front.
	_rod(r, Vector3(0, 0.0, 0), Vector3(0, -0.06, 0), 0.006, mat)
	B.box(r, Vector3(0.004, length * 0.72, 0.008), Vector3(thick * 0.5 + 0.004, -0.15 - length * 0.36, 0.0), B.color(Color(0.03, 0.03, 0.03), 0.8), false)
	return r


## A soft shadowed hollow pressed into bedding: a flat quad with a radial falloff, `size` across
## (x by z), lying at `pos`, turned `yaw` radians.
func _hollow(pos: Vector3, size: Vector2, depth: float, yaw: float) -> MeshInstance3D:
	var g := Gradient.new()
	g.set_color(0, Color(0.1, 0.095, 0.09, depth))
	g.set_color(1, Color(0.1, 0.095, 0.09, 0.0))
	g.add_point(0.6, Color(0.1, 0.095, 0.09, depth * 0.6))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(0.5, 1.0)
	gt.width = 64
	gt.height = 64
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = gt
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 1.0
	mat.render_priority = 1
	var q := PlaneMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation = Vector3(0.0, yaw, 0.0)
	return mi


## A smooth tapered cylinder (radial segments 20) for cloth shapes; casts shadows.
func _soft_cyl(parent: Node3D, r_top: float, r_bottom: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bottom
	cm.height = h
	cm.radial_segments = 20
	cm.rings = 2
	var mi := MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _apartment_shell() -> void:
	lamps.resize(3)
	lamp_uses.resize(3)
	_lamp_shades.resize(3)
	# Floors: herringbone oak through the flat, tiles in the bathroom. A ceiling at 2.7 m.
	B.slab(geo, 3.6, -8.4, 11.0, -0.15, F, 0.3, m.parquet)
	B.slab(geo, -0.1, -4.6, 3.6, -0.15, F, 0.3, m.parquet)
	B.slab(geo, -0.1, -8.4, 3.6, -4.6, F, 0.3, m.bath_floor)
	B.slab(geo, -0.2, -8.45, 11.0, -0.12, F + CEIL + 0.3, 0.3, B.mat("white_plaster_02", 0.4, Color(0.97, 0.97, 0.96)), "hard", false)
	# The party wall with 4A and a plaster lining on the outer east wall.
	B.wall(geo, Vector2(-0.1, -8.4), Vector2(-0.1, -0.15), F, CEIL, 0.2, m.plaster)
	B.wall(geo, Vector2(10.99, -8.4), Vector2(10.99, -0.15), F, CEIL, 0.02, m.bed_wall)
	# Partitions: bathroom, hall closet, bedroom.
	B.wall(geo, Vector2(3.6, -8.4), Vector2(3.6, -4.54), F, CEIL, 0.12, m.plaster, [[3.0, 1.05, 0.0, 2.1]])
	B.wall(geo, Vector2(-0.1, -4.6), Vector2(3.66, -4.6), F, CEIL, 0.12, m.plaster)
	B.wall(geo, Vector2(5.2, -8.4), Vector2(5.2, -6.84), F, CEIL, 0.12, m.plaster, [[1.1, 0.62, 0.0, 2.05]])
	B.wall(geo, Vector2(5.14, -6.9), Vector2(6.4, -6.9), F, CEIL, 0.12, m.plaster)
	B.wall(geo, Vector2(6.4, -8.4), Vector2(6.4, -0.15), F, CEIL, 0.12, m.plaster, [[4.6, 1.05, 0.0, 2.1]])
	B.wall(geo, Vector2(6.47, -8.4), Vector2(6.47, -0.15), F, CEIL, 0.02, m.bed_wall, [[4.6, 1.05, 0.0, 2.1]])
	# Linings on the corridor wall and on the inside of the front wall (window holes match the facade).
	B.wall(geo, Vector2(3.66, -8.39), Vector2(5.14, -8.39), F, CEIL, 0.02, m.plaster, [[0.74, 1.0, 0.0, 2.17]])
	B.wall(geo, Vector2(5.26, -8.39), Vector2(6.34, -8.39), F, CEIL, 0.02, m.plaster)
	B.wall(geo, Vector2(6.48, -8.39), Vector2(10.98, -8.39), F, CEIL, 0.02, m.bed_wall)
	B.wall(geo, Vector2(0.0, -0.16), Vector2(6.34, -0.16), F, CEIL, 0.02, m.plaster, [[1.7, 1.4, 0.9, 2.3], [4.5, 1.8, 0.9, 2.3]])
	B.wall(geo, Vector2(6.48, -0.16), Vector2(10.98, -0.16), F, CEIL, 0.02, m.bed_wall, [[1.12, 1.4, 0.9, 2.3], [3.22, 1.6, 0.0, 2.2]])
	# Door frames for the interior openings, and a cornice line along the ceiling.
	_frame_x(3.6, -5.4, 1.05, 2.1)
	_frame_x(6.4, -3.8, 1.05, 2.1)
	_frame_x(5.2, -7.3, 0.62, 2.05)
	for cl in [[0.0, -4.66, 3.54, -4.66], [3.66, -4.54, 3.66, -8.33], [0.06, -4.54, 0.06, -0.22], [0.0, -0.22, 6.34, -0.22], [6.34, -0.22, 6.34, -4.54],
			[6.53, -0.22, 10.93, -0.22], [10.93, -0.22, 10.93, -8.33], [6.53, -8.33, 10.93, -8.33], [6.53, -8.33, 6.53, -0.22], [5.14, -8.33, 5.14, -6.96], [3.66, -8.33, 5.14, -8.33]]:
		var c0 := Vector3(cl[0], F + CEIL - 0.03, cl[1])
		var c1 := Vector3(cl[2], F + CEIL - 0.03, cl[3])
		var cb := B.box(geo, Vector3(maxf(absf(c1.x - c0.x), 0.05), 0.06, maxf(absf(c1.z - c0.z), 0.05)), (c0 + c1) * 0.5, m.trim, false)
		cb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Skirting along the living room, hall and bedroom walls.
	for sk in [[0.0, -4.53, 3.54, -4.53], [0.01, -4.53, 0.01, -0.17], [0.0, -0.18, 6.34, -0.18], [6.33, -3.27, 6.33, -0.18], [6.33, -6.84, 6.33, -4.33],
			[3.67, -8.33, 3.67, -5.93], [3.67, -4.87, 3.67, -4.6], [5.13, -8.33, 5.13, -7.61], [5.13, -6.99, 5.13, -6.84], [5.14, -6.83, 6.34, -6.83],
			[6.49, -8.37, 6.49, -4.33], [6.49, -3.27, 6.49, -0.18], [6.49, -0.18, 8.9, -0.18], [10.5, -0.18, 10.97, -0.18], [10.97, -8.37, 10.97, -0.18]]:
		_skirt(sk[0], sk[1], sk[2], sk[3], F, m.trim)
	# The threshold under the balcony door.
	B.slab(geo, BALCONY_X[0], -0.17, BALCONY_X[1], 0.16, F + 0.01, 0.3, m.stone)


## A painted door frame (architrave) round an opening in a wall along Z at x.
func _frame_x(x: float, zc: float, w: float, h: float) -> void:
	for side in [-1.0, 1.0]:
		for zs in [zc - w * 0.5 - 0.035, zc + w * 0.5 + 0.035]:
			B.box(geo, Vector3(0.02, h + 0.035, 0.07), Vector3(x + side * 0.075, F + (h + 0.035) * 0.5, zs), m.trim, false)
		B.box(geo, Vector3(0.02, 0.07, w + 0.14), Vector3(x + side * 0.075, F + h + 0.035, zc), m.trim, false)
	# Reveal lining inside the opening.
	for zs2 in [zc - w * 0.5 - 0.005, zc + w * 0.5 + 0.005]:
		B.box(geo, Vector3(0.14, h, 0.01), Vector3(x, F + h * 0.5, zs2), m.trim, false)
	B.box(geo, Vector3(0.14, 0.01, w), Vector3(x, F + h + 0.005, zc), m.trim, false)


# ---------------------------------------------------------------- hall

func _hall() -> void:
	_architrave(4.4, -8.37)
	B.slab(geo, 3.9, -8.6, 4.9, -8.38, F + 0.01, 0.3, m.oak)
	# A small glass ceiling light.
	var hl := _apt_light(Vector3(4.4, F + 2.42, -6.5), Color(1.0, 0.82, 0.62), 1.1, 6.0, true)
	hl.shadow_bias = 0.04
	_sphere(geo, 0.15, Vector3(4.4, F + 2.66, -6.5), _glow(Color(1.0, 0.9, 0.74), 2.2, apt_emissives), Vector3(1, 0.42, 1))
	B.cylinder(geo, 0.07, 0.02, Vector3(4.4, F + 2.69, -6.5), m.brass)
	_switch(Vector3(3.67, F + 1.2, -7.75), 90.0)
	# Coat hooks on the bathroom wall, two coats already hanging, and a place for hers.
	B.cbox(geo, Vector3(0.025, 0.09, 0.78), Vector3(3.675, F + 1.76, -7.15), m.oak, 0.01, false)
	for hz in [-7.45, -7.15, -6.85]:
		_rod(geo, Vector3(3.68, F + 1.74, hz), Vector3(3.76, F + 1.78, hz), 0.008, m.brass)
		_sphere(geo, 0.013, Vector3(3.765, F + 1.785, hz), m.brass)
	# Her long hooded winter coat on the hook by the door. Its hood hangs from the hook like a
	# head; in the hunt's dark, lit from behind by lightning, it is the shape of a man (home.gd).
	hall_coat = Node3D.new()
	geo.add_child(hall_coat)
	var parka := B.mat("wool_boucle", 2.0, Color(0.12, 0.13, 0.15))
	_coat(hall_coat, Vector3(3.8, F + 1.58, -7.45), 0.48, 1.26, parka, 90.0, 0.26)
	var hood := _sphere(hall_coat, 0.13, Vector3(3.84, F + 1.65, -7.45), _cloth(parka), Vector3(0.95, 1.2, 0.92))
	hood.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_sphere(hall_coat, 0.1, Vector3(3.935, F + 1.63, -7.45), m.black, Vector3(0.3, 1.05, 0.78))
	_rod(hall_coat, Vector3(3.76, F + 1.78, -7.45), Vector3(3.8, F + 1.8, -7.45), 0.008, _cloth(parka))
	_coat(geo, Vector3(3.78, F + 1.78, -6.85), 0.4, 0.88, B.mat("rough_linen", 2.0, Color(0.62, 0.5, 0.36)), 90.0)
	coat_hung = Node3D.new()
	geo.add_child(coat_hung)
	_coat(coat_hung, Vector3(3.78, F + 1.78, -7.15), 0.4, 0.95, B.mat("cotton_jersey", 2.0, Color(0.16, 0.2, 0.18), 0.6), 90.0, 0.12)
	coat_hung.visible = false
	coat_use = _use(Vector3(3.82, F + 1.45, -7.15), Vector3(0.35, 0.9, 0.9), "Hang up your coat")
	# Boots and an umbrella on a tray under the coats.
	B.box(geo, Vector3(0.36, 0.015, 0.7), Vector3(3.86, F + 0.008, -7.2), m.dark, false)
	B.prop(geo, "rubber_boots", Vector3(3.88, F + 0.015, -7.35), 90.0, 1.0, false, "dirt")
	_rod(geo, Vector3(3.75, F + 0.02, -6.95), Vector3(3.7, F + 0.85, -6.9), 0.022, B.color(Color(0.1, 0.12, 0.2), 0.6))
	_rod(geo, Vector3(3.7, F + 0.85, -6.9), Vector3(3.7, F + 0.95, -6.97), 0.01, m.black)
	# A slim console with the key bowl, a dish, post and a round mirror above.
	B.cbox(geo, Vector3(0.28, 0.035, 0.66), Vector3(3.8, F + 0.82, -6.25), m.oak, 0.008, false)
	for lz in [-6.54, -5.96]:
		for lx in [3.69, 3.9]:
			B.box(geo, Vector3(0.025, 0.8, 0.025), Vector3(lx, F + 0.4, lz), m.iron, false)
	B.cbox(geo, Vector3(0.24, 0.025, 0.6), Vector3(3.8, F + 0.2, -6.25), m.oak, 0.006, false)
	B.blocker(geo, Vector3(0.3, 0.84, 0.66), Vector3(3.8, F + 0.42, -6.25))
	var bowl := B.prop(geo, "wooden_bowl_01", Vector3(3.8, F + 0.838, -6.35), 0.0, 0.6, false)
	keys_in_bowl = Node3D.new()
	geo.add_child(keys_in_bowl)
	keys_in_bowl.position = Vector3(3.8, _top_of(bowl) - 0.03, -6.35)
	for ki in 3:
		var key := B.box(keys_in_bowl, Vector3(0.055, 0.004, 0.018), Vector3(-0.02 + ki * 0.015, 0.0, -0.01 + ki * 0.012), m.brass if ki != 1 else m.steel, false)
		key.rotation.y = 0.6 * ki
	_rod(keys_in_bowl, Vector3(-0.03, 0.002, 0.0), Vector3(0.03, 0.002, 0.01), 0.012, m.steel)
	keys_in_bowl.visible = false
	keys_use = _use(Vector3(3.8, F + 0.95, -6.3), Vector3(0.4, 0.3, 0.6), "Put your keys in the bowl")
	for pi in 3:
		var env := B.box(geo, Vector3(0.16, 0.004, 0.22), Vector3(3.8, F + 0.84 + pi * 0.005, -6.0), m.paper if pi != 1 else B.color(Color(0.86, 0.8, 0.66), 0.85), false)
		env.rotation.y = 0.15 * pi - 0.1
	B.prop(geo, "ceramic_vase_01", Vector3(3.8, F + 0.838, -6.08), 0.0, 0.5, false)
	var mr := Node3D.new()
	geo.add_child(mr)
	mr.position = Vector3(3.675, F + 1.5, -6.25)
	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.27
	tor.outer_radius = 0.3
	ring.mesh = tor
	ring.material_override = m.brass
	mr.add_child(ring)
	ring.rotation.z = PI * 0.5
	var glass_disc := B.cylinder(mr, 0.275, 0.008, Vector3(0.002, 0, 0), m.mirror)
	glass_disc.rotation.z = PI * 0.5
	# The fuse box on the closet wall by the front door. Its door hinges on its south edge and
	# swings out into the hall (rotation.y negative opens it).
	var fb := B.cbox(geo, Vector3(0.11, 0.48, 0.38), Vector3(5.085, F + 1.55, -7.9), B.color(Color(0.78, 0.78, 0.74), 0.5), 0.01, false)
	fb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	B.box(geo, Vector3(0.01, 0.44, 0.34), Vector3(5.03, F + 1.55, -7.9), B.color(Color(0.12, 0.12, 0.12), 0.8), false)
	for bi in 8:
		var br := B.box(geo, Vector3(0.04, 0.07, 0.03), Vector3(5.025, F + 1.62, -8.04 + bi * 0.036), B.color(Color(0.9, 0.9, 0.88), 0.5), false)
		br.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tog := B.box(geo, Vector3(0.02, 0.02, 0.012), Vector3(5.0, F + 1.635, -8.04 + bi * 0.036), B.color(Color(0.1, 0.1, 0.1) if bi != 3 else Color(0.7, 0.1, 0.05), 0.5), false)
		tog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.box(geo, Vector3(0.05, 0.1, 0.12), Vector3(5.02, F + 1.44, -7.95), B.color(Color(0.08, 0.08, 0.08), 0.6), false)
	B.text(geo, "MAIN", Vector3(5.0, F + 1.5, -7.95), 0.02, -90.0, Color(0.9, 0.9, 0.9))
	fuse_door = Node3D.new()
	geo.add_child(fuse_door)
	fuse_door.position = Vector3(5.024, F + 1.55, -8.085)
	B.cbox(fuse_door, Vector3(0.015, 0.47, 0.37), Vector3(-0.006, 0, 0.185), B.color(Color(0.8, 0.8, 0.76), 0.45), 0.006, false)
	B.box(fuse_door, Vector3(0.012, 0.06, 0.02), Vector3(-0.018, 0.0, 0.34), m.grey_plastic, false)
	B.text(fuse_door, "DANGER\n120/240V", Vector3(-0.015, 0.12, 0.185), 0.018, -90.0, Color(0.7, 0.1, 0.05), Hud.font_bold)
	# The front door's inside: deadbolts, the chain, a peephole cover, a doormat.
	var lb := door_4b.body
	for ly in [1.08, 1.42]:
		B.cbox(lb, Vector3(0.07, 0.1, 0.02), Vector3(0.8, ly, 0.035), m.brass, 0.006, false)
		var thumb := B.box(lb, Vector3(0.012, 0.05, 0.02), Vector3(0.8, ly, 0.05), m.brass, false)
		thumb.rotation.z = 0.0
		var lu := Interactable.create(lb, Vector3(0.18, 0.16, 0.12), Vector3(0.8, ly, 0.06), "Lock the deadbolt", 2.0)
		lu.enabled = false
		lock_uses.append(lu)
	# The chain: a slide plate on the door, a keeper on the frame, links between them.
	B.box(lb, Vector3(0.18, 0.03, 0.012), Vector3(0.77, 1.6, 0.029), m.brass, false)
	B.box(geo, Vector3(0.014, 0.08, 0.05), Vector3(4.893, F + 1.6, -8.44), m.brass, false)
	chain_on = Node3D.new()
	geo.add_child(chain_on)
	chain_off = Node3D.new()
	geo.add_child(chain_off)
	for li in 7:
		var lk := _chain_link(chain_on, Vector3(4.88 - li * 0.026, F + 1.6 - sin(float(li) / 6.0 * PI) * 0.02, -8.447))
		lk.rotation = Vector3(0, 0, PI * 0.5 * float(li % 2))
		var lk2 := _chain_link(chain_off, Vector3(4.882, F + 1.57 - li * 0.034, -8.44))
		lk2.rotation = Vector3(PI * 0.5, 0, PI * 0.5 * float(li % 2))
	chain_on.visible = false
	B.box(geo, Vector3(0.9, 0.012, 0.55), Vector3(4.4, F + 0.006, -7.95), m.coir, false)
	B.text(geo, "HOME", Vector3(4.4, F + 0.014, -7.95), 0.09, 0.0, Color(0.12, 0.08, 0.05), Hud.font_bold).rotation.x = -PI * 0.5
	# A runner down the hall.
	B.box(geo, Vector3(0.75, 0.008, 2.4), Vector3(4.4, F + 0.004, -6.1), B.mat("quatrefoil_jacquard_fabric", 1.2, Color(0.55, 0.42, 0.38)), false)
	# On the hall's east wall (face x 6.34), past the display shelves. (They were on the line of the
	# closet's wall, x 5.13, which ends at z -6.96: both hung in mid-air in the hall.)
	_print(Vector3(6.327, F + 1.55, -4.75), 0.4, 0.5, -90.0, Color(0.55, 0.5, 0.42), m.oak)
	_socket(Vector3(6.334, F + 0.3, -6.6), -90.0)


func _chain_link(parent: Node3D, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.008
	tor.outer_radius = 0.014
	tor.rings = 10
	tor.ring_segments = 6
	mi.mesh = tor
	mi.material_override = m.brass
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = pos
	mi.scale = Vector3(1.6, 1, 1)
	return mi


## A toothbrush standing in a cup: a handle from a (in the cup) to b, and a white bristle head.
func _toothbrush(parent: Node3D, a: Vector3, b: Vector3, mat: Material) -> void:
	_rod(parent, a, b, 0.0055, mat, 8)
	var d := (b - a).normalized()
	var head := B.box(parent, Vector3(0.011, 0.026, 0.012), b - d * 0.014 + Vector3(0.0, 0.0, 0.007), B.color(Color(0.95, 0.96, 0.97), 0.7), false)
	head.basis = B.y_along(d)
	head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ---------------------------------------------------------------- bathroom

func _bathroom() -> void:
	# Tiles to 2.1 m on every wall, painted plaster above.
	B.wall(geo, Vector2(0.0, -8.38), Vector2(3.54, -8.38), F, 2.1, 0.02, m.bath_tile)
	var bath_paint := B.color(Color(0.9, 0.9, 0.87), 0.85)
	B.wall(geo, Vector2(0.0, -8.385), Vector2(3.54, -8.385), F + 2.1, CEIL - 2.1, 0.02, bath_paint)
	B.wall(geo, Vector2(0.015, -8.4), Vector2(0.015, -4.66), F + 2.1, CEIL - 2.1, 0.02, bath_paint)
	B.wall(geo, Vector2(0.0, -4.67), Vector2(3.54, -4.67), F + 2.1, CEIL - 2.1, 0.02, bath_paint)
	B.wall(geo, Vector2(3.525, -8.4), Vector2(3.525, -4.66), F + 2.1, CEIL - 2.1, 0.02, bath_paint)
	B.wall(geo, Vector2(0.01, -8.4), Vector2(0.01, -4.66), F, 2.1, 0.02, m.bath_tile)
	B.wall(geo, Vector2(0.0, -4.675), Vector2(3.54, -4.675), F, 2.1, 0.02, m.bath_tile)
	B.wall(geo, Vector2(3.53, -8.4), Vector2(3.53, -4.66), F, 2.1, 0.02, m.bath_tile, [[3.0, 1.05, 0.0, 2.1]])
	for tb in [[0.0, -8.365, 3.54, -8.365], [0.025, -8.38, 0.025, -4.66], [0.0, -4.69, 3.54, -4.69], [3.515, -8.38, 3.515, -5.93], [3.515, -4.87, 3.515, -4.69]]:
		var tbx := B.box(geo, Vector3(maxf(absf(tb[2] - tb[0]), 0.012), 0.03, maxf(absf(tb[3] - tb[1]), 0.012)), Vector3((tb[0] + tb[2]) * 0.5, F + 2.115, (tb[1] + tb[3]) * 0.5), m.chrome, false)
		tbx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The tub: enamelled steel in a tiled apron, open inside so she can lie down in it.
	var tub_white := B.color(Color(0.95, 0.95, 0.94), 0.12)
	B.cbox(geo, Vector3(1.72, 0.55, 0.05), Vector3(0.89, F + 0.275, -7.69), m.bath_tile, 0.01, true)
	B.cbox(geo, Vector3(0.05, 0.55, 0.69), Vector3(1.73, F + 0.275, -8.025), m.bath_tile, 0.01, true)
	B.cbox(geo, Vector3(1.74, 0.05, 0.12), Vector3(0.88, F + 0.565, -7.72), tub_white, 0.02, false)
	B.cbox(geo, Vector3(0.12, 0.05, 0.69), Vector3(1.7, F + 0.565, -8.025), tub_white, 0.02, false)
	B.cbox(geo, Vector3(1.74, 0.05, 0.1), Vector3(0.88, F + 0.565, -8.32), tub_white, 0.02, false)
	B.cbox(geo, Vector3(0.1, 0.05, 0.69), Vector3(0.07, F + 0.565, -8.025), tub_white, 0.02, false)
	B.box(geo, Vector3(1.56, 0.04, 0.5), Vector3(0.88, F + 0.04, -8.02), tub_white, false)
	for ins in [[Vector3(1.56, 0.5, 0.02), Vector3(0.88, F + 0.3, -7.77)], [Vector3(1.56, 0.5, 0.02), Vector3(0.88, F + 0.3, -8.27)], [Vector3(0.02, 0.5, 0.5), Vector3(1.64, F + 0.3, -8.02)], [Vector3(0.02, 0.5, 0.5), Vector3(0.12, F + 0.3, -8.02)]]:
		B.box(geo, ins[0], ins[1], tub_white, false)
	B.cylinder(geo, 0.025, 0.01, Vector3(0.3, F + 0.065, -8.02), m.chrome)
	# Mixer tap, shower riser and head on the end wall.
	B.cbox(geo, Vector3(0.05, 0.06, 0.2), Vector3(0.05, F + 0.75, -8.02), m.chrome, 0.015, false)
	_rod(geo, Vector3(0.05, F + 0.73, -8.02), Vector3(0.18, F + 0.7, -8.02), 0.014, m.chrome)
	_rod(geo, Vector3(0.04, F + 0.8, -8.15), Vector3(0.04, F + 1.95, -8.15), 0.012, m.chrome)
	_rod(geo, Vector3(0.04, F + 1.95, -8.15), Vector3(0.24, F + 1.98, -8.1), 0.01, m.chrome)
	var head := B.cylinder(geo, 0.08, 0.025, Vector3(0.26, F + 1.95, -8.1), m.chrome)
	head.rotation.z = 0.25
	B.cbox(geo, Vector3(0.1, 0.02, 0.24), Vector3(0.07, F + 1.2, -8.3), m.chrome, 0.005, false)
	for bi in 3:
		B.cylinder(geo, 0.03, 0.18 - bi * 0.03, Vector3(0.07, F + 1.3 - bi * 0.015, -8.38 + 0.06 + bi * 0.065), B.color([Color(0.2, 0.42, 0.55), Color(0.92, 0.9, 0.86), Color(0.75, 0.45, 0.5)][bi], 0.3))
	# The curtain rail and a pale frosted curtain, drawn all the way across.
	_rod(geo, Vector3(0.03, F + 2.0, -7.66), Vector3(1.75, F + 2.0, -7.66), 0.011, m.chrome)
	_rod(geo, Vector3(1.75, F + 2.0, -7.66), Vector3(1.75, F + 2.0, -8.37), 0.011, m.chrome)
	var cur := _curtain(geo, Vector3(0.05, F + 1.98, -7.665), Vector3(1.7, F + 1.98, -7.665), 1.38, 5.0, 0.035, m.shower)
	cur.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cur2 := _curtain(geo, Vector3(1.75, F + 1.98, -7.7), Vector3(1.75, F + 1.98, -7.98), 1.38, 1.5, 0.05, m.shower)
	cur2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ri in 14:
		var rg := _chain_link(geo, Vector3(0.08 + ri * 0.12, F + 1.985, -7.66))
		rg.scale = Vector3(1.4, 1.4, 1.4)
		rg.material_override = m.chrome
	# A soft dark band low on the curtain so its hem reads against the tub.
	# The vanity: a wall-hung oak cabinet with a white basin, tap, toothbrushes.
	B.cbox(geo, Vector3(0.8, 0.45, 0.46), Vector3(2.8, F + 0.6, -8.13), m.oak, 0.01, true)
	B.box(geo, Vector3(0.78, 0.004, 0.004), Vector3(2.8, F + 0.6, -7.898), m.dark, false)
	B.cbox(geo, Vector3(0.84, 0.035, 0.5), Vector3(2.8, F + 0.84, -8.13), m.counter, 0.008, false)
	var basin := B.cbox(geo, Vector3(0.48, 0.13, 0.36), Vector3(2.8, F + 0.92, -8.1), m.ceramic, 0.05, false)
	basin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	B.box(geo, Vector3(0.4, 0.004, 0.28), Vector3(2.8, F + 0.985, -8.1), B.color(Color(0.86, 0.87, 0.87), 0.06), false)
	_rod(geo, Vector3(2.8, F + 0.86, -8.33), Vector3(2.8, F + 1.1, -8.33), 0.014, m.chrome)
	_rod(geo, Vector3(2.8, F + 1.1, -8.33), Vector3(2.8, F + 1.08, -8.18), 0.012, m.chrome)
	B.cylinder(geo, 0.03, 0.1, Vector3(3.1, F + 0.905, -8.25), B.color(Color(0.85, 0.85, 0.8), 0.2))
	# Her toothbrush in the cup. In wave 2 a second one is standing beside it.
	_toothbrush(geo, Vector3(3.095, F + 0.9, -8.25), Vector3(3.065, F + 1.08, -8.26), B.color(Color(0.85, 0.35, 0.4), 0.4))
	toothbrush2 = Node3D.new()
	geo.add_child(toothbrush2)
	_toothbrush(toothbrush2, Vector3(3.11, F + 0.9, -8.245), Vector3(3.14, F + 1.085, -8.225), B.color(Color(0.08, 0.13, 0.26), 0.4))
	toothbrush2.visible = false
	B.cylinder(geo, 0.025, 0.16, Vector3(2.5, F + 0.94, -8.28), B.color(Color(0.95, 0.75, 0.6), 0.3))
	# The mirror over the basin: a real reflection (it renders only when she is near and facing it).
	B.cbox(geo, Vector3(0.68, 0.88, 0.03), Vector3(2.8, F + 1.55, -8.355), m.chrome, 0.012, false)
	B.box(geo, Vector3(0.62, 0.82, 0.005), Vector3(2.8, F + 1.55, -8.338), m.mirror, false)
	bath_mirror = Mirror.make(geo, Vector3(2.8, F + 1.55, -8.334), Vector2(0.62, 0.82), 0.0)
	bath_mirror.active_range = 4.0
	if bath_mirror.mat:
		bath_mirror.mat.set_shader_parameter("strength", 0.92)
		bath_mirror.mat.set_shader_parameter("tint", Vector3(0.9, 0.93, 0.95))
	mirror_fog = MeshInstance3D.new()
	var fq := QuadMesh.new()
	fq.size = Vector2(0.62, 0.82)
	mirror_fog.mesh = fq
	var fm := StandardMaterial3D.new()
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_texture = _fog_texture()
	fm.roughness = 0.9
	fm.render_priority = 2
	mirror_fog.material_override = fm
	mirror_fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geo.add_child(mirror_fog)
	mirror_fog.position = Vector3(2.8, F + 1.55, -8.33)
	mirror_fog.visible = false
	var strip := B.box(geo, Vector3(0.6, 0.03, 0.04), Vector3(2.8, F + 2.02, -8.34), _glow(Color(1.0, 0.95, 0.88), 2.5, apt_emissives), false)
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_apt_light(Vector3(2.8, F + 1.95, -8.15), Color(1.0, 0.94, 0.86), 0.5, 2.2, true)
	# The toilet on the west wall, facing into the room.
	B.cbox(geo, Vector3(0.18, 0.42, 0.44), Vector3(0.12, F + 0.62, -6.0), m.ceramic, 0.03, false)
	B.cbox(geo, Vector3(0.2, 0.03, 0.46), Vector3(0.12, F + 0.845, -6.0), m.ceramic, 0.012, false)
	B.cylinder(geo, 0.015, 0.012, Vector3(0.12, F + 0.865, -6.0), m.chrome)
	B.cbox(geo, Vector3(0.3, 0.38, 0.26), Vector3(0.36, F + 0.19, -6.0), m.ceramic, 0.08, false)
	_sphere(geo, 0.2, Vector3(0.43, F + 0.34, -6.0), m.ceramic, Vector3(1.25, 0.45, 0.95))
	var lid := B.cbox(geo, Vector3(0.025, 0.4, 0.36), Vector3(0.25, F + 0.6, -6.0), m.white_plastic, 0.012, false)
	lid.rotation.z = -0.12
	# The bowl's opening, and the seat: a ring hinged at the back that home.gd can leave up.
	var water := B.cylinder(geo, 0.11, 0.004, Vector3(0.46, F + 0.433, -6.0), B.color(Color(0.32, 0.37, 0.4), 0.05, 0.2))
	water.scale = Vector3(1.3, 1.0, 1.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	toilet_seat = Node3D.new()
	geo.add_child(toilet_seat)
	toilet_seat.position = Vector3(0.3, F + 0.447, -6.0)
	var seat := MeshInstance3D.new()
	var st := TorusMesh.new()
	st.inner_radius = 0.112
	st.outer_radius = 0.165
	st.rings = 24
	st.ring_segments = 8
	seat.mesh = st
	seat.material_override = m.white_plastic
	toilet_seat.add_child(seat)
	seat.position = Vector3(0.168, 0.0, 0.0)
	seat.scale = Vector3(1.22, 0.42, 1.0)
	B.blocker(geo, Vector3(0.62, 0.45, 0.44), Vector3(0.33, F + 0.225, -6.0))
	B.cylinder(geo, 0.055, 0.1, Vector3(0.09, F + 0.7, -5.55), m.paper).basis = B.y_along(Vector3(0, 0, 1))
	_rod(geo, Vector3(0.02, F + 0.7, -5.6), Vector3(0.09, F + 0.7, -5.6), 0.008, m.chrome)
	# A glass shelf over the toilet with toiletries, a print by the towel rail.
	B.box(geo, Vector3(0.14, 0.012, 0.5), Vector3(0.1, F + 1.3, -6.0), B.glass_mat(Color(0.75, 0.85, 0.85, 0.4)), false)
	for ti in 4:
		var tcol: Color = [Color(0.95, 0.93, 0.9), Color(0.3, 0.55, 0.6), Color(0.85, 0.6, 0.55), Color(0.2, 0.2, 0.22)][ti]
		B.cylinder(geo, 0.028, 0.12 + 0.03 * (ti % 2), Vector3(0.1, F + 1.306 + (0.12 + 0.03 * (ti % 2)) * 0.5, -6.18 + ti * 0.11), B.color(tcol, 0.3))
	_print(Vector3(2.75, F + 1.5, -4.69), 0.4, 0.5, 180.0, Color(0.5, 0.62, 0.66), m.oak)
	# Towel rail with a blue towel, a bath mat, a laundry basket, the duck on the tub's rim.
	_rod(geo, Vector3(1.1, F + 1.15, -4.62), Vector3(1.9, F + 1.15, -4.62), 0.012, m.chrome)
	var tw1 := B.cbox(geo, Vector3(0.62, 0.55, 0.03), Vector3(1.5, F + 0.92, -4.62), m.terry_blue, 0.012, false)
	tw1.rotation.x = 0.04
	B.cbox(geo, Vector3(0.62, 0.3, 0.03), Vector3(1.5, F + 1.02, -4.65), m.terry_blue, 0.012, false)
	B.cbox(geo, Vector3(0.75, 0.012, 0.48), Vector3(0.95, F + 0.006, -7.35), B.color(Color(0.5, 0.56, 0.5), 0.95), 0.004, false)
	# A small cabinet between the tub and the toilet: white doors, oak top, a candle and a plant.
	B.cbox(geo, Vector3(0.3, 0.78, 0.42), Vector3(0.17, F + 0.39, -7.12), m.white_plastic, 0.01, false)
	B.cbox(geo, Vector3(0.34, 0.03, 0.46), Vector3(0.17, F + 0.795, -7.12), m.oak, 0.006, false)
	for cdz: float in [-7.225, -7.015]:
		B.box(geo, Vector3(0.004, 0.7, 0.002), Vector3(0.322, F + 0.4, cdz + 0.105), m.grey_plastic, false)
		B.cylinder(geo, 0.008, 0.02, Vector3(0.33, F + 0.62, cdz + 0.09 if cdz < -7.1 else cdz - 0.09), m.chrome).rotation.z = PI * 0.5
	B.blocker(geo, Vector3(0.32, 0.8, 0.44), Vector3(0.17, F + 0.4, -7.12))
	B.cylinder(geo, 0.035, 0.06, Vector3(0.12, F + 0.84, -7.25), B.color(Color(0.9, 0.86, 0.8), 0.6))
	_no_shadow(B.prop(geo, "potted_plant_04", Vector3(0.18, F + 0.81, -7.0), 0.0, 1.0, false))
	B.prop(geo, "wicker_basket_01", Vector3(2.4, F, -4.95), 10.0, 1.0, true)
	B.prop(geo, "rubber_duck_toy", Vector3(1.55, F + 0.59, -8.32), 160.0, 0.4, false)
	B.prop(geo, "multi_cleaner_bottle", Vector3(0.7, F, -4.85), 30.0, 1.0, false)
	B.prop(geo, "bleach_bottle", Vector3(0.95, F, -4.82), -20.0, 1.0, false)
	# A heated towel ladder on the east wall with a sage towel over it.
	for lz: float in [-7.25, -6.75]:
		_rod(geo, Vector3(3.46, F + 0.45, lz), Vector3(3.46, F + 1.6, lz), 0.014, m.chrome)
	for ri2 in 6:
		_rod(geo, Vector3(3.46, F + 0.55 + ri2 * 0.2, -7.25), Vector3(3.46, F + 0.55 + ri2 * 0.2, -6.75), 0.009, m.chrome)
	var sage_towel := B.color(Color(0.55, 0.6, 0.54), 0.95)
	B.cbox(geo, Vector3(0.03, 0.5, 0.42), Vector3(3.43, F + 1.18, -7.0), sage_towel, 0.012, false)
	B.cbox(geo, Vector3(0.03, 0.34, 0.42), Vector3(3.49, F + 1.27, -7.0), sage_towel, 0.012, false)
	# An extractor and the ceiling light.
	B.cbox(geo, Vector3(0.24, 0.02, 0.24), Vector3(1.0, F + CEIL - 0.01, -6.0), m.white_plastic, 0.01, false)
	for gi in 5:
		B.box(geo, Vector3(0.18, 0.004, 0.012), Vector3(1.0, F + CEIL - 0.022, -6.08 + gi * 0.04), m.grey_plastic, false)
	var bl := _apt_light(Vector3(1.8, F + 2.45, -6.4), Color(0.96, 0.95, 1.0), 1.0, 5.0, true)
	bl.shadow_bias = 0.04
	B.cylinder(geo, 0.16, 0.05, Vector3(1.8, F + CEIL - 0.025, -6.4), _glow(Color(0.96, 0.97, 1.0), 2.0, apt_emissives))
	_switch(Vector3(3.68, F + 1.2, -4.9), 90.0)
	# After the shower: a wet tub, drops on the curtain and big wet footprints to the door.
	shower_wet = Node3D.new()
	geo.add_child(shower_wet)
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.5, 0.55, 0.6, 0.35)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.02
	wet.metallic_specular = 1.0
	B.box(shower_wet, Vector3(1.5, 0.003, 0.46), Vector3(0.88, F + 0.063, -8.02), wet, false)
	var drop_m := B.color(Color(0.8, 0.85, 0.9), 0.02, 0.2)
	for di in 60:
		var dpos := Vector3(rng.randf_range(0.1, 1.65), F + rng.randf_range(0.7, 1.9), -7.64)
		_sphere(shower_wet, rng.randf_range(0.004, 0.008), dpos, drop_m, Vector3(1, 1.6, 0.5)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fp := Vector3(1.95, F + 0.003, -7.45)
	for si in 6:
		var side := -1.0 if si % 2 == 0 else 1.0
		var step := fp + Vector3(si * 0.27, 0, si * 0.33 + side * 0.07)
		var sole := B.cbox(shower_wet, Vector3(0.3, 0.002, 0.11), step, wet, 0.04, false)
		sole.rotation.y = -0.88
	for pi2 in 5:
		B.cbox(shower_wet, Vector3(rng.randf_range(0.15, 0.3), 0.002, rng.randf_range(0.1, 0.25)), Vector3(rng.randf_range(1.85, 2.2), F + 0.003, rng.randf_range(-7.6, -7.3)), wet, 0.05, false)
	var tdamp := B.cbox(shower_wet, Vector3(0.62, 0.5, 0.032), Vector3(1.5, F + 0.93, -4.6), B.mat("terry_cloth", 2.0, Color(0.3, 0.38, 0.45)), 0.012, false)
	tdamp.rotation.x = 0.04
	shower_wet.visible = false


## The fogged mirror: condensation with a heart wiped through it, and runs of water.
func _fog_texture() -> ImageTexture:
	var w := 192
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.035
	noise.seed = 7
	for py in h:
		for px in w:
			var nv := noise.get_noise_2d(px, py) * 0.5 + 0.5
			var edge := minf(minf(px, w - 1 - px), minf(py, h - 1 - py)) / 24.0
			img.set_pixel(px, py, Color(0.93, 0.95, 0.96, (0.42 + 0.32 * nv) * clampf(0.55 + edge, 0.0, 1.0)))
	var wipe := func(cx: float, cy: float, r: int) -> void:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var qx := int(cx) + dx
				var qy := int(cy) + dy
				if dx * dx + dy * dy <= r * r and qx >= 0 and qy >= 0 and qx < w and qy < h:
					var c := img.get_pixel(qx, qy)
					c.a = minf(c.a, 0.04 + 0.04 * (float(dx * dx + dy * dy) / float(r * r)))
					img.set_pixel(qx, qy, c)
	for i in 520:
		var t := TAU * float(i) / 520.0
		var hx := 16.0 * pow(sin(t), 3)
		var hy := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		wipe.call(w * 0.5 + hx * 3.3, h * 0.36 - hy * 3.3, 4)
	var drips := [[0.38, 0.2], [0.5, 0.55], [0.63, 0.25], [0.31, 0.12], [0.69, 0.1]]
	for dr in drips:
		var x0: float = w * float(dr[0])
		var y0: float = h * 0.4 + h * 0.1 * (1.0 - absf(float(dr[0]) - 0.5) * 4.0)
		var length: float = h * float(dr[1])
		var yy := 0.0
		while yy < length:
			wipe.call(x0 + sin(yy * 0.08) * 1.5, y0 + yy, 2 if yy < length - 6.0 else 3)
			yy += 1.5
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- kitchen

func _kitchen() -> void:
	var front := B.color(Color(0.3, 0.36, 0.33), 0.45)
	var handle: Material = m.brass
	# The fridge in the corner by the bathroom wall, front facing +Z: the cabinet, a freezer door
	# and the fridge door above it, hinged on the west side so it can be left ajar (home.gd).
	B.cbox(geo, Vector3(0.7, 1.85, 0.57), Vector3(0.37, F + 0.925, -4.235), m.fridge, 0.03, true)
	B.cbox(geo, Vector3(0.7, 1.19, 0.05), Vector3(0.37, F + 0.597, -3.925), m.fridge, 0.012, false)
	B.box(geo, Vector3(0.68, 0.006, 0.01), Vector3(0.37, F + 1.2, -3.93), m.dark, false)
	_rod(geo, Vector3(0.66, F + 0.72, -3.86), Vector3(0.66, F + 1.1, -3.86), 0.012, m.steel)
	for ey in [F + 0.72, F + 1.1]:
		_rod(geo, Vector3(0.66, ey, -3.9), Vector3(0.66, ey, -3.86), 0.008, m.steel)
	fridge_door = Node3D.new()
	geo.add_child(fridge_door)
	var hinge := Vector3(0.025, F + 1.2, -3.9)
	fridge_door.position = hinge
	B.cbox(fridge_door, Vector3(0.7, 0.648, 0.05), Vector3(0.345, 0.328, -0.025), m.fridge, 0.012, false)
	_rod(fridge_door, Vector3(0.635, 0.12, 0.04), Vector3(0.635, 0.5, 0.04), 0.012, m.steel)
	for ey2 in [0.12, 0.5]:
		_rod(fridge_door, Vector3(0.635, ey2, 0.0), Vector3(0.635, ey2, 0.04), 0.008, m.steel)
	for mg in [[0.15, 1.62, Color(0.9, 0.2, 0.15)], [0.25, 1.55, Color(0.2, 0.5, 0.85)], [0.55, 1.5, Color(0.95, 0.8, 0.2)], [0.2, 1.3, Color(0.3, 0.7, 0.35)]]:
		B.cbox(fridge_door, Vector3(0.035, 0.035, 0.012), Vector3(mg[0], F + mg[1], -3.892) - hinge, B.color(mg[2], 0.4), 0.008, false)
	var memo := B.box(fridge_door, Vector3(0.1, 0.14, 0.002), Vector3(0.18, F + 1.45, -3.894) - hinge, m.paper, false)
	memo.rotation.z = 0.08
	B.text(fridge_door, "milk\noat bars\ncat food!!", Vector3(0.18, F + 1.47, -3.892) - hinge, 0.016, 0.0, Color(0.15, 0.15, 0.3), Hud.font_hand)
	_photo_ok = _photo_material(false)
	_photo_defaced = _photo_material(true)
	fridge_photo = MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(0.13, 0.152)
	fridge_photo.mesh = pq
	fridge_photo.material_override = _photo_ok
	fridge_photo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fridge_door.add_child(fridge_photo)
	fridge_photo.position = Vector3(0.42, F + 1.4, -3.894) - hinge
	fridge_photo.rotation.z = -0.05
	B.cbox(fridge_door, Vector3(0.03, 0.03, 0.012), Vector3(0.42, F + 1.47, -3.891) - hinge, B.color(Color(0.95, 0.4, 0.6), 0.4), 0.01, false)
	# Inside, seen only through the gap: a lit back wall with shelves, and the light falling out.
	fridge_inner = B.box(geo, Vector3(0.62, 0.6, 0.004), Vector3(0.37, F + 1.52, -3.953), B.emissive(Color(0.9, 0.95, 1.0), 1.4), false)
	fridge_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for shy in [F + 1.38, F + 1.6]:
		B.box(fridge_inner, Vector3(0.6, 0.012, 0.003), Vector3(0.0, shy - (F + 1.52), 0.003), B.color(Color(0.55, 0.6, 0.65), 0.2), false)
	B.box(fridge_inner, Vector3(0.07, 0.17, 0.003), Vector3(0.18, -0.13, 0.004), B.color(Color(0.92, 0.92, 0.9), 0.5), false)
	B.box(fridge_inner, Vector3(0.1, 0.07, 0.003), Vector3(0.04, -0.18, 0.004), B.color(Color(0.75, 0.35, 0.2), 0.5), false)
	fridge_inner.visible = false
	fridge_light = SpotLight3D.new()
	fridge_light.light_color = Color(0.85, 0.92, 1.0)
	fridge_light.light_energy = 2.4
	fridge_light.spot_range = 3.6
	fridge_light.spot_angle = 38.0
	fridge_light.spot_angle_attenuation = 1.4
	fridge_light.shadow_enabled = true
	fridge_light.light_volumetric_fog_energy = 0.4
	geo.add_child(fridge_light)
	fridge_light.position = Vector3(0.62, F + 1.5, -3.86)
	fridge_light.look_at(Vector3(1.3, F, -2.6), Vector3.UP)
	fridge_light.visible = false
	# West run: base units with the stove between them, marble top, wall cabinets and a hood.
	for run in [[-3.2, -2.27], [-1.73, -1.0]]:
		var z0: float = run[0]
		var z1: float = run[1]
		var zc := (z0 + z1) * 0.5
		B.cbox(geo, Vector3(0.58, 0.76, z1 - z0), Vector3(0.3, F + 0.48, zc), m.cabinet, 0.005, true)
		B.box(geo, Vector3(0.5, 0.1, z1 - z0), Vector3(0.27, F + 0.05, zc), m.dark, false)
		var nd := maxi(1, int(round((z1 - z0) / 0.45)))
		var dw := (z1 - z0) / nd
		for di in nd:
			var dz := z0 + dw * (di + 0.5)
			B.cbox(geo, Vector3(0.02, 0.72, dw - 0.006), Vector3(0.6, F + 0.48, dz), front, 0.004, false)
			_rod(geo, Vector3(0.62, F + 0.8, dz - dw * 0.25), Vector3(0.62, F + 0.8, dz + dw * 0.25), 0.007, handle)
		B.cbox(geo, Vector3(0.64, 0.04, z1 - z0 + 0.02), Vector3(0.32, F + 0.89, zc), m.counter, 0.006, false)
		# Wall cabinets above.
		B.cbox(geo, Vector3(0.34, 0.7, z1 - z0), Vector3(0.18, F + 1.86, zc), m.cabinet, 0.005, false)
		for dj in nd:
			var dz2 := z0 + dw * (dj + 0.5)
			B.cbox(geo, Vector3(0.02, 0.68, dw - 0.006), Vector3(0.36, F + 1.86, dz2), front, 0.004, false)
			_rod(geo, Vector3(0.375, F + 1.56, dz2 - dw * 0.2), Vector3(0.375, F + 1.56, dz2 + dw * 0.2), 0.006, handle)
		var ucl := B.box(geo, Vector3(0.04, 0.01, z1 - z0 - 0.06), Vector3(0.3, F + 1.505, zc), _glow(Color(1.0, 0.86, 0.66), 2.4, apt_emissives), false)
		ucl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.prop(geo, "electric_stove", Vector3(0.3, F, -2.0), 90.0, 1.0, true)
	B.cbox(geo, Vector3(0.5, 0.26, 0.56), Vector3(0.25, F + 1.9, -2.0), m.steel, 0.01, false)
	B.cbox(geo, Vector3(0.24, CEIL - 2.02, 0.3), Vector3(0.14, F + (CEIL + 2.02) * 0.5, -2.0), m.steel, 0.01, false)
	B.box(geo, Vector3(0.44, 0.01, 0.5), Vector3(0.27, F + 1.765, -2.0), m.dark, false)
	_apt_light(Vector3(0.5, F + 1.3, -2.1), Color(1.0, 0.82, 0.6), 0.5, 2.6)
	# Backsplash tiles, sockets, and the charger socket by the counter.
	B.wall(geo, Vector2(0.02, -3.2), Vector2(0.02, -1.0), F + 0.91, 0.6, 0.01, m.splash)
	_socket(Vector3(0.03, F + 1.15, -2.7), 90.0)
	_socket(Vector3(0.03, F + 1.15, -1.25), 90.0)
	# On the counter: a microwave whose clock dies with the power, a board with a lemon, knives, a toaster.
	B.cbox(geo, Vector3(0.38, 0.27, 0.5), Vector3(0.25, F + 1.045, -2.9), B.color(Color(0.12, 0.12, 0.13), 0.35, 0.2), 0.015, false)
	B.box(geo, Vector3(0.005, 0.2, 0.33), Vector3(0.442, F + 1.05, -2.95), m.screen_off, false)
	var mclock := B.text(geo, "11:41", Vector3(0.445, F + 1.12, -2.73), 0.03, 90.0, Color(0.3, 1.0, 0.5), null, 0.0, true)
	_power_labels.append(mclock)
	_microwave_clock = mclock
	Game.clock_changed.connect(_on_story_clock) # a method: freed with the level, unlike a lambda
	var board := B.prop(geo, "wooden_cutting_board", Vector3(0.33, F + 0.91, -1.4), 80.0, 1.0, false)
	B.prop(geo, "lemon", Vector3(0.35, _top_of(board), -1.38), 0.0, 1.0, false)
	B.cbox(geo, Vector3(0.12, 0.22, 0.1), Vector3(0.1, F + 1.02, -1.12), m.oak, 0.015, false)
	for kk in 4:
		B.box(geo, Vector3(0.015, 0.06, 0.02), Vector3(0.08 + kk * 0.012, F + 1.16, -1.12 - 0.03 + kk * 0.02), m.black, false)
	B.cbox(geo, Vector3(0.18, 0.18, 0.28), Vector3(0.2, F + 1.0, -3.1), m.chrome, 0.03, false)
	# North run under the window-less wall: sink, tap, drying rack; open shelves above.
	B.cbox(geo, Vector3(1.82, 0.76, 0.58), Vector3(1.65, F + 0.48, -4.27), m.cabinet, 0.005, true)
	B.box(geo, Vector3(1.82, 0.1, 0.5), Vector3(1.65, F + 0.05, -4.3), m.dark, false)
	for ni in 4:
		var nx := 0.74 + 1.82 * (ni + 0.5) / 4.0
		B.cbox(geo, Vector3(1.82 / 4.0 - 0.006, 0.72, 0.02), Vector3(nx, F + 0.48, -3.975), front, 0.004, false)
		_rod(geo, Vector3(nx - 0.1, F + 0.8, -3.955), Vector3(nx + 0.1, F + 0.8, -3.955), 0.007, handle)
	B.cbox(geo, Vector3(1.86, 0.04, 0.64), Vector3(1.65, F + 0.89, -4.28), m.counter, 0.006, false)
	B.box(geo, Vector3(0.52, 0.006, 0.4), Vector3(1.95, F + 0.912, -4.28), m.steel, false)
	B.box(geo, Vector3(0.46, 0.004, 0.34), Vector3(1.95, F + 0.914, -4.28), B.color(Color(0.18, 0.19, 0.2), 0.2, 0.8), false)
	_rod(geo, Vector3(1.95, F + 0.91, -4.52), Vector3(1.95, F + 1.22, -4.52), 0.014, m.chrome)
	var spout := _rod(geo, Vector3(1.95, F + 1.22, -4.52), Vector3(1.95, F + 1.18, -4.32), 0.011, m.chrome)
	spout.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_rod(geo, Vector3(2.02, F + 0.95, -4.5), Vector3(2.06, F + 0.95, -4.5), 0.008, m.chrome)
	# The drying rack and the two mugs that shouldn't be there.
	for rx in 5:
		_rod(geo, Vector3(2.28 + rx * 0.05, F + 0.92, -4.45), Vector3(2.28 + rx * 0.05, F + 1.05, -4.42), 0.003, m.chrome)
	_rod(geo, Vector3(2.26, F + 0.92, -4.15), Vector3(2.52, F + 0.92, -4.15), 0.004, m.chrome)
	_rod(geo, Vector3(2.26, F + 0.92, -4.45), Vector3(2.52, F + 0.92, -4.45), 0.004, m.chrome)
	mugs = Node3D.new()
	geo.add_child(mugs)
	mugs.position = Vector3(2.4, F + 0.93, -4.3)
	for mi in 2:
		var mcol: Color = [Color(0.92, 0.9, 0.85), Color(0.25, 0.32, 0.4)][mi]
		var mug := B.cylinder(mugs, 0.042, 0.095, Vector3(-0.06 + mi * 0.12, 0.048, 0.02 - mi * 0.06), B.color(mcol, 0.15))
		mug.rotation.z = 0.0
		var hnd := MeshInstance3D.new()
		var ht := TorusMesh.new()
		ht.inner_radius = 0.018
		ht.outer_radius = 0.026
		hnd.mesh = ht
		hnd.material_override = B.color(mcol, 0.15)
		mugs.add_child(hnd)
		hnd.position = Vector3(-0.06 + mi * 0.12 + 0.045, 0.05, 0.02 - mi * 0.06)
		hnd.rotation.x = PI * 0.5
	mugs.visible = false
	kettle = B.prop(geo, "vintage_electric_kettle", Vector3(1.3, F + 0.91, -4.3), 20.0, 1.0, false)
	B.cbox(geo, Vector3(0.16, 0.01, 0.16), Vector3(1.3, F + 0.915, -4.3), m.black, 0.01, false)
	# Splashback, open oak shelves with jars and plates.
	B.wall(geo, Vector2(0.74, -4.535), Vector2(2.58, -4.535), F + 0.91, 0.55, 0.01, m.splash)
	for sy in [F + 1.55, F + 1.95]:
		B.cbox(geo, Vector3(1.5, 0.03, 0.24), Vector3(1.7, sy, -4.42), m.oak, 0.006, false)
		for bx in [1.05, 2.35]:
			B.box(geo, Vector3(0.02, 0.1, 0.16), Vector3(bx, sy - 0.06, -4.48), m.iron, false)
	for ji in 5:
		var jar := B.cylinder(geo, 0.045, 0.13 + (ji % 2) * 0.04, Vector3(1.1 + ji * 0.12, F + 1.565 + (0.13 + (ji % 2) * 0.04) * 0.5, -4.42), B.glass_mat(Color(0.8, 0.85, 0.82, 0.35)))
		jar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		B.cylinder(geo, 0.047, 0.02, Vector3(1.1 + ji * 0.12, F + 1.565 + 0.13 + (ji % 2) * 0.04 + 0.01, -4.42), m.oak)
		B.cylinder(geo, 0.04, 0.08 + (ji % 2) * 0.04, Vector3(1.1 + ji * 0.12, F + 1.565 + (0.08 + (ji % 2) * 0.04) * 0.5, -4.42), B.color([Color(0.85, 0.75, 0.55), Color(0.4, 0.25, 0.15), Color(0.95, 0.95, 0.9), Color(0.75, 0.55, 0.2), Color(0.3, 0.2, 0.1)][ji], 0.9))
	for pl in 6:
		B.cylinder(geo, 0.12, 0.012, Vector3(2.05, F + 1.98 + pl * 0.014, -4.42), m.ceramic)
	for bw in 3:
		B.cylinder(geo, 0.07, 0.06, Vector3(1.45 + bw * 0.15, F + 1.995, -4.42), B.color([Color(0.7, 0.4, 0.3), Color(0.9, 0.88, 0.8), Color(0.35, 0.45, 0.5)][bw], 0.3))
	_socket(Vector3(1.0, F + 1.15, -4.53), 0.0)
	# A runner on the kitchen floor and Biscuit's bowls.
	B.box(geo, Vector3(0.7, 0.008, 1.7), Vector3(1.1, F + 0.004, -2.55), B.mat("quatrefoil_jacquard_fabric", 1.2, Color(0.5, 0.55, 0.62)), false)
	B.cbox(geo, Vector3(0.5, 0.008, 0.3), Vector3(2.85, F + 0.004, -4.3), B.color(Color(0.7, 0.3, 0.25), 0.9), 0.05, false)
	for cb in 2:
		var cbw := B.cylinder(geo, 0.075, 0.05, Vector3(2.73 + cb * 0.22, F + 0.033, -4.3), m.steel)
		cbw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	B.text(geo, "BISCUIT", Vector3(2.85, F + 0.01, -4.2), 0.035, 0.0, Color(0.95, 0.9, 0.85), Hud.font_bold).rotation.x = -PI * 0.5
	# The kitchen light: a pendant over the table, on the switch by the bathroom wall.
	_no_shadow(B.prop(geo, "modern_ceiling_lamp_01", Vector3(1.9, F + 1.82, -1.7), 0.0, 0.75, false))
	var kshade := _glow(Color(1.0, 0.85, 0.62), 3.0, apt_emissives)
	var kdisc := B.cylinder(geo, 0.09, 0.006, Vector3(1.9, F + 1.99, -1.7), kshade)
	kdisc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var kl := _apt_light(Vector3(1.9, F + 1.9, -1.7), Color(1.0, 0.8, 0.56), 1.6, 5.5, true)
	kl.shadow_bias = 0.05
	lamps[2] = kl
	_lamp_shades[2] = kshade
	_switch(Vector3(2.95, F + 1.2, -4.53), 0.0)
	lamp_uses[2] = _use(Vector3(2.95, F + 1.2, -4.48), Vector3(0.25, 0.25, 0.15), "Light switch")


## The photo on the fridge: Nora and Jess at the seaside. Defaced, Jess's face is scribbled out.
func _photo_material(defaced: bool) -> StandardMaterial3D:
	var tex := B.render_once(self, Vector2i(260, 304), _build_polaroid.bind(defaced))
	var pm := StandardMaterial3D.new()
	pm.albedo_texture = tex
	pm.roughness = 0.45
	return pm


func _build_polaroid(vp: SubViewport, defaced: bool) -> void:
	var root := Control.new()
	root.size = Vector2(260, 304)
	vp.add_child(root)
	var bg := ColorRect.new()
	bg.color = Color(0.95, 0.94, 0.9)
	bg.size = root.size
	root.add_child(bg)
	var bands := [[Color(0.62, 0.74, 0.86), 0.0, 0.42], [Color(0.32, 0.47, 0.58), 0.42, 0.6], [Color(0.82, 0.74, 0.58), 0.6, 1.0]]
	for bd in bands:
		var cr := ColorRect.new()
		cr.color = bd[0]
		cr.position = Vector2(16, 16 + 228.0 * float(bd[1]))
		cr.size = Vector2(228, 228.0 * (float(bd[2]) - float(bd[1])))
		root.add_child(cr)
	var people := [[88.0, Color(0.25, 0.16, 0.1), Color(0.78, 0.6, 0.28), Color(0.93, 0.78, 0.66)], [172.0, Color(0.88, 0.76, 0.48), Color(0.72, 0.2, 0.22), Color(0.95, 0.8, 0.7)]]
	for pp in people:
		var x: float = pp[0]
		root.add_child(_poly_ellipse(Vector2(x, 232), Vector2(52, 60), pp[2]))
		root.add_child(_poly_ellipse(Vector2(x, 138), Vector2(34, 40), pp[1]))
		root.add_child(_poly_ellipse(Vector2(x, 142), Vector2(25, 30), pp[3]))
		root.add_child(_poly_ellipse(Vector2(x - 8, 140), Vector2(2.5, 2.5), Color(0.15, 0.1, 0.08)))
		root.add_child(_poly_ellipse(Vector2(x + 8, 140), Vector2(2.5, 2.5), Color(0.15, 0.1, 0.08)))
		var smile := Line2D.new()
		smile.points = PackedVector2Array([Vector2(x - 8, 154), Vector2(x, 158), Vector2(x + 8, 154)])
		smile.width = 2.0
		smile.default_color = Color(0.55, 0.25, 0.25)
		root.add_child(smile)
	if defaced:
		var sr := RandomNumberGenerator.new()
		sr.seed = 99
		for li in 3:
			var scr := Line2D.new()
			var pts := PackedVector2Array()
			for pi in 40:
				pts.append(Vector2(172 + sr.randf_range(-30, 30), 140 + sr.randf_range(-36, 34)))
			scr.points = pts
			scr.width = 5.0 - li
			scr.default_color = Color(0.03, 0.03, 0.04, 0.95)
			root.add_child(scr)
	var lab := Label.new()
	lab.text = "N + J, Cape May"
	lab.add_theme_font_override("font", Hud.font_hand)
	lab.add_theme_font_size_override("font_size", 26)
	lab.add_theme_color_override("font_color", Color(0.15, 0.15, 0.3))
	lab.position = Vector2(30, 252)
	root.add_child(lab)


func _poly_ellipse(c: Vector2, r: Vector2, col: Color) -> Polygon2D:
	var pg := Polygon2D.new()
	var pts := PackedVector2Array()
	for i in 28:
		var a := TAU * float(i) / 28.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	pg.polygon = pts
	pg.color = col
	return pg


# ---------------------------------------------------------------- living room

func _living() -> void:
	# The sofa faces the TV on the east wall, its back to the dining table (a crouch gap behind it).
	B.prop(geo, "sofa_02", Vector3(3.95, F, -2.45), 90.0, 1.0, true)
	B.prop(geo, "throw_pillows_01", Vector3(3.8, F + 0.42, -3.1), 75.0, 1.0, false)
	var thr := B.cbox(geo, Vector3(0.62, 0.03, 0.5), Vector3(3.87, F + 0.5, -1.87), _cloth(m.throw), 0.012, false)
	thr.rotation.z = 0.12
	B.cbox(geo, Vector3(0.05, 0.42, 0.5), Vector3(3.55, F + 0.32, -1.87), _cloth(m.throw), 0.012, false)
	# Rug, coffee table with a tea set and a book, a reading lamp by the sofa's end.
	B.box(geo, Vector3(2.0, 0.008, 2.4), Vector3(4.85, F + 0.004, -2.45), m.rug, false)
	var ct := B.prop(geo, "modern_coffee_table_01", Vector3(4.95, F, -2.45), 90.0, 1.0, true)
	var ctop := _top_of(ct)
	B.prop(geo, "tea_set_01", Vector3(4.95, ctop, -2.6), 90.0, 0.6, false)
	B.cbox(geo, Vector3(0.16, 0.025, 0.22), Vector3(4.9, ctop + 0.013, -2.1), B.color(Color(0.55, 0.15, 0.12), 0.7), 0.004, false)
	B.cbox(geo, Vector3(0.15, 0.02, 0.21), Vector3(4.9, ctop + 0.035, -2.1), B.color(Color(0.15, 0.25, 0.3), 0.7), 0.004, false).rotation.y = 0.2
	B.cbox(geo, Vector3(0.07, 0.012, 0.15), Vector3(5.05, ctop + 0.006, -2.05), m.black, 0.004, false)
	# The floor lamp (lamp 0): brass stem, linen drum shade.
	B.cylinder(geo, 0.16, 0.025, Vector3(3.35, F + 0.013, -3.8), m.brass)
	B.cylinder(geo, 0.012, 1.45, Vector3(3.35, F + 0.74, -3.8), m.brass)
	var fshade := _glow(Color(1.0, 0.86, 0.66), 1.8, apt_emissives)
	fshade.albedo_color = Color(0.92, 0.88, 0.8)
	fshade.cull_mode = BaseMaterial3D.CULL_DISABLED
	var fs := _cone(geo, 0.2, 0.24, 0.3, Vector3(3.35, F + 1.5, -3.8), fshade)
	fs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # linen lets the light through
	(fs.mesh as CylinderMesh).cap_top = false
	(fs.mesh as CylinderMesh).cap_bottom = false
	var fl := _apt_light(Vector3(3.35, F + 1.45, -3.8), Color(1.0, 0.78, 0.52), 1.5, 6.0, true)
	fl.shadow_bias = 0.05
	lamps[0] = fl
	_lamp_shades[0] = fshade
	lamp_uses[0] = _use(Vector3(3.35, F + 1.0, -3.8), Vector3(0.45, 1.5, 0.45), "Lamp")
	# The TV on its low unit against the bedroom wall; its standby LED survives the power cut.
	B.cbox(geo, Vector3(0.42, 0.5, 1.6), Vector3(6.13, F + 0.25, -2.3), m.oak, 0.01, true)
	for dzz in [-2.7, -1.9]:
		B.box(geo, Vector3(0.005, 0.4, 0.76), Vector3(5.917, F + 0.27, dzz), B.color(Color(0.18, 0.13, 0.1), 0.6), false)
	B.cbox(geo, Vector3(0.05, 0.62, 1.1), Vector3(6.29, F + 1.12, -2.3), m.black, 0.008, false)
	B.box(geo, Vector3(0.004, 0.58, 1.06), Vector3(6.263, F + 1.12, -2.3), m.screen_off, false)
	# The picture, when home.gd turns the set on by itself in the hunt.
	tv_screen = MeshInstance3D.new()
	var tq := QuadMesh.new()
	tq.size = Vector2(1.04, 0.56)
	tv_screen.mesh = tq
	tv_screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	geo.add_child(tv_screen)
	tv_screen.position = Vector3(6.258, F + 1.12, -2.3)
	tv_screen.rotation.y = -PI * 0.5
	tv_screen.visible = false
	tv_glow = B.omni(geo, Vector3(5.85, F + 1.1, -2.3), Color(0.62, 0.8, 0.72), 0.9, 4.8)
	tv_glow.light_volumetric_fog_energy = 0.3
	tv_glow.visible = false
	var led_m := B.emissive(Color(1.0, 0.05, 0.03), 4.0)
	var led := _sphere(geo, 0.005, Vector3(6.26, F + 0.82, -1.82), led_m)
	led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tv_standby = B.omni(geo, Vector3(6.2, F + 0.82, -1.85), Color(1.0, 0.1, 0.06), 0.1, 1.0)
	tv_standby.light_volumetric_fog_energy = 0.0
	B.cbox(geo, Vector3(0.2, 0.08, 0.3), Vector3(6.1, F + 0.54, -2.75), m.black, 0.01, false)
	B.prop(geo, "standing_picture_frame_01", Vector3(6.1, F + 0.5, -1.7), -110.0, 1.0, false)
	B.prop(geo, "ceramic_vase_03", Vector3(6.15, F + 0.5, -1.62), 0.0, 0.8, false)
	B.cbox(geo, Vector3(0.12, 0.012, 0.05), Vector3(6.05, F + 0.506, -2.05), m.black, 0.004, false)
	# An armchair angled at the TV, a side table and a plant.
	B.prop(geo, "mid_century_lounge_chair", Vector3(5.35, F, -0.95), -135.0, 1.0, true)
	B.prop(geo, "side_table_01", Vector3(5.95, F, -0.45), 0.0, 1.0, true)
	# (A potted plant stood at (6.0, -3.6), right in front of the bedroom doorway, with a print on
	# the wall behind it, inside the opening: nobody, him included, could get into the bedroom.)
	# The dining table and two chairs; a bowl of fruit.
	var tbl := B.prop(geo, "round_wooden_table_01", Vector3(1.9, F, -1.7), 0.0, 0.8, true)
	var tt := _top_of(tbl)
	B.prop(geo, "dining_chair_02", Vector3(1.9, F, -2.45), 0.0, 1.0, true)
	B.prop(geo, "dining_chair_02", Vector3(1.9, F, -0.95), 180.0, 1.0, true)
	var fbowl := B.prop(geo, "wooden_bowl_01", Vector3(1.85, tt, -1.75), 0.0, 1.0, false)
	for ap: Vector3 in [Vector3(1.8, 0.0, -1.78), Vector3(1.9, 0.0, -1.7), Vector3(1.86, 0.0, -1.82), Vector3(1.85, 0.04, -1.75)]:
		B.prop(geo, "food_apple_01", Vector3(ap.x, _top_of(fbowl) - 0.06 + ap.y, ap.z), ap.x * 400.0, 1.0, false)
	B.cbox(geo, Vector3(0.2, 0.03, 0.15), Vector3(2.15, tt + 0.015, -1.45), B.color(Color(0.2, 0.3, 0.35), 0.7), 0.004, false).rotation.y = 0.3
	B.cylinder(geo, 0.035, 0.07, Vector3(1.6, tt + 0.035, -1.5), B.color(Color(0.92, 0.9, 0.84), 0.6))
	# Plants: a tall money tree in the window corner, a smaller one on the sill.
	_no_shadow(B.prop(geo, "pachira_aquatica_01", Vector3(0.6, F, -0.72), 0.0, 1.0, false, "!_d$"))
	B.cylinder(geo, 0.2, 0.01, Vector3(0.6, F + 0.005, -0.72), m.dark)
	_no_shadow(B.prop(geo, "anthurium_botany_01", Vector3(1.9, F + 0.92, -0.32), 0.0, 1.0, false, "!_01_a$"))
	# Shelves and books in the alcove by the hall, and Biscuit's bed.
	# Back against the hall wall (face at x 6.34), open side to the room.
	B.prop(geo, "wooden_display_shelves_01", Vector3(6.145, F, -5.7), 0.0, 1.0, true)
	for bk in 3:
		B.prop(geo, "book_encyclopedia_set_01", Vector3(6.15, F + 0.62 + bk * 0.42, -5.665), 0.0, 0.8, false)
	B.cylinder(geo, 0.26, 0.11, Vector3(5.6, F + 0.055, -6.45), m.boucle)
	B.cylinder(geo, 0.2, 0.06, Vector3(5.6, F + 0.09, -6.45), B.mat("wool_boucle", 2.0, Color(0.6, 0.55, 0.5)))
	# Pictures on the walls.
	_print(Vector3(6.33, F + 1.6, -0.85), 0.42, 0.55, -90.0, Color(0.75, 0.62, 0.45), m.black)
	_print(Vector3(0.02, F + 1.6, -0.6), 0.36, 0.48, 90.0, Color(0.7, 0.5, 0.35), m.oak)
	_socket(Vector3(6.33, F + 0.3, -1.4), -90.0)
	_socket(Vector3(0.02, F + 0.3, -3.5), 90.0)
	_switch(Vector3(3.68, F + 1.2, -4.45), 0.0)
	# The smoke detector housing (the camera itself is added in _cameras).


# ---------------------------------------------------------------- bedroom

func _bedroom() -> void:
	# A linen drum pendant.
	# (no shadow: the lamp below it would throw the cord up onto the ceiling as a dark smudge)
	_rod(geo, Vector3(8.6, F + CEIL, -3.4), Vector3(8.6, F + 2.25, -3.4), 0.004, m.black).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dshade := _glow(Color(1.0, 0.85, 0.66), 1.2, apt_emissives)
	dshade.albedo_color = Color(0.85, 0.82, 0.75)
	dshade.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ds := _cone(geo, 0.24, 0.24, 0.22, Vector3(8.6, F + 2.14, -3.4), dshade)
	ds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # no hard band round the walls
	(ds.mesh as CylinderMesh).cap_top = false
	(ds.mesh as CylinderMesh).cap_bottom = false
	var bl := _apt_light(Vector3(8.6, F + 2.05, -3.4), Color(1.0, 0.8, 0.58), 1.1, 6.5, true)
	bl.shadow_bias = 0.05
	_switch(Vector3(6.49, F + 1.2, -4.45), 90.0)
	# The bed: head against the outer wall, raised on legs with a dark gap underneath (no valance
	# on the room side, so from under it she can see his shoes). Only its rim collides.
	var frame_m: Material = m.oak
	for lx in [8.95, 10.92]:
		for lz in [-5.15, -3.65]:
			B.box(geo, Vector3(0.05, 0.36, 0.05), Vector3(lx, F + 0.18, lz), frame_m, false)
	B.box(geo, Vector3(2.06, 0.14, 0.04), Vector3(9.94, F + 0.43, -3.62), frame_m, false)
	B.box(geo, Vector3(2.06, 0.14, 0.04), Vector3(9.94, F + 0.43, -5.18), frame_m, false)
	B.box(geo, Vector3(0.04, 0.14, 1.6), Vector3(8.92, F + 0.43, -4.4), frame_m, false)
	for slat in 8:
		B.box(geo, Vector3(0.07, 0.02, 1.52), Vector3(9.05 + slat * 0.26, F + 0.4, -4.4), frame_m, false)
	B.box(geo, Vector3(2.0, 0.005, 1.52), Vector3(9.94, F + 0.385, -4.4), m.dark, false)
	B.cbox(geo, Vector3(2.0, 0.22, 1.52), Vector3(9.94, F + 0.61, -4.4), m.linen, 0.05, false)
	# The far (north) half of the bedding never changes. bed_made is the rest as she left it;
	# bed_slept (wave 2) has the duvet turned back off the near half and someone's shape in it.
	# Mattress top is at F + 0.72, from x 8.94 (foot) to 10.94 (head), z -5.16 to -3.64.
	var top := F + 0.722
	# Her pillows and the cushion on the far side never change.
	B.cushion(geo, Vector3(0.42, 0.15, 0.64), Vector3(10.66, top + 0.1, -4.8), _cloth(m.linen), 0.32).rotation.z = 0.42
	B.cushion(geo, Vector3(0.38, 0.13, 0.6), Vector3(10.48, top + 0.1, -4.72), _cloth(m.linen), 0.32).rotation = Vector3(0.0, 0.1, 0.28)
	B.cushion(geo, Vector3(0.3, 0.12, 0.42), Vector3(10.3, top + 0.1, -4.4), _cloth(m.velvet), 0.4).rotation = Vector3(0.05, -0.2, 0.32)
	bed_made = Node3D.new()
	geo.add_child(bed_made)
	# The duvet, quilted in squares, drapes down both sides and over the foot; the top sheet is
	# folded back over it at the head end.
	B.quilt(bed_made, 8.94, -5.16, 10.32, -3.64, top, Vector4(0.24, 0.0, 0.22, 0.22), m.duvet, 0.035, 0.34, 3)
	B.quilt(bed_made, 10.16, -5.16, 10.44, -3.64, top + 0.05, Vector4(0.0, 0.0, 0.2, 0.2), m.linen, 0.012, 0.5, 5)
	B.cushion(bed_made, Vector3(0.42, 0.15, 0.64), Vector3(10.66, top + 0.1, -3.98), _cloth(m.linen), 0.32).rotation.z = 0.42
	B.quilt(bed_made, 8.98, -5.16, 9.42, -3.64, top + 0.075, Vector4(0.0, 0.0, 0.18, 0.18), m.throw, 0.008, 0.6, 7)
	bed_slept = Node3D.new()
	geo.add_child(bed_slept)
	# The duvet thrown back off the near half: it covers the far half and is turned over on itself
	# in a soft roll down the middle.
	B.quilt(bed_slept, 8.94, -5.16, 10.32, -4.55, top, Vector4(0.24, 0.0, 0.22, 0.0), m.duvet, 0.035, 0.34, 3)
	B.quilt(bed_slept, 10.16, -5.16, 10.44, -4.55, top + 0.05, Vector4(0.0, 0.0, 0.2, 0.0), m.linen, 0.012, 0.5, 5)
	var roll := MeshInstance3D.new()
	var rc := CapsuleMesh.new()
	rc.radius = 0.09
	rc.height = 1.5
	rc.radial_segments = 24
	roll.mesh = rc
	roll.material_override = _cloth(m.duvet)
	bed_slept.add_child(roll)
	roll.position = Vector3(9.66, top + 0.07, -4.48)
	roll.rotation = Vector3(0.0, 0.04, PI * 0.5)
	roll.scale = Vector3(0.75, 1.0, 1.25)
	# Her pillow, dented, and the long hollow of a body in the bottom sheet.
	B.cushion(bed_slept, Vector3(0.42, 0.11, 0.62), Vector3(10.64, top + 0.07, -3.98), _cloth(m.linen), 0.32).rotation = Vector3(0.05, 0.12, 0.3)
	bed_slept.add_child(_hollow(Vector3(10.6, F + 0.84, -3.98), Vector2(0.34, 0.3), 0.8, -0.22))
	# Shoulders, hips, legs: a body's length of hollows in the bottom sheet.
	bed_slept.add_child(_hollow(Vector3(10.05, F + 0.7225, -3.98), Vector2(0.7, 0.55), 0.85, 0.0))
	bed_slept.add_child(_hollow(Vector3(9.55, F + 0.723, -3.97), Vector2(0.75, 0.5), 0.8, 0.05))
	bed_slept.add_child(_hollow(Vector3(9.05, F + 0.7235, -3.93), Vector2(0.8, 0.36), 0.65, 0.08))
	B.quilt(bed_slept, 8.98, -5.16, 9.42, -4.6, top + 0.075, Vector4(0.0, 0.0, 0.18, 0.0), m.throw, 0.008, 0.6, 7)
	bed_slept.visible = false
	B.cbox(geo, Vector3(0.08, 1.2, 1.72), Vector3(10.93, F + 0.75, -4.4), m.velvet_head, 0.04, false)
	for bz in [-5.17, -3.63]:
		B.blocker(geo, Vector3(2.1, 0.44, 0.06), Vector3(9.95, F + 0.58, bz))
	B.blocker(geo, Vector3(0.06, 0.44, 1.6), Vector3(8.93, F + 0.58, -4.4))
	# Nightstands, the alarm clock (a camera, added in _cameras) and the bedside lamp (lamp 1).
	var ns := B.prop(geo, "painted_wooden_nightstand", Vector3(10.7, F, -2.95), -90.0, 1.0, true)
	var nst := _top_of(ns)
	B.cylinder(geo, 0.06, 0.24, Vector3(10.72, nst + 0.12, -3.13), B.color(Color(0.55, 0.62, 0.6), 0.2))
	var bshade := _glow(Color(1.0, 0.84, 0.62), 1.6, apt_emissives)
	bshade.albedo_color = Color(0.95, 0.9, 0.82)
	bshade.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bsh := _cone(geo, 0.1, 0.15, 0.18, Vector3(10.72, nst + 0.33, -3.13), bshade)
	(bsh.mesh as CylinderMesh).cap_top = false
	(bsh.mesh as CylinderMesh).cap_bottom = false
	bsh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bdl := _apt_light(Vector3(10.65, nst + 0.3, -3.13), Color(1.0, 0.76, 0.5), 1.0, 4.5, true)
	bdl.shadow_bias = 0.05
	lamps[1] = bdl
	_lamp_shades[1] = bshade
	lamp_uses[1] = _use(Vector3(10.72, nst + 0.25, -3.13), Vector3(0.35, 0.45, 0.35), "Lamp")
	B.cbox(geo, Vector3(0.12, 0.02, 0.17), Vector3(10.75, nst + 0.01, -2.78), B.color(Color(0.3, 0.12, 0.1), 0.7), 0.004, false)
	B.cylinder(geo, 0.035, 0.1, Vector3(10.62, nst + 0.05, -2.8), B.glass_mat(Color(0.8, 0.85, 0.9, 0.3)))
	var ns2 := B.prop(geo, "ClassicNightstand_01", Vector3(10.7, F, -5.75), -90.0, 1.0, true)
	_no_shadow(B.prop(geo, "potted_plant_04", Vector3(10.7, _top_of(ns2), -5.75), 0.0, 1.6, false))
	# The desk under the corkboard, with her laptop, a lamp and a chair.
	B.cbox(geo, Vector3(0.6, 0.035, 1.2), Vector3(6.79, F + 0.74, -1.5), m.oak, 0.008, true)
	for dlz in [-2.05, -0.95]:
		for dlx in [6.53, 7.04]:
			_rod(geo, Vector3(dlx, F, dlz), Vector3(dlx + (0.02 if dlx > 7.0 else -0.0), F + 0.72, dlz), 0.012, m.iron)
	B.cbox(geo, Vector3(0.5, 0.12, 0.4), Vector3(6.77, F + 0.66, -1.9), m.oak, 0.006, false)
	B.box(geo, Vector3(0.12, 0.012, 0.012), Vector3(7.025, F + 0.66, -1.9), m.brass, false)
	B.blocker(geo, Vector3(0.6, 0.76, 1.2), Vector3(6.79, F + 0.38, -1.5))
	var lb := B.cbox(geo, Vector3(0.24, 0.018, 0.33), Vector3(6.73, F + 0.769, -1.5), B.color(Color(0.62, 0.63, 0.65), 0.3, 0.6), 0.006, false)
	lb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	B.box(geo, Vector3(0.14, 0.002, 0.28), Vector3(6.75, F + 0.779, -1.5), B.color(Color(0.1, 0.1, 0.11), 0.5), false)
	var lid := Node3D.new()
	geo.add_child(lid)
	lid.position = Vector3(6.615, F + 0.776, -1.5)
	lid.rotation.z = deg_to_rad(15.0)
	B.cbox(lid, Vector3(0.012, 0.23, 0.33), Vector3(-0.006, 0.115, 0), B.color(Color(0.62, 0.63, 0.65), 0.3, 0.6), 0.005, false)
	B.box(lid, Vector3(0.002, 0.215, 0.315), Vector3(0.0005, 0.115, 0), m.black, false)
	laptop_screen = MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(0.29, 0.185)
	laptop_screen.mesh = sq
	var scr := B.emissive(Color(0.08, 0.1, 0.14), 0.4)
	laptop_screen.material_override = scr
	laptop_screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lid.add_child(laptop_screen)
	laptop_screen.position = Vector3(0.0025, 0.118, 0)
	laptop_screen.rotation.y = PI * 0.5
	laptop_use = _use(Vector3(6.78, F + 0.9, -1.5), Vector3(0.45, 0.35, 0.5), "Use the laptop")
	OfficeDressing.sit(B.prop(geo, "desk_lamp_arm_01", Vector3(6.78, F + 0.757, -2.0), 90.0, 1.0, false), F + 0.757)
	OfficeDressing.sit(B.prop(geo, "vintage_stapler", Vector3(6.6, F + 0.757, -1.0), 70.0, 1.0, false), F + 0.757)
	OfficeDressing.pencil_cup(geo, Vector3(6.6, F + 0.757, -1.22))
	var mug := B.cylinder(geo, 0.04, 0.09, Vector3(6.95, F + 0.802, -1.95), B.color(Color(0.85, 0.65, 0.3), 0.2))
	mug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	B.prop(geo, "dining_chair_02", Vector3(7.35, F, -1.45), -100.0, 1.0, true)
	# Corkboard: pinned notes, a calendar, photos.
	B.cbox(geo, Vector3(0.02, 0.62, 0.92), Vector3(6.49, F + 1.45, -1.5), m.cork, 0.005, false)
	B.box(geo, Vector3(0.03, 0.66, 0.96), Vector3(6.485, F + 1.45, -1.5), m.oak, false)
	var notes := [[1.62, -1.78, Color(0.98, 0.92, 0.5)], [1.32, -1.86, Color(0.95, 0.95, 0.92)], [1.58, -1.25, Color(0.6, 0.8, 0.95)], [1.3, -1.2, Color(0.95, 0.7, 0.75)], [1.45, -1.52, Color(0.95, 0.95, 0.92)]]
	for nt in notes:
		var nb := B.box(geo, Vector3(0.003, 0.13, 0.11), Vector3(6.503, F + float(nt[0]), float(nt[1])), B.color(nt[2], 0.85), false)
		nb.rotation.x = rng.randf_range(-0.12, 0.12)
		_sphere(geo, 0.007, Vector3(6.507, F + float(nt[0]) + 0.05, float(nt[1])), B.color(Color(0.8, 0.1, 0.1), 0.3))
	B.text(geo, "rent 1st\ndentist thu\nmom bday!", Vector3(6.506, F + 1.33, -1.86), 0.016, 90.0, Color(0.15, 0.15, 0.3), Hud.font_hand)
	# A full-length mirror on the outer wall, a rug, a chair for clothes, plants and pictures.
	B.cbox(geo, Vector3(0.03, 1.62, 0.52), Vector3(10.96, F + 0.92, -1.3), m.oak, 0.01, false)
	B.box(geo, Vector3(0.005, 1.52, 0.42), Vector3(10.943, F + 0.92, -1.3), m.mirror, false)
	B.box(geo, Vector3(1.7, 0.008, 1.1), Vector3(9.7, F + 0.004, -2.85), B.mat("quatrefoil_jacquard_fabric", 1.2, Color(0.66, 0.66, 0.72)), false)
	_no_shadow(B.prop(geo, "potted_plant_01", Vector3(10.72, F, -0.55), 0.0, 1.0, true))
	_no_shadow(B.prop(geo, "potted_plant_02", Vector3(6.88, F, -0.45), 0.0, 1.0, true))
	_print(Vector3(10.97, F + 1.7, -4.4), 0.95, 0.62, -90.0, Color(0.5, 0.6, 0.62), m.oak)
	_print(Vector3(8.0, F + 1.55, -8.37), 0.4, 0.5, 0.0, Color(0.62, 0.5, 0.42), m.black)
	_socket(Vector3(10.97, F + 0.3, -3.3), -90.0)
	_socket(Vector3(6.49, F + 0.3, -2.3), 90.0)
	# Her dressing gown on a hook by the door. In wave 2 it is folded on the desk chair instead.
	_rod(geo, Vector3(6.48, F + 1.7, -5.05), Vector3(6.56, F + 1.74, -5.05), 0.008, m.brass)
	_sphere(geo, 0.013, Vector3(6.565, F + 1.745, -5.05), m.brass)
	var terry_pink := B.color(Color(0.84, 0.66, 0.64), 0.97)
	gown_hook = Node3D.new()
	geo.add_child(gown_hook)
	_coat(gown_hook, Vector3(6.58, F + 1.74, -5.05), 0.42, 1.12, terry_pink, 90.0, 0.13)
	# The belt's two ends hanging down the front.
	for bz: float in [-5.1, -4.99]:
		_rod(gown_hook, Vector3(6.665, F + 1.1, bz), Vector3(6.67, F + 0.72, bz + (bz + 5.045) * 0.6), 0.014, _cloth(terry_pink), 8)
	gown_chair = Node3D.new()
	geo.add_child(gown_chair)
	gown_chair.position = Vector3(7.4, F + 0.47, -1.45)
	gown_chair.rotation.y = deg_to_rad(-100.0)
	var g1 := B.cbox(gown_chair, Vector3(0.36, 0.07, 0.32), Vector3(0.0, 0.035, 0.0), _cloth(terry_pink), 0.03, false)
	g1.rotation.y = 0.04
	var g2 := B.cbox(gown_chair, Vector3(0.33, 0.055, 0.3), Vector3(0.01, 0.095, 0.005), _cloth(terry_pink), 0.025, false)
	g2.rotation.y = -0.05
	_rod(gown_chair, Vector3(-0.15, 0.13, -0.1), Vector3(0.15, 0.13, -0.08), 0.014, _cloth(terry_pink), 8)
	gown_chair.visible = false
	# Clothes over the back of a chair in the corner and a laundry pile.
	var lbk := B.prop(geo, "wicker_basket_01", Vector3(10.6, F, -6.55), -20.0, 1.0, true)
	B.cbox(geo, Vector3(0.36, 0.06, 0.3), Vector3(10.6, _top_of(lbk) + 0.01, -6.55), _cloth(m.jersey), 0.03, false).rotation.y = 0.5
	B.cbox(geo, Vector3(0.5, 0.04, 0.35), Vector3(10.45, F + 0.02, -6.2), _cloth(m.jersey), 0.02, false).rotation.y = -0.4


# ---------------------------------------------------------------- the bedroom closet

func _wardrobe() -> void:
	var paint := B.color(Color(0.88, 0.87, 0.83), 0.45)
	var z_front := -7.6
	# Carcass: sides, top, plinth; fixed panels at each end; two hinged doors in the middle.
	for sx in [6.72, 10.18]:
		B.box(geo, Vector3(0.04, 2.36, 0.8), Vector3(sx, F + 1.18, -8.0), paint)
	B.box(geo, Vector3(3.5, 0.04, 0.8), Vector3(8.45, F + 2.34, -8.0), paint, false)
	B.box(geo, Vector3(3.5, 0.34, 0.04), Vector3(8.45, F + 2.53, z_front), paint, false)
	B.box(geo, Vector3(3.5, 0.06, 0.78), Vector3(8.45, F + 0.03, -8.0), m.dark, false)
	for fp in [[6.74, 7.6], [9.3, 10.16]]:
		var fx := (float(fp[0]) + float(fp[1])) * 0.5
		var fw := float(fp[1]) - float(fp[0])
		B.cbox(geo, Vector3(fw, 2.26, 0.03), Vector3(fx, F + 1.19, z_front), paint, 0.006, false)
		for py in [0.62, 1.72]:
			B.box(geo, Vector3(fw - 0.16, 0.9, 0.005), Vector3(fx, F + py, z_front + 0.017), B.color(Color(0.84, 0.83, 0.79), 0.5), false)
	B.blocker(geo, Vector3(3.46, 2.3, 0.06), Vector3(8.45, F + 1.15, z_front - 0.02))
	for di in 2:
		var pv := Node3D.new()
		geo.add_child(pv)
		var sgn := 1.0 if di == 0 else -1.0
		pv.position = Vector3(7.6 if di == 0 else 9.3, F + 0.05, z_front + 0.02)
		B.cbox(pv, Vector3(0.84, 2.24, 0.03), Vector3(sgn * 0.425, 1.12, 0), paint, 0.006, false)
		for py2 in [0.55, 1.65]:
			B.box(pv, Vector3(0.68, 0.9, 0.005), Vector3(sgn * 0.425, py2, 0.017), B.color(Color(0.84, 0.83, 0.79), 0.5), false)
		_rod(pv, Vector3(sgn * 0.8, 0.95, 0.04), Vector3(sgn * 0.8, 1.25, 0.04), 0.009, m.brass)
		wardrobe_doors.append(pv)
	wardrobe_use = _use(Vector3(8.45, F + 1.1, -7.5), Vector3(1.6, 2.0, 0.3), "Open the closet", 1.5)
	# Inside: a rail with clothes at both ends and an empty space in the middle.
	_rod(geo, Vector3(6.76, F + 1.95, -8.0), Vector3(10.14, F + 1.95, -8.0), 0.014, m.chrome)
	B.box(geo, Vector3(3.42, 0.025, 0.7), Vector3(8.45, F + 2.1, -8.02), paint, false)
	var cloth_cols := [Color(0.18, 0.2, 0.25), Color(0.6, 0.15, 0.15), Color(0.85, 0.82, 0.75), Color(0.25, 0.3, 0.22), Color(0.1, 0.1, 0.1), Color(0.55, 0.5, 0.65), Color(0.75, 0.6, 0.45)]
	var hx := 6.85
	var ci := 0
	while hx < 10.1:
		if hx > 7.72 and hx < 9.18:
			hx += 0.06
			continue
		var c: Color = cloth_cols[ci % cloth_cols.size()]
		var ln := 0.7 + 0.35 * float((ci * 7) % 5) / 4.0
		var hang := _coat(geo, Vector3(hx, F + 1.92, -8.0), 0.36, ln, B.mat("cotton_jersey", 2.0, c), 0.0, 0.05)
		hang.rotation.y = rng.randf_range(-0.12, 0.12)
		_rod(geo, Vector3(hx - 0.18, F + 1.9, -8.0), Vector3(hx + 0.18, F + 1.9, -8.0), 0.006, m.oak)
		hx += 0.09
		ci += 1
	for bxi in 4:
		B.cbox(geo, Vector3(0.36, 0.22, 0.3), Vector3(6.98 + bxi * 0.42 + (1.75 if bxi > 1 else 0.0), F + 2.23, -8.1), B.color([Color(0.75, 0.6, 0.45), Color(0.3, 0.32, 0.35), Color(0.85, 0.82, 0.75), Color(0.55, 0.4, 0.3)][bxi], 0.8), 0.01, false)
	for sb in 3:
		B.cbox(geo, Vector3(0.3, 0.12, 0.22), Vector3(7.0 + sb * 0.3 + (2.4 if sb == 2 else 0.0), F + 0.12, -8.1), B.color(Color(0.7, 0.66, 0.6), 0.8), 0.008, false)
	B.prop(geo, "cardboard_box_01", Vector3(9.8, F + 0.06, -8.05), 15.0, 0.55, false)
	# The hall closet off the hall: a louvred door she can see out through, coats, a vacuum, boxes.
	hall_closet_door = Door.create(self, Vector3(5.2, F, -6.99), 0.6, 2.03, paint, 90.0, m.brass)
	(hall_closet_door.body.get_child(0) as MeshInstance3D).visible = false
	var hb := hall_closet_door.body
	for stx in [0.035, 0.565]:
		B.box(hb, Vector3(0.06, 2.01, 0.04), Vector3(stx, 1.005, 0), paint, false)
	for ry in [0.06, 1.0, 1.97]:
		B.box(hb, Vector3(0.48, 0.09 if ry != 1.0 else 0.1, 0.04), Vector3(0.3, ry, 0), paint, false)
	for seg in [[0.13, 0.93], [1.07, 1.9]]:
		var yy := float(seg[0])
		while yy < float(seg[1]):
			var sl := B.box(hb, Vector3(0.48, 0.006, 0.045), Vector3(0.3, yy, 0), paint, false)
			sl.rotation.x = 0.6 # gaps wide enough to watch the hall through
			sl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			yy += 0.055
	_rod(geo, Vector3(6.1, F + 1.85, -8.33), Vector3(6.1, F + 1.85, -6.97), 0.012, m.chrome)
	B.box(geo, Vector3(1.08, 0.02, 1.38), Vector3(5.8, F + 2.08, -7.65), paint, false)
	for cc in [[-8.2, Color(0.3, 0.25, 0.2), 0.95], [-8.05, Color(0.15, 0.17, 0.22), 1.05], [-7.1, Color(0.4, 0.42, 0.45), 0.85]]:
		_coat(geo, Vector3(6.1, F + 1.83, float(cc[0])), 0.4, float(cc[2]), B.mat("wool_boucle", 2.0, cc[1]), 180.0, 0.1)
	B.cbox(geo, Vector3(0.3, 0.32, 0.25), Vector3(6.15, F + 0.16, -8.15), B.color(Color(0.55, 0.12, 0.14), 0.4), 0.06, false)
	_rod(geo, Vector3(6.15, F + 0.3, -8.15), Vector3(6.1, F + 0.95, -8.05), 0.015, m.grey_plastic)
	for bb in 2:
		B.cbox(geo, Vector3(0.45, 0.3, 0.38), Vector3(5.75, F + 2.25, -8.05 + bb * 0.5), B.color([Color(0.72, 0.58, 0.42), Color(0.66, 0.55, 0.4)][bb], 0.85), 0.01, false)
	var hbroom := B.prop(geo, "wooden_broom", Vector3(6.2, F, -7.05), 0.0, 1.0, false)
	hbroom.rotation.z = -0.06
	OfficeDressing.sit(hbroom, F)


# ---------------------------------------------------------------- 4B's windows, street spill, lightning

func _windows_4b() -> void:
	var sill_m: Material = m.oak
	var rod_m: Material = m.iron
	var openings := [[1.0, 2.4, 0.9, 2.3, m.velvet], [3.6, 5.4, 0.9, 2.3, m.velvet], [6.9, 8.3, 0.9, 2.3, m.velvet], [BALCONY_X[0], BALCONY_X[1], 0.0, 2.2, m.velvet]]
	for op in openings:
		var x0: float = op[0]
		var x1: float = op[1]
		var y0: float = F + float(op[2])
		var y1: float = F + float(op[3])
		var cx := (x0 + x1) * 0.5
		# Plaster reveals through the wall's depth, and a deep sill.
		for rx in [x0 - 0.01, x1 + 0.01]:
			B.box(geo, Vector3(0.02, y1 - y0, 0.17), Vector3(rx, (y0 + y1) * 0.5, -0.07), m.plaster, false)
		B.box(geo, Vector3(x1 - x0 + 0.02, 0.02, 0.17), Vector3(cx, y1 + 0.01, -0.07), m.plaster, false)
		if float(op[2]) > 0.1:
			B.cbox(geo, Vector3(x1 - x0 + 0.1, 0.035, 0.24), Vector3(cx, y0 - 0.0175, -0.1), sill_m, 0.008, false)
		# A curtain rod above and two heavy curtains drawn to the sides.
		var ry := F + 2.45
		_rod(geo, Vector3(x0 - 0.32, ry, -0.3), Vector3(x1 + 0.32, ry, -0.3), 0.013, rod_m)
		for ex in [x0 - 0.34, x1 + 0.34]:
			_sphere(geo, 0.025, Vector3(ex, ry, -0.3), rod_m)
		var cm := _cloth(op[4])
		var c1 := _curtain(geo, Vector3(x0 - 0.3, ry - 0.03, -0.3), Vector3(x0 + 0.08, ry - 0.03, -0.3), 2.38, 3.0, 0.05, cm)
		var c2 := _curtain(geo, Vector3(x1 - 0.08, ry - 0.03, -0.3), Vector3(x1 + 0.3, ry - 0.03, -0.3), 2.38, 3.0, 0.05, cm)
		c1.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		c2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Radiators under the windows, things on the sills.
	_radiator(Vector3(1.7, F + 0.05, -0.27), 1.0, 0.0)
	_radiator(Vector3(4.5, F + 0.05, -0.27), 1.3, 0.0)
	_radiator(Vector3(7.6, F + 0.05, -0.27), 1.0, 0.0)
	B.prop(geo, "ceramic_vase_01", Vector3(4.0, F + 0.9, -0.12), 0.0, 0.7, false)
	B.cylinder(geo, 0.03, 0.08, Vector3(4.9, F + 0.94, -0.12), B.color(Color(0.95, 0.92, 0.85), 0.5))
	B.cylinder(geo, 0.032, 0.12, Vector3(7.3, F + 0.96, -0.12), B.color(Color(0.9, 0.86, 0.8), 0.5))
	# The street outside spills cold light through every window: it stays when the power dies.
	# Just outside each opening, aimed in and down, it lays the window frames and curtains across
	# the floor. The bedroom's has a little sodium orange from the lamp below.
	var spill := [[Vector3(1.7, F + 2.0, 1.2), Vector3(1.9, F, -3.2), Color(0.55, 0.64, 0.82), 5.0],
		[Vector3(4.5, F + 2.0, 1.2), Vector3(4.4, F, -3.4), Color(0.55, 0.64, 0.82), 5.5],
		[Vector3(7.6, F + 2.0, 1.2), Vector3(7.9, F, -3.4), Color(0.78, 0.68, 0.58), 4.5],
		[Vector3(9.7, F + 1.9, 1.3), Vector3(9.9, F, -3.0), Color(0.56, 0.64, 0.8), 4.5]]
	for sp in spill:
		var l := SpotLight3D.new()
		l.light_color = sp[2]
		l.light_energy = sp[3]
		l.spot_range = 10.0
		l.spot_angle = 26.0
		l.spot_angle_attenuation = 1.0
		l.shadow_enabled = true
		l.shadow_bias = 0.06
		l.shadow_normal_bias = 2.0 # no saw-tooth edges on the window reveals
		l.light_volumetric_fog_energy = 0.3
		l.light_specular = 0.4
		l.light_projector = _window_cookie()
		geo.add_child(l)
		l.position = sp[0]
		l.look_at(sp[1], Vector3.UP)
		window_lights.append(l)
	# Lightning: strong cold lights far outside, off until home.gd flashes them.
	for lp in [[Vector3(1.7, F + 0.2, 5.0), Vector3(1.9, F + 3.0, -5.0)], [Vector3(4.5, F + 0.2, 5.0), Vector3(4.6, F + 3.0, -6.0)], [Vector3(8.2, F + 0.2, 5.0), Vector3(8.6, F + 3.0, -6.0)]]:
		var ll := SpotLight3D.new()
		ll.light_color = Color(0.68, 0.78, 1.0)
		ll.light_energy = 0.0
		ll.spot_range = 20.0
		ll.spot_angle = 30.0
		ll.spot_angle_attenuation = 0.8
		ll.shadow_enabled = true
		ll.shadow_bias = 0.08
		ll.light_volumetric_fog_energy = 0.6
		geo.add_child(ll)
		ll.position = lp[0]
		ll.look_at(lp[1], Vector3.UP)
		lightning_lights.append(ll)
	# The flash's bounce down the windowless hall, so the far end (and her coat by the door) shows.
	var hb := B.omni(geo, Vector3(4.5, F + 2.2, -5.6), Color(0.68, 0.78, 1.0), 0.0, 5.0)
	hb.shadow_enabled = true
	hb.set_meta("flash_scale", 0.11)
	lightning_lights.append(hb)


## The shape a street light makes coming through a rainy window: the frame and its glazing bars
## in shadow, and the glass broken up by darker runs and beads of water.
var _cookie: ImageTexture
func _window_cookie() -> ImageTexture:
	if _cookie:
		return _cookie
	var n := 192
	var img := Image.create(n, n, false, Image.FORMAT_L8)
	var r := RandomNumberGenerator.new()
	r.seed = 77
	var val := PackedFloat32Array()
	val.resize(n * n)
	val.fill(1.0)
	# Rain on the glass: wavering runs and beads that dim the light a little.
	for k in 70:
		var x := r.randf_range(0, n)
		var y := r.randf_range(0, n * 0.6)
		var length := r.randf_range(10, 70)
		var w := r.randf_range(1.0, 2.6)
		for s in int(length):
			x += r.randf_range(-0.6, 0.6)
			var yy := int(y + s)
			for dx in range(-3, 4):
				var xx := int(x) + dx
				if xx < 0 or xx >= n or yy >= n:
					continue
				var f := exp(-float(dx * dx) / (w * w))
				val[yy * n + xx] = minf(val[yy * n + xx], 1.0 - 0.35 * f)
	for k in 160:
		var cx := r.randf_range(0, n)
		var cy := r.randf_range(0, n)
		var rad := r.randf_range(1.0, 3.0)
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var xx := int(cx) + dx
				var yy := int(cy) + dy
				if xx < 0 or yy < 0 or xx >= n or yy >= n:
					continue
				var d := sqrt(float(dx * dx + dy * dy)) / rad
				if d < 1.0:
					val[yy * n + xx] = minf(val[yy * n + xx], 0.6 + 0.4 * d)
	for y in n:
		for x in n:
			var v := val[y * n + x]
			# frame, a centre bar and a transom a third of the way down
			var fx := float(x) / n
			var fy := float(y) / n
			var frame := fx < 0.06 or fx > 0.94 or fy < 0.06 or fy > 0.94
			var bar := absf(fx - 0.5) < 0.018 or absf(fy - 0.36) < 0.016
			if frame or bar:
				v = 0.03
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	_cookie = ImageTexture.create_from_image(img)
	return _cookie


# ---------------------------------------------------------------- balcony and fire escape

func _balcony_and_fire_escape() -> void:
	var alu := B.color(Color(0.16, 0.17, 0.18), 0.35, 0.6)
	var x0: float = BALCONY_X[0]
	var x1: float = BALCONY_X[1]
	var top := F + 2.2
	# The frame in the opening, a fixed pane (outer track) and the sliding panel (inner track).
	for fx in [x0 + 0.02, x1 - 0.02]:
		B.box(geo, Vector3(0.04, 2.2, 0.14), Vector3(fx, F + 1.1, 0.0), alu)
	B.box(geo, Vector3(x1 - x0, 0.05, 0.14), Vector3((x0 + x1) * 0.5, top - 0.025, 0.0), alu, false)
	B.box(geo, Vector3(x1 - x0, 0.03, 0.14), Vector3((x0 + x1) * 0.5, F + 0.025, 0.0), alu, false)
	var fixed := Node3D.new()
	geo.add_child(fixed)
	fixed.position = Vector3(10.09, F, 0.04)
	B.box(fixed, Vector3(0.78, 2.12, 0.04), Vector3(0, 1.08, 0), alu)
	var fg := B.box(fixed, Vector3(0.68, 2.0, 0.012), Vector3(0, 1.08, 0.0), m.rain_glass, false)
	fg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Hide the solid frame face behind the glass: the panel is a frame of four bars.
	(fixed.get_child(0) as MeshInstance3D).visible = false
	for bar in [[Vector3(0.05, 2.12, 0.05), Vector3(-0.365, 1.08, 0)], [Vector3(0.05, 2.12, 0.05), Vector3(0.365, 1.08, 0)], [Vector3(0.78, 0.06, 0.05), Vector3(0, 0.05, 0)], [Vector3(0.78, 0.06, 0.05), Vector3(0, 2.11, 0)]]:
		B.box(fixed, bar[0], bar[1], alu, false)
	var slider := AnimatableBody3D.new()
	slider.sync_to_physics = false
	slider.set_meta("surface", "hard")
	add_child(slider)
	slider.position = Vector3(9.31, F, -0.03)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.78, 2.12, 0.05)
	cs.shape = bs
	cs.position = Vector3(0, 1.08, 0)
	slider.add_child(cs)
	for bar2 in [[Vector3(0.05, 2.12, 0.05), Vector3(-0.365, 1.08, 0)], [Vector3(0.06, 2.12, 0.05), Vector3(0.36, 1.08, 0)], [Vector3(0.78, 0.07, 0.05), Vector3(0, 0.05, 0)], [Vector3(0.78, 0.06, 0.05), Vector3(0, 2.11, 0)]]:
		B.box(slider, bar2[0], bar2[1], alu, false)
	var sg := B.box(slider, Vector3(0.68, 2.0, 0.012), Vector3(0, 1.08, 0), m.rain_glass, false)
	sg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.cbox(slider, Vector3(0.03, 0.22, 0.03), Vector3(0.33, 1.05, -0.04), m.chrome, 0.008, false)
	B.box(slider, Vector3(0.02, 0.05, 0.02), Vector3(0.33, 1.05, -0.065), m.grey_plastic, false)
	balcony_door = slider
	_balcony_x0 = slider.position.x
	balcony_use = _use(Vector3(9.3, F + 1.1, -0.1), Vector3(0.8, 1.2, 0.3), "Force the balcony door", 3.0)
	# The balcony: a concrete slab on brackets, iron railings, a gap where the fire escape starts.
	B.slab(geo, 8.6, 0.15, 11.0, 1.45, F, 0.16, m.concrete)
	B.box(geo, Vector3(2.4, 0.02, 1.3), Vector3(9.8, F + 0.002, 0.8), B.mat("rough_concrete", 0.6, Color(0.42, 0.42, 0.44), 0.3), false)
	for bx in [8.8, 10.8]:
		_beam(geo, Vector3(bx, F - 0.7, 0.16), Vector3(bx, F - 0.17, 1.35), 0.08, 0.08, m.iron)
	_railing(Vector3(8.6, F, 1.42), Vector3(11.0, F, 1.42))
	_railing(Vector3(10.98, F, 0.15), Vector3(10.98, F, 1.42))
	_railing(Vector3(8.62, F, 0.15), Vector3(8.62, F, 0.85))
	B.blocker(geo, Vector3(2.4, 1.1, 0.06), Vector3(9.8, F + 0.55, 1.45))
	B.blocker(geo, Vector3(0.06, 1.1, 1.3), Vector3(11.0, F + 0.55, 0.8))
	B.blocker(geo, Vector3(0.06, 1.1, 0.7), Vector3(8.6, F + 0.55, 0.5))
	B.blocker(geo, Vector3(0.06, 1.1, 0.6), Vector3(8.58, F + 0.55, 1.12))
	# On the balcony: a plant pot gone to seed, an ashtray, a folding chair.
	_no_shadow(B.prop(geo, "potted_plant_02", Vector3(10.7, F, 0.45), 40.0, 0.9, true))
	B.cylinder(geo, 0.06, 0.03, Vector3(10.5, F + 0.015, 1.2), m.steel)
	B.prop(geo, "plastic_monobloc_chair_01", Vector3(10.3, F, 0.95), 200.0, 1.0, true)
	# The fire escape: two landings, two flights and a drop ladder to the pavement.
	_fe_platform(Vector3(4.6, 6.0, 0.15), Vector3(9.6, 6.0, 0.85))
	_fe_platform(Vector3(4.6, 6.0, 0.85), Vector3(5.6, 6.0, 1.4))
	_fe_platform(Vector3(9.2, 6.0, 0.85), Vector3(9.6, 6.0, 1.4))
	_fe_platform(Vector3(5.2, 3.0, 0.15), Vector3(10.6, 3.0, 1.4))
	_railing(Vector3(4.6, 6.0, 1.38), Vector3(5.6, 6.0, 1.38))
	_railing(Vector3(9.2, 6.0, 1.38), Vector3(9.6, 6.0, 1.38))
	_railing(Vector3(4.62, 6.0, 0.15), Vector3(4.62, 6.0, 1.38))
	_railing(Vector3(9.58, 6.0, 0.15), Vector3(9.58, 6.0, 1.38))
	_railing(Vector3(5.2, 3.0, 1.38), Vector3(9.6, 3.0, 1.38))
	_railing(Vector3(10.1, 3.0, 1.38), Vector3(10.6, 3.0, 1.38))
	_railing(Vector3(10.58, 3.0, 0.15), Vector3(10.58, 3.0, 1.38))
	_railing(Vector3(5.22, 3.0, 0.15), Vector3(5.22, 3.0, 1.38))
	_fe_stairs(Vector3(8.6, F, 1.125), Vector3(5.0, 6.0, 1.125))
	_fe_stairs(Vector3(9.2, 6.0, 1.125), Vector3(5.6, 3.0, 1.125))
	for lx in [9.65, 10.05]:
		_rod(geo, Vector3(lx, 0.4, 1.5), Vector3(lx, 3.95, 1.5), 0.018, m.iron)
	var ry := 0.55
	while ry < 3.9:
		_rod(geo, Vector3(9.65, ry, 1.5), Vector3(10.05, ry, 1.5), 0.012, m.iron)
		ry += 0.3
	for gy in [3.0, 3.9]:
		_beam(geo, Vector3(9.6, gy, 1.42), Vector3(9.6, gy, 1.52), 0.04, 0.04, m.iron)
		_beam(geo, Vector3(10.1, gy, 1.42), Vector3(10.1, gy, 1.52), 0.04, 0.04, m.iron)
	escape_path = [Vector3(9.8, F + 0.05, 0.8), Vector3(8.75, F + 0.05, 1.125), Vector3(4.95, 6.05, 1.125), Vector3(4.9, 6.05, 0.45),
		Vector3(9.4, 6.05, 0.45), Vector3(9.45, 6.05, 1.125), Vector3(5.45, 3.05, 1.125), Vector3(5.4, 3.05, 0.45), Vector3(9.85, 3.05, 0.45),
		Vector3(9.85, 3.05, 1.2), ESCAPE_DOWN]


## An iron railing with posts, a top rail, a mid rail and balusters (visual only).
func _railing(a: Vector3, b: Vector3) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / length
	_rod(geo, a + Vector3(0, 1.0, 0), b + Vector3(0, 1.0, 0), 0.02, m.iron)
	_rod(geo, a + Vector3(0, 0.5, 0), b + Vector3(0, 0.5, 0), 0.01, m.iron)
	var n := int(length / 0.14)
	for i in n + 1:
		var p := a + dir * (length * float(i) / float(maxi(n, 1)))
		_rod(geo, p + Vector3(0, 0.04, 0), p + Vector3(0, 1.0, 0), 0.008 if i % 6 != 0 else 0.016, m.iron, 6)


## A fire-escape landing: a rusty grating in an iron frame, braced back to the wall.
func _fe_platform(a: Vector3, b: Vector3) -> void:
	var c := (a + b) * 0.5
	var sz := Vector3(absf(b.x - a.x), 0.03, absf(b.z - a.z))
	B.box(geo, sz, Vector3(c.x, a.y - 0.015, c.z), m.grate, false)
	for zz in [minf(a.z, b.z), maxf(a.z, b.z)]:
		B.box(geo, Vector3(sz.x, 0.08, 0.03), Vector3(c.x, a.y - 0.04, zz), m.iron, false)
	for xx in [minf(a.x, b.x), maxf(a.x, b.x)]:
		B.box(geo, Vector3(0.03, 0.08, sz.z), Vector3(xx, a.y - 0.04, c.z), m.iron, false)
	if a.z < 0.2:
		var bx := minf(a.x, b.x) + 0.2
		while bx < maxf(a.x, b.x):
			_beam(geo, Vector3(bx, a.y - 0.75, 0.16), Vector3(bx, a.y - 0.06, maxf(a.z, b.z) - 0.05), 0.04, 0.04, m.iron)
			bx += 1.6


## A fire-escape flight from `top` down to `bottom`: stringers, grating treads and handrails.
func _fe_stairs(top: Vector3, bottom: Vector3) -> void:
	var w := 0.55
	for side in [-1.0, 1.0]:
		var off := Vector3(0, 0, side * w * 0.5)
		_beam(geo, top + off - Vector3(0, 0.1, 0), bottom + off - Vector3(0, 0.1, 0), 0.03, 0.18, m.iron)
		_rod(geo, top + off + Vector3(0, 0.9, 0), bottom + off + Vector3(0, 0.9, 0), 0.016, m.iron)
		var steps := 6
		for si in steps + 1:
			var p := top.lerp(bottom, float(si) / float(steps)) + off
			_rod(geo, p, p + Vector3(0, 0.9, 0), 0.01, m.iron, 6)
	var n := int(absf(top.y - bottom.y) / 0.19)
	for i in n:
		var t := (float(i) + 0.5) / float(n)
		var p2 := top.lerp(bottom, t)
		var tr := B.box(geo, Vector3(absf(top.x - bottom.x) / float(n) + 0.03, 0.025, w - 0.04), Vector3(p2.x, p2.y - 0.02, p2.z), m.grate, false)
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# ---------------------------------------------------------------- hidden cameras

func _cameras() -> void:
	var led_m := B.emissive(Color(1.0, 0.05, 0.02), 6.0)
	# 1. The smoke detector over the living room.
	var c0 := Node3D.new()
	geo.add_child(c0)
	c0.position = CAM_LENS[0]
	B.cylinder(c0, 0.07, 0.035, Vector3(0, 0.022, 0), m.white_plastic, false, 28)
	B.cylinder(c0, 0.055, 0.008, Vector3(0, 0.002, 0), B.color(Color(0.82, 0.82, 0.8), 0.5), false, 28)
	for gi in 6:
		var slot := B.box(c0, Vector3(0.04, 0.004, 0.004), Vector3(0, 0.005, -0.03 + gi * 0.012), m.grey_plastic, false)
		slot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sphere(c0, 0.004, Vector3(0.035, -0.003, 0.0), m.lens)
	var l0 := _sphere(c0, 0.003, Vector3(0.025, -0.002, 0.02), led_m)
	# 2. The alarm clock on the nightstand, facing the bed.
	var c1 := Node3D.new()
	geo.add_child(c1)
	c1.position = CAM_LENS[1]
	B.prop(geo, "alarm_clock_01", Vector3(10.72, CAM_LENS[1].y - 0.12, CAM_LENS[1].z), -90.0, 1.0, false)
	_sphere(c1, 0.004, Vector3(-0.005, 0, 0), m.lens)
	var l1 := _sphere(c1, 0.003, Vector3(-0.004, -0.02, 0.03), led_m)
	# 3. The USB charger in the socket over the kitchen counter.
	var c2 := Node3D.new()
	geo.add_child(c2)
	c2.position = CAM_LENS[2]
	_socket(Vector3(0.03, CAM_LENS[2].y, CAM_LENS[2].z), 90.0)
	B.cbox(c2, Vector3(0.04, 0.05, 0.045), Vector3(0.0, 0, 0), m.white_plastic, 0.006, false)
	_sphere(c2, 0.003, Vector3(0.021, 0.012, 0), m.lens)
	var l2 := _sphere(c2, 0.0025, Vector3(0.021, -0.015, 0.012), led_m)
	_rod(geo, CAM_LENS[2] + Vector3(0.02, -0.02, 0), Vector3(0.12, F + 0.915, -2.5), 0.003, m.white_plastic, 6)
	B.cbox(geo, Vector3(0.075, 0.009, 0.15), Vector3(0.18, F + 0.915, -2.52), m.black, 0.005, false)
	for cam in [c0, c1, c2]:
		cameras.append(cam)
	for led in [l0, l1, l2]:
		led.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		led.visible = false
		camera_leds.append(led)
	camera_uses.append(_use(CAM_LENS[0] + Vector3(0, -0.05, 0), Vector3(0.3, 0.2, 0.3), "Cover the camera", 2.0))
	camera_uses.append(_use(CAM_LENS[1] + Vector3(0.05, -0.05, 0), Vector3(0.25, 0.25, 0.25), "Cover the camera", 2.0))
	camera_uses.append(_use(CAM_LENS[2] + Vector3(0.05, 0, 0), Vector3(0.2, 0.2, 0.25), "Cover the camera", 2.0))


# ---------------------------------------------------------------- Biscuit

func _biscuit() -> void:
	biscuit = Node3D.new()
	add_child(biscuit)
	biscuit.position = WARDROBE_INSIDE
	var fur := B.mat("cotton_jersey", 6.0, Color(0.2, 0.17, 0.14), 1.0, true, false)
	var light_fur := B.mat("cotton_jersey", 6.0, Color(0.42, 0.36, 0.3), 1.0, true, false)
	_sphere(biscuit, 0.1, Vector3(0, 0.17, 0.02), fur, Vector3(0.95, 0.9, 2.0))
	_sphere(biscuit, 0.075, Vector3(0, 0.15, -0.13), light_fur, Vector3(0.9, 0.85, 1.0))
	var head := Node3D.new()
	biscuit.add_child(head)
	head.position = Vector3(0, 0.27, -0.22)
	_sphere(head, 0.072, Vector3.ZERO, fur, Vector3(1.0, 0.9, 0.95))
	_sphere(head, 0.035, Vector3(0, -0.025, -0.055), light_fur, Vector3(1.1, 0.8, 0.9))
	_sphere(head, 0.008, Vector3(0, -0.012, -0.088), B.color(Color(0.35, 0.18, 0.18), 0.4))
	for ex in [-0.042, 0.042]:
		var ear := _cone(head, 0.0, 0.03, 0.06, Vector3(ex, 0.07, 0.005), fur)
		ear.rotation.z = -signf(ex) * 0.3
		var eye_m := B.emissive(Color(0.75, 0.85, 0.3), 1.6)
		eye_m.albedo_color = Color(0.7, 0.8, 0.2)
		_sphere(head, 0.013, Vector3(ex * 0.62, 0.012, -0.062), eye_m)
		_sphere(head, 0.005, Vector3(ex * 0.62, 0.012, -0.074), m.black, Vector3(0.4, 1.0, 0.5))
	for lp in [[-0.05, -0.12], [0.05, -0.12], [-0.05, 0.15], [0.05, 0.15]]:
		B.cylinder(biscuit, 0.018, 0.14, Vector3(lp[0], 0.07, lp[1]), fur, false, 8)
		_sphere(biscuit, 0.022, Vector3(lp[0], 0.012, float(lp[1]) - 0.01), light_fur, Vector3(1, 0.6, 1.3))
	_rod(biscuit, Vector3(0, 0.2, 0.2), Vector3(0, 0.3, 0.34), 0.017, fur, 8)
	_rod(biscuit, Vector3(0, 0.3, 0.34), Vector3(0, 0.42, 0.33), 0.015, fur, 8)
	_sphere(biscuit, 0.016, Vector3(0, 0.43, 0.32), fur)
	for mi in biscuit.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	biscuit.visible = false


# ---------------------------------------------------------------- hiding, patrol, rain, look

func _hide_spots() -> void:
	# "eye" is a suggested eye height (player.eye_override) for the spot, so the view is really from
	# under the bed, low in the tub, crouched behind the sofa.
	var spots := {
		"bed": {"pos": Vector3(9.95, F + 0.05, -4.4), "yaw": 180.0, "crouch": true, "look": Vector3(9.4, F, -2.9), "eye": 0.2, "prompt": "Hide under the bed", "at": Vector3(9.9, F + 0.3, -3.55), "size": Vector3(1.6, 0.6, 0.3)},
		"tub": {"pos": Vector3(0.9, F + 0.05, -8.02), "yaw": 180.0, "crouch": true, "look": Vector3(1.0, F, -7.1), "eye": 0.55, "prompt": "Hide in the tub", "at": Vector3(0.9, F + 0.8, -7.66), "size": Vector3(1.5, 1.0, 0.25)},
		"hall_closet": {"pos": Vector3(5.75, F + 0.05, -7.3), "yaw": 90.0, "crouch": false, "look": Vector3(4.2, F, -7.3), "eye": 1.55, "prompt": "Hide in the hall closet", "at": Vector3(5.12, F + 1.1, -7.3), "size": Vector3(0.25, 1.6, 0.7)},
		"sofa": {"pos": Vector3(3.15, F + 0.05, -2.45), "yaw": -90.0, "crouch": true, "look": Vector3(3.2, F, -0.8), "eye": 0.75, "prompt": "Hide behind the sofa", "at": Vector3(3.3, F + 0.6, -2.45), "size": Vector3(0.4, 0.8, 1.6)},
	}
	for k in spots.keys():
		var sd: Dictionary = spots[k]
		sd["use"] = _use(sd["at"], sd["size"], sd["prompt"])
		hide_spots[k] = sd


func _patrol() -> void:
	for pp in [Vector2(4.4, -7.4), Vector2(4.4, -5.6), Vector2(2.5, -6.4), Vector2(1.3, -3.0), Vector2(3.0, -0.8), Vector2(5.0, -3.7), Vector2(5.0, -5.4), Vector2(7.6, -3.8), Vector2(8.2, -6.6), Vector2(8.4, -1.0)]:
		patrol_points.append(Vector3(pp.x, F, pp.y))


func _make_rain() -> void:
	rain = B.rain(self, Vector3(18, 1, 7), 5500, 9.0, 1.4)
	rain.position = Vector3(START.x, 9.0, 7.5)

func _environment_tweaks() -> void:
	env.fog_density = 0.006
	env.fog_light_color = Color(0.14, 0.13, 0.13)
	env.ambient_light_color = Color(0.42, 0.48, 0.6)
	env.ambient_light_energy = 0.07
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.012
	env.volumetric_fog_albedo = Color(0.85, 0.86, 0.9)
	env.volumetric_fog_anisotropy = 0.4
	env.volumetric_fog_length = 40.0
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	env.ssr_max_steps = 64
	env.ssr_fade_in = 0.1
	env.ssr_depth_tolerance = 0.3


## More life in the lobby: a bench with plants, moving boxes, a residents' board, a bin, stains.
func _lobby_extra() -> void:
	# A slatted oak bench on the east wall with a plant at each end and a print above.
	var bx := 1.78
	for li in 3:
		B.box(geo, Vector3(0.38, 0.42, 0.05), Vector3(bx, 0.21, -3.6 - li * 0.85), m.iron, false)
	for si in 5:
		B.cbox(geo, Vector3(0.07, 0.035, 1.8), Vector3(bx - 0.15 + si * 0.075, 0.44, -4.45), m.oak, 0.008, false)
	B.blocker(geo, Vector3(0.4, 0.46, 1.8), Vector3(bx, 0.23, -4.45))
	_no_shadow(B.prop(geo, "potted_plant_01", Vector3(1.6, 0, -2.85), 0.0, 1.0, true))
	_no_shadow(B.prop(geo, "potted_plant_02", Vector3(1.65, 0, -6.05), 0.0, 1.0, true))
	_print(Vector3(2.04, 1.65, -4.45), 1.1, 0.7, -90.0, Color(0.42, 0.5, 0.55), m.oak)
	OfficeDressing.notepad(geo, Vector3(1.75, 0.457, -4.9), 30.0, "_a4_stack")
	# Somebody moving in: boxes by the mailboxes.
	var mbox := B.prop(geo, "cardboard_box_01", Vector3(-4.4, 0, -2.2), 15.0, 1.0, true)
	B.prop(geo, "cardboard_box_01", Vector3(-4.42, _top_of(mbox), -2.22), 40.0, 0.8, false)
	B.prop(geo, "cardboard_box_01", Vector3(-3.8, 0, -1.6), -20.0, 0.9, true)
	# The residents' board by the lift.
	B.cbox(geo, Vector3(0.7, 0.9, 0.03), Vector3(0.4, 1.6, -9.98), m.oak, 0.01, false)
	B.box(geo, Vector3(0.62, 0.82, 0.005), Vector3(0.4, 1.6, -9.962), B.color(Color(0.08, 0.08, 0.09), 0.6), false)
	B.text(geo, "31 MARLOWE COURT", Vector3(0.4, 1.95, -9.955), 0.035, 0.0, Color(0.85, 0.8, 0.65), Hud.font_bold)
	var names := "1A  KOWALSKI\n1B  ADEYEMI\n1D  SILVA\n2A  BRENNAN\n2C  DUNNE\n3A  MORENO\n3B  ---\n4A  PRICE\n4B  VALE\n4C  LINDQVIST"
	B.text(geo, names, Vector3(0.4, 1.55, -9.955), 0.028, 0.0, Color(0.9, 0.88, 0.8), null, 0.0, true)
	# A bin and a wet-weather mat; damp stains in the corner.
	B.prop(geo, "metal_trash_can", Vector3(-4.6, 0, -9.6), 0.0, 0.8, true)
	B.box(geo, Vector3(1.8, 0.01, 1.2), Vector3(-2.3, 0.005, -0.9), m.coir, false)
	B.decal(geo, "leak_016a_grime", Vector3(-4.98, 2.0, -9.2), Vector3(1.2, 0.3, 1.8), Vector3(1, 0, 0), Color(1, 1, 1, 0.8))
	B.decal(geo, "leak_013a_grime", Vector3(2.0, 2.2, -8.2), Vector3(1.0, 0.3, 1.4), Vector3(-1, 0, 0), Color(1, 1, 1, 0.7))
	B.prop(geo, "fire_alarm", Vector3(1.98, 1.5, -8.9), -90.0, 1.0, false)
