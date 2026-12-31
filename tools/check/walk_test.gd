extends Node
## Dev tool: a real walk test. Plays a chapter with the player's own movement and interaction
## code: it holds the move/sprint/crouch actions, turns the view, and presses E on what the view
## ray finds. It never teleports her. Routes come from NavigationServer paths between waypoints.
## Every physics step it checks for: getting stuck (no progress for ~3 s), falling out of the
## level, passing through walls, unreachable interactables (not hit by her view ray from where
## she can stand), doors that don't open, and the stalker standing still while he should move.
## Args: chapter=office|street|subway|home checkpoint=<id> route=main|alley exit=door|window|call
##       watch=1|0 (subway: watch the door) path=catch (let him catch her twice in the chase)
##       hunt_watch=<s> (home: hide under the bed and watch him hunt first, default 60)
##       calm=1|0 (home: take him out of play after that, to check every hide and exit; default 1)
##       scale=<time scale, default 3> timeout=<s> trace=1
## Prints WALK lines, then "WALK DONE fails=<n> warns=<n>".
var args := {}
var level: Node
var chapter := "office"
var t := 0.0
var fails: Array[String] = []
var warns: Array[String] = []
var _prev := Vector3.INF
var _floor_y := 0.0
var _prev_level: Node = null
var _prev_hidden := false
var _stalk_hist: Array = []
var _stalk_flag_t := -100.0
var _stalk_log_t := 0.0
var _pressed := {}
var _done := false
var trace := false
var _used_ok := {}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	chapter = args.get("chapter", "office")
	trace = args.get("trace", "0") == "1"
	Game.new_game()
	Game.settings.content_note_seen = true
	Game.settings.struggle_hold = false
	# toggles=1 plays with "press once instead of holding": the bot then taps to start and stop.
	Game.settings.toggle_holds = args.get("toggles", "0") == "1"
	Game.chapter = chapter
	var first := {"office": "c1_start", "street": "c2_start", "subway": "c3_start", "home": "c4_start"}
	Game.checkpoint = args.get("checkpoint", first.get(chapter, "c1_start"))
	if args.has("route"):
		Game.flags["route"] = args.route
	var sc := float(args.get("scale", "3"))
	Engine.time_scale = sc
	# Keep the physics step the size it is at normal speed, so nothing is easier to clip through.
	Engine.physics_ticks_per_second = int(60 * sc)
	Engine.max_physics_steps_per_frame = int(8 * sc)
	level = load(Game.chapter_scene(chapter)).instantiate()
	get_tree().root.add_child.call_deferred(level)
	(func(): get_tree().current_scene = level).call_deferred()
	_run.call_deferred()


func say(s: String) -> void:
	var cp := Game.checkpoint
	var p := "-"
	if _alive():
		p = str(level.player.global_position.snapped(Vector3(0.01, 0.01, 0.01)))
	print("WALK [%6.1fs] %s  (cp %s, pos %s)" % [t, s, cp, p])


func fail(s: String) -> void:
	fails.append(s)
	say("FAIL " + s)


func warn(s: String) -> void:
	warns.append(s)
	say("WARN " + s)


func _alive() -> bool:
	return is_instance_valid(level) and level.is_inside_tree() and level.get("player") != null and is_instance_valid(level.player)


func _physics_process(delta: float) -> void:
	t += delta
	if t > float(args.get("timeout", "1200")) and not _done:
		fail("TIMEOUT")
		_finish()
		return
	if not _alive():
		_prev = Vector3.INF
		return
	var p: Player = level.player
	var pos := p.global_position
	if _prev != Vector3.INF:
		var d := pos.distance_to(_prev)
		if d > 1.2:
			if trace:
				say("scripted move %.1f m" % d)
		elif d > 0.02 and not p.frozen and level.gameplay and p.hidden == _prev_hidden:
			# Passing through a wall: the step from the last position to this one crosses solid geometry.
			for h in [0.5, 1.2]:
				var q := PhysicsRayQueryParameters3D.create(_prev + Vector3(0, h, 0), pos + Vector3(0, h, 0), 1, [p.get_rid()])
				q.hit_from_inside = false
				var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
				if not hit.is_empty():
					fail("WALL PASS at %s through %s (h %.1f)" % [pos.snapped(Vector3(0.01, 0.01, 0.01)), _node_name(hit.collider), h])
					break
	_prev = pos
	_prev_hidden = p.hidden # (a hiding place moves her in and out by place(), through its sides)
	if p.is_on_floor() or _prev_level != level:
		_floor_y = pos.y
		_prev_level = level
	elif pos.y < _floor_y - 2.6 and not p.frozen:
		fail("FALL: y %.2f, last floor %.2f" % [pos.y, _floor_y])
		_floor_y = pos.y
	if pos.y < -60.0 or pos.y > 80.0:
		fail("OUT OF LEVEL y %.1f" % pos.y)
	_watch_stalker(delta)


func _node_name(n: Object) -> String:
	if n is Node3D:
		var nd := n as Node3D
		var extra := ""
		var par := nd.get_parent()
		if par is MeshInstance3D and (par as MeshInstance3D).mesh:
			extra = " size %s" % (par as MeshInstance3D).mesh.get_aabb().size.snapped(Vector3(0.01, 0.01, 0.01))
		return "%s @%s%s" % [str(nd.get_path()).replace(str(level.get_path()), ""), nd.global_position.snapped(Vector3(0.01, 0.01, 0.01)), extra]
	if n is Node:
		return str((n as Node).get_path()).replace(str(level.get_path()), "")
	return str(n)


## The stalker: while he is meant to be moving (walk, approach, chase), he must not stand still.
func _watch_stalker(delta: float) -> void:
	var s: Stalker = level.stalker
	if s == null or not s.visible:
		_stalk_hist.clear()
		return
	var moving_mode: bool = s.mode in [Stalker.Mode.WALK, Stalker.Mode.CHASE, Stalker.Mode.APPROACH]
	if not moving_mode or s.stunned > 0.0 or not s.is_physics_processing() or get_tree().paused:
		_stalk_hist.clear()
		return
	_stalk_hist.append([t, s.global_position])
	while _stalk_hist.size() > 0 and t - _stalk_hist[0][0] > 3.0:
		_stalk_hist.pop_front()
	_stalk_log_t -= delta
	if s.mode == Stalker.Mode.CHASE and _stalk_log_t <= 0.0:
		_stalk_log_t = 2.0
		say("stalker chase at %s, %.1f m from her" % [s.global_position.snapped(Vector3(0.1, 0.1, 0.1)), s.global_position.distance_to(level.player.global_position)])
	if _stalk_hist.size() > 10 and t - _stalk_hist[0][0] > 2.9:
		var moved: float = (_stalk_hist[0][1] as Vector3).distance_to(s.global_position)
		var to_her := s.global_position.distance_to(level.player.global_position)
		if moved < 0.3 and to_her > 1.5 and t - _stalk_flag_t > 6.0:
			_stalk_flag_t = t
			fail("STALKER STUCK in mode %s at %s, %.1f m from her" % [Stalker.Mode.keys()[s.mode], s.global_position.snapped(Vector3(0.1, 0.1, 0.1)), to_her])


# ================================================================ input

func act(action: String, on: bool) -> void:
	if Game.settings.get("toggle_holds", false) and action in ["sprint", "slow_walk"] and is_instance_valid(level) and level.get("player"):
		# Single-press mode: a tap flips it, so tap only when it isn't already what we want, and
		# let go on the next frame (as a finger would).
		if _pressed.get(action, false):
			_send(action, false)
			return
		if bool(level.player._toggled.get(action, false)) != on:
			_send(action, true)
		return
	if _pressed.get(action, false) == on:
		return
	_send(action, on)


func _send(action: String, on: bool) -> void:
	_pressed[action] = on
	var e := InputEventAction.new()
	e.action = action
	e.pressed = on
	e.strength = 1.0 if on else 0.0
	Input.parse_input_event(e)


func tap(action: String) -> void:
	act(action, true)
	await frames(2)
	act(action, false)
	await frames(1)


func release_all() -> void:
	for a in _pressed.keys():
		act(a, false)


func frames(n := 1) -> void:
	for i in n:
		await get_tree().physics_frame


func sec(s: float) -> void:
	var end := t + s
	while t < end:
		await get_tree().physics_frame


## Wait for a condition (checked every physics step); false on timeout.
func until(cond: Callable, timeout := 60.0, what := "") -> bool:
	var end := t + timeout
	while t < end:
		if not _alive():
			return false
		if cond.call():
			return true
		await get_tree().physics_frame
	if what != "":
		fail("WAITED %.0f s for: %s" % [timeout, what])
	return false


func aim(point: Vector3) -> void:
	var p: Player = level.player
	var from := p.cam.global_position
	var d := point - from
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = clamp(atan2(d.y, Vector2(d.x, d.z).length()), deg_to_rad(-85), deg_to_rad(85))


func face_dir(dir: Vector3) -> void:
	level.player.yaw = atan2(-dir.x, -dir.z)
	level.player.pitch = 0.0


# ================================================================ walking

func _nav_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var map: RID = level.get_world_3d().navigation_map
	return NavigationServer3D.map_get_path(map, from, to, true)


func _hd(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## Walk to `target` (within `radius`, horizontally) along a navigation path, with the real
## movement input. sprint/crouch as asked. Returns false (and reports) if she gets stuck.
func walk(target: Vector3, radius := 0.5, opts := {}) -> bool:
	if not _alive():
		return false
	var p: Player = level.player
	var sprint: bool = opts.get("sprint", false)
	var crouch: bool = opts.get("crouch", false)
	var direct: bool = opts.get("direct", false)
	var label: String = opts.get("label", str(target.snapped(Vector3(0.1, 0.1, 0.1))))
	var max_t: float = opts.get("max_time", 90.0)
	if crouch and not p.crouching:
		await tap("crouch")
	if not crouch and p.crouching:
		await tap("crouch")
	if opts.has("direct_first"):
		var o3 := opts.duplicate()
		o3.erase("direct_first")
		o3["direct"] = true
		o3["label"] = label + " (through the doorway)"
		if not await walk(opts["direct_first"], 0.4, o3):
			return false
	var path := PackedVector3Array()
	var idx := 0
	var repath_t := 0.0
	var best := INF
	var best_t := t
	var start_t := t
	var stuck_reported := false
	var tries := 0
	while true:
		if not _alive():
			release_all()
			return false
		var pos := p.global_position
		var dist := _hd(pos, target)
		if dist <= radius:
			break
		if opts.has("done_if") and (opts["done_if"] as Callable).call():
			break # the story took over (a cut, a ride): stop walking
		if t - start_t > max_t:
			fail("WALK TIMEOUT to %s (%.1f m left)" % [label, dist])
			release_all()
			return false
		if p._struggling:
			release_all()
			say("caught while walking to %s: struggling free" % label)
			await _mash()
			best_t = t
			continue
		if p.frozen or p.move_locked or get_tree().paused:
			act("move_forward", false)
			best_t = t
			await frames(1)
			continue
		repath_t -= get_physics_process_delta_time()
		if repath_t <= 0.0 or path.is_empty():
			repath_t = 1.5
			path = PackedVector3Array() if direct else _nav_path(pos, target)
			if path.size() < 2 or _hd(path[path.size() - 1], target) > max(radius, 0.9) + 0.6:
				if not direct and not opts.get("no_detour", false) and opts.get("detours", 0) < 2:
					# A closed door between here and there? Go to it, open it, carry on.
					var dd = _door_between(pos, target, radius)
					if dd != null:
						say("route to %s goes through door %s at %s (%s)" % [label, dd[0].name, dd[0].global_position, "open" if dd[0].is_open else "closed"])
						act("move_forward", false)
						var o2 := opts.duplicate()
						o2["detours"] = opts.get("detours", 0) + 1
						o2["no_detour"] = true
						o2["label"] = "door " + dd[0].name
						if not await walk(dd[1], 0.35, o2):
							release_all()
							return false
						if not dd[0].is_open:
							await _use_at(dd[0].interact, "door " + dd[0].name)
							await sec(1.0)
						o2["label"] = label
						o2["no_detour"] = false
						if dd[0].is_open:
							o2["direct_first"] = dd[2]
						return await walk(target, radius, o2)
				if not direct and path.size() >= 2 and trace:
					say("nav path to %s ends %.1f m short; going straight" % [label, _hd(path[path.size() - 1], target)])
				path = PackedVector3Array([pos, target])
			idx = 1
		while idx < path.size() - 1 and _hd(pos, path[idx]) < 0.35:
			idx += 1
		var next: Vector3 = path[min(idx, path.size() - 1)]
		var dir := Vector3(next.x - pos.x, 0, next.z - pos.z)
		if dir.length() > 0.01:
			face_dir(dir)
		await _open_door_ahead()
		act("move_forward", true)
		act("sprint", sprint)
		if dist < best - 0.25:
			best = dist
			best_t = t
		elif t - best_t > 3.0:
			if not stuck_reported:
				stuck_reported = true
				warn("no progress for 3 s walking to %s (%.1f m left)" % [label, dist])
			tries += 1
			best_t = t
			# Try to get loose: open a door if there is one, back off and strafe, then re-path.
			act("move_forward", false)
			if not await _try_doors():
				act("move_back", true)
				act("move_left" if tries % 2 == 0 else "move_right", true)
				await sec(0.5)
				act("move_back", false)
				act("move_left", false)
				act("move_right", false)
			repath_t = 0.0
			if tries >= 4:
				fail("STUCK walking to %s at %s (%.1f m left)%s" % [label, pos.snapped(Vector3(0.01, 0.01, 0.01)), dist, _blocked_by(pos, next, path, idx)])
				release_all()
				return false
		await frames(1)
	act("move_forward", false)
	act("sprint", false)
	if stuck_reported:
		say("got there in the end: " + label)
	return true


## What is in her way: the path ahead and the first thing a ray toward the next point hits.
func _blocked_by(pos: Vector3, next: Vector3, path: PackedVector3Array, idx: int) -> String:
	var pts := []
	for k in range(max(idx - 1, 0), min(idx + 3, path.size())):
		pts.append(path[k].snapped(Vector3(0.01, 0.01, 0.01)))
	var out := "\n      path ahead: %s" % [pts]
	var sp: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for h in [0.3, 1.0]:
		var dir := Vector3(next.x - pos.x, 0, next.z - pos.z).normalized()
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, h, 0), pos + Vector3(0, h, 0) + dir * 1.0, 1)
		q.exclude = [level.player.get_rid()]
		var r: Dictionary = sp.intersect_ray(q)
		if r:
			out += "\n      at h %.1f the way ahead is blocked by %s at %s" % [h, _node_name(r.collider), (r.position as Vector3).snapped(Vector3(0.01, 0.01, 0.01))]
	return out


## Walk a list of waypoints.
func route(points: Array, opts := {}) -> bool:
	for pt in points:
		if not await walk(pt, opts.get("radius", 0.6), opts):
			return false
	return true


## A closed door that joins where she is to `target`: [door, near-side point, far-side point].
func _door_between(pos: Vector3, target: Vector3, radius: float):
	var best = null
	var best_len := INF
	for d in level.find_children("*", "Door", true, false):
		var door: Door = d
		if door.locked or not door.interact.enabled and not door.is_open:
			continue
		var c := door.global_position + door.global_basis.x * door.width * 0.5
		var n := door.global_basis.z.normalized()
		for side in [1.0, -1.0]:
			var near: Vector3 = c + n * 0.75 * side
			var far: Vector3 = c - n * 0.75 * side
			near.y = door.global_position.y
			far.y = door.global_position.y
			var a := _nav_path(pos, near)
			var b := _nav_path(far, target)
			if a.size() < 2 or b.size() < 2:
				continue
			if _hd(a[a.size() - 1], near) > 0.6 or _hd(b[b.size() - 1], target) > max(radius, 0.9) + 0.6:
				continue
			var l := _plen(a) + _plen(b)
			if l < best_len:
				best_len = l
				best = [door, near, far]
	return best


func _plen(a: PackedVector3Array) -> float:
	var l := 0.0
	for i in range(1, a.size()):
		l += a[i].distance_to(a[i - 1])
	return l


func _door_of(i: Interactable) -> Door:
	var n: Node = i
	while n != null and n != level:
		if n is Door:
			return n
		n = n.get_parent()
	return null


func _open_door_ahead() -> void:
	var p: Player = level.player
	var tg = p._target
	if tg == null or not (tg is Interactable):
		return
	var d := _door_of(tg)
	if d and not d.is_open and not d.locked and tg.prompt == "Open":
		say("open door %s" % d.name)
		act("move_forward", false)
		await tap("interact")


## Stuck: is there a closed door near her? Turn to it and open it.
func _try_doors() -> bool:
	var p: Player = level.player
	for d in level.find_children("*", "Door", true, false):
		var door: Door = d
		if door.is_open or not door.interact.enabled:
			continue
		var c := door.interact.global_position
		if p.global_position.distance_to(c) < 2.4:
			if door.locked:
				say("stuck at a locked door %s" % door.name)
				continue
			if await _use_at(door.interact, "door " + door.name, false):
				await sec(1.0)
				return true
	return false


# ================================================================ interacting

func _shape_points(i: Interactable) -> Array:
	var pts := [i.global_position]
	for c in i.get_children():
		if c is CollisionShape3D and c.shape is BoxShape3D:
			var cs: CollisionShape3D = c
			var e: Vector3 = (cs.shape as BoxShape3D).size * 0.35
			var o := cs.global_position
			pts = [o]
			for v in [Vector3(e.x, 0, 0), Vector3(-e.x, 0, 0), Vector3(0, e.y, 0), Vector3(0, -e.y, 0), Vector3(0, 0, e.z), Vector3(0, 0, -e.z)]:
				pts.append(o + cs.global_basis * v)
	return pts


## Aim at the interactable from where she stands; true if her own view ray targets it.
func _try_aim(i: Interactable) -> bool:
	var p: Player = level.player
	for pt in _shape_points(i):
		aim(pt)
		await frames(2)
		if p._target == i:
			return true
	return false


## Use an interactable the way a player would: walk up to a spot the navigation mesh says she
## can stand on, look at it, press (or hold) E. Fails if her view ray can't target it.
func use(i: Interactable, label: String, opts := {}) -> bool:
	if not _alive():
		return false
	if i == null or not is_instance_valid(i):
		fail("USE %s: no such interactable" % label)
		return false
	if not i.enabled:
		if not await until(func(): return is_instance_valid(i) and i.enabled, opts.get("wait", 30.0)):
			fail("USE %s: never enabled" % label)
			return false
	if not opts.get("no_walk", false):
		var stand: Vector3 = opts.get("from", Vector3.INF)
		if stand == Vector3.INF:
			var map: RID = level.get_world_3d().navigation_map
			stand = NavigationServer3D.map_get_closest_point(map, i.global_position)
		var r: float = opts.get("radius", 0.9)
		if _hd(level.player.global_position, i.global_position) > 1.3 or opts.has("from"):
			if not await walk(stand, r, {"label": label, "sprint": opts.get("sprint", false), "direct": opts.get("direct", false)}):
				return false
	return await _use_at(i, label, true, opts)


func _use_at(i: Interactable, label: String, report := true, opts := {}) -> bool:
	var p: Player = level.player
	var retry: int = opts.get("retry", 0)
	if retry < 3 and await _held(label):
		var o2 := opts.duplicate()
		o2["retry"] = retry + 1
		return await _use_at(i, label, report, o2) if _alive() and is_instance_valid(i) and i.enabled else false
	var ok := await _try_aim(i)
	if not ok:
		# Step closer along the line to it, then try again.
		for step in 3:
			var to := i.global_position - p.global_position
			to.y = 0
			face_dir(to)
			act("move_forward", true)
			await sec(0.25)
			act("move_forward", false)
			await sec(0.15)
			ok = await _try_aim(i)
			if ok:
				break
	if not ok:
		if report:
			var hit = p.ray.get_collider()
			fail("UNREACHABLE %s: view ray hits %s, distance %.2f m (max %.1f)" % [label, _node_name(hit) if hit else "nothing", p.cam.global_position.distance_to(i.global_position), i.max_distance])
		return false
	var used := [false]
	var cb := func(_pl): used[0] = true
	i.used.connect(cb)
	var hold: float = i.hold_time
	say("use %s (%s%s)" % [label, i.prompt, ", hold %.1f s" % hold if hold > 0.0 else ""])
	act("interact", true)
	if hold > 0.0:
		var end := t + hold + 0.6
		while t < end and not used[0]:
			await frames(1)
			if is_instance_valid(i) and p._target != i and not used[0] and not p.frozen:
				await _try_aim(i)
	else:
		await frames(3)
	act("interact", false)
	await frames(2)
	if is_instance_valid(i) and i.used.is_connected(cb):
		i.used.disconnect(cb)
	if not used[0] and _alive() and (p._struggling or p.frozen):
		# He caught her mid-reach (or a scene took over): that is play, not a broken interactable.
		await _held(label)
		if _alive() and is_instance_valid(i) and i.enabled and retry < 3:
			var o3 := opts.duplicate()
			o3["retry"] = retry + 1
			return await _use_at(i, label, report, o3)
		return false
	if not used[0] and _alive() and is_instance_valid(i) and i.enabled and retry < 1 and level.get("_unlock_dropped") == true:
		# Chapter 4: she drops her keys halfway through the first unlock (the scare pass). Hold again.
		say("she dropped her keys: hold again")
		await sec(1.5)
		var o4 := opts.duplicate()
		o4["retry"] = retry + 1
		return await _use_at(i, label, report, o4)
	if not used[0] and report:
		fail("USE %s: pressed E but it did not fire" % label)
	_used_ok[label] = used[0]
	return used[0]


# ================================================================ phone

## Send a pending reply with the real keys: Tab to raise, X to the thread, E to send.
func reply() -> bool:
	var ph: Phone = level.player.phone
	if ph._pending_reply.is_empty():
		return false
	var th: String = ph._pending_reply.keys()[0]
	if not ph.raised:
		await tap("phone")
		await sec(0.5)
	var n := 0
	while ph.current_thread != th and n < 8:
		await tap("phone_next_thread")
		n += 1
	if ph.current_thread != th:
		fail("PHONE: could not reach thread " + th)
		return false
	say("reply on %s: %s" % [th, ph._pending_reply[th]])
	await tap("interact")
	await sec(0.3)
	if ph._pending_reply.has(th):
		fail("PHONE: E did not send the reply on " + th)
		return false
	return true


func lower_phone() -> void:
	var ph: Phone = level.player.phone
	if ph.raised and not ph.locked_raised:
		await tap("phone")
		await sec(0.4)


## Take a photo of a spot with the phone camera (right-click, aim, left-click).
func photo(spot_pos: Vector3, label: String) -> void:
	var ph: Phone = level.player.phone
	aim(spot_pos)
	await frames(2)
	if not ph.raised or ph.app != "camera":
		await tap("phone_camera")
		await sec(0.5)
	aim(spot_pos)
	await frames(2)
	var before := Game.evidence.size()
	await tap("phone_primary")
	await sec(0.3)
	say("photo %s: evidence %d -> %d" % [label, before, Game.evidence.size()])
	await tap("phone_camera")
	await lower_phone()


# ================================================================ run

func _run() -> void:
	# (The prologue plays with gameplay off until the report is done: start straight away there.)
	await until(func(): return _alive() and (level.gameplay or Game.checkpoint == "prologue"), 60.0, "level start")
	say("start %s at %s" % [chapter, Game.checkpoint])
	match chapter:
		"office":
			await _office()
		"street":
			await _street()
		"subway":
			await _subway()
		"home":
			await _home()
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	release_all()
	print("WALK DONE fails=%d warns=%d" % [fails.size(), warns.size()])
	for f in fails:
		print("  FAIL: " + f)
	for w in warns:
		print("  WARN: " + w)
	get_tree().quit(1 if fails.size() > 0 else 0)


## Wait for the chapter to hand over to the next scene.
func _await_leave(timeout := 60.0) -> bool:
	var lv = level
	var end := t + timeout
	var ok := false
	while t < end:
		if _gone(lv):
			ok = true
			break
		await get_tree().physics_frame
	await frames(3)
	if ok:
		say("left the chapter -> %s" % (get_tree().current_scene.scene_file_path if get_tree().current_scene else "?"))
	else:
		fail("chapter did not end")
	return ok


# ================================================================ chapter 1

func _office() -> void:
	var L = level
	var cp := Game.checkpoint
	if cp == "prologue":
		for k in 3:
			await until(func(): return L.phone != null and not L.phone._pending_reply.is_empty(), 60.0, "prologue reply %d" % k)
			await sec(0.4)
			await reply()
		await until(func(): return Game.checkpoint == "c1_start" and L.gameplay, 60.0, "c1_start")
		cp = "c1_start"
	if cp == "c1_start":
		# Seated: hold E on the laptop.
		await sec(1.0)
		await use(L.interact.laptop, "laptop", {"no_walk": true})
		await until(func(): return not L.player.move_locked, 20.0, "stand up")
		# The sticky note: photograph it on the way.
		await sec(2.0)
		await use(L.interact.printer, "printer (check)", {"wait": 20.0})
		await use(L.interact.paper, "paper", {"wait": 10.0})
		await use(L.interact.printer, "printer (load)", {"wait": 10.0})
		# Zone F lights up at the far end: go and look.
		await until(func(): return L.zones["F"].is_on, 20.0, "zone F on")
		await walk(Vector3(29.3, 0, 4.25), 3.5, {"label": "zone F"})
		await sec(3.5)
		await use(L.interact.printer, "printer (take pages)", {"wait": 40.0})
		await until(func(): return L.player.frozen, 5.0, "photo shown")
		await sec(2.0)
		await tap("interact")
		await until(func(): return not L.player.frozen, 10.0, "photo put down")
		# Back to her desk: look at the popup, photograph it, put the report down.
		await walk(L.NORA_CHAIR + Vector3(-0.7, 0, 0.1), 0.3, {"label": "beside Nora's chair"})
		aim(L.NORA_DESK + Vector3(0, 0.12, -0.15))
		await sec(1.0)
		for e in EvidenceSpot.all:
			if e.evidence_id == "webcam_popup":
				await photo(e.global_position, "webcam popup")
		aim(L.NORA_DESK + Vector3(0, 0.12, -0.15))
		await sec(4.0)
		await use(L.interact.get("desk_drop"), "desk drop", {"wait": 30.0, "no_walk": true})
		await until(func(): return Game.checkpoint == "c1_tired", 30.0, "c1_tired")
		cp = "c1_tired"
	if cp == "c1_tired":
		# The kitchenette (safe room) on the way, then the fire stairs down to 13.
		await walk(Vector3(3.0, 0, 11.5), 0.8, {"label": "kitchenette"})
		await sec(1.0)
		await route([Vector3(7.0, 0, 5.5), Vector3(5.3, 0, 5.4)], {"label": "stair door 14"})
		await walk(Vector3(0.7, L.F13 * 0.5, 1.5), 0.5, {"label": "stairs (half landing)"})
		await walk(Vector3(5.0, L.F13, 3.0), 0.6, {"label": "13 landing"})
		await walk(Vector3(5.3, L.F13, 5.4), 0.5, {"label": "13 stair door"})
		await walk(Vector3(7.0, L.F13, 5.5), 0.5, {"label": "out on 13"})
		await walk(Vector3(10.5, L.F13, 5.5), 1.5, {"label": "security desk"})
		for e in EvidenceSpot.all:
			if e.evidence_id == "shift_email":
				await walk(e.global_position, 1.3, {"label": "guard screen"})
				await photo(e.global_position, "shift email")
		await use(L.interact.cctv4, "CCTV 4", {"wait": 20.0})
		await until(func(): return not L.player.frozen, 20.0, "cctv zoom over")
		await route([Vector3(7.0, L.F13, 5.5), Vector3(5.3, L.F13, 5.4), Vector3(5.0, L.F13, 3.0)], {"label": "stair door 13"})
		await walk(Vector3(0.7, L.F13 * 0.5, 1.5), 0.5, {"label": "stairs up (half landing)"})
		await walk(Vector3(1.2, L.F13 * 0.5, 0.8), 0.4, {"label": "foot of the upper flight"})
		await walk(Vector3(4.8, 0, 0.8), 0.4, {"label": "top of the upper flight"})
		await walk(Vector3(5.0, 0, 3.0), 0.6, {"label": "14 landing"})
		await walk(Vector3(5.3, 0, 5.4), 0.5, {"label": "14 stair door"})
		await walk(Vector3(7.0, 0, 5.5), 0.5, {"label": "out of the stairwell"})
		await walk(L.NORA_CHAIR + Vector3(0.0, 0, 0.9), 0.6, {"label": "desk again"})
		await until(func(): return Game.checkpoint == "c1_getout", 30.0, "c1_getout")
		cp = "c1_getout"
	if cp == "c1_getout":
		# Through reception and the open glass doors to the lifts (the gap between the two glass
		# panels is narrower than the navigation mesh's agent, so this stretch is walked straight).
		await route([Vector3(11.0, 0, 18.5), Vector3(9.2, 0, 20.0)], {"label": "reception"})
		await walk(Vector3(6.6, 0, 20.0), 0.4, {"direct": true, "label": "through the glass doors"})
		# The staff board and the directory by the lifts.
		for e in EvidenceSpot.all:
			if e.evidence_id == "staff_board":
				await walk(e.global_position + Vector3(0, 0, 1.6) * Vector3(1, 0, 1), 0.5, {"label": "staff board"})
				await photo(e.global_position, "staff board")
		await use(L.interact.call, "call elevator")
		var c14: Dictionary = L.cars["14"]
		# (The car is off the navigation mesh: walk straight in, then press L.)
		await until(func(): return c14.button.enabled, 15.0, "lift doors open")
		await walk(c14.node.global_position + Vector3(-0.8, 0, 0), 0.3, {"direct": true, "label": "into the car"})
		await use(c14.button, "L button", {"wait": 15.0, "from": c14.node.global_position + Vector3(-0.6, 0, 0), "direct": true})
		var c12: Dictionary = L.cars["12"]
		await until(func(): return c12.button.enabled, 40.0, "corridor choice")
		await sec(0.5)
		await use(c12.button, "close doors", {"no_walk": true})
		await until(func(): return Game.checkpoint == "c1_lobby", 60.0, "c1_lobby")
		cp = "c1_lobby"
	if cp == "c1_lobby":
		await until(func(): return L.interact.revolving.enabled, 30.0, "revolving door enabled")
		await use(L.interact.revolving, "revolving door")
		await _await_leave(60.0)


func _street() -> void:
	var L = level
	var cp := Game.checkpoint
	var alley: bool = args.get("route", "main") == "alley"
	var z := 2.2
	if cp == "c2_start":
		await until(func(): return L.phone != null and not L.phone._pending_reply.is_empty(), 20.0, "Jess: home yet?")
		await reply()
		await lower_phone()
		await walk(Vector3(14.0, 0, z), 0.6, {"label": "x 14"})
		# The front camera, walking.
		await tap("phone_camera")
		await sec(0.4)
		await tap("phone_flip")
		await walk(Vector3(20.0, 0, z), 0.6, {"label": "x 20 (front camera)"})
		say("front camera used: %s" % L._used_front_cam)
		await tap("phone_flip")
		await tap("phone_camera")
		await lower_phone()
		# The bridal shop window: look into it.
		await walk(Vector3(27.0, 0, 2.6), 0.5, {"label": "bridal window"})
		face_dir(Vector3(0, 0, -1))
		await until(func(): return L.stalker.visible, 10.0, "reflection")
		await until(func(): return not L.stalker.visible, 20.0, "bus hides him")
		# The bus shelter screen.
		await walk(Vector3(58.0, 0, 1.3), 0.6, {"label": "before the shelter"})
		aim(L.shelter_screen.global_position)
		await until(func(): return Game.flags.get("ad_seen", false), 8.0, "advert glitch")
		await walk(Vector3(72.0, 0, 1.3), 0.6, {"label": "past the shelter"})
		await until(func(): return Game.checkpoint == "c2_choice", 10.0, "c2_choice")
		cp = "c2_choice"
	if cp == "c2_choice":
		if alley:
			await route([Vector3(83.5, 0, 1.0), Vector3(83.5, 0, -9.5), Vector3(83.5, 0, -17.0), Vector3(83.5, 0, -28.6), Vector3(83.5, 0, -31.5)], {"label": "alley"})
			face_dir(Vector3(1, 0, 0))
			await until(func(): return L.stalker.visible, 10.0, "silhouette crosses")
			await until(func(): return not L.stalker.visible, 20.0, "silhouette gone")
			# Along the alley's dog-leg (off the navmesh, which starts at x 98), then into the bay.
			await walk(Vector3(97.5, 0, -31.5), 0.6, {"direct": true, "label": "along the dog-leg"})
			await walk(Vector3(104.5, 0, -31.5), 0.6, {"label": "into the bay"})
			await until(func(): return L.phone.threads.has("jess2"), 15.0, "spoofed text (alley)")
		else:
			await walk(Vector3(100.0, 0, 1.3), 0.6, {"label": "on past the alley"})
			await route([Vector3(123.75, 0, 1.2), Vector3(123.75, 0, -1.5)], {"label": "into QuikStop"})
			await walk(Vector3(122.4, 0, -2.4), 1.0, {"label": "the counter"})
			aim(L.ACROSS + Vector3(0, 1.4, 0))
			await until(func(): return L.phone.threads.has("jess2"), 40.0, "spoofed text")
		# Compare the numbers and screenshot the fake Jess.
		await sec(2.0)
		var ph: Phone = L.player.phone
		if not ph.raised:
			await tap("phone")
		var n := 0
		while ph.current_thread != "jess2" and n < 6:
			await tap("phone_next_thread")
			n += 1
		await tap("phone_primary")
		say("screenshot: evidence %s" % Game.has_evidence("spoofed_text"))
		await lower_phone()
		if not alley:
			await until(func(): return not L.stock_door.locked, 40.0, "stock door unlocked")
			await walk(Vector3(128.0, 0, -16.0), 0.6, {"label": "stockroom"})
			await walk(L.BACK_DOOR + Vector3(0, 0, -1.5), 0.5, {"label": "back door"})
		await until(func(): return Game.checkpoint == "c2_bay", 15.0, "c2_bay")
		cp = "c2_bay"
	if cp == "c2_bay":
		var r: String = str(Game.flags.get("route", "main"))
		var catch: bool = args.get("path", "run") == "catch"
		if r == "alley":
			await walk(Vector3(118.0, 0, -31.5), 0.6, {"label": "across the bay"})
		else:
			await walk(L.BACK_DOOR + Vector3(0, 0, -4.0), 0.6, {"label": "into the bay"})
		await until(func(): return L._chasing, 15.0, "chase starts")
		if catch:
			await until(func(): return L.player._struggling, 30.0, "first catch")
			await _mash()
			await until(func(): return L.player._struggling or not _alive() or _gone(L), 30.0, "second catch")
			if L.player._struggling:
				await _mash()
			await until(func(): return _gone(L), 20.0, "restart after the catch")
			if _gone(L):
				say("caught twice: the chapter restarted (checkpoint %s)" % Game.checkpoint)
			return
		await walk(Vector3(158.8, 0, -24.0), 0.6, {"sprint": true, "label": "the gate"})
		await use(L.gate_chain, "gate chain", {"no_walk": true})
		await walk(Vector3(158.9, 0, -38.5), 0.4, {"sprint": true, "label": "the fence gap"})
		await walk(Vector3(161.6, 0, -38.5), 0.4, {"crouch": true, "direct": true, "label": "through the gap"})
		await walk(Vector3(171.5, 0, -21.5), 1.0, {"sprint": true, "label": "the passage"})
		await until(func(): return L._shutter_down, 3.0, "shutter comes down")
		await route([Vector3(186.5, 0, -20.0), Vector3(186.5, 0, -6.0)], {"sprint": true, "label": "scaffolding"})
		if L.plank_use.enabled:
			await use(L.plank_use, "planks", {"no_walk": true})
		else:
			fail("planks not offered at (186.5, -6)")
		await walk(Vector3(184.6, 0, 2.0), 0.5, {"sprint": true, "label": "the station steps"})
		await walk(Vector3(176.0, -3.4, 2.0), 0.6, {"label": "down the steps"})
		await until(func(): return Game.checkpoint == "c2_end", 20.0, "c2_end")
		await _await_leave(40.0)


## Win a struggle by alternating A and D, like a player.
## Caught (struggle) or held by a scene: wait it out. True if she was.
func _held(label: String) -> bool:
	var p: Player = level.player
	if not (p._struggling or p.frozen):
		return false
	release_all()
	say("held while going for %s (%s)" % [label, "caught" if p._struggling else "frozen"])
	var end := t + 20.0
	while _alive() and (p._struggling or p.frozen) and t < end:
		if p._struggling:
			await _mash()
		await frames(1)
	return true


## The level has been freed or taken out of the tree (a restart, or the next chapter).
func _gone(lv: Node) -> bool:
	return not is_instance_valid(lv) or not lv.is_inside_tree()


func _mash() -> void:
	var p: Player = level.player
	var n := 0
	while is_instance_valid(p) and p._struggling and n < 40:
		await tap("struggle_a" if n % 2 == 0 else "struggle_b")
		n += 1
	say("struggle: %d presses, %s" % [n, "free" if not p._struggling else "still held"])


func _subway() -> void:
	var L = level
	var cp := Game.checkpoint
	var R: Vector3 = L.RIDE
	var watch: bool = args.get("watch", "1") == "1"
	var catch: bool = args.get("path", "run") == "catch"
	if cp == "c3_start":
		await walk(Vector3(-0.825, 0, -9.2), 0.4, {"label": "the gates"})
		await use(L.gates[1][3], "turnstile", {"no_walk": true})
		await walk(Vector3(-0.825, 0, -12.5), 0.5, {"direct": true, "label": "through the gate"})
		# The lanyard by the gates.
		await sec(1.0)
		await photo_spot(L.lanyard_spot, "lanyard", L.LANYARD + Vector3(0.2, 0, -1.1))
		await walk(Vector3(L.ESC_A_X, 0, L.ESC_TOP_Z + 1.0), 0.5, {"label": "top of the escalator"})
		await walk(Vector3(L.ESC_A_X, L.LOW_Y, L.ESC_TOP_Z - L.ESC_RUN - 1.5), 0.6, {"label": "down the escalator"})
		await walk(Vector3(-3.0, L.LOW_Y, -38.5), 0.6, {"label": "Platform 1"})
		face_dir(Vector3(0, 0, -1))
		await until(func(): return L.stalker.visible, 30.0, "man on platform 2")
		await until(func(): return not L.stalker.visible, 60.0, "train hides him")
		await until(func(): return L.phone != null and not L.phone._pending_reply.is_empty(), 30.0, "Jess: call me")
		await reply()
		await lower_phone()
		await until(func(): return L.train_p1.doors_open, 60.0, "her train's doors")
		await walk(Vector3(-4.0, L.LOW_Y, -40.4), 0.3, {"label": "a door of car 2"})
		await walk(Vector3(-4.0, L.LOW_Y, -42.5), 0.3, {"direct": true, "label": "onto the train", "done_if": func(): return not L.gameplay})
		await until(func(): return Game.checkpoint == "c3_train", 20.0, "c3_train")
		cp = "c3_train"
	if cp == "c3_train":
		await until(func(): return L.gameplay and L._riding, 20.0, "seated on the ride")
		var answered := false
		while _alive() and not (L.marlowe.visible and L.tun_speed == 0.0 and L.ride_train != null):
			if L.player._struggling:
				await _mash()
			if L._in_call and not answered:
				answered = true
				await tap("phone")
				await sec(4.0)
				await lower_phone()
			if watch or catch == false and L._row >= 3:
				aim(R + L.WATCH)
			else:
				face_dir(Vector3(0, 0, -1))
			if catch and not watch:
				face_dir(Vector3(0, 0, -1))
			await frames(1)
			if _gone(L):
				say("left the ride: restarted after a catch on the train")
				return
		say("Marlowe Park: rows reached %d, ride catches %d" % [L._row, L._ride_catches])
		await sec(2.0)
		await tap("interact")
		await until(func(): return not L.player.move_locked, 5.0, "stand up")
		await until(func(): return Game.checkpoint == "c3_marlowe", 10.0, "c3_marlowe")
		cp = "c3_marlowe"
	if cp == "c3_marlowe":
		if L.player.global_position.z > R.z - 1.5: # still in the car (the checkpoint puts her on the platform)
			await walk(R + Vector3(-12.8, 0, -0.3), 0.6, {"label": "the nearest door of car 3"})
			await walk(R + Vector3(-12.8, 0, -3.0), 0.4, {"direct": true, "label": "off the train"})
		await until(func(): return L._chasing, 15.0, "chase 2 starts")
		await walk(R + Vector3(L.M_JAM_X, 0, L.M_GATE_Z + 1.2), 0.5, {"sprint": true, "label": "the jammed gate"})
		await use(L.m_jam, "jammed gate (vault)", {"no_walk": true})
		await until(func(): return L._she_vaulted and not L.player.frozen, 5.0, "vault")
		await walk(R + Vector3(L.M_ESC_X, 0, L.M_ESC_LO_Z + 1.0), 0.5, {"sprint": true, "label": "foot of the dead escalator"})
		await walk(R + Vector3(L.M_ESC_X, L.M_TOP_Y, L.M_ESC_LO_Z - L.M_ESC_RUN - 1.5), 0.6, {"sprint": true, "label": "up the dead escalator"})
		if catch:
			await until(func(): return L.player._struggling, 40.0, "caught")
			await _mash()
			await until(func(): return L.player._struggling or _gone(L), 40.0, "second catch")
			if _alive() and L.player._struggling:
				await _mash()
			await until(func(): return _gone(L), 20.0, "restart after the catch")
			return
		await until(func(): return L.m_hide.enabled, 20.0, "hide offered")
		await use(L.m_hide, "newsstand hide", {"sprint": true})
		await until(func(): return L._searching, 40.0, "he listens")
		act("hold_breath", true)
		await until(func(): return not L._searching, 10.0)
		act("hold_breath", false)
		await until(func(): return L._search_done, 40.0, "he gives up")
		await use(L.m_squeeze, "scissor gate squeeze", {"wait": 10.0})
		# The gap is the 0.75 m between the pulled gate and the wall (the navmesh was baked with it shut).
		var gap_x: float = L.M_GATE_EXIT_X + 1.125
		await walk(R + Vector3(gap_x, L.M_TOP_Y, L.M_EXIT_Z + 0.6), 0.25, {"label": "the gap in the gate"})
		await walk(R + Vector3(gap_x, L.M_TOP_Y, L.M_EXIT_Z - 1.0), 0.3, {"direct": true, "label": "through the gap"})
		await walk(R + Vector3(L.M_GATE_EXIT_X, L.M_STREET_Y, L.M_EXIT_Z - 9.0), 0.8, {"label": "up to the street"})
		await until(func(): return Game.checkpoint == "c3_end", 40.0, "c3_end")
		await _await_leave(40.0)


## Walk close enough to an evidence spot to photograph it, then do.
func photo_spot(e: EvidenceSpot, label: String, from := Vector3.INF) -> void:
	if e == null:
		fail("PHOTO %s: no such evidence spot" % label)
		return
	if from == Vector3.INF:
		var map: RID = level.get_world_3d().navigation_map
		var me: Vector3 = level.player.global_position
		var dir := Vector3(me.x - e.global_position.x, 0, me.z - e.global_position.z).normalized()
		from = NavigationServer3D.map_get_closest_point(map, e.global_position + dir * e.max_distance * 0.5)
	await walk(from, 0.35, {"label": label + " (photo spot)"})
	var before := Game.evidence.size()
	await photo(e.global_position, label)
	if Game.evidence.size() == before and not Game.has_evidence(e.evidence_id):
		fail("PHOTO %s: no evidence from %s%s" % [label, level.player.global_position.snapped(Vector3(0.01, 0.01, 0.01)), _why_not_visible(e)])


## Why EvidenceSpot.visible_from says no, from her eyes (the phone camera follows them).
func _why_not_visible(e: EvidenceSpot) -> String:
	var cam: Camera3D = level.player.cam
	var p := e.global_position
	var out := "\n      spot %s active=%s, distance %.2f (max %.1f), in frustum %s" % [p.snapped(Vector3(0.01, 0.01, 0.01)), e.active, cam.global_position.distance_to(p), e.max_distance, cam.is_position_in_frustum(p)]
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p)
	q.collision_mask = 1
	var hit: Dictionary = level.get_world_3d().direct_space_state.intersect_ray(q)
	if hit:
		out += ", ray hits %s %.2f m short" % [_node_name(hit.collider), (hit.position as Vector3).distance_to(p)]
	return out


func _home() -> void:
	var L = level
	var cp := Game.checkpoint
	var F: float = L.F
	var exit: String = args.get("exit", "door")
	var catch: bool = args.get("path", "escape") == "catch"
	if cp == "c4_start":
		await until(func(): return not L.player.frozen, 20.0, "title card")
		await walk(Vector3(-2.5, 0.05, 1.2), 0.4, {"label": "the entrance"})
		await walk(Vector3(-3.6, 0.05, -5.0), 0.4, {"label": "the mailboxes"})
		await use(L.mailbox_use, "mailbox", {"no_walk": true})
		await until(func(): return L._overlay_open, 5.0, "note shown")
		await sec(1.0)
		await tap("interact")
		await until(func(): return not L._overlay_open and not L.player.frozen, 10.0, "note closed")
		await use(L._elevator_use, "elevator (out of order)")
		# Up the stairs to the 4th floor, flight by flight.
		for k in 3:
			var y := 3.0 * k
			await walk(Vector3(-8.0, y, -9.5), 0.5, {"label": "floor %d landing" % k})
			await walk(Vector3(-8.0, y + 1.5, -13.5), 0.5, {"label": "floor %d mid landing" % k})
			await walk(Vector3(-6.0, y + 1.5, -13.5), 0.5, {"label": "floor %d mid landing (east)" % k})
			await walk(Vector3(-6.0, y + 3.0, -10.0), 0.5, {"label": "floor %d up" % (k + 1)})
		await walk(L.APT_ENTRY, 0.4, {"label": "outside 4B"})
		await use(L.door_4b.interact, "door 4B (unlock)", {"no_walk": true})
		await sec(1.0)
		await walk(Vector3(4.4, F, -6.6), 0.4, {"label": "into the hall"})
		await until(func(): return Game.checkpoint == "c4_home", 20.0, "c4_home")
		await until(func(): return not L.player.frozen, 10.0, "lock-up done")
		if L.player.global_position.z < -8.5:
			fail("LOCKED OUT: the door shut with her in the corridor at %s" % L.player.global_position)
		cp = "c4_home"
	if cp == "c4_home":
		await until(func(): return L.keys_use.enabled, 15.0, "routines offered")
		await use(L.keys_use, "keys in the bowl")
		await use(L.coat_use, "coat")
		# One-shots: no second go.
		aim(L.keys_use.global_position)
		await frames(3)
		if L.keys_use.enabled or L.player._target == L.keys_use:
			fail("ONE-SHOT: the key bowl can be used again")
		for i in L.lamp_uses.size():
			await use(L.lamp_uses[i], "lamp %d" % i)
		await until(func(): return L.phone != null and not L.phone._pending_reply.is_empty(), 15.0, "Jess reply offered")
		await reply()
		await lower_phone()
		await until(func(): return L.wave == 2, 60.0, "wave 2")
		var corner := Vector3(10.2, F + 0.05, -7.2)
		var centre := {"kettle": Vector3(2.6, F, -2.2), "mugs": Vector3(2.6, F, -2.2), "bath": Vector3(1.8, F, -6.6), "fridge": Vector3(2.6, F, -2.2), "smoke": Vector3(3.2, F, -1.6), "toilet": Vector3(2.0, F, -5.8), "bed": Vector3(8.2, F, -2.4)}
		while _alive() and L.wave == 2 and L._detail_i < L.DETAIL_ORDER.size():
			var id: String = L.DETAIL_ORDER[L._detail_i]
			if id == "laptop":
				await walk(Vector3(7.3, F, -1.5), 0.7, {"label": "the desk"})
				await use(L.laptop_use, "laptop", {"wait": 20.0, "no_walk": true})
				await until(func(): return L._overlay_open, 10.0, "laptop screens")
				while L._overlay_open:
					await sec(1.0)
					await tap("interact")
				break
			if not L._detail_changed.get(id, false):
				await walk(corner, 0.5, {"label": "away from " + id})
				face_dir(Vector3(1, 0, 0))
				await until(func(): return L._detail_changed.get(id, false), 30.0, id + " changes")
			var i0: int = L._detail_i # (before the walk: she may notice it on the way)
			var target: Vector3 = L._detail_pos(id)[0]
			var c: Vector3 = centre[id]
			var from := target + Vector3(c.x - target.x, 0, c.z - target.z).normalized() * (1.6 if id == "smoke" else 1.1)
			from.y = F
			var map: RID = level.get_world_3d().navigation_map
			await walk(NavigationServer3D.map_get_closest_point(map, from), 0.35, {"label": "look at " + id})
			var look_end := t + 8.0
			while _alive() and L._detail_i == i0 and t < look_end:
				aim(target)
				await frames(1)
			if L._detail_i == i0:
				fail("WAVE 2: looked at %s from %s for 8 s and she did not notice it" % [id, L.player.global_position.snapped(Vector3(0.01, 0.01, 0.01))])
			if id == "smoke":
				await sec(6.0)
				await photo_spot(L._hidden_cam_spot, "hidden camera", from)
		await sec(4.0)
		await photo_spot(L._folder_spot, "laptop folder")
		await until(func(): return Game.checkpoint == "c4_wrong", 40.0, "c4_wrong (the meow)")
		cp = "c4_wrong"
	if cp == "c4_wrong":
		await use(L.wardrobe_use, "wardrobe", {"wait": 10.0})
		await until(func(): return not L.player.frozen and L.gameplay, 20.0, "blackout")
		await sec(4.0)
		await tap("flashlight")
		await until(func(): return Game.checkpoint == "c4_hunt", 40.0, "c4_hunt")
		cp = "c4_hunt"
	if cp == "c4_hunt":
		await until(func(): return L.hunt_state != "intro" and L.hunt_state != "", 40.0, "hunt starts")
		if catch:
			await until(func(): return L.player._struggling or _gone(L), 120.0, "caught")
			if _alive() and L.player._struggling:
				await _mash()
			await until(func(): return _gone(L), 120.0, "restart after the catch")
			return
		# Watch him hunt from under the bed (the nearest hiding place), holding her breath when he
		# is close: the stalker monitor flags him if he gets stuck on the furniture.
		# (Cover the bedroom's camera first: if it sees her go under the bed, he comes straight for her.)
		await use(L.camera_uses[1], "cover camera 1 (bedroom)", {"wait": 5.0})
		var watch_s := float(args.get("hunt_watch", "60"))
		if watch_s > 0.0 and await use(L.hide_spots["bed"]["use"], "hide: bed (watch him)", {"wait": 5.0}):
			var end := t + watch_s
			while _alive() and t < end and L.hidden_in == "bed":
				var close: bool = L.hunt_state == "listen" and L.stalker.global_position.distance_to(L.player.global_position) < 2.6
				act("hold_breath", close)
				act("phone_primary", L.ringing) # silence the phone when it rings
				if L.player._struggling:
					await _mash()
				await frames(1)
			act("hold_breath", false)
			if not _alive():
				return
			say("watched him for %.0f s; caught %d times" % [watch_s, L._catches])
			if L.hidden_in == "bed":
				await tap("interact")
				await until(func(): return L.hidden_in == "", 4.0, "out from under the bed")
		# Then take him out of play, so the rest checks the flat itself: every camera, hiding place
		# and exit, reached on foot.
		if args.get("calm", "1") == "1" and _alive():
			L.stalker.hide_now()
			L.hunt_state = "off"
			say("calm: the stalker is out of play from here")
		# The cameras first (a camera that sees her hide sends him straight there).
		for ci in L.camera_uses.size():
			if L.camera_uses[ci].enabled:
				# The smoke detector is over the sofa: reach up to it from beside the sofa.
				var o := {"wait": 5.0}
				if ci == 0:
					o["from"] = Vector3(3.0, L.F, -2.0)
				await use(L.camera_uses[ci], "cover camera %d" % ci, o)
		# Every hiding place: in, and out again.
		for k in ["sofa", "hall_closet", "tub", "bed"]:
			var spot: Dictionary = L.hide_spots[k]
			if await use(spot["use"], "hide: " + k, {"wait": 5.0}):
				await until(func(): return L.hidden_in == k and not L.player.frozen, 4.0, "hidden in " + k)
				await sec(1.5)
				await tap("interact")
				await until(func(): return L.hidden_in == "", 4.0, "out of " + k)
				if L.hidden_in != "":
					fail("HIDE: could not leave " + k)
		match exit:
			"door":
				for li in L.lock_uses.size():
					await use(L.lock_uses[li], "deadbolt %d" % li, {"wait": 20.0})
				await use(L.door_4b.interact, "front door (get out)", {"wait": 10.0})
			"window":
				await use(L.balcony_use, "balcony door", {"wait": 20.0})
				await until(func(): return L._climb_use.enabled, 5.0, "climb offered")
				# Through the open half of the slider (x 8.94..9.68), then out to the fire escape.
				await walk(Vector3(9.3, L.F, -0.6), 0.25, {"label": "the open balcony door"})
				await walk(Vector3(9.3, L.F, 0.5), 0.3, {"direct": true, "label": "onto the balcony"})
				if _alive() and not L.ended:
					await use(L._climb_use, "climb down")
			"call":
				await until(func(): return L.phone._pending_reply.has("emergency"), 10.0, "911 offered")
				var ph: Phone = L.player.phone
				if not ph.raised:
					await tap("phone")
				var n := 0
				while ph.current_thread != "emergency" and n < 8:
					await tap("phone_next_thread")
					n += 1
				await tap("interact")
				await until(func(): return L.call_made and not ph.locked_raised, 40.0, "911 call")
				await lower_phone()
				await use(L.hide_spots["bed"]["use"], "hide: bed (wait for police)", {"wait": 5.0})
				while _alive() and not L.ended:
					var close: bool = L.hunt_state == "listen" and L.stalker.global_position.distance_to(L.player.global_position) < 2.6
					act("hold_breath", close)
					act("phone_primary", L.ringing)
					if L.player._struggling:
						await _mash()
					await frames(1)
				act("hold_breath", false)
		await until(func(): return L.ended, 60.0, "ending " + exit)
		await until(func(): return Game.checkpoint == "c4_end", 60.0, "c4_end")
		await _await_leave(400.0)
