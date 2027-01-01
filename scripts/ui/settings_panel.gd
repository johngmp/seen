extends VBoxContainer
## Settings: controls, camera comfort, sound, accessibility and graphics (DESIGN §14).

signal closed


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	_build()


func _build() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	add_child(UIStyle.label("Settings", 44, "light", 1.0))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(820, 640)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true   # a controller moving down the list scrolls it
	add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)

	_section(list, "Controls")
	_slider(list, "Look sensitivity", "mouse_sensitivity", 0.03, 0.4, 0.01)
	_toggle(list, "Invert look (Y axis)", "invert_y")
	_toggle(list, "Controller vibration", "vibration")
	_toggle(list, "Struggle: hold one button instead of alternating", "struggle_hold")
	_toggle(list, "Press once instead of holding (run, walk quietly, hold breath, use)", "toggle_holds")
	_keys_section(list)
	_section(list, "Camera comfort")
	_slider(list, "Field of view", "fov", 60.0, 100.0, 1.0)
	_toggle(list, "Head bob", "head_bob")
	_toggle(list, "Camera shake", "camera_shake")
	_section(list, "Sound")
	_slider(list, "Master volume", "master_volume", 0.0, 1.0, 0.05)
	_slider(list, "Music and drones", "music_volume", 0.0, 1.0, 0.05)
	_slider(list, "Jump-scare stingers", "stinger_volume", 0.0, 1.0, 0.05)
	_toggle(list, "Mono sound (both ears hear everything)", "mono_audio")
	_section(list, "Accessibility")
	_toggle(list, "Subtitles and sound captions", "subtitles")
	_option(list, "Subtitle size", "subtitle_scale", ["Small", "Medium", "Large", "Largest"], [0.8, 1.0, 1.25, 1.55])
	_option(list, "Prompt, hint and task text size", "hud_text_scale", ["Medium", "Large", "Largest"], [1.0, 1.2, 1.4])
	_toggle(list, "Larger phone (held closer, for bigger text)", "phone_large")
	_toggle(list, "Dark box behind subtitles", "subtitle_bg")
	_toggle(list, "Animated subtitles (letters type in)", "subtitle_anim")
	_toggle(list, "Photosensitivity mode (less flicker)", "photosensitive")
	_toggle(list, "Screen effects (film grain, blur, lens distortion)", "screen_effects")
	_toggle(list, "Chase assist after repeated catches", "chase_assist")
	_toggle(list, "Evidence photo prompts", "evidence_prompts")
	_toggle(list, "Show tasks (top-left corner)", "show_tasks")
	_section(list, "Graphics")
	_slider(list, "Brightness", "brightness", 0.6, 1.6, 0.05)
	var q := OptionButton.new()
	for n in ["Low", "Medium", "High"]:
		q.add_item(n)
	q.selected = int(Game.settings.quality)
	q.add_theme_font_size_override("font_size", 22)
	q.item_selected.connect(func(i): Game.set_setting("quality", i))
	list.add_child(_row("Quality preset (High adds real-time global illumination)", q))
	_slider(list, "Render resolution (lower runs faster; upscaled with FSR)", "render_scale", 0.5, 1.0, 0.05)
	_toggle(list, "Adaptive resolution (drops below this when the frame rate falls)", "adaptive_res")
	_option(list, "Display", "window_mode", ["Fullscreen", "Borderless window", "Windowed"])
	_toggle(list, "VSync", "vsync")
	_option(list, "Frame-rate cap", "fps_cap", ["None", "30", "60", "120"], [0, 30, 60, 120])
	_toggle(list, "Show frame rate", "show_fps")
	_section(list, "Help and playtesting")
	var reset := UIStyle.button("Show control hints again", 22)
	reset.pressed.connect(func():
		Game.set_setting("hints_seen", [])
		reset.text = "Control hints will show again")
	list.add_child(_row("First-time control hints", reset))
	_toggle(list, "Record a playtest log", "playtest_log")
	var open := UIStyle.button("Open log folder", 22)
	open.pressed.connect(func():
		DirAccess.make_dir_recursive_absolute(Playtest.DIR)
		OS.shell_open(Playtest.folder()))
	list.add_child(_row("Playtest logs (one file per session)", open))
	var where := UIStyle.label(Playtest.folder().replace(OS.get_environment("HOME"), "~"), 17, "regular", 0.5)
	where.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	where.custom_minimum_size.x = 780
	list.add_child(where)

	var back := UIStyle.button("Back", 30)
	back.pressed.connect(func(): closed.emit())
	add_child(back)
	back.call_deferred("grab_focus")


## Focus the first setting (opened from a menu), so a controller starts at the top.
func focus_first() -> void:
	for c in find_children("*", "Control", true, false):
		var ctl := c as Control
		if ctl.focus_mode == Control.FOCUS_ALL and ctl.is_visible_in_tree() and not (ctl is ScrollContainer):
			ctl.grab_focus()
			return


# ---------------------------------------------------------------- keyboard keys

var _key_buttons := {}
var _waiting_for := ""


func _keys_section(list: Control) -> void:
	_section(list, "Keyboard keys (click one, then press the new key)")
	for r in Game.REBINDABLE:
		var action: String = r[0]
		var b := UIStyle.button(Game.key_name(action, true, 0), 22)
		b.pressed.connect(func():
			_refresh_keys()
			_waiting_for = action
			b.text = "Press a key…  (Esc or any controller button cancels)")
		_key_buttons[action] = b
		list.add_child(_row(r[3], b))
	var reset := UIStyle.button("Reset keys to default", 22)
	reset.pressed.connect(func():
		_waiting_for = ""
		Game.reset_key_binds()
		_refresh_keys())
	list.add_child(_row("All keyboard keys", reset))


func _refresh_keys() -> void:
	for a in _key_buttons:
		(_key_buttons[a] as Button).text = Game.key_name(a, true, 0)


func _input(event: InputEvent) -> void:
	if _waiting_for != "" and event is InputEventJoypadButton and event.pressed:
		# A controller can't pick a keyboard key: any button cancels.
		get_viewport().set_input_as_handled()
		var a := _waiting_for
		_waiting_for = ""
		_refresh_keys()
		(_key_buttons[a] as Button).grab_focus.call_deferred()
		return
	if _waiting_for == "" or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	get_viewport().set_input_as_handled()
	var k: int = (event as InputEventKey).physical_keycode
	if k == KEY_NONE:
		k = (event as InputEventKey).keycode
	var action := _waiting_for
	_waiting_for = ""
	# Esc stays the pause key, and Enter stays the menu's confirm key.
	if k not in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER]:
		Game.rebind(action, k)
	_refresh_keys()
	(_key_buttons[action] as Button).grab_focus.call_deferred()


func _section(list: Control, text: String) -> void:
	var l := UIStyle.label(text.to_upper(), 16, "bold", 0.5)
	l.add_theme_constant_override("line_spacing", 0)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 14)
	list.add_child(spacer)
	list.add_child(l)


func _row(text: String, control: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := UIStyle.label(text, 22, "regular", 0.8)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	control.custom_minimum_size.x = max(control.custom_minimum_size.x, 240)
	h.add_child(control)
	return h


func _option(list: Control, text: String, key: String, names: Array, values: Array = []) -> void:
	var o := OptionButton.new()
	for n in names:
		o.add_item(n)
	var cur = Game.settings.get(key, 0)
	var sel := int(cur)
	if values.size() > 0:
		sel = 0
		for i in values.size():
			if is_equal_approx(float(values[i]), float(cur)):
				sel = i
	o.selected = sel
	o.add_theme_font_size_override("font_size", 22)
	o.item_selected.connect(func(i): Game.set_setting(key, values[i] if values.size() > 0 else i))
	list.add_child(_row(text, o))


func _toggle(list: Control, text: String, key: String) -> void:
	var c := CheckButton.new()
	c.button_pressed = bool(Game.settings[key])
	c.toggled.connect(func(v): Game.set_setting(key, v))
	list.add_child(_row(text, c))


func _slider(list: Control, text: String, key: String, lo: float, hi: float, step: float) -> void:
	var h := HBoxContainer.new()
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(Game.settings[key])
	s.custom_minimum_size = Vector2(180, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var v := UIStyle.label(_fmt(s.value, step), 20, "regular", 0.6)
	v.custom_minimum_size.x = 60
	s.value_changed.connect(func(val):
		v.text = _fmt(val, step)
		Game.set_setting(key, val))
	h.add_child(s)
	h.add_child(v)
	list.add_child(_row(text, h))


func _fmt(v: float, step: float) -> String:
	if step >= 1.0:
		return str(int(v))
	if step >= 0.05:
		return "%d%%" % int(round(v * 100))
	return "%.2f" % v
