extends Node
## Screen overlay: post-processing, interaction prompt, subtitles, phone notifications,
## Nora's to-do note, evidence toasts, chapter cards, struggle prompt, fades and the pause menu.

## Emitted for every line of dialogue or caption (the director counts these as "something happened").
signal subtitled(text: String)

const INTER := preload("res://assets/fonts/Inter-Variable.ttf")
const CAVEAT := preload("res://assets/fonts/Caveat-Variable.ttf")

var font_regular: FontVariation
var font_bold: FontVariation
var font_light: FontVariation
var font_hand: FontVariation

var post_layer: CanvasLayer
var post_rect: ColorRect
var post_mat: ShaderMaterial
var ui: CanvasLayer
var fade_layer: CanvasLayer
var fade_rect: ColorRect
var flash_rect: ColorRect

var crosshair: Control
var prompt_label: Label
var prompt_progress := 0.0
var prompt_ring: Control
var subtitle_label: Label
var notif_panel: PanelContainer
var notif_title: Label
var notif_body: Label
var note_panel: PanelContainer
var note_label: Label
var toast_label: Label
var saving_label: Label
var title_label: Label
var subtitle_card: Label
var struggle_box: VBoxContainer
var struggle_keys: Label
var struggle_bar: ProgressBar
var hint_label: Label

var _subtitle_queue: Array = []
var _subtitle_timer := 0.0
var _objectives: Array = []
var hurt := 0.0
var fear := 0.0
## The director's menace gauge, 0–1 (1 in a chase). Drives her breath and her shaking hands.
var menace := 0.0
var post_enabled := true
var fps_label: Label
var pause_menu: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	font_regular = _font(INTER, 450)
	font_bold = _font(INTER, 650)
	font_light = _font(INTER, 250)
	font_hand = _font(CAVEAT, 500)
	_build()


func _font(base: Font, weight: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = base
	f.variation_opentype = {"wght": weight}
	return f


func _process(delta: float) -> void:
	if fps_label:
		fps_label.visible = bool(Game.settings.get("show_fps", false))
		if fps_label.visible:
			fps_label.text = "%d fps" % Engine.get_frames_per_second()
	if post_mat:
		post_mat.set_shader_parameter("hurt", hurt)
		post_mat.set_shader_parameter("fear", fear)
	if prompt_ring:
		prompt_ring.queue_redraw()
	# Subtitles
	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			_next_subtitle()
	elif not _subtitle_queue.is_empty():
		_next_subtitle()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("pause") and pause_menu and _can_pause():
		toggle_pause()
		get_viewport().set_input_as_handled()


func _can_pause() -> bool:
	var s := get_tree().current_scene
	return s != null and s.has_method("is_gameplay") and s.is_gameplay()


# ---------------------------------------------------------------- build

func _label(text: String, size: int, font: Font = null, color := Color(1, 1, 1)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font if font else font_regular)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _build() -> void:
	post_layer = CanvasLayer.new()
	post_layer.layer = 1
	add_child(post_layer)
	post_rect = ColorRect.new()
	post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_mat = ShaderMaterial.new()
	post_mat.shader = load("res://shaders/post.gdshader")
	post_rect.material = post_mat
	post_layer.add_child(post_rect)
	post_layer.visible = false

	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(root)

	# Crosshair: a tiny soft dot, brighter when something can be used.
	crosshair = Control.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.custom_minimum_size = Vector2(8, 8)
	crosshair.position = Vector2(-4, -4)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.draw.connect(func():
		crosshair.draw_circle(Vector2(4, 4), 2.0, Color(1, 1, 1, crosshair.get_meta("alpha", 0.35))))
	root.add_child(crosshair)

	prompt_ring = Control.new()
	prompt_ring.set_anchors_preset(Control.PRESET_CENTER)
	prompt_ring.position = Vector2(-18, -18)
	prompt_ring.custom_minimum_size = Vector2(36, 36)
	prompt_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prompt_ring.draw.connect(func():
		if prompt_progress > 0.0:
			prompt_ring.draw_arc(Vector2(18, 18), 14.0, -PI / 2, -PI / 2 + TAU * prompt_progress, 48, Color(1, 1, 1, 0.85), 2.5, true))
	root.add_child(prompt_ring)

	prompt_label = _label("", 22, font_regular, Color(1, 1, 1, 0.92))
	prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.position = Vector2(-300, 26)
	prompt_label.size = Vector2(600, 40)
	prompt_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	prompt_label.add_theme_constant_override("shadow_offset_y", 2)
	root.add_child(prompt_label)

	subtitle_label = _label("", 30, font_regular)
	subtitle_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle_label.position = Vector2(-700, -170)
	subtitle_label.size = Vector2(1400, 100)
	subtitle_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	subtitle_label.add_theme_constant_override("shadow_offset_y", 2)
	subtitle_label.add_theme_constant_override("shadow_outline_size", 6)
	root.add_child(subtitle_label)

	# Phone notification banner (top right), styled like a lock-screen notification.
	notif_panel = PanelContainer.new()
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color(0.12, 0.12, 0.14, 0.86)
	nsb.set_corner_radius_all(18)
	nsb.content_margin_left = 22; nsb.content_margin_right = 22
	nsb.content_margin_top = 14; nsb.content_margin_bottom = 16
	notif_panel.add_theme_stylebox_override("panel", nsb)
	notif_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	notif_panel.position = Vector2(-560, 40)
	notif_panel.custom_minimum_size = Vector2(520, 0)
	notif_panel.modulate.a = 0.0
	var nv := VBoxContainer.new()
	notif_title = _label("", 20, font_bold, Color(1, 1, 1, 0.95))
	notif_body = _label("", 22, font_regular, Color(1, 1, 1, 0.85))
	notif_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notif_body.custom_minimum_size = Vector2(476, 0)
	nv.add_child(notif_title)
	nv.add_child(notif_body)
	notif_panel.add_child(nv)
	root.add_child(notif_panel)

	# Nora's to-do note (top left), a handwritten sticky note.
	note_panel = PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.98, 0.93, 0.62, 0.95)
	psb.shadow_color = Color(0, 0, 0, 0.4)
	psb.shadow_size = 10
	psb.content_margin_left = 22; psb.content_margin_right = 22
	psb.content_margin_top = 14; psb.content_margin_bottom = 18
	note_panel.add_theme_stylebox_override("panel", psb)
	note_panel.position = Vector2(40, 40)
	note_panel.rotation = deg_to_rad(-1.5)
	note_panel.modulate.a = 0.0
	note_label = _label("", 34, font_hand, Color(0.12, 0.12, 0.2))
	note_panel.add_child(note_label)
	root.add_child(note_panel)

	toast_label = _label("", 24, font_regular, Color(1, 1, 1, 0.95))
	toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_label.position = Vector2(-400, 60)
	toast_label.size = Vector2(800, 40)
	toast_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	toast_label.add_theme_constant_override("shadow_offset_y", 2)
	toast_label.modulate.a = 0.0
	root.add_child(toast_label)

	saving_label = _label("Saving…", 18, font_light, Color(1, 1, 1, 0.7))
	saving_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	saving_label.position = Vector2(-140, -60)
	saving_label.modulate.a = 0.0
	root.add_child(saving_label)

	hint_label = _label("", 20, font_regular, Color(1, 1, 1, 0.75))
	hint_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint_label.position = Vector2(40, -80)
	hint_label.size = Vector2(900, 40)
	hint_label.modulate.a = 0.0
	root.add_child(hint_label)

	title_label = _label("", 120, font_light, Color(1, 1, 1))
	title_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.add_theme_constant_override("outline_size", 0)
	title_label.modulate.a = 0.0
	root.add_child(title_label)
	subtitle_card = _label("", 30, font_light, Color(1, 1, 1, 0.8))
	subtitle_card.set_anchors_preset(Control.PRESET_CENTER)
	subtitle_card.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle_card.position = Vector2(-600, 90)
	subtitle_card.size = Vector2(1200, 50)
	subtitle_card.modulate.a = 0.0
	root.add_child(subtitle_card)

	struggle_box = VBoxContainer.new()
	struggle_box.set_anchors_preset(Control.PRESET_CENTER)
	struggle_box.position = Vector2(-200, 120)
	struggle_box.custom_minimum_size = Vector2(400, 0)
	struggle_keys = _label("", 54, font_bold)
	struggle_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	struggle_bar = ProgressBar.new()
	struggle_bar.show_percentage = false
	struggle_bar.custom_minimum_size = Vector2(400, 8)
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(1, 1, 1, 0.15)
	var fg := StyleBoxFlat.new(); fg.bg_color = Color(1, 1, 1, 0.9)
	struggle_bar.add_theme_stylebox_override("background", bg)
	struggle_bar.add_theme_stylebox_override("fill", fg)
	struggle_box.add_child(struggle_keys)
	struggle_box.add_child(struggle_bar)
	struggle_box.visible = false
	root.add_child(struggle_box)

	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_rect)

	fade_layer = CanvasLayer.new()
	fade_layer.layer = 100
	add_child(fade_layer)
	fade_rect = ColorRect.new()
	fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_rect.color = Color(0, 0, 0, 1)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_layer.add_child(fade_rect)

	# Title cards sit above the fade: they are shown over black.
	var title_layer := CanvasLayer.new()
	title_layer.layer = 110
	add_child(title_layer)
	var title_root := Control.new()
	title_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_layer.add_child(title_root)
	title_label.reparent(title_root, false)
	subtitle_card.reparent(title_root, false)

	var pm_layer := CanvasLayer.new()
	pm_layer.layer = 50
	add_child(pm_layer)
	pause_menu = preload("res://scripts/ui/pause_menu.gd").new()
	pause_menu.visible = false
	pm_layer.add_child(pause_menu)
	fps_label = _label("", 16, font_regular, Color(1, 1, 1, 0.6))
	fps_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	fps_label.position = Vector2(-120, 12)
	fps_label.size = Vector2(108, 24)
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fps_layer := CanvasLayer.new()
	fps_layer.layer = 60
	add_child(fps_layer)
	fps_layer.add_child(fps_label)
	set_gameplay_hud(false)


# ---------------------------------------------------------------- API

func set_gameplay_hud(on: bool) -> void:
	post_layer.visible = on and post_enabled
	crosshair.visible = on
	prompt_label.visible = on
	prompt_ring.visible = on
	if not on:
		hurt = 0.0
		fear = 0.0
		menace = 0.0


func set_prompt(text: String, progress := 0.0, highlight := false) -> void:
	prompt_label.text = text
	prompt_progress = progress
	crosshair.set_meta("alpha", 0.9 if highlight else 0.3)
	crosshair.queue_redraw()


func subtitle(text: String, duration := 3.0, speaker := "") -> void:
	subtitled.emit(text)
	if not Game.settings.subtitles and not text.begins_with("["):
		return
	if not Game.settings.subtitles:
		return
	var line := text if speaker == "" else "%s: %s" % [speaker, text]
	_subtitle_queue.append([line, duration])
	if _subtitle_timer <= 0.0:
		_next_subtitle()


func caption(text: String, duration := 2.5) -> void:
	# Sound captions like "[footsteps stop]".
	subtitle("[" + text + "]", duration)


func _next_subtitle() -> void:
	if _subtitle_queue.is_empty():
		var tw := create_tween()
		tw.tween_property(subtitle_label, "modulate:a", 0.0, 0.3)
		_subtitle_timer = 0.0
		return
	var item = _subtitle_queue.pop_front()
	subtitle_label.text = item[0]
	subtitle_label.modulate.a = 1.0
	_subtitle_timer = item[1]


func notify(title: String, body: String) -> void:
	notif_title.text = title
	notif_body.text = body
	var tw := create_tween()
	notif_panel.position.y = 10
	tw.set_parallel(true)
	tw.tween_property(notif_panel, "modulate:a", 1.0, 0.25)
	tw.tween_property(notif_panel, "position:y", 40.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(4.5)
	tw.chain().tween_property(notif_panel, "modulate:a", 0.0, 0.6)


func hide_notification() -> void:
	notif_panel.modulate.a = 0.0


## Nora's to-do list. Each item: [text, done:bool, struck:bool]
func set_objectives(items: Array, show_for := 7.0) -> void:
	_objectives = items
	var lines := []
	for it in items:
		var mark := "☑" if it[1] else "☐"
		var t: String = it[0]
		if it.size() > 2 and it[2]:
			t = _strike(t)
		lines.append("%s  %s" % [mark, t])
	note_label.text = "\n".join(lines)
	show_note(show_for)


func show_note(duration := 6.0) -> void:
	if _objectives.is_empty():
		return
	var tw := create_tween()
	tw.tween_property(note_panel, "modulate:a", 1.0, 0.4)
	tw.tween_interval(duration)
	tw.tween_property(note_panel, "modulate:a", 0.0, 0.8)


func _strike(s: String) -> String:
	var out := ""
	for ch in s:
		out += ch + "\u0336"
	return out


func toast(text: String, duration := 3.0) -> void:
	toast_label.text = text
	var tw := create_tween()
	tw.tween_property(toast_label, "modulate:a", 1.0, 0.3)
	tw.tween_interval(duration)
	tw.tween_property(toast_label, "modulate:a", 0.0, 0.6)


func hint(text: String, duration := 6.0) -> void:
	hint_label.text = text
	var tw := create_tween()
	tw.tween_property(hint_label, "modulate:a", 1.0, 0.4)
	tw.tween_interval(duration)
	tw.tween_property(hint_label, "modulate:a", 0.0, 0.8)


## A first-time control hint: shown once ever (Settings can reset them). `pad` is the same hint
## for a controller, used when the last input came from one. Returns whether it was shown.
func hint_once(key: String, keys: String, pad := "", duration := 5.0) -> bool:
	var seen: Array = Game.settings.get("hints_seen", [])
	if seen.has(key):
		return false
	seen = seen.duplicate()
	seen.append(key)
	Game.set_setting("hints_seen", seen)
	hint(pad if Game.using_pad and pad != "" else keys, duration)
	return true


func show_saving() -> void:
	var tw := create_tween()
	tw.tween_property(saving_label, "modulate:a", 1.0, 0.3)
	tw.tween_interval(1.5)
	tw.tween_property(saving_label, "modulate:a", 0.0, 0.6)


func title_card(title: String, sub := "", hold := 3.0) -> void:
	title_label.text = title
	subtitle_card.text = sub
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(title_label, "modulate:a", 1.0, 1.5)
	tw.tween_property(subtitle_card, "modulate:a", 1.0, 2.0).set_delay(0.6)
	tw.chain().tween_interval(hold)
	tw.chain().tween_property(title_label, "modulate:a", 0.0, 1.5)
	tw.parallel().tween_property(subtitle_card, "modulate:a", 0.0, 1.5)
	await tw.finished


func flash(color := Color(1, 1, 1), time := 0.4, strength := 0.8) -> void:
	flash_rect.color = Color(color.r, color.g, color.b, strength)
	var tw := create_tween()
	tw.tween_property(flash_rect, "color:a", 0.0, time)


func fade_out(time := 1.0) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 1.0, time)
	await tw.finished


func fade_in(time := 1.0) -> void:
	var tw := create_tween()
	tw.tween_property(fade_rect, "color:a", 0.0, time)
	await tw.finished


func black(on: bool) -> void:
	fade_rect.color.a = 1.0 if on else 0.0


func show_struggle(on: bool, keys := "", progress := 0.0) -> void:
	struggle_box.visible = on
	struggle_keys.text = keys
	struggle_bar.value = progress * 100.0


func toggle_pause() -> void:
	var p := not get_tree().paused
	get_tree().paused = p
	pause_menu.visible = p
	if p:
		pause_menu.call("opened")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
