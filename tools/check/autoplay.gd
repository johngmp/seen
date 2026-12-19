extends Node
## Dev tool: plays Chapter 1 automatically (headless, sped up) to catch runtime errors.
## Args: checkpoint=<id> scale=<time scale> path=close|catch
var args := {}
var level: Node
var steps: Array = []
var step_i := 0
var t := 0.0
var wait_t := 0.0

func _ready():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2: args[kv[0]] = kv[1]
	Game.new_game()
	Game.checkpoint = args.get("checkpoint", "prologue")
	Game.settings.content_note_seen = true
	Engine.time_scale = float(args.get("scale", "4"))
	level = load("res://scenes/office.tscn").instantiate()
	get_tree().root.add_child.call_deferred(level)
	(func(): get_tree().current_scene = level).call_deferred()
	var I = func(name): return func(): return level.interact.has(name) and is_instance_valid(level.interact[name]) and level.interact[name].enabled
	var use = func(name): return func(): log_step("use " + name); level.interact[name].use(level.player)
	var tp = func(p, yaw := 0.0): return func(): log_step("tp %s" % p); level.player.place(p, yaw)
	var pending = func(): return level.phone != null and level.phone._pending_reply.size() > 0
	var send = func():
		var th = level.phone._pending_reply.keys()[0]
		level.phone.open_thread(th)
		log_step("reply " + th)
		level.phone._send_pending()
	steps = [
		[pending, send], [pending, send], [pending, send],
		[I.call("laptop"), use.call("laptop")],
		[I.call("printer"), use.call("printer")],
		[I.call("paper"), use.call("paper")],
		[I.call("printer"), use.call("printer")],
		[func(): return level.zones["F"].is_on and level.zones["F"].locked, tp.call(Vector3(29, 0, 6.0))],
		[func(): return level.zones["F"].locked == false or wait_for(8.0), tp.call(Vector3(38, 0, 13.5), -90.0)],
		[I.call("printer"), use.call("printer")],
		[func(): return wait_for(2.0), func(): press("interact")],
		[func(): return wait_for(1.0), tp.call(Vector3(19.2, 0, 5.8), 0.0)],
		[func(): return level.interact.has("desk_drop") and is_instance_valid(level.interact.desk_drop) and level.interact.desk_drop.enabled and wait_for(1.0), func(): level.player.pitch = -0.6],
		[func(): return wait_for(6.0), use.call("desk_drop")],
		[func(): return Game.checkpoint == "c1_tired", tp.call(Vector3(5.0, 0.05, 5.0))],
		[func(): return wait_for(3.0), tp.call(Vector3(5.0, -3.55, 5.0))],
		[func(): return wait_for(2.0), tp.call(Vector3(10.5, -3.55, 4.6))],
		[I.call("cctv4"), use.call("cctv4")],
		[func(): return not level.interact.cctv4.enabled and wait_for(9.0), tp.call(Vector3(18.5, 0.05, 6.5))],
		[func(): return Game.checkpoint == "c1_getout", tp.call(Vector3(1.5, 0.05, 19.5), 90.0)],
		[func(): return wait_for(1.0), use.call("call")],
		[func(): return level.cars["14"].button.enabled, func(): log_step("press L"); level.cars["14"].button.use(level.player)],
		[func(): return wait_for(1.0), tp.call(Vector3(-1.0, 0.05, 19.1), 90.0)],
		[func(): return level.cars["12"].button.enabled, func():
			if args.get("path", "close") == "close":
				log_step("hold close"); level.cars["12"].button.use(level.player)],
		[func(): return level.player._struggling or Game.checkpoint == "c1_lobby", func():
			if level.player._struggling:
				log_step("struggle"); level.player._struggle_progress = 1.0; level.player._end_struggle()],
		[func(): return Game.checkpoint == "c1_lobby", tp.call(Vector3(-101.5, 0.05, 70), -90.0)],
		[I.call("revolving"), use.call("revolving")],
		[func(): return get_tree().current_scene != level and wait_for(1.0), func(): log_step("DONE back at menu"); get_tree().quit()],
	]
	step_i = {"prologue": 0, "c1_start": 3, "c1_tired": 14, "c1_getout": 19, "c1_lobby": 25}.get(Game.checkpoint, 0)

func wait_for(s: float) -> bool:
	return wait_t >= s

func press(a: String):
	log_step("press " + a)
	Input.action_press(a)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(a)

func log_step(s: String):
	print("AUTO [%6.1fs] %s  (checkpoint %s, clock %s)" % [t, s, Game.checkpoint, Game.clock_text()])

func _process(delta):
	t += delta
	wait_t += delta
	if t > 900.0:
		print("AUTO TIMEOUT at step ", step_i); get_tree().quit(); return
	if step_i >= steps.size() or level == null or not is_instance_valid(level) and step_i < steps.size() - 1:
		return
	var s = steps[step_i]
	if s[0].call():
		step_i += 1
		wait_t = 0.0
		s[1].call()
