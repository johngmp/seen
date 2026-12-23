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
	geo = Node3D.new()
	geo.name = "Geometry"
	nav = NavigationRegion3D.new()
	nav.name = "Nav"
	add_child(nav)
	nav.add_child(geo)
	_make_environment()
	_build()
	_bake_nav()
	player = Player.new()
	player.name = "Player"
	add_child(player)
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
	stalker.caught_player.connect(func(): Playtest.caught(player.global_position))
	Playtest.chapter_loaded.call_deferred()
	Hud.clear_subtitles() # nothing said before a restart carries over
	Game.mark_chapter_reached(Game.chapter)
	_start.call_deferred()


## Override: build geometry under `geo`.
func _build() -> void:
	pass


## Override: run the chapter from Game.checkpoint.
func _start() -> void:
	pass


func _on_settings() -> void:
	Game.apply_quality(env)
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
