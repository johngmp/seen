extends Node
## Dev tool: plays Chapter 3 automatically (sped up) to catch runtime errors.
## Args: checkpoint=<id> scale=<time scale> path=watch|catch timeout=<s>
var args := {}
var level: Node
var steps: Array = []
var step_i := 0
var t := 0.0
var wait_t := 0.0
var watch := true


func _ready():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2: args[kv[0]] = kv[1]
	Game.new_game()
	Game.chapter = "subway"
	Game.checkpoint = args.get("checkpoint", "c3_start")
	Game.settings.content_note_seen = true
	Engine.time_scale = float(args.get("scale", "4"))
	watch = args.get("path", "watch") == "watch"
	level = load("res://scenes/subway.tscn").instantiate()
	get_tree().root.add_child.call_deferred(level)
	(func(): get_tree().current_scene = level).call_deferred()
	var R: Vector3 = SubwayBuild.RIDE
	var tp = func(p, yaw := 0.0): return func(): log_step("tp %s" % p); level.player.place(p, yaw)
	var pending = func(): return level.phone != null and level.phone._pending_reply.size() > 0
	var send = func():
		var th = level.phone._pending_reply.keys()[0]
		level.phone.open_thread(th)
		log_step("reply " + th)
		level.phone._send_pending()
	var cp = func(id): return func(): return Game.checkpoint == id
	var halden = [
		[func(): return level.gameplay and wait_for(2.0), tp.call(Vector3(-0.825, 0.05, -9.6))],
		[func(): return wait_for(0.5), func(): log_step("tap gate"); level.gates[1][3].use(level.player)],
		[func(): return wait_for(0.6), tp.call(Vector3(-0.825, 0.05, -12.5))],
		[func(): return wait_for(1.0), tp.call(Vector3(0.0, -6.95, -32.0), 180.0)],
		[func(): return wait_for(1.0), tp.call(Vector3(-3.0, -6.95, -38.5), 20.0)],
		[func(): return level.stalker.visible, func(): log_step("MAN on platform 2")],
		[func(): return level.train_p2.visible, func(): log_step("P2 train arriving")],
		[func(): return not level.stalker.visible, func(): log_step("man gone behind the train")],
		[pending, send],
		[func(): return level.train_p1.doors_open, tp.call(Vector3(-0.5, -6.95, -42.6), -90.0)],
		[cp.call("c3_train"), func(): log_step("ON THE TRAIN")],
	]
	var ride = [
		[func(): return level._gaze_on, func(): log_step("he is in car 2, row %d" % level._row)],
		[func(): return level._in_call, func(): log_step("Jess calling")],
		[func(): return level.marlowe.visible and level.tun_speed == 0.0, func(): log_step("MARLOWE, rows reached %d, ride catches %d" % [level._row, level._ride_catches])],
		[func(): return wait_for(2.5), func(): Input.action_press("interact")],
		[func(): return wait_for(0.3), func(): Input.action_release("interact")],
		[cp.call("c3_marlowe"), func(): log_step("checkpoint c3_marlowe")],
	]
	var marl = [
		[func(): return level.gameplay and wait_for(1.0), tp.call(R + Vector3(-14.0, 0.05, -3.5), 90.0)],
		[func(): return level._chasing, func(): log_step("CHASE on")],
		[func(): return wait_for(0.5), tp.call(R + Vector3(SubwayBuild.M_JAM_X, 0.05, SubwayBuild.M_GATE_Z + 0.8), 0.0)],
		[func(): return wait_for(0.3), func(): log_step("vault"); level.m_jam.use(level.player)],
		[func(): return level._she_vaulted and wait_for(1.0), tp.call(R + Vector3(-23.0, 0.3, -24.5), 0.0)],
		[func(): return wait_for(1.0), tp.call(R + Vector3(-23.0, 7.1, -38.0), 0.0)],
		[func(): return level._vaulted, func(): log_step("he vaulted")],
		[func(): return level._tripped, func(): log_step("he tripped")],
		[func(): return level.m_hide.enabled, func(): log_step("hide"); level.m_hide.use(level.player)],
		[func(): return level._searching, func(): log_step("he listens; holding breath" if watch else "he listens; breathing"); if watch: Input.action_press("hold_breath")],
	]
	if watch:
		marl += [
			[func(): return level._search_done, func(): Input.action_release("hold_breath"); log_step("he left")],
			[func(): return level.m_squeeze.enabled, func(): log_step("squeeze"); level.m_squeeze.use(level.player)],
			[func(): return wait_for(0.5), tp.call(R + Vector3(SubwayBuild.M_GATE_EXIT_X + 1.1, SubwayBuild.M_TOP_Y + 0.05, SubwayBuild.M_EXIT_Z - 1.0), 180.0)],
			[func(): return wait_for(0.5), tp.call(R + Vector3(SubwayBuild.M_GATE_EXIT_X, SubwayBuild.M_STREET_Y + 0.1, SubwayBuild.M_EXIT_Z - 9.0), 180.0)],
			[func(): return level._ended, func(): log_step("window lit")],
			[cp.call("c3_end"), func(): log_step("c3_end")],
			[func(): return get_tree().current_scene != level, func(): log_step("DONE left the level (on to Chapter 4)"); get_tree().quit()],
		]
	else:
		marl += [
			[func(): return level.player._struggling, func(): log_step("found: struggle"); level.player._struggle_progress = 1.0; level.player._end_struggle()],
			[func(): return get_tree().current_scene != level or not is_instance_valid(level), func(): log_step("CAUGHT -> restarted"); get_tree().quit()],
		]
	var start: String = Game.checkpoint
	if start == "c3_start":
		steps += halden
	if start in ["c3_start", "c3_train"]:
		steps += ride
	steps += marl


func wait_for(s: float) -> bool:
	return wait_t >= s


func log_step(s: String):
	print("AUTO [%6.1fs] %s  (checkpoint %s, clock %s, stalker %s)" % [t, s, Game.checkpoint, Game.clock_text(), level.stalker.global_position if is_instance_valid(level) and level.stalker else "-"])


func _process(delta):
	t += delta
	wait_t += delta
	if t > float(args.get("timeout", "600")):
		print("AUTO TIMEOUT at step ", step_i)
		get_tree().quit(1)
		return
	if not is_instance_valid(level) or level.player == null or get_tree().current_scene != level:
		if t > 3.0:
			print("AUTO [%6.1fs] %s" % [t, "CAUGHT -> restarted" if not watch else "DONE: left the level"])
			get_tree().quit()
		return
	# On the train: either keep watching the door (watch) or look out of the window (catch).
	if level._riding and level.player.move_locked:
		var R: Vector3 = SubwayBuild.RIDE
		if watch:
			level.player.yaw = deg_to_rad(-90.0)
			level.player.pitch = 0.0
		else:
			level.player.yaw = 0.0
		if level.player._struggling:
			log_step("struggle on the train")
			level.player._struggle_progress = 1.0
			level.player._end_struggle()
	if step_i < steps.size() and steps[step_i][0].call():
		steps[step_i][1].call()
		step_i += 1
		wait_t = 0.0
