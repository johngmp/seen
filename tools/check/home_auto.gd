extends Node
## Dev tool: plays Chapter 4 automatically (sped up) to catch runtime errors.
## Args: checkpoint=<id> exit=door|window|call path=escape|catch scale=<time scale> timeout=<s>
## It does not follow a fixed script: every tick it looks at which of HomeBuild's interactables are
## enabled (docs/CH4-SPEC.md), walks (teleports) to the right one and uses it, sends any offered
## phone reply and wins struggles. In wave 2 it steps away until the next "wrong detail" changes
## (home.gd changes them only behind her back), then goes and looks at it. With path=catch it stops
## hiding and running once the hunt starts and lets him catch her twice.
var args := {}
var level: Node
var t := 0.0
var wait_t := 0.0
var tick := 0.0
var exit := "door"
var catch_path := false
var _last_cp := ""
var _last_ending := ""
var _used := {}        # interactables already used once (by instance id)
var _hidden_in := ""
var _done := false
var _struggles := 0
var _photos := 0

var _away_for := ""
var _looked_at := ""
## Where to stand back towards when looking at each changed detail (x, z on the apartment floor).
const ROOM_CENTRE := {
	"kettle": Vector3(2.6, 0.0, -2.2), "mugs": Vector3(2.6, 0.0, -2.2), "bath": Vector3(1.8, 0.0, -6.6),
	"fridge": Vector3(2.6, 0.0, -2.2), "smoke": Vector3(3.2, 0.0, -1.6),
	"toilet": Vector3(2.0, 0.0, -5.8), "bed": Vector3(8.2, 0.0, -2.4),
}


func _ready():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2: args[kv[0]] = kv[1]
	Game.new_game()
	Game.chapter = "home"
	Game.checkpoint = args.get("checkpoint", "c4_start")
	Game.settings.content_note_seen = true
	exit = args.get("exit", "door")
	catch_path = args.get("path", "escape") == "catch"
	Game.flags["auto_exit"] = exit
	Engine.time_scale = float(args.get("scale", "4"))
	level = load("res://scenes/home.tscn").instantiate()
	get_tree().root.add_child.call_deferred(level)
	(func(): get_tree().current_scene = level).call_deferred()


func log_step(s: String):
	var st = "-"
	if is_instance_valid(level) and level.get("stalker") and is_instance_valid(level.stalker) and level.stalker.visible:
		st = "%s" % [level.stalker.global_position.snapped(Vector3(0.1, 0.1, 0.1))]
	print("AUTO [%6.1fs] %s  (checkpoint %s, clock %s, stalker %s)" % [t, s, Game.checkpoint, Game.clock_text(), st])


func _F() -> float:
	return float(level.get("F")) if level.get("F") != null else 9.0


## Stand ~0.9 m from a point, on the floor of whichever storey it is on, facing it.
func go_near(target: Vector3, toward := Vector3.INF):
	var floor_y := 0.05
	if target.y > _F() - 0.6:
		floor_y = _F() + 0.05
	var from := target
	var c: Vector3 = toward if toward != Vector3.INF else Vector3(4.0, floor_y, -3.0)
	var d := Vector3(c.x - target.x, 0, c.z - target.z)
	if d.length() < 0.01:
		d = Vector3(0, 0, 1)
	from = target + d.normalized() * 0.9
	from.y = floor_y
	look(from, target)


func look(from: Vector3, to: Vector3):
	var d := to - (from + Vector3(0, 1.6, 0))
	var yaw := rad_to_deg(atan2(-d.x, -d.z))
	var pitch := rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length()))
	level.player.place(from, yaw, pitch)


func use(i, what: String, toward := Vector3.INF) -> bool:
	if i == null or not is_instance_valid(i) or not i.enabled:
		return false
	go_near(i.global_position, toward)
	log_step("use: " + what + " (" + str(i.prompt) + ")")
	i.use(level.player)
	_used[i.get_instance_id()] = true
	wait_t = 0.0
	return true


func fresh(i) -> bool:
	return i != null and is_instance_valid(i) and i.enabled and not _used.has(i.get_instance_id())


func _process(delta):
	t += delta
	wait_t += delta
	if t > float(args.get("timeout", "900")):
		print("AUTO TIMEOUT (checkpoint %s, ending %s)" % [Game.checkpoint, Game.flags.get("ending", "")])
		get_tree().quit(1)
		return
	if _done:
		return
	if not is_instance_valid(level) or level.get("player") == null or get_tree().current_scene != level:
		if t > 3.0:
			var end: String = str(Game.flags.get("ending", ""))
			if end != "":
				print("AUTO [%6.1fs] DONE: ending %s, evidence %d, left the level" % [t, end, Game.evidence.size()])
			else:
				print("AUTO [%6.1fs] %s" % [t, "CAUGHT -> restarted" if catch_path else "LEFT THE LEVEL without an ending (checkpoint %s)" % Game.checkpoint])
			_done = true
			get_tree().quit()
		return
	if Game.checkpoint != _last_cp:
		_last_cp = Game.checkpoint
		log_step("checkpoint " + _last_cp)
	var end_now: String = str(Game.flags.get("ending", ""))
	if end_now != _last_ending:
		_last_ending = end_now
		log_step("ENDING " + end_now)
	var p = level.player
	if p._struggling:
		_struggles += 1
		log_step("struggle #%d: win it" % _struggles)
		p._struggle_progress = 1.0
		p._end_struggle()
		return
	tick += delta
	if tick < 0.5 or not level.gameplay:
		return
	tick = 0.0
	_drive()


func _drive():
	var p = level.player
	var phone = p.phone
	# Any offered reply (Jess, 911): send it.
	if phone and phone._pending_reply.size() > 0:
		var th = phone._pending_reply.keys()[0]
		if exit == "call" or th != "emergency" and th != "911":
			phone.open_thread(th)
			log_step("reply " + th + ": " + str(phone._pending_reply[th]))
			phone._send_pending()
			return
	var cp := Game.checkpoint
	if cp == "c4_start":
		if fresh(level.get("mailbox_use")) and use(level.mailbox_use, "mailbox", Vector3(-3.0, 0.05, -5.0)):
			return
		if level.get("lobby_door") and not level.lobby_door.is_open and p.global_position.z > 0.0:
			use(level.lobby_door.interact, "lobby door", Vector3(-2.5, 0.05, 3.0))
			return
		if p.global_position.y < _F() - 1.0 and wait_for(1.0):
			log_step("climb (tp to 4th floor corridor)")
			look(level.APT_ENTRY, level.APT_ENTRY + Vector3(0, 1.6, 2.0))
			return
		# Once she is inside (home.gd's _inside), the lock-up beat runs: don't touch the door again.
		if level.get("_inside"):
			return
		if level.get("door_4b") and not level.door_4b.is_open and level.door_4b.interact.enabled and wait_for(1.0):
			use(level.door_4b.interact, "door 4B", level.APT_ENTRY)
			return
		if level.get("door_4b") and level.door_4b.is_open and p.global_position.z < -8.6 and wait_for(1.0):
			log_step("step inside 4B")
			look(Vector3(4.4, _F() + 0.05, -7.2), Vector3(4.4, _F() + 1.6, -4.0)) # clear of the door's swing
			return
		return
	if cp in ["c4_home", "c4_wrong"]:
		for pair in [["keys_use", "keys"], ["coat_use", "coat"]]:
			if fresh(level.get(pair[0])) and use(level.get(pair[0]), pair[1], Vector3(4.4, _F(), -6.8)):
				return
		var lu = level.get("lamp_uses")
		if lu:
			for i in lu.size():
				if fresh(lu[i]) and use(lu[i], "lamp %d" % i):
					return
		if fresh(level.get("laptop_use")) and use(level.laptop_use, "laptop", Vector3(7.4, _F(), -1.5)):
			return
		if cp == "c4_wrong" and fresh(level.get("wardrobe_use")) and wait_for(2.0) and use(level.wardrobe_use, "wardrobe", Vector3(8.4, _F(), -6.4)):
			return
		if cp == "c4_wrong" or level.get("wave") != 2:
			return
		_wave2_details()
		return
	if cp == "c4_hunt":
		_hunt()


## Wave 2 (home.gd): one detail at a time changes while she is away and not looking, then she
## has to look at it from close for half a second. Walk away until it changes, then go and look.
func _wave2_details():
	var order: Array = level.DETAIL_ORDER
	var i: int = level._detail_i
	if i >= order.size():
		return
	var id: String = order[i]
	if id == "laptop":
		return # the laptop interactable is enabled by the level; used above
	var pts: Array = level._detail_pos(id)
	if pts.is_empty():
		return
	if not level._detail_changed.get(id, false):
		if _away_for != id:
			_away_for = id
			log_step("away from " + id + " so it can change")
			# The bedroom's far corner, facing the outside wall: > 3 m from every detail, none in view.
			look(Vector3(10.2, _F() + 0.05, -7.4), Vector3(11.5, _F() + 1.6, -7.4))
		return
	if _looked_at == id + str(i) and not wait_for(6.0):
		return
	_looked_at = id + str(i)
	var target: Vector3 = pts[0]
	var toward: Vector3 = ROOM_CENTRE.get(id, Vector3(3.2, 0.0, -2.4)) + Vector3(0, _F(), 0)
	var from := target + Vector3(toward.x - target.x, 0, toward.z - target.z).normalized() * (1.6 if id == "smoke" else 1.1)
	from.y = _F() + 0.05
	look(from, target)
	log_step("look at " + id)
	wait_t = 0.0


func wait_for(s: float) -> bool:
	return wait_t >= s


func _hunt():
	var p = level.player
	if catch_path:
		# Stand in the living room and wait for him.
		if _hidden_in == "" and wait_for(2.0):
			_hidden_in = "none"
			look(Vector3(3.0, _F() + 0.05, -1.0), Vector3(4.4, _F() + 1.6, -6.0))
			log_step("waiting in the open")
		return
	# Cover the cameras first when they are offered (each once).
	var cu = level.get("camera_uses")
	if cu:
		for i in cu.size():
			if fresh(cu[i]):
				use(cu[i], "cover camera %d" % i)
				return
	match exit:
		"door":
			var lu = level.get("lock_uses")
			if lu:
				for i in lu.size():
					if fresh(lu[i]):
						use(lu[i], "deadbolt %d" % i, Vector3(4.4, _F(), -7.0))
						return
			if level.door_4b.interact.enabled and not level.door_4b.is_open and wait_for(1.0):
				use(level.door_4b.interact, "front door", Vector3(4.4, _F(), -7.0))
		"window":
			if fresh(level.get("balcony_use")):
				use(level.balcony_use, "balcony door", Vector3(9.7, _F(), -1.2))
		"call":
			# After the call, hide under the bed and hold the breath while he is close.
			var hs = level.get("hide_spots")
			if _hidden_in == "" and hs and hs.has("bed") and hs.bed.use.enabled and wait_for(4.0):
				_hidden_in = "bed"
				use(hs.bed.use, "hide: bed", Vector3(8.0, _F(), -4.4))
			# Silence the phone when it rings (hold left click): it calls him straight to her.
			if level.get("ringing") != null:
				if level.ringing and not Input.is_action_pressed("phone_primary"):
					Input.action_press("phone_primary")
				elif not level.ringing and Input.is_action_pressed("phone_primary"):
					Input.action_release("phone_primary")
			if _hidden_in != "" and is_instance_valid(level.stalker) and level.stalker.visible:
				# Only while he stands listening beside her: held any longer, her breath runs out
				# (8 s) and the gasp gives her away.
				var close: bool = level.hunt_state == "listen" and level.stalker.global_position.distance_to(p.global_position) < 2.6
				if close and not p.holding_breath:
					Input.action_press("hold_breath")
				elif not close and p.holding_breath:
					Input.action_release("hold_breath")
