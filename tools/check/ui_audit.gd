extends Node
## Dev: screenshots of every menu page and HUD element, with the longest real texts, plus a
## layout check (anything off screen, clipped, or overlapping another HUD panel).
##   -- out=DIR tag=NAME texts=/path/ui_texts.json
var out := "/tmp"
var tag := "ui"
var a11y := false
var texts := {}

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		match kv[0]:
			"out": out = kv[1]
			"tag": tag = kv[1]
			"texts": texts = JSON.parse_string(FileAccess.get_file_as_string(kv[1]))
			"a11y": a11y = true
	var saved := Game.settings.duplicate(true)
	if a11y: # the largest prompt text, single presses and a moved key, to see them on screen
		Game.settings.hud_text_scale = 1.4
		Game.settings.toggle_holds = true
		Game.settings.phone_large = true
		Game.settings.key_binds = {"sprint": KEY_K}
		Game.apply_key_binds()
	Game.settings.show_fps = true
	Game.settings.chapters_reached = ["street", "subway", "home"]
	# --- first launch: content note, then brightness
	Game.settings.content_note_seen = false
	Game.settings.brightness_set = false
	var menu: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(menu)
	await _wait(2.5)
	await _shot("m01_content_note")
	(menu._note.find_children("*", "Button", true, false)[0] as Button).pressed.emit()
	await _wait(0.5)
	await _shot("m02_brightness")
	menu.queue_free()
	await _wait(0.3)
	Game.settings.content_note_seen = true
	Game.settings.brightness_set = true
	if not Game.has_save():
		Game.new_game()
		Game.save_game()
	menu = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(menu)
	await _wait(2.5)
	await _shot("m03_main")
	menu._show_page(menu._make_confirm_new())
	await _shot("m03b_confirm_new")
	menu._show_page(null)
	await _shot("m03c_back_focus")
	menu._show_page(menu._make_chapters())
	await _shot("m04_chapters")
	menu._show_page(menu._settings)
	await _shot("m05_settings")
	var sc0: ScrollContainer = menu._settings.find_children("*", "ScrollContainer", true, false)[0]
	sc0.scroll_vertical = 330
	await _shot("m05b_settings_keys")
	var sc: ScrollContainer = menu._settings.find_children("*", "ScrollContainer", true, false)[0]
	sc.scroll_vertical = 100000
	await _shot("m06_settings_end")
	menu._show_page(menu._page("Controls", HelpText.controls(), 1150.0))
	await _shot("m07_controls")
	menu._show_page(menu._make_support())
	await _shot("m08_support")
	menu._show_page(menu._make_credits())
	await _shot("m09_credits")
	menu._show_page(menu._page("Content note", HelpText.CONTENT_NOTE))
	await _shot("m10_content_page")
	menu.queue_free()
	await _wait(0.3)
	# --- gameplay HUD in the office
	Game.chapter = "home"
	Game.checkpoint = "c4_hunt"
	var lv: Node = load("res://scenes/home.tscn").instantiate()
	get_tree().root.add_child(lv)
	get_tree().current_scene = lv
	await _wait(6.0)
	Hud.fade_in(0.01)
	Hud._apply_text_scale()
	Hud.title_label.modulate.a = 0.0
	Hud.subtitle_card.modulate.a = 0.0
	Game.settings.subtitle_scale = 1.55
	var obj := []
	for t in texts.get("objs", []):
		obj.append([t, obj.size() == 0])
	Hud.set_objectives(obj)
	Hud.set_step(texts.get("steps", ["Step"])[0])
	Hud.set_prompt("Hold {interact}   " + texts.get("prompts", ["Use"])[0], 0.5, true)
	Hud.hint(texts.get("hints", ["hint"])[0].replace("\\\"", "\""), 30.0)
	Hud.toast("Evidence saved: %s  (%d / %d)" % [Game.EVIDENCE_NAMES.values()[0], 3, Game.EVIDENCE_TOTAL], 30.0)
	Hud.notify("Unknown", "Remote support session active. Somebody is connected to your laptop.")
	Hud.subtitle("I don't know who you are, but I know you've been following me since I left the office tonight.", 30.0, "Nora")
	Hud.caption("footsteps on the stairs, getting closer", 30.0)
	await _wait(1.0)
	await _shot("g01_hud_all")
	Game.using_pad = true
	Hud.set_prompt("Hold {interact}   Look through the peephole", 0.3, true)
	Hud.hint("Hold {hold_breath} to hold your breath.   {Interact} to come out.", 30.0)
	await _wait(0.3)
	await _shot("g02_hud_pad")
	Game.using_pad = false
	Hud.show_struggle(true, lv.player._struggle_keys() if lv.get("player") else "Mash  A  /  D", 0.4)
	await _shot("g03_struggle")
	Hud.show_struggle(false)
	var cards: Array = texts.get("cards", [["Chapter 4", "Home"]])
	Hud.title_label.text = "Chapter 4"
	Hud.subtitle_card.text = cards[0][1]
	Hud.title_label.modulate.a = 1.0
	Hud.subtitle_card.modulate.a = 1.0
	await _shot("g04_title_card")
	Hud.title_label.modulate.a = 0.0
	Hud.subtitle_card.modulate.a = 0.0
	for id in Game.EVIDENCE_NAMES:
		Game.evidence[id] = true
	Hud.toggle_pause()
	await _shot("g05_pause")
	Hud.pause_menu._confirm("Quit to the main menu?", "Continue picks up from the last checkpoint. Anything since then is lost.", "Quit", func(): pass)
	await _shot("g05b_pause_confirm")
	Hud.pause_menu._close_settings()
	Hud.pause_menu._open_settings()
	await _shot("g06_pause_settings")
	Hud.pause_menu._close_settings()
	Hud.pause_menu._open_controls()
	await _shot("g07_pause_controls")
	Hud.toggle_pause()
	# A controller dropping out mid-game should pause it.
	Game.using_pad = true
	Hud._on_joy_connection(0, false)
	await _wait(0.3)
	print("UIPAD disconnect paused=%s menu=%s" % [get_tree().paused, Hud.pause_menu.visible])
	await _shot("g07b_pad_disconnect")
	if get_tree().paused:
		Hud.toggle_pause()
	Game.using_pad = false
	var pl = lv.get("player")
	if pl and pl.phone:
		pl.phone.raise()
		await _wait(1.0)
		await _shot("g08_phone")
		pl.phone.handle_action("phone_camera")
		await _wait(1.0)
		await _shot("g09_phone_camera")
	Game.settings = saved
	Game.apply_key_binds()
	Game.save_settings() # hints seen during the run saved the test settings: put the real ones back
	get_tree().quit()


func _wait(t: float) -> void:
	await get_tree().create_timer(t, true, false, true).timeout


func _shot(n: String) -> void:
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, n])
	_layout(n)


func _layout(n: String) -> void:
	var vr := get_viewport().get_visible_rect()
	var f := get_viewport().gui_get_focus_owner()
	print("UIFOCUS %s %s %s" % [tag, n, (f.get("text") if f and f.get("text") != null else (f.get_class() if f else "NONE"))])
	var panels := []
	for c in get_tree().root.find_children("*", "Control", true, false):
		var ctl := c as Control
		if ctl.get_viewport() != get_tree().root or not ctl.is_visible_in_tree() or ctl.get_global_rect().size.x <= 1.0:
			continue
		var a := ctl.modulate.a
		var p := ctl.get_parent()
		while p:
			if p is CanvasItem:
				a *= (p as CanvasItem).modulate.a
			p = p.get_parent()
		if a < 0.05:
			continue
		var r := ctl.get_global_rect()
		var txt := ""
		if ctl is Label: txt = (ctl as Label).text
		elif ctl is Button: txt = (ctl as Button).text
		elif ctl is RichTextLabel: txt = (ctl as RichTextLabel).get_parsed_text()
		if txt.strip_edges() == "" and not (ctl is PanelContainer):
			continue
		if ctl.get_parent() is ScrollContainer or _in_scroll(ctl):
			continue
		var clip := r.intersection(vr)
		if clip.get_area() < r.get_area() * 0.98:
			print("UI %s %s OFFSCREEN %s %s \"%s\"" % [tag, n, ctl.get_class(), r, txt.left(50)])
		if ctl is PanelContainer or (ctl is Label and ctl.get_parent() is Control and not (ctl.get_parent() is Container)):
			panels.append([ctl, r, txt.left(40)])
	for i in panels.size():
		for j in range(i + 1, panels.size()):
			var A: Control = panels[i][0]
			var Bc: Control = panels[j][0]
			if A.is_ancestor_of(Bc) or Bc.is_ancestor_of(A):
				continue
			var ov: Rect2 = panels[i][1].intersection(panels[j][1])
			if ov.get_area() > 200.0:
				print("UI %s %s OVERLAP %s \"%s\" <> %s \"%s\" (%d px²)" % [tag, n, A.name, panels[i][2], Bc.name, panels[j][2], int(ov.get_area())])


func _in_scroll(n: Node) -> bool:
	var p := n.get_parent()
	while p:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false
