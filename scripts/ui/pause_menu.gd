extends Control
## Pause menu: resume, Nora's notes and evidence, settings, quit to the main menu.

var _main: VBoxContainer
var _settings: Control
var _evidence: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(UIStyle.backdrop(0.78))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 140)
	margin.add_theme_constant_override("margin_top", 140)
	add_child(margin)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 120)
	margin.add_child(h)
	_main = VBoxContainer.new()
	_main.add_theme_constant_override("separation", 12)
	h.add_child(_main)
	_main.add_child(UIStyle.label("Paused", 56, "light", 1.0))
	var resume := UIStyle.button("Resume")
	resume.pressed.connect(func(): Hud.toggle_pause())
	_main.add_child(resume)
	var settings := UIStyle.button("Settings")
	settings.pressed.connect(_open_settings)
	_main.add_child(settings)
	var controls := UIStyle.button("Controls")
	controls.pressed.connect(_open_controls)
	_main.add_child(controls)
	var restart := UIStyle.button("Restart from checkpoint")
	restart.pressed.connect(func():
		Hud.toggle_pause()
		Playtest.restarted("pause menu")
		Game.go_to(Game.chapter_scene(Game.chapter), 0.6))
	_main.add_child(restart)
	var quit := UIStyle.button("Quit to main menu")
	quit.pressed.connect(func():
		Hud.toggle_pause()
		Audio.stop_all_loops(0.5)
		Game.go_to("res://scenes/main.tscn", 0.8))
	_main.add_child(quit)

	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 10)
	h.add_child(side)
	side.add_child(UIStyle.label("EVIDENCE", 16, "bold", 0.5))
	_evidence = UIStyle.label("", 22, "regular", 0.8)
	side.add_child(_evidence)

	_settings = preload("res://scripts/ui/settings_panel.gd").new()
	_settings.visible = false
	_settings.closed.connect(_close_settings)
	margin.add_child(_settings)


func opened() -> void:
	_close_settings()
	var lines := ["%d of %d collected" % [Game.evidence.size(), Game.EVIDENCE_TOTAL], ""]
	for id in Game.evidence:
		lines.append("•  " + Game.EVIDENCE_NAMES.get(id, id))
	_evidence.text = "\n".join(lines)
	Hud.show_note(4.0)
	_main.get_child(1).grab_focus()


func _open_controls() -> void:
	_main.get_parent().visible = false
	var v := VBoxContainer.new()
	v.name = "Controls"
	v.add_theme_constant_override("separation", 16)
	v.add_child(UIStyle.label("Controls", 44, "light", 1.0))
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.custom_minimum_size = Vector2(900, 0)
	rt.add_theme_font_override("normal_font", Hud.font_regular)
	rt.add_theme_font_override("bold_font", Hud.font_bold)
	rt.add_theme_font_size_override("normal_font_size", 20)
	rt.add_theme_font_size_override("bold_font_size", 20)
	rt.add_theme_color_override("default_color", Color(1, 1, 1, 0.82))
	rt.add_theme_constant_override("table_h_separation", 22)
	rt.add_theme_constant_override("table_v_separation", 4)
	rt.text = HelpText.CONTROLS
	v.add_child(rt)
	var back := UIStyle.button("Back", 26)
	back.pressed.connect(func():
		v.queue_free()
		_main.get_parent().visible = true
		_main.get_child(1).grab_focus())
	v.add_child(back)
	_main.get_parent().get_parent().add_child(v)
	back.grab_focus.call_deferred()


func _open_settings() -> void:
	_main.get_parent().visible = false
	_settings.visible = true


func _close_settings() -> void:
	_settings.visible = false
	var c := _main.get_parent().get_parent().get_node_or_null("Controls")
	if c:
		c.queue_free()
	_main.get_parent().visible = true
