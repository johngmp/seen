extends Node3D
## Main menu: a rain-streaked office window at night with the city behind it.
## First launch shows the content note. Pages: Continue, New game, Settings, Support, Credits.

var _ui: Control
var _main: VBoxContainer
var _pages: Control
var _settings: Control
var _note: Control
var _opener: Control   # the main-menu button that opened the current page: focus goes back to it


func is_gameplay() -> bool:
	return false


func _ready() -> void:
	Hud.set_gameplay_hud(false)
	Hud.clear_tasks()
	Hud.reset_overlays()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_scene()
	_build_ui()
	Audio.stop_all_loops(0.5)
	Audio.loop("menu_rain", "rain_loop", -10.0, 2.0)
	Audio.loop("menu_drone", "drone_office", -16.0, 3.0, "Music")
	Hud.fade_in(2.0)
	if not Game.settings.content_note_seen:
		_show_content_note()
	else:
		_main.get_child(1).grab_focus.call_deferred()


func _build_scene() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.008, 0.009, 0.014)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.glow_enabled = true
	env.glow_intensity = 0.8
	env.glow_bloom = 0.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.09, 0.075, 0.07)
	env.fog_density = 0.006
	env.fog_aerial_perspective = 0.3
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var cam := Camera3D.new()
	cam.fov = 50.0
	cam.position = Vector3(0, 0, 0)
	add_child(cam)
	cam.make_current()
	var t := create_tween().set_loops()
	t.tween_property(cam, "rotation_degrees:y", 2.0, 14.0).set_trans(Tween.TRANS_SINE)
	t.tween_property(cam, "rotation_degrees:y", -2.0, 14.0).set_trans(Tween.TRANS_SINE)
	# Window and its frame
	B.glass(self, Vector3(6, 4, 0.02), Vector3(0.8, 0, -1.6), 0.0, B.shader_mat("res://shaders/rain_glass.gdshader", {"drop_scale": 9.0}), false)
	var frame := B.color(Color(0.04, 0.04, 0.045), 0.5, 0.6)
	B.box(self, Vector3(0.09, 4, 0.12), Vector3(-0.35, 0, -1.6), frame, false)
	B.box(self, Vector3(6, 0.09, 0.12), Vector3(0.8, -0.95, -1.6), frame, false)
	# City
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 26:
		var h := rng.randf_range(30, 140)
		var w := rng.randf_range(14, 34)
		var pos := Vector3(rng.randf_range(-160, 160), h * 0.5 - 70, -rng.randf_range(70, 320))
		var m := B.shader_mat("res://shaders/city_building.gdshader", {"seed": rng.randf() * 10.0, "lit_fraction": rng.randf_range(0.08, 0.3)})
		B.box(self, Vector3(w, h, rng.randf_range(14, 34)), pos, m, false)
	# The tower across the street, with one window lit on 14 and a figure... no: just the lit window.
	B.omni(self, Vector3(-1.5, -0.6, -0.6), Color(0.6, 0.7, 0.9), 0.25, 3.0)


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_ui)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Dark behind the menu and its pages (their text spans to about 0.8 of the width), clear to
	# the right where the city shows.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0.9), Color(0, 0, 0, 0.72), Color(0, 0, 0, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0.95, 0)
	var tr := TextureRect.new()
	tr.texture = gt
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	_ui.add_child(tr)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 150)
	margin.add_theme_constant_override("margin_top", 200)
	margin.add_theme_constant_override("margin_bottom", 100)
	_ui.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 140)
	margin.add_child(row)
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 6)
	row.add_child(_main)
	var title := UIStyle.label("SEEN", 120, "light", 0.95)
	title.add_theme_constant_override("line_spacing", 0)
	_main.add_child(title)
	var sum := Game.save_summary()
	if sum.size() > 0:
		# Say where it picks up. (A finished game has nothing to continue: New game or Chapters.)
		var cont := UIStyle.button("Continue" + ("   ·   " + sum[0] if sum[0] != "" else ""))
		cont.pressed.connect(_continue)
		_main.add_child(cont)
	var newg := UIStyle.button("New game")
	newg.pressed.connect(func(): _show_page(_make_confirm_new()) if Game.has_save() else _new_game())
	_main.add_child(newg)
	if Game.chapter_reached("street"):
		var chs := UIStyle.button("Chapters")
		chs.pressed.connect(func(): _show_page(_make_chapters()))
		_main.add_child(chs)
	var sett := UIStyle.button("Settings")
	sett.pressed.connect(func(): _show_page(_settings))
	_main.add_child(sett)
	var ctl := UIStyle.button("Controls")
	ctl.pressed.connect(func(): _show_page(_page("Controls", HelpText.controls(), 1150.0)))
	_main.add_child(ctl)
	var sup := UIStyle.button("Support")
	sup.pressed.connect(func(): _show_page(_make_support()))
	_main.add_child(sup)
	var note := UIStyle.button("Content note")
	note.pressed.connect(func(): _show_page(_page("Content note", HelpText.CONTENT_NOTE)))
	_main.add_child(note)
	var cred := UIStyle.button("Credits")
	cred.pressed.connect(func(): _show_page(_make_credits()))
	_main.add_child(cred)
	var quit := UIStyle.button("Quit")
	quit.pressed.connect(func(): get_tree().quit())
	_main.add_child(quit)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main.add_child(spacer)
	_main.add_child(UIStyle.label("Headphones recommended.  v" + str(ProjectSettings.get_setting("application/config/version")), 16, "regular", 0.35))

	_pages = Control.new()
	_pages.custom_minimum_size = Vector2(900, 700)
	row.add_child(_pages)
	_settings = preload("res://scripts/ui/settings_panel.gd").new()
	_settings.visible = false
	_settings.closed.connect(func(): _show_page(null))
	_pages.add_child(_settings)


func _show_page(p: Control) -> void:
	if p and _opener == null:
		var f := get_viewport().gui_get_focus_owner()
		_opener = f if f and _main.is_ancestor_of(f) else null
	for c in _pages.get_children():
		if c != _settings:
			c.queue_free()
		else:
			c.visible = false
	if p:
		if p != _settings:
			_pages.add_child(p)
		p.visible = true
		if p == _settings:
			_settings.focus_first.call_deferred()
	else:
		var back_to: Control = _opener if is_instance_valid(_opener) and _opener.visible else _main.get_child(1)
		_opener = null
		back_to.grab_focus.call_deferred()


## Esc / B: back out of a page.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _main.visible and _page_open():
		_show_page(null)
		get_viewport().set_input_as_handled()


func _page_open() -> bool:
	for c in _pages.get_children():
		if c.visible and not c.is_queued_for_deletion():
			return true
	return false


func _make_confirm_new() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	v.add_child(UIStyle.label("New game", 40, "light", 1.0))
	var body := UIStyle.label("Start again from the beginning? This replaces your saved progress. Chapters you have reached stay open in Chapters.", 22, "regular", 0.82)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(760, 0)
	v.add_child(body)
	var yes := UIStyle.button("Start a new game", 28)
	yes.pressed.connect(_new_game)
	v.add_child(yes)
	var back := UIStyle.button("Back", 26)
	back.pressed.connect(func(): _show_page(null))
	v.add_child(back)
	back.grab_focus.call_deferred()
	return v


func _page(title: String, body: String, width := 900.0) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	v.add_child(UIStyle.label(title, 40, "light", 1.0))
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.custom_minimum_size = Vector2(width, 0)
	rt.add_theme_font_override("normal_font", Hud.font_regular)
	rt.add_theme_font_override("bold_font", Hud.font_bold)
	rt.add_theme_font_size_override("normal_font_size", 22)
	rt.add_theme_font_size_override("bold_font_size", 22)
	rt.add_theme_color_override("default_color", Color(1, 1, 1, 0.82))
	rt.add_theme_constant_override("table_h_separation", 22)
	rt.add_theme_constant_override("table_v_separation", 4)
	rt.text = body
	v.add_child(ScrollPage.new(rt, 640.0)) # long pages (Controls, Credits) scroll
	var back := UIStyle.button("Back", 26)
	back.pressed.connect(func(): _show_page(null))
	v.add_child(back)
	back.grab_focus.call_deferred()
	return v


## Replay any chapter already reached (remembered across new games).
func _make_chapters() -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.add_child(UIStyle.label("Chapters", 40, "light", 1.0))
	var first: Button = null
	for c in Game.CHAPTERS:
		var open := Game.chapter_reached(c[0])
		var b := UIStyle.button("%s   ·   %s" % [c[2], c[3]] if open else "%s   ·   ———" % c[2], 28)
		b.disabled = not open
		if not open:
			b.modulate.a = 0.35
			b.focus_mode = Control.FOCUS_NONE   # nothing to do there: the controller skips it
		var ch: String = c[0]
		b.pressed.connect(func(): _start_chapter(ch))
		v.add_child(b)
		if open and first == null:
			first = b
	var note := UIStyle.label("Starting a chapter replaces your current save. Evidence starts empty.", 18, "regular", 0.5)
	v.add_child(note)
	var back := UIStyle.button("Back", 26)
	back.pressed.connect(func(): _show_page(null))
	v.add_child(back)
	(first if first else back).grab_focus.call_deferred()
	return v


func _start_chapter(ch: String, confirmed := false) -> void:
	var sum := Game.save_summary()
	if not confirmed and sum.size() > 0:
		# There's a game in progress: ask first, as New game does.
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 18)
		var title := ""
		for c in Game.CHAPTERS:
			if c[0] == ch:
				title = "%s · %s" % [c[2], c[3]]
		v.add_child(UIStyle.label(title, 40, "light", 1.0))
		var body := UIStyle.label("Start this chapter? It replaces your saved game (%s), and evidence starts empty." % sum[0], 22, "regular", 0.82)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(760, 0)
		v.add_child(body)
		var yes := UIStyle.button("Start the chapter", 28)
		yes.pressed.connect(func(): _start_chapter(ch, true))
		v.add_child(yes)
		var back := UIStyle.button("Back", 26)
		back.pressed.connect(func(): _show_page(_make_chapters()))
		v.add_child(back)
		_show_page(v)
		back.grab_focus.call_deferred()
		return
	Audio.stop_all_loops(1.0)
	Game.start_chapter(ch)


func _make_support() -> Control:
	return _page("Support", """SEEN is fiction, but stalking is not. If someone is following, watching or contacting you when you don't want them to, [b]you are not overreacting[/b], and it is not your fault.

[b]United States[/b] · National Domestic Violence Hotline: 1-800-799-7233 (text START to 88788) · thehotline.org
[b]United States[/b] · Stalking Prevention, Awareness and Resource Center: stalkingawareness.org
[b]United Kingdom[/b] · National Stalking Helpline: 0808 802 0300 · suzylamplugh.org
[b]Canada[/b] · Find local support at sheltersafe.ca
[b]Australia[/b] · 1800RESPECT: 1800 737 732
[b]Anywhere[/b] · If you are in danger right now, call your local emergency number.

[b]If you think your phone or computer is being monitored:[/b] stalkerware can alert the person who installed it when it is removed. Talk to an advocate first, use a device they can't reach (a friend's or a library computer), and keep a record of what happens: dates, times, screenshots and messages.""")


func _make_credits() -> Control:
	return _page("Credits", """[b]SEEN[/b] · a short psychological horror game made with Godot Engine (MIT license).

[b]3D models, textures and skies[/b] · Poly Haven and ambientCG (CC0)
[b]People[/b] · made with MakeHuman and its CC0 assets
[b]Animation[/b] · Universal Animation Library by Quaternius (CC0)
[b]Sound effects[/b] · OpenGameArt contributors, including OwlishMedia, rubberduck, Kenney, IgnasD, qubodup and LEGIT Audio (CC0); other sounds synthesized for this game
[b]Fonts[/b] · Inter by Rasmus Andersson, Caveat by Impallari Type (SIL Open Font License)

The full list of assets and their sources is in CREDITS.md, in the game's source repository.""")


func _show_content_note() -> void:
	_main.visible = false
	_note = Control.new()
	_note.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(_note)
	_note.add_child(UIStyle.backdrop(0.92))
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_note.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 26)
	v.custom_minimum_size = Vector2(900, 0)
	c.add_child(v)
	v.add_child(UIStyle.label("CONTENT NOTE", 18, "bold", 0.55))
	var body := UIStyle.label(HelpText.CONTENT_NOTE, 26, "regular", 0.9)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(900, 0)
	v.add_child(body)
	var ok := UIStyle.button("Continue", 28)
	ok.pressed.connect(func():
		Game.set_setting("content_note_seen", true)
		_note.queue_free()
		if not Game.settings.get("brightness_set", false):
			_show_brightness()
			return
		_main.visible = true
		_main.get_child(1).grab_focus())
	v.add_child(ok)
	ok.grab_focus.call_deferred()


## First-launch brightness check: SEEN is a dark game, and a too-dark screen hides the
## very things the player is meant to half-see.
func _show_brightness() -> void:
	_main.visible = false
	var page := Control.new()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.add_child(page)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(bg)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(c)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 30)
	v.custom_minimum_size = Vector2(900, 0)
	c.add_child(v)
	v.add_child(UIStyle.label("BRIGHTNESS", 18, "bold", 0.55))
	var body := UIStyle.label("Adjust until the left figure is barely visible and the right one is clear. Play in a dark room if you can.", 24, "regular", 0.85)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(900, 0)
	v.add_child(body)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 80)
	v.add_child(row)
	var figs: Array[ColorRect] = []
	var bases := [0.018, 0.045, 0.11]
	for b in bases:
		var f := ColorRect.new()
		f.custom_minimum_size = Vector2(120, 220)
		row.add_child(f)
		figs.append(f)
	var s := HSlider.new()
	s.min_value = 0.6
	s.max_value = 1.6
	s.step = 0.05
	s.value = float(Game.settings.get("brightness", 1.0))
	s.custom_minimum_size = Vector2(600, 32)
	s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var refresh := func(val: float):
		for i in figs.size():
			var g: float = clamp(bases[i] * pow(val, 2.2) * 1.0, 0.0, 1.0)
			figs[i].color = Color(g, g, g * 1.05)
	refresh.call(s.value)
	s.value_changed.connect(func(val): refresh.call(val))
	v.add_child(s)
	var ok := UIStyle.button("Done", 28)
	ok.pressed.connect(func():
		Game.set_setting("brightness", s.value)
		Game.set_setting("brightness_set", true)
		page.queue_free()
		_main.visible = true
		_main.get_child(1).grab_focus())
	v.add_child(ok)
	s.grab_focus.call_deferred()


func _new_game() -> void:
	Game.new_game()
	Game.save_game() # the old save is replaced now, not only at the end of the prologue
	Audio.stop_all_loops(1.5)
	Game.go_to(Game.chapter_scene("office"), 1.5)


func _continue() -> void:
	Audio.stop_all_loops(1.0)
	if not Game.continue_game():
		_show_page(_page("Continue", "Your saved game couldn't be read. Start a New game, or pick a chapter you've reached from Chapters."))
