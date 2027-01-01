class_name Level
extends Node3D
## Base for every playable chapter: environment, player, stalker, director, navigation,
## checkpoints and small helpers for scripting beats.

var player: Player
var stalker: Stalker
var director: Director
var env: Environment
var world_env: WorldEnvironment
var nav: NavigationRegion3D
var geo: Node3D # static level geometry (parsed for the navigation mesh)
var gameplay := false


func is_gameplay() -> bool:
	return gameplay


func _ready() -> void:
	Hud.clear_tasks() # a new chapter, or a restart: the level sets its own tasks
	Hud.reset_overlays()
	geo = Node3D.new()
	geo.name = "Geometry"
	nav = NavigationRegion3D.new()
	nav.name = "Nav"
	add_child(nav)
	nav.add_child(geo)
	_make_environment()
	_build()
	ZFightPass.apply(self)
	var fades := perf_fades()
	PerfPass.apply(self, fades.x, fades.y)
	_bake_nav()
	player = Player.new()
	player.name = "Player"
	add_child(player)
	if player.phone:
		player.phone.raised_changed.connect(_on_phone_raised)
	stalker = Stalker.new()
	stalker.name = "Stalker"
	add_child(stalker)
	director = Director.new()
	director.name = "Director"
	add_child(director)
	director.setup(player, stalker)
	Hud.set_gameplay_hud(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.settings_changed.connect(_on_settings)
	_on_settings()
	Game.adapt_grace(6.0) # the first seconds of a level compile shaders: don't judge the frame rate yet
	stalker.caught_player.connect(func(): Playtest.caught(player.global_position))
	Playtest.chapter_loaded.call_deferred()
	Hud.clear_subtitles() # nothing said before a restart carries over
	Hud.rain_lens(false)
	_place_probes.call_deferred()
	Game.mark_chapter_reached(Game.chapter)
	_start.call_deferred()


## While she reads her phone the room behind it softens, the way an eye refocuses at arm's length.
## Off on the Low preset (depth of field costs a full-screen blur).
var _dof_tween: Tween
func _on_phone_raised(raised: bool) -> void:
	var ca := world_env.camera_attributes as CameraAttributesPractical
	if ca == null:
		return
	if _dof_tween:
		_dof_tween.kill()
	if raised and int(Game.settings.quality) >= 1 and bool(Game.settings.get("screen_effects", true)):
		ca.dof_blur_far_enabled = true
		ca.dof_blur_far_distance = 1.1
		ca.dof_blur_far_transition = 2.5
		_dof_tween = create_tween()
		_dof_tween.tween_property(ca, "dof_blur_amount", 0.07, 0.45).from(0.0)
	elif ca.dof_blur_far_enabled:
		_dof_tween = create_tween()
		_dof_tween.tween_property(ca, "dof_blur_amount", 0.0, 0.3)
		_dof_tween.tween_callback(func(): ca.dof_blur_far_enabled = false)


# ---------------------------------------------------------------- reflections

## Bounce light for an interior on the highest quality: a VoxelGI volume over `box`, baked from
## the level's geometry a moment after it loads. Its lighting stays live, so lamps and power cuts
## still change how light spills round the room.
var voxel_gis: Array[VoxelGI] = []
## The bake is shipped (assets/gi/<key>.res, made by tools/check/bake_gi.tscn), so loading costs
## nothing; without the file it bakes here, inside the load. Re-bake after changing the room.
func add_bounce_light(box: AABB, key: String) -> void:
	if int(Game.settings.quality) < 2 and not OS.get_cmdline_user_args().has("bake_gi"):
		return
	var vg := VoxelGI.new()
	vg.size = box.size
	vg.subdiv = VoxelGI.SUBDIV_128
	vg.name = "Bounce_" + key
	add_child(vg)
	vg.global_position = box.get_center()
	vg.set_meta("key", key)
	voxel_gis.append(vg)
	var path := "res://assets/gi/%s.res" % key
	if ResourceLoader.exists(path) and not OS.get_cmdline_user_args().has("bake_gi"):
		vg.data = load(path)
		return
	_bake_bounce(vg)


func _bake_bounce(vg: VoxelGI) -> void:
	var t := Time.get_ticks_msec()
	vg.bake(geo if geo else self)
	if vg.data:
		vg.data.energy = 1.0
		vg.data.propagation = 0.75
		vg.data.normal_bias = 0.6
	print("VOXELGI baked in %d ms" % (Time.get_ticks_msec() - t))


## Reflection probes, placed automatically: without them every glossy floor, window and tap
## reflects the dark sky instead of the room it's in. Points sampled across the walkable floor cast
## rays to the walls and ceiling; each distinct room gets one box-projected probe fitted to it (so
## reflections line up with the walls), and open spaces get a looser outdoor probe.
var probes: Array[ReflectionProbe] = []
const PROBE_CELL := 5.0
const PROBE_MAX := 56

func _place_probes() -> void:
	if int(Game.settings.quality) < 1:
		return
	await get_tree().physics_frame
	await get_tree().physics_frame
	# A level that bakes its nav mesh on a thread isn't ready yet: wait for it (a level with its
	# own seed points, the subway, whose nav mesh only covers the ride, doesn't need it).
	var extra := probe_seeds()
	for _w in 600:
		if not extra.is_empty() or (nav.navigation_mesh != null and nav.navigation_mesh.get_polygon_count() > 0 and not nav.is_baking()):
			break
		await get_tree().process_frame
	var nm := nav.navigation_mesh
	if nm == null or not is_inside_tree():
		return
	var verts := nm.get_vertices()
	var seen := {}
	var seeds: Array[Vector3] = []
	for c in extra:
		var key := Vector3i(floori(c.x / PROBE_CELL), floori(c.y / 2.5), floori(c.z / PROBE_CELL))
		if not seen.has(key):
			seen[key] = true
			seeds.append(c + Vector3(0, 1.4, 0))
	for i in nm.get_polygon_count():
		var poly := nm.get_polygon(i)
		var c := Vector3.ZERO
		for vi in poly:
			c += verts[vi]
		c /= poly.size()
		c = nav.global_transform * c
		var key := Vector3i(floori(c.x / PROBE_CELL), floori(c.y / 2.5), floori(c.z / PROBE_CELL))
		if seen.has(key):
			continue
		seen[key] = true
		seeds.append(c + Vector3(0, 1.4, 0))
	var space := get_world_3d().direct_space_state
	var boxes: Array[AABB] = []
	var outdoor: Array[bool] = []
	for sp in seeds:
		var hit := func(dir: Vector3, far: float) -> float:
			var q := PhysicsRayQueryParameters3D.create(sp, sp + dir * far, 1 | Audio.AUDIO_LAYER)
			var r := space.intersect_ray(q)
			return sp.distance_to(r.position) if r else -1.0
		var e := hit.call(Vector3.RIGHT, 40.0) as float
		var w := hit.call(Vector3.LEFT, 40.0) as float
		var n := hit.call(Vector3.FORWARD, 40.0) as float
		var so := hit.call(Vector3.BACK, 40.0) as float
		var up := hit.call(Vector3.UP, 12.0) as float
		var dn := hit.call(Vector3.DOWN, 4.0) as float
		var open := e < 0 or w < 0 or n < 0 or so < 0 or up < 0
		var box: AABB
		if open:
			# Outdoors: a generous box around the point; no box projection.
			box = AABB(sp - Vector3(14, 3, 14), Vector3(28, 18, 28))
		else:
			var lo := Vector3(sp.x - w, sp.y - (dn if dn > 0 else 1.4), sp.z - n)
			var hi := Vector3(sp.x + e, sp.y + up, sp.z + so)
			box = AABB(lo, hi - lo)
		var dup := false
		for b in boxes:
			if b.get_center().distance_to(box.get_center()) < (6.0 if open else 0.8) and absf(b.size.x - box.size.x) < 1.5 and absf(b.size.z - box.size.z) < 1.5:
				dup = true
				break
		if dup:
			continue
		boxes.append(box)
		outdoor.append(open)
		if boxes.size() >= PROBE_MAX:
			break
	for i in boxes.size():
		var b := boxes[i]
		var rp := ReflectionProbe.new()
		rp.name = "Probe%d" % i
		rp.size = b.size + Vector3(0.3, 0.3, 0.3)
		rp.box_projection = not outdoor[i]
		rp.interior = not outdoor[i]
		rp.update_mode = ReflectionProbe.UPDATE_ONCE
		rp.max_distance = 60.0
		rp.mesh_lod_threshold = 4.0
		rp.cull_mask = 1 # world geometry only: no player, phone or characters in the reflections
		add_child(rp)
		rp.global_position = b.get_center()
		probes.append(rp)
	print("PROBES %d (from %d seeds)" % [probes.size(), seeds.size()])


## Re-capture every probe: call after a big lighting change (a blackout, lights switching off),
## or the floors keep reflecting lamps that are no longer on.
func refresh_probes() -> void:
	for rp in probes:
		rp.update_mode = ReflectionProbe.UPDATE_ALWAYS
	await get_tree().process_frame
	await get_tree().process_frame
	for rp in probes:
		rp.update_mode = ReflectionProbe.UPDATE_ONCE


## Override: build geometry under `geo`.
## Distances (m) at which lights, then their shadows, fade out (see PerfPass). The street keeps its
## lamps glowing in the fog a long way off; indoor chapters override these with shorter ones.
func perf_fades() -> Vector2:
	return Vector2(80.0, 24.0)


func _build() -> void:
	pass


## Override: run the chapter from Game.checkpoint.
func _start() -> void:
	pass


## Floor points for reflection probes, for a level whose nav mesh doesn't cover its rooms.
func probe_seeds() -> Array[Vector3]:
	return []


func _on_settings() -> void:
	Game.apply_quality(env)
	Game.adapt_grace(2.0)
	Hud.post_enabled = true


func _make_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.01, 0.012, 0.02)
	sm.sky_horizon_color = Color(0.32, 0.22, 0.16)
	sm.sky_curve = 0.08
	sm.ground_bottom_color = Color(0.01, 0.01, 0.012)
	sm.ground_horizon_color = Color(0.3, 0.2, 0.15)
	sm.sun_angle_max = 0.0
	sm.energy_multiplier = 1.0
	sky.sky_material = sm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.5, 0.6)
	env.ambient_light_energy = 0.06
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.2
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssr_enabled = true
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssil_enabled = false
	env.ssil_intensity = 1.0
	env.ssil_radius = 4.0
	env.sdfgi_use_occlusion = true
	env.sdfgi_energy = 0.8
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.2, 0.15, 0.12)
	env.fog_light_energy = 0.6
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 0.88
	world_env = WorldEnvironment.new()
	world_env.environment = env
	var ca := CameraAttributesPractical.new()
	ca.auto_exposure_enabled = true
	ca.auto_exposure_scale = 0.35
	ca.auto_exposure_speed = 0.6
	ca.auto_exposure_min_sensitivity = 50.0
	ca.auto_exposure_max_sensitivity = 400.0
	world_env.camera_attributes = ca
	add_child(world_env)


func _bake_nav() -> void:
	var nm := NavigationMesh.new()
	nm.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nm.geometry_collision_mask = 1
	nm.agent_radius = 0.4
	nm.agent_height = 1.8
	nm.agent_max_climb = 0.3
	nm.cell_size = 0.1
	nm.cell_height = 0.1
	nav.navigation_mesh = nm
	nav.bake_navigation_mesh(false)


# ---------------------------------------------------------------- helpers

func wait(t: float) -> void:
	await get_tree().create_timer(t, false).timeout


## The time a coroutine loop that waits on SceneTree frames should count this frame. Those frames
## keep coming while the game is paused, so no time passes then (a timeout or a missed call must
## not run out behind the pause menu).
func step_dt(physics := true) -> float:
	if get_tree().paused:
		return 0.0
	return get_physics_process_delta_time() if physics else get_process_delta_time()


func checkpoint(id: String) -> void:
	if not is_inside_tree():
		return # a beat that ended in a level being left (restart, quit) saves nothing
	Game.reach_checkpoint(id)


## Was `checkpoint` reached at or after `id` in this chapter's order?
func at_or_after(order: Array, id: String) -> bool:
	return order.find(Game.checkpoint) >= order.find(id)


func whisper(text: String, duration := 2.5) -> void:
	Hud.subtitle(text, duration, "Nora")


## Wait until the player is within `radius` of `pos` (XZ distance).
func until_near(pos: Vector3, radius: float) -> void:
	while is_instance_valid(player):
		var d := Vector2(player.global_position.x - pos.x, player.global_position.z - pos.z).length()
		if d <= radius:
			return
		await get_tree().physics_frame


func until_flag(obj: Object, prop: String) -> void:
	while not obj.get(prop):
		await get_tree().physics_frame


## Second catch in an encounter (§11): hard cut, sting, restart in under 5 seconds.
func caught() -> void:
	gameplay = false
	player.frozen = true
	Hud.black(true)
	Audio.duck_all(-60.0, 0.05)
	Audio.play("low_hit", 0.0, 0.0, "Stinger")
	Audio.play("breathing_heavy", -2.0, 0.04, "Body")
	await wait(1.6)
	Audio.unduck_all(0.1)
	Game.restart_from_checkpoint()


# ---------------------------------------------------------------- the phone's history (all chapters)

## Every checkpoint of the night, in story order.
const STORY_ORDER := ["prologue", "c1_start", "c1_tired", "c1_getout", "c1_lobby", "c1_end",
	"c2_start", "c2_choice", "c2_bay", "c2_end", "c3_start", "c3_train", "c3_marlowe", "c3_end",
	"c4_start", "c4_home", "c4_wrong", "c4_hunt", "c4_end"]


## Was this message sent before checkpoint `cp` began? (Messages sent during the checkpoint
## being played arrive live instead.)
static func _sent_by(cp: String, first_cp: String) -> bool:
	return STORY_ORDER.find(cp) >= STORY_ORDER.find(first_cp)


## Pictures sent earlier in the night, saved so later chapters can show them again.
static func save_phone_image(key: String, tex: Texture2D) -> void:
	if tex == null:
		return
	var img := tex.get_image()
	if img and not img.is_empty():
		img.save_png("user://phone_%s.png" % key)


## Pictures this level already has in memory (the office renders its own), by key.
var phone_images := {}


func _phone_image(key: String) -> Texture2D:
	if phone_images.has(key):
		return phone_images[key]
	var path := "user://phone_%s.png" % key
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	return ImageTexture.create_from_image(img) if img else null


## A reply Nora sent: its "Read" time, or "" when she never sent it. Chapter select (no record)
## assumes she did, at `fallback`.
static func _reply_read(key: String, fallback: String) -> String:
	var v = Game.flags.get(key, fallback)
	return v if typeof(v) == TYPE_STRING else ""


## Rebuild everything on Nora's phone that was sent before checkpoint `cp`, the same way in every
## chapter: one record of the night, so a restart or a later chapter never shows a different past.
func phone_history(cp: String) -> void:
	var phone: Phone = player.phone
	phone.add_thread("jess", "Jess", "+1 (608) 555-0134")
	phone.add_thread("unknown", "Unknown", "No Caller ID")
	if _sent_by(cp, "c1_start"):
		phone.add_history("jess", false, "Still at work?? It's FRIDAY")
		phone.add_history("jess", true, "Q4 report. last one I swear")
		phone.add_history("jess", false, "you said that in October")
		phone.add_history("jess", false, "don't take the shortcut home. the alley by the pawn shop. love you")
		phone.add_history("jess", true, "❤️", null, "Read 9:52 PM")
		var tower := _phone_image("tower")
		if tower:
			phone.add_history("unknown", false, "", tower)
		phone.add_history("unknown", true, "who is this?", null, "Seen 11:42 PM")
		if Game.flags.get("meme", false):
			var meme := _phone_image("meme")
			if meme:
				phone.add_history("jess", false, "", meme)
			phone.add_history("jess", false, "this is biscuit when you're late")
	if _sent_by(cp, "c1_tired"):
		phone.add_history("unknown", false, "You look tired. You should go home.")
	if _sent_by(cp, "c1_end"):
		phone.add_history("unknown", false, "Jess is right. Don't take the shortcut.")
	if _sent_by(cp, "c2_choice"):
		phone.add_history("jess", false, "home yet?? 🙃")
		var r2 := _reply_read("reply_c2", "10:41 PM")
		if r2 != "":
			phone.add_history("jess", true, "walking to the train now", null, "Read " + r2)
	if _sent_by(cp, "c2_bay"):
		if Game.flags.get("photo_from_behind", false):
			var behind := _phone_image("behind")
			if behind:
				phone.add_history("unknown", false, "", behind)
			phone.add_history("unknown", false, "You walk faster when you're scared.")
		if Game.flags.get("route", "") == "alley":
			phone.add_history("unknown", false, "I said don't take the shortcut.")
		phone.add_thread("jess2", "Jess", "+1 (608) 555-0143", "spoofed_text")
		phone.add_history("jess2", false, "Babe I'm outside your building, where are you??")
	if _sent_by(cp, "c3_start"):
		phone.add_history("unknown", false, "Run faster next time.")
	if _sent_by(cp, "c3_train"):
		phone.add_history("jess", false, "call me when you're home ok? love u")
		var r3 := _reply_read("reply_c3", "11:05 PM")
		if r3 != "":
			phone.add_history("jess", true, "I will. Train's nearly here.", null, "Read " + r3)
	if _sent_by(cp, "c3_marlowe"):
		phone.add_history("unknown", false, "You always sit in the last car.")
		if Game.flags.get("jess_call_missed", false):
			phone.add_history("jess", false, "pick up!! where are you")
		phone.add_history("unknown", false, "Almost home.")
	if _sent_by(cp, "c4_start"):
		phone.add_history("unknown", false, "Welcome home.")
