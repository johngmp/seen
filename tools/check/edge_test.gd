extends Node
## Dev tool: state and edge cases outside the story beats.
##   test=continue  For every checkpoint: save it, open the main menu, press Continue, and check the
##                  chapter comes back at that checkpoint, playable, with her standing on a floor.
##   test=settings  Main menu > Settings: move every slider to both ends and flip every toggle; check
##                  Game.settings, the audio buses and a level's brightness follow; then the same
##                  panel from the pause menu during play.
##   test=pause     Pause and resume during the Chapter 2 chase, the Chapter 4 hunt (911 countdown)
##                  and an incoming phone message: nothing may move or count down while paused.
## Prints EDGE lines, then "EDGE DONE fails=<n>".
var args := {}
var t := 0.0
var fails: Array[String] = []

const CHECKPOINTS := {
	"office": ["prologue", "c1_start", "c1_tired", "c1_getout", "c1_lobby"],
	"street": ["c2_start", "c2_choice", "c2_bay"],
	"subway": ["c3_start", "c3_train", "c3_marlowe"],
	"home": ["c4_start", "c4_home", "c4_wrong", "c4_hunt", "c4_end"],
}


var _done := false
var _saved_files := {} # user:// path -> its contents before the test (null: it didn't exist)


func _ready() -> void:
	# This writes the save and the settings: put the player's own back afterwards.
	for f in [Game.SAVE_PATH, Game.SETTINGS_PATH]:
		_saved_files[f] = FileAccess.get_file_as_string(f) if FileAccess.file_exists(f) else null
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.settings.content_note_seen = true
	Game.settings.brightness_set = true
	Engine.time_scale = float(args.get("scale", "2"))
	_setup.call_deferred()


## Scene changes free the current scene: hand that role to a placeholder so this node survives.
func _setup() -> void:
	var holder := Node.new()
	holder.name = "Placeholder"
	get_tree().root.add_child(holder)
	get_tree().current_scene = holder
	_run()


func say(s: String) -> void:
	print("EDGE [%6.1fs] %s" % [t, s])


func fail(s: String) -> void:
	fails.append(s)
	say("FAIL " + s)


func _process(delta: float) -> void:
	t += delta
	if t > float(args.get("timeout", "1800")):
		fail("timeout")
		_finish()


func frames(n := 1) -> void:
	for i in n:
		await get_tree().process_frame


func sec(s: float) -> void:
	var end := t + s
	while t < end:
		await get_tree().process_frame


func until(cond: Callable, timeout := 30.0) -> bool:
	var end := t + timeout
	while t < end:
		if cond.call():
			return true
		await get_tree().process_frame
	return false


func _run() -> void:
	match args.get("test", "continue"):
		"continue":
			await _test_continue()
		"settings":
			await _test_settings()
		"pause":
			await _test_pause()
	_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	say("EDGE DONE fails=%d" % fails.size())
	for f in fails:
		print("  FAIL: " + f)
	get_tree().paused = false
	for f in _saved_files:
		if _saved_files[f] == null:
			DirAccess.remove_absolute(f)
		else:
			var fa := FileAccess.open(f, FileAccess.WRITE)
			fa.store_string(_saved_files[f])
	get_tree().quit(1 if fails.size() > 0 else 0)


func _find_button(root: Node, text: String) -> Button:
	for b in root.find_children("*", "Button", true, false):
		if (b as Button).text.strip_edges() == text and (b as Button).is_visible_in_tree():
			return b
	return null


func _level() -> Node:
	var s := get_tree().current_scene
	return s if s != null and s.has_method("is_gameplay") else null


func _open_menu() -> Node:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")
	await frames(3)
	await until(func(): return get_tree().current_scene != null and get_tree().current_scene.scene_file_path == "res://scenes/main.tscn", 10.0)
	await sec(1.0)
	return get_tree().current_scene


# ---------------------------------------------------------------- continue

func _test_continue() -> void:
	var only: String = args.get("only", "")
	for ch in CHECKPOINTS:
		if only != "" and ch != only:
			continue
		for cp in CHECKPOINTS[ch]:
			Game.new_game()
			Game.chapter = ch
			Game.checkpoint = cp
			if ch == "street" and cp == "c2_bay":
				Game.flags["route"] = "main"
			if ch == "home" and cp == "c4_end":
				Game.flags["ending_saved"] = "window"
			Game.add_evidence("ticket_note")
			Game.save_game()
			# Scramble the in-memory state: Continue must restore it from the file.
			Game.new_game()
			var menu := await _open_menu()
			var cont := _find_button(menu, "Continue")
			if cont == null:
				fail("CONTINUE %s/%s: no Continue button on the main menu" % [ch, cp])
				continue
			cont.pressed.emit()
			var ok := await until(func():
				var l := _level()
				return l != null and l.scene_file_path == Game.chapter_scene(ch) and (l.gameplay or cp in ["prologue", "c4_end"]), 60.0)
			var l := _level()
			if not ok:
				fail("CONTINUE %s/%s: the chapter did not become playable (scene %s, checkpoint %s)" % [ch, cp, get_tree().current_scene.scene_file_path if get_tree().current_scene else "-", Game.checkpoint])
				continue
			await sec(3.0)
			l = _level()
			if l == null:
				fail("CONTINUE %s/%s: the level went away within 3 s" % [ch, cp])
				continue
			var p: Node3D = l.player
			var msg := "CONTINUE %s/%s -> checkpoint %s, evidence %d, clock %s, at %s" % [ch, cp, Game.checkpoint, Game.evidence.size(), Game.clock_text(), p.global_position.snapped(Vector3(0.01, 0.01, 0.01))]
			say(msg)
			if Game.checkpoint != cp and ORDER_INDEX(ch, Game.checkpoint) < ORDER_INDEX(ch, cp):
				fail("CONTINUE %s/%s: came back at an earlier checkpoint %s" % [ch, cp, Game.checkpoint])
			if not Game.has_evidence("ticket_note"):
				fail("CONTINUE %s/%s: evidence not restored" % [ch, cp])
			if cp not in ["prologue", "c4_end"]:
				var y0 := p.global_position.y
				await sec(2.0)
				if is_instance_valid(p) and p.global_position.y < y0 - 1.5:
					fail("CONTINUE %s/%s: she is falling (y %.2f -> %.2f)" % [ch, cp, y0, p.global_position.y])
				if is_instance_valid(p) and not (p as CharacterBody3D).is_on_floor() and not p.frozen and not p.move_locked:
					fail("CONTINUE %s/%s: not on a floor at %s" % [ch, cp, p.global_position])


func ORDER_INDEX(ch: String, cp: String) -> int:
	return CHECKPOINTS[ch].find(cp)


# ---------------------------------------------------------------- settings

func _test_settings() -> void:
	var menu := await _open_menu()
	var sb := _find_button(menu, "Settings")
	if sb == null:
		fail("SETTINGS: no Settings button on the main menu")
		return
	sb.pressed.emit()
	await frames(3)
	await _exercise_panel(menu, "main menu")
	# In play, from the pause menu.
	Game.new_game()
	Game.chapter = "street"
	Game.checkpoint = "c2_start"
	get_tree().change_scene_to_file(Game.chapter_scene("street"))
	await until(func(): return _level() != null and _level().gameplay, 60.0)
	var l := _level()
	if l == null:
		fail("SETTINGS: street did not load")
		return
	Game.set_setting("brightness", 1.4)
	await frames(2)
	if absf(l.env.adjustment_brightness - 1.4) > 0.01:
		fail("SETTINGS: brightness 1.4 not applied to the level (env says %.2f)" % l.env.adjustment_brightness)
	else:
		say("brightness applied to the running level")
	Game.set_setting("brightness", 1.0)
	Hud.toggle_pause()
	await frames(3)
	var psb := _find_button(Hud.pause_menu, "Settings")
	if psb == null:
		fail("SETTINGS: no Settings button in the pause menu")
	else:
		psb.pressed.emit()
		await frames(3)
		await _exercise_panel(Hud.pause_menu, "pause menu")
		var fov := float(Game.settings.fov)
		if absf(l.player.cam.fov - fov) > 0.5:
			fail("SETTINGS: field of view %.0f not applied to her camera (%.0f)" % [fov, l.player.cam.fov])
		var back := _find_button(Hud.pause_menu, "Back")
		if back:
			back.pressed.emit()
	await frames(2)
	var resume := _find_button(Hud.pause_menu, "Resume")
	if resume:
		resume.pressed.emit()
	await frames(3)
	if get_tree().paused:
		fail("SETTINGS: Resume did not unpause")
	# Put the settings back the way a fresh install has them.
	for k in ["master_volume", "music_volume", "stinger_volume"]:
		Game.set_setting(k, 1.0)


func _exercise_panel(root: Node, where: String) -> void:
	var sliders := root.find_children("*", "HSlider", true, false).filter(func(s): return s.is_visible_in_tree())
	var toggles := root.find_children("*", "CheckButton", true, false).filter(func(s): return s.is_visible_in_tree())
	say("%s settings: %d sliders, %d toggles" % [where, sliders.size(), toggles.size()])
	if sliders.size() < 6 or toggles.size() < 7:
		fail("SETTINGS (%s): expected 6 sliders and 7 toggles" % where)
	var changed := []
	for s: HSlider in sliders:
		s.value = s.min_value
		await frames(1)
		var at_min: Dictionary = Game.settings.duplicate()
		s.value = s.max_value
		await frames(1)
		for k in Game.settings:
			if at_min.get(k) != Game.settings[k] and not changed.has(k):
				changed.append(k)
		s.value = (s.min_value + s.max_value) * 0.5
		await frames(1)
	say("%s: sliders changed %s" % [where, changed])
	for k in ["mouse_sensitivity", "fov", "master_volume", "music_volume", "stinger_volume", "brightness"]:
		if not changed.has(k):
			fail("SETTINGS (%s): slider for %s did not change Game.settings" % [where, k])
	# Volumes reach the buses.
	Game.set_setting("master_volume", 0.5)
	var db := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master"))
	if absf(db - linear_to_db(0.5)) > 0.1:
		fail("SETTINGS: master volume 0.5 gives %.1f dB on the bus" % db)
	for c: CheckButton in toggles:
		var was := c.button_pressed
		c.button_pressed = not was
		await frames(1)
		c.button_pressed = was
		await frames(1)
	say("%s: toggles flipped and restored; chase_assist=%s" % [where, Game.settings.chase_assist])
	var data = JSON.parse_string(FileAccess.get_file_as_string(Game.SETTINGS_PATH))
	if typeof(data) != TYPE_DICTIONARY or absf(float(data.get("master_volume", -1)) - 0.5) > 0.01:
		fail("SETTINGS: settings.json does not hold the new master volume")


# ---------------------------------------------------------------- pause

func _load(ch: String, cp: String, flags := {}) -> Node:
	get_tree().paused = false
	Game.new_game()
	Game.chapter = ch
	Game.checkpoint = cp
	for k in flags:
		Game.flags[k] = flags[k]
	get_tree().change_scene_to_file(Game.chapter_scene(ch))
	await until(func(): return _level() != null and _level().scene_file_path == Game.chapter_scene(ch) and _level().gameplay, 60.0)
	return _level()


func _paused_for(s: float) -> void:
	Hud.toggle_pause()
	await frames(2)
	if not get_tree().paused:
		fail("PAUSE: toggle_pause did not pause")
	await sec(s)
	Hud.toggle_pause()
	await frames(2)


func _test_pause() -> void:
	# 1. The Chapter 2 chase: neither of them moves while paused.
	var l := await _load("street", "c2_bay", {"route": "main"})
	if l == null:
		fail("PAUSE: street c2_bay did not load")
		return
	l.player.place(l.BACK_DOOR + Vector3(0, 0, -6.0), 180.0, 0.0)
	await until(func(): return l._chasing, 20.0)
	if not l._chasing:
		fail("PAUSE: the bay chase did not start")
	else:
		await sec(0.5)
		var sp: Vector3 = l.stalker.global_position
		var pp: Vector3 = l.player.global_position
		Input.action_press("move_forward")
		await _paused_for(3.0)
		Input.action_release("move_forward")
		var moved := 0.0
		# (He may move a frame or two after the resume; compare with a tolerance.)
		moved = sp.distance_to(l.stalker.global_position)
		say("chase: paused 3 s, he moved %.2f m, she moved %.2f m" % [moved, pp.distance_to(l.player.global_position)])
		if moved > 0.6:
			fail("PAUSE: he moved %.2f m during a 3 s pause in the chase" % moved)
	# 2. A phone message typed while paused must not arrive during the pause.
	var ph: Phone = l.player.phone
	ph.raise()
	ph.open_thread("jess")
	await sec(0.5)
	var n0: int = ph.threads["jess"].messages.size()
	ph.receive("jess", "QA: typing test", null, 1.0)
	await frames(2)
	Hud.toggle_pause()
	await sec(2.5)
	var n_paused: int = ph.threads["jess"].messages.size()
	Hud.toggle_pause()
	await sec(1.5)
	var n_after: int = ph.threads["jess"].messages.size()
	say("phone: messages %d -> %d while paused -> %d after" % [n0, n_paused, n_after])
	if n_paused != n0:
		fail("PAUSE: a phone message arrived while the game was paused")
	if n_after != n0 + 1:
		fail("PAUSE: the phone message never arrived after the pause")
	# 3. The Chapter 4 hunt: the 911 countdown and the hunt clock stop while paused.
	l = await _load("home", "c4_hunt")
	if l == null:
		fail("PAUSE: home c4_hunt did not load")
		return
	await until(func(): return l.hunt_state != "intro", 40.0)
	l._start_call()
	await until(func(): return l.call_left > 0.0, 40.0)
	await sec(1.0)
	var c0: float = l.call_left
	var h0: float = l.hunt_time
	Hud.toggle_pause()
	await sec(4.0)
	var c1: float = l.call_left
	var h1: float = l.hunt_time
	Hud.toggle_pause()
	say("hunt: paused 4 s: call_left %.2f -> %.2f, hunt_time %.2f -> %.2f" % [c0, c1, h0, h1])
	if c0 - c1 > 0.2 or h1 - h0 > 0.2:
		fail("PAUSE: the hunt kept counting while paused (911 %.1f s, hunt %.1f s)" % [c0 - c1, h1 - h0])
	await sec(2.0)
	if l.call_left >= c1:
		fail("PAUSE: the 911 countdown did not resume")
	# 4. The phone can't be raised while paused, and Tab during a scripted freeze does nothing bad.
	Hud.toggle_pause()
	var was: bool = l.player.phone.raised
	Input.action_press("phone")
	await frames(3)
	Input.action_release("phone")
	await frames(3)
	if l.player.phone.raised != was:
		fail("PAUSE: Tab toggled the phone behind the pause menu")
	Hud.toggle_pause()
	await frames(3)
