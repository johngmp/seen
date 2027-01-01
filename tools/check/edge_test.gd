extends Node
## Dev tool: state and edge cases outside the story beats.
##   test=continue  For every checkpoint: save it, open the main menu, press Continue, and check the
##                  chapter comes back at that checkpoint, playable, with her standing on a floor.
##   test=settings  Main menu > Settings: move every slider to both ends and flip every toggle; check
##                  Game.settings, the audio buses and a level's brightness follow; then the same
##                  panel from the pause menu during play.
##   test=pause     Pause and resume during the Chapter 2 chase, the Chapter 4 hunt (911 countdown)
##                  and an incoming phone message: nothing may move or count down while paused.
##   test=rollback  Evidence and story flags picked up after a checkpoint are dropped by "Restart from
##                  checkpoint" (pause menu), by the restart after being caught and by Continue; what
##                  was collected before the checkpoint stays.
##   test=hide      Chapter 4: right after the first catch (the struggle, then his 4.5 s recovery) she
##                  hides in the hall closet and presses E: she must come out at once.
##   test=assist    Chapter 1 corridor on 12: with 3 catches at the checkpoint and chase assist on he
##                  walks 8% slower; with the setting off, or fewer catches, at full speed.
##   test=shop      Chapter 2 shop: she steps out of the front door (he starts across the road), then
##                  goes back in: he must turn back to his lamp across the street and never reach
##                  the shop front.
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
var _hitch := false # slow frames (several physics steps each), as on a machine that hitches


func _ready() -> void:
	# This writes the save and the settings: put the player's own back afterwards.
	for f in [Game.SAVE_PATH, Game.SETTINGS_PATH, Game.SAVE_BACKUP]:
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
	if _hitch:
		OS.delay_msec(70)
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
		"rollback":
			await _test_rollback()
		"hide":
			await _test_hide()
		"assist":
			await _test_assist()
		"shop":
			await _test_shop()
		"ends":
			await _test_ends()
		"saves":
			await _test_saves()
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
		var t := (b as Button).text.strip_edges()
		if (t == text or t.begins_with(text + "   ·")) and (b as Button).is_visible_in_tree():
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
			Game.checkpoint = ""
			if ch == "street" and cp == "c2_bay":
				Game.flags["route"] = "main"
			if ch == "home" and cp == "c4_end":
				Game.flags["ending_saved"] = "window"
			# Evidence from before the checkpoint stays; a photo taken after it does not.
			Game.add_evidence("ticket_note")
			Game.reach_checkpoint(cp)
			Game.add_evidence("webcam_popup")
			Game.flags["qa_after_checkpoint"] = true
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
			if Game.has_evidence("webcam_popup") or Game.flags.has("qa_after_checkpoint"):
				fail("CONTINUE %s/%s: kept evidence/flags picked up after the checkpoint" % [ch, cp])
			if cp not in ["prologue", "c4_end"]:
				var y0 := p.global_position.y
				await sec(2.0)
				if is_instance_valid(p) and p.global_position.y < y0 - 1.5:
					fail("CONTINUE %s/%s: she is falling (y %.2f -> %.2f)" % [ch, cp, y0, p.global_position.y])
				if is_instance_valid(p) and not (p as CharacterBody3D).is_on_floor() and not p.frozen and not p.move_locked:
					fail("CONTINUE %s/%s: not on a floor at %s" % [ch, cp, p.global_position])


## Continue from the end of a chapter (quit during its end card): the end card plays and the next
## chapter starts, with the evidence kept.
func _test_ends() -> void:
	for pair in [["office", "c1_end", "street", "c2_start"], ["street", "c2_end", "subway", "c3_start"], ["subway", "c3_end", "home", "c4_start"]]:
		Game.new_game()
		Game.chapter = pair[0]
		Game.checkpoint = ""
		Game.add_evidence("ticket_note")
		Game.reach_checkpoint(pair[1])
		Game.save_game()
		Game.new_game()
		var menu := await _open_menu()
		var cont := _find_button(menu, "Continue")
		if cont == null:
			fail("END %s: no Continue button" % pair[1])
			continue
		cont.pressed.emit()
		var ok := await until(func():
			var l := _level()
			return l != null and l.scene_file_path == Game.chapter_scene(pair[2]) and l.gameplay, 120.0)
		if not ok:
			fail("END %s: never reached %s (scene %s, checkpoint %s)" % [pair[1], pair[2], get_tree().current_scene.scene_file_path if get_tree().current_scene else "-", Game.checkpoint])
			continue
		say("END %s -> %s at %s, evidence %d, clock %s" % [pair[1], Game.chapter, Game.checkpoint, Game.evidence.size(), Game.clock_text()])
		if Game.checkpoint != pair[3]:
			fail("END %s: arrived at %s, not %s" % [pair[1], Game.checkpoint, pair[3]])
		if not Game.has_evidence("ticket_note"):
			fail("END %s: evidence lost between chapters" % pair[1])
		var d: Dictionary = Game._read_save(Game.SAVE_PATH)
		if d.get("chapter") != pair[2]:
			fail("END %s: the save still says %s" % [pair[1], d.get("chapter")])


## The save file itself: a damaged save falls back to the backup, a finished game offers no
## Continue, New game replaces the save at once, and the catch count survives a quit.
func _test_saves() -> void:
	# Two saves in a row, then damage the newest: Continue should use the one before.
	Game.new_game()
	Game.chapter = "street"
	Game.checkpoint = ""
	Game.reach_checkpoint("c2_start")
	Game.chapter = "street"
	Game.reach_checkpoint("c2_choice")
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	f.store_string("{\"chapter\": \"str") # cut off mid-write
	f.close()
	if not Game.has_save():
		fail("SAVES: a damaged save with a good backup says there is no save")
	if not Game.load_game():
		fail("SAVES: could not load from the backup")
	else:
		say("SAVES damaged save -> backup: %s/%s" % [Game.chapter, Game.checkpoint])
		if Game.chapter != "street" or Game.checkpoint != "c2_start":
			fail("SAVES: backup gave %s/%s, expected street/c2_start" % [Game.chapter, Game.checkpoint])
	# Both damaged: no Continue, and the menu still opens.
	for p in [Game.SAVE_PATH, Game.SAVE_BACKUP]:
		var g := FileAccess.open(p, FileAccess.WRITE)
		g.store_string("not json")
		g.close()
	var menu := await _open_menu()
	if _find_button(menu, "Continue") != null:
		fail("SAVES: Continue offered for an unreadable save")
	# A finished game: no Continue.
	Game.new_game()
	Game.chapter = "home"
	Game.checkpoint = "c4_end"
	Game.flags["completed"] = true
	Game.save_game()
	menu = await _open_menu()
	if _find_button(menu, "Continue") != null:
		fail("SAVES: Continue offered after the game was finished (it would replay the ending)")
	# A game in progress: Continue names the chapter.
	Game.new_game()
	Game.chapter = "subway"
	Game.checkpoint = ""
	Game.reach_checkpoint("c3_train")
	Game.catches_here = 2
	Game.save_game()
	menu = await _open_menu()
	var c := _find_button(menu, "Continue")
	say("SAVES continue button: %s" % (c.text if c else "none"))
	if c == null or not "Last Train" in c.text:
		fail("SAVES: Continue doesn't say where it picks up")
	Game.catches_here = 0
	Game.load_game()
	if Game.catches_here != 2:
		fail("SAVES: catches not kept across a quit (%d)" % Game.catches_here)
	# Chapter select with a game in progress asks first.
	menu._start_chapter("street")
	await frames(3)
	if _find_button(menu, "Start the chapter") == null:
		fail("SAVES: chapter select replaced a game in progress without asking")
	# New game replaces the save straight away.
	menu._new_game()
	await frames(2)
	var d: Dictionary = Game._read_save(Game.SAVE_PATH)
	say("SAVES after New game: %s/%s" % [d.get("chapter"), d.get("checkpoint")])
	if d.get("checkpoint") != "prologue":
		fail("SAVES: New game left the old save in place until the prologue ended")
	await sec(3.0)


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


func _paused_for(s: float, loop_player = null) -> void:
	Hud.toggle_pause()
	await frames(2)
	if not get_tree().paused:
		fail("PAUSE: toggle_pause did not pause")
	if is_instance_valid(loop_player) and not loop_player.stream_paused:
		fail("PAUSE: the chase music kept playing in the pause menu")
	await sec(s)
	Hud.toggle_pause()
	await frames(2)
	if is_instance_valid(loop_player):
		say("pause: chase music held %s, playing again %s" % [true, not loop_player.stream_paused and loop_player.playing])
		if loop_player.stream_paused:
			fail("PAUSE: the chase music stayed paused after resuming")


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
		var chase_loop = Audio._loops.get("chase")
		await _paused_for(3.0, chase_loop)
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


# ---------------------------------------------------------------- rollback to the checkpoint

## Restart from the pause menu: press its button, wait for the chapter to come back playable.
func _pause_menu_restart(ch: String) -> Node:
	var old := _level()
	Hud.toggle_pause()
	await frames(3)
	var b := _find_button(Hud.pause_menu, "Restart from checkpoint")
	if b == null:
		fail("ROLLBACK: no Restart from checkpoint button in the pause menu")
		Hud.toggle_pause()
		return null
	b.pressed.emit()
	await frames(3)
	# The menu now asks first; answer the confirm page.
	var yes := _find_button(Hud.pause_menu, "Restart")
	if yes == null:
		fail("ROLLBACK: the restart confirm page has no Restart button")
		return null
	yes.pressed.emit()
	await until(func(): return _level() != null and _level() != old and _level().gameplay and _level().scene_file_path == Game.chapter_scene(ch), 60.0)
	return _level() if _level() != old else null


func _check_rolled_back(how: String, keep: Array, gone: Array, flags_gone: Array) -> void:
	for e in keep:
		if not Game.has_evidence(e):
			fail("ROLLBACK (%s): lost %s, collected before the checkpoint" % [how, e])
	for e in gone:
		if Game.has_evidence(e):
			fail("ROLLBACK (%s): kept %s, photographed after the checkpoint" % [how, e])
	for f in flags_gone:
		if Game.flags.has(f):
			fail("ROLLBACK (%s): kept flag %s, set after the checkpoint" % [how, f])
	var data = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
	if typeof(data) == TYPE_DICTIONARY:
		for e in gone:
			if (data.get("evidence", {}) as Dictionary).has(e):
				fail("ROLLBACK (%s): the save file still holds %s" % [how, e])
	say("rollback (%s): evidence %s, flags %s" % [how, Game.evidence.keys(), Game.flags.keys()])


func _test_rollback() -> void:
	# Reach c2_bay on the main route with one piece of evidence already collected.
	get_tree().paused = false
	Game.new_game()
	Game.chapter = "street"
	Game.checkpoint = ""
	Game.flags["route"] = "main"
	Game.add_evidence("ticket_note")
	Game.reach_checkpoint("c2_bay")
	get_tree().change_scene_to_file(Game.chapter_scene("street"))
	await until(func(): return _level() != null and _level().gameplay, 60.0)
	if _level() == null:
		fail("ROLLBACK: street c2_bay did not load")
		return
	# 1. Pause menu > Restart from checkpoint. With slow frames: the old level's beats must not
	# carry on to the next checkpoint while the scene changes (they used to, now and then).
	Game.add_evidence("spoofed_text")
	Game.flags["photo_from_behind"] = true
	var catches := Game.catches_here
	_hitch = true
	var l := await _pause_menu_restart("street")
	_hitch = false
	if l == null:
		fail("ROLLBACK: the pause-menu restart did not bring the chapter back")
		return
	_check_rolled_back("pause menu", ["ticket_note"], ["spoofed_text"], ["photo_from_behind"])
	if Game.flags.get("route", "") != "main":
		fail("ROLLBACK (pause menu): lost the route chosen before the checkpoint")
	if Game.catches_here != catches:
		fail("ROLLBACK (pause menu): a restart from the menu counted as a catch (%d -> %d)" % [catches, Game.catches_here])
	if Game.checkpoint != "c2_bay":
		fail("ROLLBACK (pause menu): came back at %s, not c2_bay" % Game.checkpoint)
	# 2. Caught: the hard cut and the restart.
	Game.add_evidence("spoofed_text")
	Game.flags["photo_from_behind"] = true
	_hitch = true
	l.caught()
	await until(func(): return _level() != null and _level() != l and _level().gameplay, 60.0)
	_hitch = false
	if _level() == null or _level() == l:
		fail("ROLLBACK: being caught did not restart the chapter")
		return
	_check_rolled_back("caught", ["ticket_note"], ["spoofed_text"], ["photo_from_behind"])
	if Game.catches_here != catches + 1:
		fail("ROLLBACK (caught): catches at this checkpoint %d, expected %d" % [Game.catches_here, catches + 1])
	# 3. Quit to the menu and Continue.
	Game.add_evidence("spoofed_text")
	Game.flags["photo_from_behind"] = true
	var menu := await _open_menu()
	var cont := _find_button(menu, "Continue")
	if cont == null:
		fail("ROLLBACK: no Continue button")
		return
	cont.pressed.emit()
	await until(func(): return _level() != null and _level().scene_file_path == Game.chapter_scene("street") and _level().gameplay, 60.0)
	_check_rolled_back("continue", ["ticket_note"], ["spoofed_text"], ["photo_from_behind"])
	# 4. A new checkpoint keeps what was collected before it (the record is taken there).
	Game.add_evidence("spoofed_text")
	Game.reach_checkpoint("c2_end")
	Game.add_evidence("lanyard")
	Game.rollback_to_checkpoint()
	_check_rolled_back("after a new checkpoint", ["ticket_note", "spoofed_text"], ["lanyard"], [])
	# 5. A save from before this change (no checkpoint record) keeps its evidence on Continue.
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"chapter": "street", "checkpoint": "c2_bay", "evidence": {"ticket_note": true, "lanyard": true}, "flags": {"route": "main"}, "clock": 1373.0}))
	f.close()
	Game.load_game()
	if not (Game.has_evidence("ticket_note") and Game.has_evidence("lanyard")):
		fail("ROLLBACK: an older save lost its evidence on load (%s)" % [Game.evidence.keys()])
	else:
		say("older save: evidence kept %s" % [Game.evidence.keys()])


# ---------------------------------------------------------------- hiding after a catch

func _test_hide() -> void:
	Game.settings.struggle_hold = false
	var l := await _load("home", "c4_hunt")
	if l == null:
		fail("HIDE: home c4_hunt did not load")
		return
	var p: Player = l.player
	# No thunder for the test: a lightning hold that was under way when he caught her would hand
	# him back the chase in the middle of the reveal (a second catch, and a restart).
	await until(func(): return is_instance_valid(l) and l.hunting and l.hunt_state not in ["", "intro"], 40.0)
	if is_instance_valid(l):
		# Hold his AI still while the scene is set up (he would find her and catch her himself).
		l.hunt_state = "off"
		l.stalker.stop()
		for i in l.covered.size(): # (a camera that saw her would send him after her)
			l.covered[i] = true
		l._thunder_t = 1.0e6
		l._stalk_d = INF
	await sec(1.5)
	if not is_instance_valid(l) or _level() != l:
		fail("HIDE: the level restarted before the test could start")
		return
	# He catches her in the living room (out of the hall): the reveal and the struggle.
	l.stalker.show_at(Vector3(5.0, l.F, -4.7), Vector3(5.0, l.F, -3.7), "Idle")
	p.place(Vector3(5.0, l.F + 0.05, -3.7), 180.0)
	l._on_caught()
	if not await until(func(): return is_instance_valid(p) and p._struggling, 15.0):
		fail("HIDE: the first catch did not start a struggle")
		return
	await sec(0.3)
	p._struggle_progress = 1.0
	p._end_struggle()
	await sec(0.3)
	var after := t
	say("struggle won; hunt_state %s" % l.hunt_state)
	if l.hunt_state != "script":
		say("(note: hunt_state is not 'script' after the struggle: the window this test covers has changed)")
	# Into the hall closet, then E.
	if _level() != l:
		fail("HIDE: the level restarted after the struggle (caught again?)")
		return
	l._enter_hide("hall_closet")
	if not await until(func(): return is_instance_valid(l) and l.hidden_in == "hall_closet" and p.hidden and not p.frozen, 3.0):
		fail("HIDE: could not get into the hall closet after the catch (hidden_in '%s')" % l.hidden_in)
		return
	await sec(0.3)
	var state: String = l.hunt_state
	Input.action_press("interact")
	await frames(3)
	Input.action_release("interact")
	var out := await until(func(): return is_instance_valid(l) and l.hidden_in == "" and not p.hidden, 1.0)
	say("pressed E %.1f s after the struggle (hunt_state %s): %s" % [t - after, state, "out" if out else "still hidden"])
	if not out:
		fail("HIDE: E did not leave the hall closet %.1f s after the catch (hunt_state %s)" % [t - after, state])
		return
	# And she can walk away: not stuck on the open closet door.
	var p0 := p.global_position
	p.yaw = PI # facing +Z: up the hall toward the bathroom and the living room
	Input.action_press("move_forward")
	await sec(1.0)
	Input.action_release("move_forward")
	var moved := Vector2(p.global_position.x - p0.x, p.global_position.z - p0.z).length()
	say("walked %.2f m up the hall after leaving the closet" % moved)
	if moved < 0.5:
		fail("HIDE: after leaving the hall closet she could not walk up the hall (moved %.2f m from %s)" % [moved, p0])


# ---------------------------------------------------------------- chase assist in Chapter 1

## The corridor on 12 with the given catches and setting: his walking speed toward the doors.
func _corridor_speed(catches: int, assist: bool) -> float:
	get_tree().paused = false
	Game.new_game()
	Game.chapter = "office"
	Game.checkpoint = "c1_getout"
	Game.settings.chase_assist = assist
	get_tree().change_scene_to_file(Game.chapter_scene("office"))
	await until(func(): return _level() != null and _level().scene_file_path == Game.chapter_scene("office") and _level().gameplay, 60.0)
	var l := _level()
	if l == null:
		fail("ASSIST: office c1_getout did not load")
		return -1.0
	Game.catches_here = catches
	l.player.place(Vector3(1.5, 0.05, 19.5), 90.0)
	await sec(1.0)
	l.interact.call.use(l.player)
	if not await until(func(): return l.cars["14"].button.enabled, 30.0):
		fail("ASSIST: the lift never came")
		return -1.0
	l.cars["14"].button.use(l.player)
	await sec(1.0)
	l.player.place(Vector3(-1.0, 0.05, 19.1), 90.0)
	if not await until(func(): return l.cars["12"].button.enabled, 40.0):
		fail("ASSIST: the doors never opened on 12")
		return -1.0
	# Don't close the doors: he starts walking after 3 s.
	if not await until(func(): return l.stalker.mode == Stalker.Mode.WALK, 10.0):
		fail("ASSIST: he never started down the corridor")
		return -1.0
	await sec(1.5) # up to speed
	var x0: float = l.stalker.global_position.x
	var t0 := t
	await sec(2.0)
	var v: float = absf(l.stalker.global_position.x - x0) / (t - t0)
	say("corridor: catches %d, assist %s -> walk_speed %.3f, measured %.3f m/s" % [catches, assist, l.stalker.walk_speed, v])
	return l.stalker.walk_speed


func _test_assist() -> void:
	var was: bool = Game.settings.chase_assist
	var full := await _corridor_speed(0, true)
	var assisted := await _corridor_speed(3, true)
	var off := await _corridor_speed(3, false)
	Game.settings.chase_assist = was
	if full < 0.0 or assisted < 0.0 or off < 0.0:
		return
	if absf(assisted - full * 0.92) > 0.01:
		fail("ASSIST: with 3 catches and chase assist on he walks at %.3f, expected %.3f" % [assisted, full * 0.92])
	if absf(off - full) > 0.01:
		fail("ASSIST: with chase assist off he walks at %.3f, expected full speed %.3f" % [off, full])


# ---------------------------------------------------------------- the shop in Chapter 2

func _test_shop() -> void:
	var l := await _load("street", "c2_choice")
	if l == null:
		fail("SHOP: street c2_choice did not load")
		return
	var p: Player = l.player
	# On past the alley: the main route, into the shop, up to the counter.
	p.place(Vector3(l.ALLEY_X1 + 8.0, 0.05, 2.0), -90.0)
	await sec(0.5)
	p.place(Vector3(l.STORE_DOOR_X, 0.05, -2.0), 180.0)
	await until(func(): return l._in_store, 10.0)
	p.place(Vector3(122.5, 0.05, -1.6), 180.0)
	if not await until(func(): return l.stalker.visible and l.stalker.global_position.distance_to(l.ACROSS) < 0.5, 15.0):
		fail("SHOP: he never appeared across the road")
		return
	var lamp: Vector3 = l.stalker.global_position
	if not await until(func(): return not l.stock_door.locked, 90.0):
		fail("SHOP: the clerk never sent her to the back door")
		return
	await sec(0.5)
	# Out of the front door: he starts across the road toward her.
	p.place(Vector3(l.STORE_DOOR_X, 0.05, 3.0), 0.0)
	await sec(1.5)
	var crossing: bool = l.stalker.mode in [Stalker.Mode.WALK, Stalker.Mode.APPROACH]
	say("out of the front door: he is %s at %s" % [Stalker.Mode.keys()[l.stalker.mode], l.stalker.global_position.snapped(Vector3(0.1, 0.1, 0.1))])
	if not crossing:
		fail("SHOP: stepping out of the front door did not bring him across the road")
	# Back inside.
	var old := l
	p.place(Vector3(122.5, 0.05, -1.6), 180.0)
	var nearest := INF
	var end := t + 14.0
	while t < end:
		if _level() != old or not is_instance_valid(old):
			fail("SHOP: she was caught inside the shop (the level restarted)")
			return
		nearest = minf(nearest, old.stalker.global_position.z)
		if p.global_position.z > -0.6:
			fail("SHOP: she did not stay inside (at %s)" % p.global_position)
			return
		if p._struggling:
			fail("SHOP: he came into the shop and grabbed her")
			return
		await frames(1)
	var s: Stalker = old.stalker
	var d := Vector2(s.global_position.x - lamp.x, s.global_position.z - lamp.z).length()
	say("back inside: he is %s at %s, %.1f m from his lamp, nearest z %.1f" % [Stalker.Mode.keys()[s.mode], s.global_position.snapped(Vector3(0.1, 0.1, 0.1)), d, nearest])
	if d > 1.5:
		fail("SHOP: he did not go back to his lamp across the road (%.1f m from it, mode %s)" % [d, Stalker.Mode.keys()[s.mode]])
	if nearest < l.ROAD_N:
		fail("SHOP: he came up onto the shop's pavement (z %.1f) after she went back in" % nearest)
	if not s.visible:
		fail("SHOP: he vanished instead of watching from across the road")
	# She can still leave by the back: the chase beat is untouched.
	p.place(Vector3(130.0, 0.05, -10.5), 0.0)
	await sec(0.5)
	p.place(Vector3(128.0, 0.05, -13.0), 0.0)
	await until(func(): return Game.checkpoint == "c2_bay", 10.0)
	await sec(0.5)
	p.place(Vector3(128.0, 0.05, -19.5), 0.0)
	if not await until(func(): return l._chasing, 25.0):
		fail("SHOP: the back-door chase did not start after the front-door detour")
	else:
		say("back door: the chase started")
