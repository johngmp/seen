class_name PerfPass
## After a level is built: cheap ways to skip drawing what can't be seen.
## (Occlusion culling with box occluders on the walls was tried and dropped: it crashed the engine
## at random while reflection probes rendered.)
##   - Small props stop drawing at a distance where they are a few pixels across.
##   - Lights and their shadows fade out far away.
## Nothing here changes how a level looks up close.

## Biggest object size (m) -> distance (m) beyond which it isn't drawn.
const RANGES := [[0.3, 24.0], [0.7, 38.0], [1.6, 65.0], [3.0, 85.0]]
## Props smaller than this (m) cast no shadow: a pen's shadow costs a draw per shadow map.
const NO_SHADOW_BELOW := 0.15

static var stats := {}
static var _light_fade := 42.0
static var _shadow_fade := 24.0


## light_fade / shadow_fade: beyond these distances from her (m) a light, then its shadow, fade out.
## Indoors these are short: a lamp two floors down still cost a shadow map every frame.
static var _off := ""   # dev: SEEN_PERF_OFF=range,shadow,fade,gate turns parts off


static func apply(level: Node3D, light_fade := 42.0, shadow_fade := 24.0) -> void:
	stats = {"ranged": 0, "lights": 0, "no_shadow": 0, "gated": 0}
	_off = OS.get_environment("SEEN_PERF_OFF")
	_light_fade = light_fade
	_shadow_fade = shadow_fade
	_walk(level)
	if not "gate" in _off:
		var gate := LightGate.new()
		gate.name = "LightGate"
		level.add_child(gate)
		stats.gated = gate.collect(level)
	if OS.has_environment("SEEN_SANITY") or OS.get_cmdline_user_args().has("stats=1"):
		print("PERFPASS ", level.name, " ", stats)


static func _walk(n: Node) -> void:
	# Characters, particles and anything marked perf_skip are left alone.
	if n is Skeleton3D or n is CharacterBody3D or n is GPUParticles3D or n is CPUParticles3D:
		return
	if n.has_meta("perf_skip"):
		return
	if n is MeshInstance3D:
		_mesh(n as MeshInstance3D)
	elif n is Light3D:
		_light(n as Light3D)
	for c in n.get_children():
		_walk(c)


static func _mesh(mi: MeshInstance3D) -> void:
	if mi.mesh == null or mi.skin != null:
		return
	var emissive := _emissive(mi)
	var aabb := mi.get_aabb()
	var sc := mi.global_basis.get_scale().abs()
	var size := aabb.size * sc
	var longest := maxf(size.x, maxf(size.y, size.z))
	if not "shadow" in _off and longest < NO_SHADOW_BELOW and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stats.no_shadow += 1
	# Visibility range for small, non-glowing props (a lit window or a lamp still reads far away).
	if not "range" in _off and not emissive and mi.visibility_range_end == 0.0:
		for r in RANGES:
			if longest < r[0]:
				mi.visibility_range_end = r[1]
				mi.visibility_range_end_margin = 2.0
				stats.ranged += 1
				break


static func _light(l: Light3D) -> void:
	if "fade" in _off or l is DirectionalLight3D:
		return
	if l.distance_fade_enabled:
		# Faded already by its level (stairwell lamps): keep that, but its shadow can't outlast
		# the light (the default shadow fade, 50 m, kept far landings' shadow maps alive).
		l.distance_fade_shadow = minf(l.distance_fade_shadow, l.distance_fade_begin)
		return
	var r: float = (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range
	l.distance_fade_enabled = true
	l.distance_fade_begin = maxf(_light_fade, r * 2.5)
	l.distance_fade_shadow = maxf(_shadow_fade, r * 1.5)
	l.distance_fade_length = clampf(_shadow_fade * 0.4, 3.0, 10.0)
	stats.lights += 1


static func _materials(mi: MeshInstance3D) -> Array:
	var out := []
	if mi.material_override:
		out.append(mi.material_override)
	else:
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m:
				out.append(m)
	return out


static func _emissive(mi: MeshInstance3D) -> bool:
	for m in _materials(mi):
		if m is BaseMaterial3D and (m as BaseMaterial3D).emission_enabled:
			return true
		if m is BaseMaterial3D and (m as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			return true
		if m is ShaderMaterial:
			# Glowing shaders (lit windows, light streaks, screens) still read far away; the rest
			# (shop products, puddles, worn paint) are ordinary props.
			var sh := (m as ShaderMaterial).shader
			if sh == null or sh.code.contains("EMISSION") or sh.code.contains("unshaded"):
				return true
	return false
