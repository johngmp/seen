extends Node
## Dev tool: plays Chapter 2 automatically (headless, sped up) to catch runtime errors.
## Args: checkpoint=<id> scale=<time scale> route=main|alley path=run|catch
var args := {}
var level: Node
var steps: Array = []
var step_i := 0
var t := 0.0
var wait_t := 0.0
var errors := 0


func _ready():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2: args[kv[0]] = kv[1]
	Game.new_game()
	Game.chapter = "street"
	Game.checkpoint = args.get("checkpoint", "c2_start")
	Game.settings.content_note_seen = true
	if args.get("route", "") != "":
		Game.flags["route"] = args.route
	Engine.time_scale = float(args.get("scale", "4"))
	level = load("res://scenes/street.tscn").instantiate()
	get_tree().root.add_child.call_deferred(level)
	(func(): get_tree().current_scene = level).call_deferred()
	var tp = func(p, yaw := -90.0): return func(): log_step("tp %s" % p); level.player.place(p, yaw)
	var pending = func(): return level.phone != null and level.phone._pending_reply.size() > 0
	var send = func():
		var th = level.phone._pending_reply.keys()[0]
		level.phone.open_thread(th)
		log_step("reply " + th)
		level.phone._send_pending()
	var cp = func(id): return func(): return Game.checkpoint == id
	var alley: bool = args.get("route", "main") == "alley"
	var c2 = [
		[func(): return level.gameplay and pending.call(), send],
		[func(): return wait_for(1.0), tp.call(Vector3(2, 0, 2))],
		[func(): return wait_for(1.5), tp.call(Vector3(9, 0, 2))],
		[func(): return wait_for(1.5), tp.call(Vector3(15, 0, 2))],
		[func(): return wait_for(1.5), func(): log_step("front cam"); level.phone.raise(); level.phone._set_app("camera"); level.phone.facing = "front"],
		[func(): return wait_for(1.5), func(): level.phone.facing = "rear"; level.phone.lower(); tp.call(Vector3(25, 0, 2.6), 0.0).call()],
		[func(): return level.stalker.visible, func(): log_step("REFLECTION: stalker at %s" % level.stalker.global_position)],
		[func(): return not level.stalker.visible, func(): log_step("bus passed, stalker gone")],
		[func(): return wait_for(3.0), tp.call(Vector3(35, 0, 2))],
		[func(): return wait_for(1.0), tp.call(Vector3(57, 0, 2.6))],
		[func(): return Game.flags.get("ad_seen", false), func(): log_step("AD GLITCH done")],
		[func(): return wait_for(1.0), tp.call(Vector3(69, 0, 2.2))],
		[cp.call("c2_choice"), func(): log_step("at choice")],
		[func(): return wait_for(1.0), tp.call(Vector3(76, 0, 2.2))],
		[func(): return Game.flags.get("photo_from_behind", false), func(): log_step("PHOTO FROM BEHIND arrived")],
	]
	var main = [
		[func(): return wait_for(1.0), tp.call(Vector3(92, 0, 2))],
		[func(): return level.route == "main", tp.call(Vector3(123.75, 0, -1.5), 0.0)],
		[func(): return level._in_store and wait_for(2.0), tp.call(Vector3(122.5, 0, -1.6), 180.0)],
		[func(): return level.phone.threads.has("jess2"), func(): log_step("spoofed text arrived")],
		[func(): return not level.stock_door.locked, func(): log_step("stock door unlocked"); tp.call(Vector3(130.0, 0, -10.5), 0.0).call()],
		[func(): return wait_for(0.5), tp.call(Vector3(128.0, 0, -13.0), 0.0)],
		[cp.call("c2_bay"), func(): log_step("bay checkpoint")],
	]
	var alley_steps = [
		[func(): return wait_for(1.0), tp.call(Vector3(83.5, 0, -3.0), 0.0)],
		[func(): return level.route == "alley", tp.call(Vector3(83.5, 0, -9.5), 0.0)],
		[func(): return wait_for(1.5), tp.call(Vector3(83.5, 0, -16.5), 0.0)],
		[func(): return wait_for(2.0), tp.call(Vector3(83.5, 0, -31.0), -90.0)],
		[func(): return level.stalker.visible, func(): log_step("silhouette crossing")],
		[func(): return not level.stalker.visible, tp.call(Vector3(104.5, 0, -31.5))],
		[cp.call("c2_bay"), func(): log_step("bay checkpoint (alley)")],
	]
	var run = [
		[func(): return wait_for(0.5), tp.call(Vector3(128.0, 0, -19.5), 0.0) if not alley else tp.call(Vector3(118.0, 0, -31.5))],
		[func(): return level._chasing, func(): log_step("CHASE on, stalker at %s" % level.stalker.global_position)],
	]
	if args.get("path", "run") == "catch":
		run += [
			[func(): return level.player._struggling, func(): log_step("struggle 1"); level.player._struggle_progress = 1.0; level.player._end_struggle()],
			[func(): return get_tree().current_scene != level or not is_instance_valid(level), func(): log_step("CAUGHT -> restarted"); get_tree().quit()],
		]
	else:
		run += [
			[func(): return wait_for(0.4), tp.call(Vector3(158.5, 0, GAP()))],
			[func(): return wait_for(0.4), func(): level.gate_chain.use(level.player); level.player._set_crouch(true); tp.call(Vector3(161.5, 0, GAP())).call()],
			[func(): return level._climbing, func(): log_step("he climbs the gate")],
			[func(): return wait_for(1.2), func(): level.player._set_crouch(false); tp.call(Vector3(171.5, 0, -24.0), 180.0).call()],
			[func(): return level._shutter_down, func(): log_step("shutter down")],
			[func(): return wait_for(2.0), tp.call(Vector3(186.5, 0, -12.0), 180.0)],
			[func(): return wait_for(0.5), tp.call(Vector3(186.5, 0, -6.0), 180.0)],
			[func(): return level.plank_use.enabled, func(): log_step("knock planks"); level.plank_use.use(level.player)],
			[func(): return wait_for(0.5), tp.call(Vector3(185.0, 0, 2.0), 90.0)],
			[func(): return wait_for(0.3), tp.call(Vector3(180.0, -1.9, 2.0), 90.0)],
			[func(): return level._ended, tp.call(Vector3(174.0, -3.4, 2.0), 90.0)],
			[cp.call("c2_end"), func(): log_step("station, c2_end")],
			[func(): return get_tree().current_scene != level, func(): log_step("DONE back at menu"); get_tree().quit()],
		]
	steps = []
	var start: String = Game.checkpoint
	if start == "c2_start":
		steps += c2
	if start in ["c2_start", "c2_choice"]:
		steps += alley_steps if alley else main
	steps += run


func GAP() -> float:
	return -38.5


func wait_for(s: float) -> bool:
	return wait_t >= s


func log_step(s: String):
	print("AUTO [%6.1fs] %s  (checkpoint %s, clock %s, stalker %s)" % [t, s, Game.checkpoint, Game.clock_text(), level.stalker.global_position if is_instance_valid(level) and level.is_inside_tree() and level.stalker else "-"])


func _process(delta):
	t += delta
	wait_t += delta
	if t > float(args.get("timeout", "400")):
		print("AUTO TIMEOUT at step ", step_i)
		get_tree().quit(1)
		return
	if not is_instance_valid(level) or level.player == null:
		if step_i < steps.size() and steps[step_i][0].call():
			steps[step_i][1].call()
		return
	if step_i < steps.size() and steps[step_i][0].call():
		steps[step_i][1].call()
		step_i += 1
		wait_t = 0.0
