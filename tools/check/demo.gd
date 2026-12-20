extends Node
## Dev tool: plays part of Chapter 2 with the real controls (held keys, turning the view) so it can be
## recorded with Godot's movie mode:  godot --path . --write-movie out.avi --fixed-fps 30 \
##   res://tools/check/demo.tscn -- clip=walk|chase
## The script steers like a player: it turns toward the next point and holds W (and Shift to run).
var level: Node
var clip := "walk"
var acts: Array = []
var ai := 0
var act_t := 0.0
var target_yaw := 0.0
var target_pitch := 0.0
var turn_rate := 2.2 # rad/s
var path: PackedVector3Array = []
var done := false
var _aimed := false


func _ready():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("clip="): clip = a.substr(5)
	Game.new_game()
	Game.chapter = "street"
	Game.settings.content_note_seen = true
	Game.checkpoint = "c2_start" if clip == "walk" else "c2_bay"
	Game.flags["route"] = "main"
	level = load("res://scenes/street.tscn").instantiate()
	get_tree().root.add_child.call_deferred(level)
	(func(): get_tree().current_scene = level).call_deferred()
	var P = func(): return level.player
	if clip == "walk":
		acts = [
			["until", func(): return level.gameplay and level.phone._pending_reply.size() > 0],
			["wait", 1.0],
			["do", func(): level.phone.raise()],
			["wait", 1.6],
			["do", func(): level.phone.open_thread("jess"); level.phone._send_pending()],
			["wait", 1.4],
			["do", func(): level.phone.lower()],
			["go", Vector3(9.0, 0, 1.7)],
			["wait", 2.4], # stop: the footsteps behind stop too, a beat late
			["look", 95.0, 0.0], ["wait", 1.6],
			["look", -90.0, 0.0], ["wait", 0.6],
			["go", Vector3(15.5, 0, 1.7)],
			["do", func(): level.phone.handle_action("phone_camera")],
			["wait", 0.8],
			["do", func(): level.phone.handle_action("phone_flip")],
			["wait", 3.2],
			["do", func(): level.phone.handle_action("phone_flip"); level.phone.lower()],
			["wait", 0.4],
			["go", Vector3(25.8, 0, 2.3)],
			["look", 0.0, -2.0],
			["until", func(): return level.stalker.visible],
			["wait", 2.0],
			["until", func(): return not level.stalker.visible],
			["wait", 0.8],
			["look", 180.0, 0.0], ["wait", 2.4],
			["look", -90.0, 0.0], ["wait", 0.4],
			["go", Vector3(56.0, 0, 2.7)],
			["look", -88.0, -1.0],
			["until", func(): return Game.flags.get("ad_seen", false)],
			["wait", 3.5],
			["end"],
		]
	else:
		acts = [
			["until", func(): return level.gameplay and level.player != null],
			["wait", 1.5],
			["do", func(): level.back_door.open()],
			["wait", 0.8],
			["go", Vector3(128.0, 0, -20.6)],
			["look", -10.0, 2.0],
			["until", func(): return level._chasing],
			["wait", 0.5],
			["run", true],
			["nav", Vector3(157.5, 0, -38.5)],
			["do", func(): P.call()._set_crouch(true)],
			["go", Vector3(162.0, 0, -38.5)],
			["do", func(): P.call()._set_crouch(false)],
			["look_at_stalker", 1.0],
			["nav", Vector3(171.5, 0, -25.5)],
			["nav", Vector3(186.4, 0, -14.0)],
			["go", Vector3(186.4, 0, -6.2)],
			["do", func(): level.plank_use.use(P.call())],
			["go", Vector3(186.4, 0, -1.0)],
			["go", Vector3(183.5, 0, 2.0)],
			["go", Vector3(176.0, -3.4, 2.0)],
			["run", false],
			["look", 90.0, 18.0], # turn back up the steps: he is at the top, watching
			["until", func(): return level._station_done],
			["wait", 6.0],
			["end"],
		]


func _yaw_to(d: Vector3) -> float:
	return atan2(-d.x, -d.z)


func _release():
	Input.action_release("move_forward")


func _process(delta):
	if done or not is_instance_valid(level) or level.player == null:
		return
	var p: Player = level.player
	if not _aimed:
		if not level.gameplay:
			return
		_aimed = true
		target_yaw = p.yaw
		target_pitch = p.pitch
	# Struggle if grabbed: mash through it like a player would.
	if p._struggling:
		p._struggle_progress = min(1.0, p._struggle_progress + delta * 0.9)
		if p._struggle_progress >= 1.0:
			p._end_struggle()
		return
	# Smooth view turning toward the target.
	p.yaw = p.yaw + clamp(angle_difference(p.yaw, target_yaw), -turn_rate * delta, turn_rate * delta)
	p.pitch = move_toward(p.pitch, target_pitch, delta * 0.8)
	if ai >= acts.size():
		return
	var a: Array = acts[ai]
	act_t += delta
	match a[0]:
		"wait":
			if act_t >= a[1]: _next()
		"until":
			if a[1].call(): _next()
		"do":
			a[1].call(); _next()
		"run":
			if a[1]: Input.action_press("sprint")
			else: Input.action_release("sprint")
			_next()
		"look":
			target_yaw = deg_to_rad(a[1]); target_pitch = deg_to_rad(a[2])
			if absf(angle_difference(p.yaw, target_yaw)) < 0.05: _next()
		"look_at_stalker":
			var d: Vector3 = level.stalker.global_position - p.global_position
			target_yaw = _yaw_to(d)
			_release()
			if act_t >= a[1]:
				target_yaw = p.yaw
				_next()
		"go":
			if _steer(p, a[1]): _next()
		"nav":
			if DisplayServer.get_name() == "headless" and int(act_t * 2.0) != int((act_t - delta) * 2.0):
				print("  nav %s -> %s, next %s, path %d, stalker %s" % [p.global_position, a[1], path[0] if path.size() else "-", path.size(), level.stalker.global_position])
			if path.is_empty():
				path = NavigationServer3D.map_get_path(p.get_world_3d().navigation_map, p.global_position, a[1], true)
				print("  NAV PATH ", path)
				if path.size() < 2:
					path = PackedVector3Array([a[1]])
			var tgt: Vector3 = path[0]
			if _steer(p, tgt, path.size() > 1):
				path.remove_at(0)
				if path.is_empty():
					_next()
		"end":
			_release(); Input.action_release("sprint")
			done = true
			print("DEMO END")
			await get_tree().create_timer(0.5).timeout
			get_tree().quit()


## Turn toward `tgt` and hold W; true once within reach (XZ).
func _steer(p: Player, tgt: Vector3, passing := false) -> bool:
	var d := tgt - p.global_position
	d.y = 0
	if d.length() < (0.9 if passing else 0.35):
		if not passing: _release()
		return true
	target_yaw = _yaw_to(d)
	target_pitch = deg_to_rad(-2.0)
	if absf(angle_difference(p.yaw, target_yaw)) < 0.6:
		Input.action_press("move_forward")
	else:
		_release()
	return false


func _next():
	if OS.has_feature("headless") or DisplayServer.get_name() == "headless":
		print("DEMO act %d done at %s (t=%.1f)" % [ai, level.player.global_position, Time.get_ticks_msec() / 1000.0])
	ai += 1
	act_t = 0.0
	path = PackedVector3Array()
