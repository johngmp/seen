class_name UIStyle
extends RefCounted
## Shared look for menus: quiet, typographic, dark.


static func button(text: String, size := 30) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", Hud.font_light)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color(1, 1, 1, 0.62))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	b.add_theme_color_override("font_focus_color", Color(1, 1, 1, 1))
	b.add_theme_color_override("font_pressed_color", Color(0.85, 0.85, 0.9))
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(s, empty)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_entered.connect(func(): b.grab_focus())
	b.focus_entered.connect(func(): Audio.play("switch_01", -18.0, 0.1, "SFX"))
	return b


static func label(text: String, size := 24, weight := "regular", alpha := 0.85) -> Label:
	var l := Label.new()
	l.text = text
	var f: Font = Hud.font_regular
	match weight:
		"bold": f = Hud.font_bold
		"light": f = Hud.font_light
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1, 1, 1, alpha))
	return l


static func backdrop(alpha := 0.82) -> ColorRect:
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.color = Color(0.02, 0.02, 0.03, alpha)
	return r
