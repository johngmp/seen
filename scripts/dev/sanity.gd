extends Node
## Dev only (SEEN_SANITY=1, see playtest.gd): watches a level for gameplay faults while the
## automated playthroughs run, and prints one "SANE <kind>" line per fault (throttled).
##   FELL / FALLING    the player or Evan below the level or dropping fast
##   IN_WALL           the player's or Evan's body overlapping solid level geometry
##   CAM_IN_WALL       the camera inside solid geometry
##   STUCK             Evan meant to be moving but not getting anywhere
##   OFF_NAV           Evan walking or chasing away from the navigation mesh
##   SOFTLOCK          the player frozen for a long time while gameplay is on
##   UNREACHABLE       an enabled interactable that can't be reached or seen from walkable floor

var _t := 0.0
var _last := {}           # kind|key -> time printed
var _min_y := INF
var _scene: Node = null
var _frozen_t := 0.0
var _st_hist: Array = []  # [time, pos]
var _checked := {}        # interactable id -> true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _say(kind: String, key: String, msg: String) -> void:
	var now := Time.get_ticks_msec() * 0.001
	var k := kind + "|" + key
	if _last.has(k) and now - float(_last[k]) < 5.0:
		return
	_last[k] = now
	print("SANE %s chapter=%s cp=%s %s" % [kind, Game.chapter, Game.checkpoint, msg])


# --- frame cost (SEEN_SANITY): script and physics time per frame, hitches, and node growth.
var _pf := {"frames": 0, "proc": 0.0, "phys": 0.0, "proc_max": 0.0, "phys_max": 0.0, "hitch": 0, "nodes0": 0, "t": 0.0}
var _pf_scene: Node = null


func _process(delta: float) -> void:
	var lv := get_tree().current_scene as Level
	if lv != _pf_scene:
		_perf_summary()
		_pf_scene = lv
		_pf = {"frames": 0, "proc": 0.0, "phys": 0.0, "proc_max": 0.0, "phys_max": 0.0, "hitch": 0, "nodes0": get_tree().get_node_count(), "t": 0.0, "ch": Game.chapter, "cp": Game.checkpoint}
	if lv == null or get_tree().paused:
		return
	# Per real 60 Hz frame: the tests may run the clock faster, with more physics ticks per frame.
	var ticks := maxf(1.0, Engine.physics_ticks_per_second / 60.0)
	var proc := Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	var phys := Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0 / ticks
	_pf.frames += 1
	_pf.t += delta
	if _pf.frames < 30:   # skip the loading frames
		return
	_pf.proc += proc
	_pf.phys += phys
	_pf.proc_max = maxf(_pf.proc_max, proc)
	_pf.phys_max = maxf(_pf.phys_max, phys)
	if proc + phys > 8.0:
		_pf.hitch += 1
		_say("HITCH", str(int(_pf.t)), "script %.1f ms + physics %.1f ms in one frame, at %s" % [proc, phys, lv.player.global_position.snapped(Vector3.ONE * 0.1) if lv.player else Vector3.ZERO])


func _perf_summary() -> void:
	if _pf_scene == null or not is_instance_valid(_pf_scene) or _pf.frames < 31:
		return
	var n := float(_pf.frames - 29)
	print("PERFSUM chapter=%s cp=%s frames=%d script_avg=%.2f script_max=%.1f physics_avg=%.2f physics_max=%.1f hitches=%d nodes_start=%d nodes_end=%d objects=%d" % [
		_pf.ch, _pf.cp, _pf.frames, _pf.proc / n, _pf.proc_max, _pf.phys / n, _pf.phys_max, _pf.hitch,
		_pf.nodes0, get_tree().get_node_count(), Performance.get_monitor(Performance.OBJECT_COUNT)])


func _exit_tree() -> void:
	_perf_summary()


func _physics_process(delta: float) -> void:
	var lv := get_tree().current_scene as Level
	if lv == null or get_tree().paused:
		return
	if lv != _scene:
		_scene = lv
		_min_y = INF
		_checked.clear()
		_st_hist.clear()
		_frozen_t = 0.0
	if _min_y == INF and lv.nav and lv.nav.navigation_mesh and lv.nav.navigation_mesh.get_vertices().size() > 0:
		for v in lv.nav.navigation_mesh.get_vertices():
			_min_y = minf(_min_y, (lv.nav.global_transform * v).y)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.1
	var space := lv.get_world_3d().direct_space_state
	var p := lv.player
	if p and p.is_inside_tree():
		var pp := p.global_position
		if _min_y < INF and pp.y < _min_y - 2.0:
			_say("FELL", "player", "player at %s (lowest floor %.1f)" % [pp.snapped(Vector3.ONE * 0.1), _min_y])
		elif p.velocity.y < -12.0:
			_say("FALLING", "player", "player at %s vy %.1f" % [pp.snapped(Vector3.ONE * 0.1), p.velocity.y])
		if p.shape and not p.shape.disabled and not p.hidden and not p.frozen:
			var hit := _overlap(space, p.shape, [p.get_rid()])
			if hit != "":
				_say("IN_WALL", "player%s" % Vector3i(pp.round()), "player at %s inside %s" % [pp.snapped(Vector3.ONE * 0.1), hit])
		if p.cam and p.cam.current and not p.hidden:
			var q := PhysicsPointQueryParameters3D.new()
			q.position = p.cam.global_position
			q.collision_mask = 1
			for r in space.intersect_point(q, 4):
				if r.collider is StaticBody3D and _visible_solid(r.collider):
					_say("CAM_IN_WALL", "%s" % Vector3i(q.position.round()), "camera at %s inside %s" % [q.position.snapped(Vector3.ONE * 0.1), _name(r.collider)])
					break
		if p.frozen and lv.gameplay:
			_frozen_t += 0.1
			if _frozen_t > 25.0:
				_say("SOFTLOCK", "frozen", "player frozen %.0f s with gameplay on, at %s" % [_frozen_t, pp.snapped(Vector3.ONE * 0.1)])
		else:
			_frozen_t = 0.0
	var s := lv.stalker
	if s and s.is_inside_tree() and s.visible and s.mode != Stalker.Mode.ABSENT and s.is_physics_processing():
		var sp := s.global_position
		if _min_y < INF and sp.y < _min_y - 2.0:
			_say("FELL", "stalker", "Evan at %s (lowest floor %.1f), mode %s" % [sp.snapped(Vector3.ONE * 0.1), _min_y, Stalker.Mode.keys()[s.mode]])
		elif s.velocity.y < -12.0:
			_say("FALLING", "stalker", "Evan at %s vy %.1f" % [sp.snapped(Vector3.ONE * 0.1), s.velocity.y])
		for c in s.get_children():
			if c is CollisionShape3D and not c.disabled:
				var hit := _overlap(space, c, [s.get_rid()])
				if hit != "":
					_say("IN_WALL", "stalker%s" % Vector3i(sp.round()), "Evan at %s inside %s, mode %s" % [sp.snapped(Vector3.ONE * 0.1), hit, Stalker.Mode.keys()[s.mode]])
				break
		var moving := s.mode in [Stalker.Mode.WALK, Stalker.Mode.APPROACH, Stalker.Mode.CHASE, Stalker.Mode.SEARCH]
		var now := Time.get_ticks_msec() * 0.001
		if moving:
			_st_hist.append([now, sp])
			while _st_hist.size() > 0 and now - float(_st_hist[0][0]) > 4.0:
				_st_hist.pop_front()
			if _st_hist.size() > 30 and now - float(_st_hist[0][0]) > 3.8:
				var moved := 0.0
				for h in _st_hist:
					moved = maxf(moved, Vector2(h[1].x - sp.x, h[1].z - sp.z).length())
				if moved < 0.3:
					_say("STUCK", "%s" % Vector3i(sp.round()), "Evan hasn't moved in 4 s at %s, mode %s" % [sp.snapped(Vector3.ONE * 0.1), Stalker.Mode.keys()[s.mode]])
			if lv.nav and s.mode in [Stalker.Mode.WALK, Stalker.Mode.CHASE]:
				var cp := NavigationServer3D.map_get_closest_point(lv.nav.get_navigation_map(), sp)
				if Vector2(cp.x - sp.x, cp.z - sp.z).length() > 1.2 or absf(cp.y - sp.y) > 1.5:
					_say("OFF_NAV", "%s" % Vector3i(sp.round()), "Evan at %s, nearest walkable %s, mode %s" % [sp.snapped(Vector3.ONE * 0.1), cp.snapped(Vector3.ONE * 0.1), Stalker.Mode.keys()[s.mode]])
		else:
			_st_hist.clear()
	_check_interactables(lv, space)


func _check_interactables(lv: Level, space: PhysicsDirectSpaceState3D) -> void:
	# Physics, not the nav mesh (that one is Evan's and doesn't cover every room): look for floor
	# near the thing, room to stand there, and a clear line from her eyes to it.
	var stand := CapsuleShape3D.new()
	stand.radius = 0.22
	stand.height = 1.2
	for i in lv.find_children("*", "Interactable", true, false):
		var it := i as Interactable
		if not it.enabled or not it.is_visible_in_tree() or _checked.has(it.get_instance_id()):
			continue
		_checked[it.get_instance_id()] = true
		var c := it.global_position
		var ok := false
		var best := INF
		for a in 16:
			var ang := TAU * a / 16.0
			for r in [0.35, 0.7, 1.1, 1.5]:
				var top := c + Vector3(cos(ang) * r, 1.0, sin(ang) * r)
				var dq := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 3.2)
				dq.collision_mask = 1
				var fl := space.intersect_ray(dq)
				if fl.is_empty() or fl.normal.y < 0.7:
					continue
				var foot: Vector3 = fl.position
				var eye := foot + Vector3(0, 1.55, 0)
				var d := eye.distance_to(c)
				best = minf(best, d)
				if d > it.max_distance + 0.3:
					continue
				var sq := PhysicsShapeQueryParameters3D.new()
				sq.shape = stand
				sq.transform = Transform3D(Basis(), foot + Vector3(0, 0.75, 0))
				sq.collision_mask = 1
				if not space.intersect_shape(sq, 1).is_empty():
					continue
				var rq := PhysicsRayQueryParameters3D.create(eye, c)
				rq.collision_mask = 1 | Interactable.LAYER
				rq.collide_with_areas = true
				var h := space.intersect_ray(rq)
				if h.is_empty() or h.collider == it or (h.collider is Node and it.is_ancestor_of(h.collider)) or h.position.distance_to(c) < 0.35:
					ok = true
					break
			if ok:
				break
		if not ok:
			_say("UNREACHABLE", str(it.get_instance_id()), "\"%s\" at %s (closest standing eye %.1f m, reach %.1f)" % [it.prompt, c.snapped(Vector3.ONE * 0.1), best, it.max_distance])


func _overlap(space: PhysicsDirectSpaceState3D, cs: CollisionShape3D, ex: Array) -> String:
	var sh := cs.shape
	var shrunk: Shape3D = sh
	if sh is CapsuleShape3D:
		var c := CapsuleShape3D.new()
		c.radius = maxf(0.05, (sh as CapsuleShape3D).radius - 0.06)
		c.height = maxf(c.radius * 2.0, (sh as CapsuleShape3D).height - 0.3)
		shrunk = c
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shrunk
	q.transform = cs.global_transform
	q.collision_mask = 1
	q.exclude = ex
	for r in space.intersect_shape(q, 4):
		if r.collider is StaticBody3D:
			return _name(r.collider)
	return ""


func _visible_solid(c: Object) -> bool:
	var n := c as Node
	for ch in n.get_children():
		if ch is MeshInstance3D:
			return true
	return n.get_parent() is MeshInstance3D


func _name(c: Object) -> String:
	var n := c as Node
	var par := n.get_parent()
	var nm := String(n.name)
	if par:
		nm = "%s/%s" % [par.name, nm]
	if n is Node3D:
		nm += " at %s" % (n as Node3D).global_position.snapped(Vector3.ONE * 0.1)
	return nm
