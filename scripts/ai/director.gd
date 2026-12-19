class_name Director
extends Node
## The Watcher Director (DESIGN §9.1–9.4). Keeps the menace gauge, picks sighting points for
## "filler" glimpses between scripted beats, and drives the music intensity.

signal glimpse_started(point: SightingPoint)
signal glimpse_ended

enum Mode { ABSENT, GLIMPSE, SHADOWING, GAZE, APPROACH, CHASE, SEARCH, HUNT, SCRIPTED }

var mode := Mode.ABSENT
var menace := 0.0
var player: Player
var stalker: Stalker
var points: Array[SightingPoint] = []
var safe_room := false
var glimpse_min_interval := 40.0

var _calm := 0.0
var _since_glimpse := 0.0
var _glimpsing: SightingPoint
var _glimpse_time := 0.0
var _glimpse_max := 4.0
var _seen_once := false
var _backoff := 0.0


func setup(p: Player, s: Stalker) -> void:
	player = p
	stalker = s
	for n in get_tree().get_nodes_in_group("sighting_point"):
		points.append(n)


func set_mode(m: Mode) -> void:
	if _glimpsing and m != Mode.GLIMPSE:
		_end_glimpse(false)
	mode = m


func _physics_process(delta: float) -> void:
	if player == null:
		return
	var seen := stalker != null and stalker.visible and stalker.is_seen_by(player.cam)
	var near := stalker != null and stalker.visible and stalker.global_position.distance_to(player.global_position) < 10.0
	var d := 0.0
	if seen: d += 4.0
	if near: d += 3.0
	if mode == Mode.CHASE: d += 6.0
	if not seen and not near and mode != Mode.CHASE:
		d -= 5.0 if safe_room else 2.0
	menace = clamp(menace + d * delta, 0.0, 100.0)
	_backoff = max(0.0, _backoff - delta)
	_calm = _calm + delta if menace < 20.0 else 0.0
	_since_glimpse += delta

	# Music follows menace and what is happening.
	var target := menace / 100.0
	if mode == Mode.CHASE:
		target = 1.0
	Audio.set_intensity(target)
	Hud.fear = lerp(Hud.fear, clamp(menace / 80.0, 0.0, 1.0) if seen else 0.0, delta * 2.0)

	if mode == Mode.GLIMPSE:
		_update_glimpse(delta, seen)


# ---------------------------------------------------------------- glimpses (§9.3)

func _update_glimpse(delta: float, seen: bool) -> void:
	if _glimpsing:
		_glimpse_time += delta
		if seen:
			_seen_once = true
		var dist := stalker.global_position.distance_to(player.global_position)
		# Gone the moment line of sight breaks after being seen, or if she gets close.
		if (_seen_once and not seen) or dist < 12.0 or _glimpse_time > _glimpse_max or menace > 70.0:
			if not seen or dist < 12.0 or menace > 70.0:
				_end_glimpse(true)
		return
	if _backoff > 0.0 or safe_room:
		return
	if _since_glimpse > glimpse_min_interval and (_calm > 20.0 or _since_glimpse > glimpse_min_interval * 2.0):
		var p := pick_point()
		if p:
			start_glimpse(p)


func pick_point(tags: Array = []) -> SightingPoint:
	var cam := player.cam
	var best: SightingPoint = null
	var best_score := -1.0
	var now := Time.get_ticks_msec() / 1000.0
	for p in points:
		if not p.enabled or (tags.size() > 0 and not tags.has(p.tag)):
			continue
		if now - p.last_used < 300.0 and p.last_used > 0.0:
			continue
		var pos := p.global_position + Vector3(0, 1.3, 0)
		var dist := cam.global_position.distance_to(pos)
		if dist < 15.0 or dist > 45.0:
			continue
		if cam.is_position_behind(pos):
			continue
		var fwd := -cam.global_basis.z
		var ang := rad_to_deg(fwd.angle_to((pos - cam.global_position).normalized()))
		if ang > cam.fov * 0.6 or ang < 8.0:
			continue # in view, but not dead centre
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, pos, 1)
		if not player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		var score: float = 1.0 - abs(ang - 22.0) / 40.0 + randf() * 0.3
		if score > best_score:
			best_score = score
			best = p
	return best


func start_glimpse(p: SightingPoint, duration := -1.0) -> void:
	_glimpsing = p
	_glimpse_time = 0.0
	_seen_once = false
	_glimpse_max = duration if duration > 0.0 else randf_range(1.5, 6.0)
	p.last_used = Time.get_ticks_msec() / 1000.0
	stalker.show_at(p.global_position, player.global_position, "Idle")
	stalker.player = player
	stalker.look_at_player = true
	if p.light_zone:
		p.light_zone.force(true, true)
	glimpse_started.emit(p)


func _end_glimpse(backoff: bool) -> void:
	if _glimpsing and _glimpsing.light_zone:
		_glimpsing.light_zone.locked = false
	_glimpsing = null
	_since_glimpse = 0.0
	stalker.hide_now()
	if backoff and menace > 70.0:
		_backoff = randf_range(60.0, 120.0)
	glimpse_ended.emit()
