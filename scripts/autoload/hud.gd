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
var sub_layer: CanvasLayer
var subtitle_box: PanelContainer
var subtitle_rt: RichTextLabel
var caption_rt: RichTextLabel
var _caption_timer := 0.0
var _sub_t := 0.0
var _sub_fade: Tween
var font_italic: FontVariation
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
var _struggle_caps: Array[PanelContainer] = []
var _struggle_last_progress := 0.0
var _struggle_turn := 0
var hint_label: Label

var _subtitle_queue: Array = []
var _subtitle_timer := 0.0
var _objectives: Array = []
# The task tracker (top left): the chapter's to-do list and, above it, what to do right now.
var task_panel: PanelContainer
var task_step: Label
var task_list: VBoxContainer
var _task_step_text := ""
var _task_alpha := 0.0
var hurt := 0.0
var fear := 0.0
## The director's menace gauge, 0–1 (1 in a chase). Drives her breath and her shaking hands.
var menace := 0.0
var post_enabled := true
var fps_label: Label
var pause_menu: Control


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	(func(): Game.input_device_changed.connect(_on_input_device_changed)).call_deferred()
	(func(): Game.settings_changed.connect(_apply_text_scale)).call_deferred()
	Input.joy_connection_changed.connect(_on_joy_connection)
	font_regular = _font(INTER, 450)
	font_bold = _font(INTER, 650)
	font_light = _font(INTER, 250)
	font_hand = _font(CAVEAT, 500)
	font_italic = _font(INTER, 400)
	font_italic.variation_transform = Transform2D(Vector2(1, 0.2), Vector2(0, 1), Vector2.ZERO) # slanted: her own voice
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
			var rs := get_viewport().scaling_3d_scale
			fps_label.text = "%d fps" % Engine.get_frames_per_second() if rs > 0.99 else "%d fps · %d%% res" % [Engine.get_frames_per_second(), roundi(rs * 100.0)]
	if post_mat:
		# With screen effects off, only a steady vignette and a gentle hurt cue stay.
		var fx := bool(Game.settings.get("screen_effects", true))
		post_mat.set_shader_parameter("hurt", hurt if fx else hurt * 0.3)
		post_mat.set_shader_parameter("fear", fear if fx else 0.0)
		post_mat.set_shader_parameter("grain", 0.045 if fx else 0.0)
		post_mat.set_shader_parameter("aberration", 0.0018 if fx else 0.0)
		post_mat.set_shader_parameter("barrel", 0.02 if fx else 0.0)
		post_mat.set_shader_parameter("lens_dirt", 0.35 if fx else 0.0)
	if prompt_ring:
		prompt_ring.queue_redraw()
	if task_panel:
		_task_alpha = move_toward(_task_alpha, 1.0 if _tasks_should_show() else 0.0, delta * 3.0)
		task_panel.modulate.a = _task_alpha
	# Nothing else over the pause menu. (A scene change also freezes the game during its fade, but
	# what's on screen stays until the black covers it.)
	var menu_up := get_tree().paused and not Game.transitioning
	if ui:
		ui.visible = not menu_up
	if _title_layer:
		_title_layer.visible = not menu_up
	# Subtitles
	if sub_layer:
		sub_layer.visible = not menu_up # don't sit over the pause menu
		if get_tree().paused:
			return
	_sub_t += delta
	SubtitleFX.t = _sub_t if bool(Game.settings.get("subtitle_anim", true)) else 99.0
	if _caption_timer > 0.0:
		_caption_timer -= delta
		if _caption_timer <= 0.0:
			var tc := create_tween()
			tc.tween_property(caption_rt, "modulate:a", 0.0, 0.5)
	if _subtitle_timer > 0.0:
		_subtitle_timer -= delta
		if _subtitle_timer <= 0.0:
			_next_subtitle()
	elif not _subtitle_queue.is_empty():
		_next_subtitle()


func _input(event: InputEvent) -> void:
	var back := event.is_action_pressed("pause") or (event.is_action_pressed("ui_cancel") and get_tree().paused)
	if back and pause_menu and pause_menu.visible and pause_menu.sub_page_open():
		pause_menu._close_settings()   # Esc / B in Settings or Controls: back to the pause menu
		get_viewport().set_input_as_handled()
	elif back and pause_menu and (_can_pause() or pause_menu.visible):
		toggle_pause()
		get_viewport().set_input_as_handled()


func _can_pause() -> bool:
	if Game.transitioning:
		return false   # mid scene change: the next scene would start paused
	var s := get_tree().current_scene
	return s != null and s.has_method("is_gameplay") and s.is_gameplay()


## The window lost focus (alt-tab, a notification): pause rather than let him walk up.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and pause_menu and not get_tree().paused and _can_pause() \
			and not OS.has_feature("headless") and DisplayServer.get_name() != "headless":
		toggle_pause()


## A controller that drops out (battery, cable) mid-game pauses it, so Evan doesn't get a free run.
func _on_joy_connection(_device: int, connected: bool) -> void:
	if connected or not Game.using_pad:
		return
	if pause_menu and not get_tree().paused and _can_pause():
		toggle_pause()
	toast("Controller disconnected. Reconnect it, or carry on with the keyboard.", 5.0)


# ---------------------------------------------------------------- build

func _label(text: String, size: int, font: Font = null, color := Color(1, 1, 1)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font if font else font_regular)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _build() -> void:
	# Raindrops on the lens, under the film grain and grade.
	var lens_layer := CanvasLayer.new()
	lens_layer.layer = 1
	add_child(lens_layer)
	_lens_rect = ColorRect.new()
	_lens_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lens_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lens_mat = ShaderMaterial.new()
	_lens_mat.shader = load("res://shaders/rain_lens.gdshader")
	_lens_rect.material = _lens_mat
	_lens_rect.visible = false
	lens_layer.add_child(_lens_rect)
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
	prompt_label.position = Vector2(-300, 70)
	prompt_label.size = Vector2(600, 40)
	prompt_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	prompt_label.add_theme_constant_override("shadow_offset_y", 2)
	root.add_child(prompt_label)

	# Subtitles: animated text, no voices. A bottom-centred box that grows with the line, and a
	# separate line above it for sound captions so [footsteps] never hold up what is said.
	# Above the black fade (lines heard in darkness still read), below title cards.
	sub_layer = CanvasLayer.new()
	sub_layer.layer = 105
	add_child(sub_layer)
	var sub_root := Control.new()
	sub_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	sub_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_layer.add_child(sub_root)
	var sub_anchor := Control.new()
	sub_anchor.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	sub_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_root.add_child(sub_anchor)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_END
	col.add_theme_constant_override("separation", 10)
	col.position = Vector2(-760, -330)
	col.size = Vector2(1520, 210)
	col.grow_vertical = Control.GROW_DIRECTION_BEGIN   # a long line grows up, never into the hints
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub_anchor.add_child(col)
	_sub_col = col
	caption_rt = _subtitle_rt()
	caption_rt.modulate.a = 0.0
	col.add_child(caption_rt)
	subtitle_box = PanelContainer.new()
	subtitle_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	subtitle_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_box.modulate.a = 0.0
	col.add_child(subtitle_box)
	subtitle_rt = _subtitle_rt()
	subtitle_box.add_child(subtitle_rt)
	_style_subtitles()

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

	# The task tracker (top left): always on during play, so the player always knows what to do.
	task_panel = PanelContainer.new()
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.04, 0.04, 0.06, 0.62)
	tsb.set_corner_radius_all(10)
	tsb.border_width_left = 3
	tsb.border_color = Color(0.95, 0.78, 0.45, 0.9)
	tsb.content_margin_left = 18; tsb.content_margin_right = 20
	tsb.content_margin_top = 12; tsb.content_margin_bottom = 14
	task_panel.add_theme_stylebox_override("panel", tsb)
	task_panel.position = Vector2(32, 32)
	task_panel.custom_minimum_size = Vector2(300, 0)
	task_panel.modulate.a = 0.0
	task_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	var th := _label("TASKS", 14, font_bold, Color(0.95, 0.78, 0.45, 0.85))
	th.add_theme_constant_override("outline_size", 0)
	tv.add_child(th)
	task_step = _label("", 23, font_bold, Color(1, 1, 1, 0.97))
	task_step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	task_step.custom_minimum_size = Vector2(380, 0)
	task_step.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	task_step.add_theme_constant_override("shadow_offset_y", 1)
	tv.add_child(task_step)
	task_step.visible = false
	task_list = VBoxContainer.new()
	task_list.add_theme_constant_override("separation", 2)
	tv.add_child(task_list)
	task_panel.add_child(tv)
	root.add_child(task_panel)

	# (The old handwritten sticky note: no longer shown; the tracker replaces it.)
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
	# Narrower than the gap between the task list and the banner; long or enlarged lines wrap.
	toast_label.position = Vector2(-330, 60)
	toast_label.size = Vector2(660, 40)
	toast_label.custom_minimum_size = Vector2(660, 0)
	toast_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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

	# Struggle: a quiet label, two key caps that light as she fights, and a grip bar. Low on the
	# screen so his face, not the prompt, is what fills the middle.
	struggle_box = VBoxContainer.new()
	struggle_box.set_anchors_preset(Control.PRESET_CENTER)   # above the subtitles, under his face
	struggle_box.position = Vector2(-220, 40)
	struggle_box.custom_minimum_size = Vector2(440, 0)
	struggle_box.add_theme_constant_override("separation", 12)
	struggle_keys = _label("STRUGGLE", 18, font_bold, Color(1, 1, 1, 0.55))
	struggle_keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	struggle_box.add_child(struggle_keys)
	var caps := HBoxContainer.new()
	caps.alignment = BoxContainer.ALIGNMENT_CENTER
	caps.add_theme_constant_override("separation", 18)
	struggle_box.add_child(caps)
	for i in 2:
		var cap := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0, 0, 0, 0.45)
		sb.border_color = Color(1, 1, 1, 0.55)
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(8)
		sb.content_margin_left = 18; sb.content_margin_right = 18
		sb.content_margin_top = 6; sb.content_margin_bottom = 8
		cap.add_theme_stylebox_override("panel", sb)
		cap.custom_minimum_size = Vector2(72, 64)
		var l := _label("", 34, font_bold, Color(1, 1, 1, 0.95))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cap.add_child(l)
		caps.add_child(cap)
		_struggle_caps.append(cap)
	struggle_bar = ProgressBar.new()
	struggle_bar.show_percentage = false
	struggle_bar.custom_minimum_size = Vector2(440, 6)
	var bg := StyleBoxFlat.new(); bg.bg_color = Color(1, 1, 1, 0.15); bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new(); fg.bg_color = Color(1, 1, 1, 0.9); fg.set_corner_radius_all(3)
	struggle_bar.add_theme_stylebox_override("background", bg)
	struggle_bar.add_theme_stylebox_override("fill", fg)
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
	_title_layer = title_layer
	add_child(title_layer)
	var title_root := Control.new()
	title_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_layer.add_child(title_root)
	title_label.reparent(title_root, false)
	subtitle_card.reparent(title_root, false)

	var pm_layer := CanvasLayer.new()
	pm_layer.layer = 120   # over everything, the black fade included: pausing mid-fade still shows it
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
	fps_layer.layer = 130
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
	prompt_label.text = Game.keys(text)
	prompt_progress = progress
	crosshair.set_meta("alpha", 0.9 if highlight else 0.3)
	crosshair.queue_redraw()


func subtitle(text: String, duration := 3.0, speaker := "") -> void:
	subtitled.emit(text)
	if not Game.settings.subtitles:
		return
	if text.begins_with("[") and text.ends_with("]") and speaker == "":
		_show_caption(text.substr(1, text.length() - 2), duration)
		return
	var line := _format_line(text, speaker)
	_subtitle_queue.append([line[0], maxf(duration, line[1])])
	if _subtitle_timer <= 0.0:
		_next_subtitle()


func caption(text: String, duration := 2.5) -> void:
	# Sound captions like "[footsteps stop]": their own line, above what is said.
	subtitle("[" + text + "]", duration)


## Drop everything queued and clear the screen (a cut, a death, a chapter end).
func clear_subtitles() -> void:
	_subtitle_queue.clear()
	_subtitle_timer = 0.0
	subtitle_box.modulate.a = 0.0
	caption_rt.modulate.a = 0.0
	_caption_timer = 0.0


const SPEAKER_COLORS := {
	"Evan": Color(0.72, 0.82, 1.0), "???": Color(0.72, 0.82, 1.0),
	"Clerk": Color(1.0, 0.78, 0.5), "Dispatcher": Color(0.62, 0.9, 0.78),
	"Officer": Color(0.62, 0.86, 1.0), "Mr. Lindqvist": Color(0.92, 0.84, 0.7),
}


## Turn a line into BBCode with its delivery, and say how long it needs on screen.
func _format_line(text: String, speaker: String) -> Array:
	var size := _sub_size()
	var t := text
	var hushed := false
	if t.begins_with("(whispering) "):
		t = t.substr(13)
		hushed = true
	var shout := t.ends_with("!") or t.ends_with("!\"")
	var trailing := t.ends_with("...") or t.ends_with("—") or t.begins_with("...")
	var speed := 46.0
	var order := 0
	var jit := 0.0
	var jolt := 0.0
	var color := Color(1, 1, 1)
	var head := ""
	var font_tag := ""
	if speaker == "Nora" or speaker == "":
		# Her own voice: no name, slanted, warm. Muttered lines are quieter and type slower.
		color = Color(1.0, 0.95, 0.88)
		font_tag = "i"
		if hushed or trailing:
			speed = 30.0
			color.a = 0.82
		if shout:
			speed = 75.0
			jolt = 2.6
		if t.contains("No—") or t.begins_with("No.") or t.ends_with("Go!"):
			jit = 0.35 # her voice shaking
	else:
		var sc: Color = SPEAKER_COLORS.get(speaker, Color(0.85, 0.85, 0.85))
		head = "[font_size=%d][color=#%s][b]%s[/b][/color][/font_size]\n" % [int(size * 0.72), sc.to_html(false), speaker.to_upper()]
		if shout:
			speed = 75.0
			jolt = 2.0
		if speaker == "Evan" or speaker == "???":
			# Him: pale, slow, the letters surfacing out of order with a faint tremor.
			color = Color(0.86, 0.9, 1.0)
			speed = 24.0
			order = 1
			jit = 0.45
	var body := t.replace("[", "[lb]")
	if font_tag != "":
		body = "[%s]%s[/%s]" % [font_tag, body, font_tag]
	if hushed:
		body = "[font_size=%d]%s[/font_size]" % [int(size * 0.85), body]
	var bb := "[center]%s[color=#%s][reveal speed=%.0f order=%d drift=7 jit=%.2f jolt=%.1f]%s[/reveal][/color][/center]" % [
		head, color.to_html(true), speed, order, jit, jolt, body]
	var need := float(t.length()) / speed + 1.0 + t.length() * 0.012
	return [bb, need]


func _next_subtitle() -> void:
	if _sub_fade:
		_sub_fade.kill()
	if _subtitle_queue.is_empty():
		_sub_fade = create_tween()
		_sub_fade.tween_property(subtitle_box, "modulate:a", 0.0, 0.45)
		_subtitle_timer = 0.0
		return
	var item = _subtitle_queue.pop_front()
	subtitle_rt.text = item[0]
	_style_subtitles()
	_sub_t = 0.0
	subtitle_box.modulate.a = 1.0
	_subtitle_timer = item[1]


func _show_caption(text: String, duration: float) -> void:
	var size := _sub_size()
	caption_rt.add_theme_font_size_override("italics_font_size", int(size * 0.78))
	caption_rt.add_theme_font_size_override("normal_font_size", int(size * 0.78))
	caption_rt.text = "[center][color=#c9cdd4b8][i][lb] %s [rb][/i][/color][/center]" % text.replace("[", "")
	var tw := create_tween()
	tw.tween_property(caption_rt, "modulate:a", 1.0, 0.35)
	_caption_timer = maxf(duration, 1.5)


func _sub_size() -> int:
	return int(round(30.0 * float(Game.settings.get("subtitle_scale", 1.0))))


func _subtitle_rt() -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size = Vector2(0, 0)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.install_effect(SubtitleFX.new())
	r.add_theme_font_override("normal_font", font_regular)
	r.add_theme_font_override("italics_font", font_italic)
	r.add_theme_font_override("bold_font", font_bold)
	r.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.95))
	r.add_theme_constant_override("shadow_offset_y", 2)
	r.add_theme_constant_override("shadow_outline_size", 7)
	r.add_theme_constant_override("line_separation", 4)
	return r


## Size and backing follow the settings (Subtitle size, Subtitle background).
func _style_subtitles() -> void:
	var size := _sub_size()
	for k in ["normal_font_size", "italics_font_size", "bold_font_size"]:
		subtitle_rt.add_theme_font_size_override(k, size)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.55 if bool(Game.settings.get("subtitle_bg", false)) else 0.0)
	bg.set_corner_radius_all(6)
	bg.content_margin_left = 22
	bg.content_margin_right = 22
	bg.content_margin_top = 8
	bg.content_margin_bottom = 10
	subtitle_box.add_theme_stylebox_override("panel", bg)
	# The box hugs the line instead of spanning the screen.
	var w := 0.0
	for part in subtitle_rt.get_parsed_text().split("\n"):
		w = maxf(w, font_regular.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
	subtitle_rt.custom_minimum_size.x = clampf(w * 1.06 + 12.0, 120.0, _sub_w_max)


var _sub_col: VBoxContainer
var _title_layer: CanvasLayer
var _sub_w_max := 1400.0
var _sub_tw: Tween


## The phone is up: subtitles move into the left part of the screen so they don't cover it.
func set_phone_up(on: bool) -> void:
	if _sub_col == null:
		return
	if _sub_tw:
		_sub_tw.kill()
	# Narrow the line first (a wide line holds the column open), then slide it over.
	var big := bool(Game.settings.get("phone_large", false)) # the larger phone takes more room
	_sub_w_max = (740.0 if big else 900.0) if on else 1400.0
	_style_subtitles()
	_sub_col.size.x = (820.0 if big else 980.0) if on else 1520.0
	_sub_tw = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_sub_tw.tween_property(_sub_col, "position:x", -900.0 if on else -760.0, 0.3)


func notify(title: String, body: String) -> void:
	notif_title.text = title
	_notif_raw = body
	notif_body.text = Game.keys(body)
	if _notif_tw:
		_notif_tw.kill()
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_notif_tw = tw
	notif_panel.position.y = 10
	tw.set_parallel(true)
	tw.tween_property(notif_panel, "modulate:a", 1.0, 0.25)
	tw.tween_property(notif_panel, "position:y", 40.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(4.5)
	tw.chain().tween_property(notif_panel, "modulate:a", 0.0, 0.6)


func hide_notification() -> void:
	if _notif_tw:
		_notif_tw.kill()
	notif_panel.modulate.a = 0.0


## Clear everything a level may have left on screen: called when a level or the menu starts, so
## a restart or quit in the middle of a struggle, hint or hurt effect doesn't carry it over.
func reset_overlays() -> void:
	show_struggle(false)
	hurt = 0.0
	fear = 0.0
	menace = 0.0
	for tw in [_toast_tw, _hint_tw, _notif_tw]:
		if tw:
			tw.kill()
	toast_label.modulate.a = 0.0
	hint_label.modulate.a = 0.0
	notif_panel.modulate.a = 0.0


func _text_scale() -> float:
	return float(Game.settings.get("hud_text_scale", 1.0))


## Prompts, hints, pop-ups, the banner and the task list follow the text-size setting.
func _apply_text_scale() -> void:
	var s := _text_scale()
	for l: Label in [prompt_label, notif_title, notif_body, task_step, toast_label, hint_label, struggle_keys]:
		if l == null:
			continue
		if not l.has_meta("base_size"):
			l.set_meta("base_size", l.get_theme_font_size("font_size"))
		l.add_theme_font_size_override("font_size", roundi(int(l.get_meta("base_size")) * s))
	if not _objectives.is_empty():
		set_objectives(_objectives)


## Nora's to-do list. Each item: [text, done:bool, struck:bool]. Shown in the task tracker.
func set_objectives(items: Array, _show_for := 7.0) -> void:
	_objectives = items
	for c in task_list.get_children():
		c.queue_free()
	for it in items:
		var t: String = it[0]
		var done: bool = it[1]
		var struck: bool = it.size() > 2 and it[2]
		var l := _label(("✓  " if done else "•  ") + (_strike(t) if (struck or done) else t), roundi(19 * _text_scale()), font_regular,
			Color(1, 1, 1, 0.42) if (done or struck) else Color(1, 1, 1, 0.82))
		task_list.add_child(l)
	_pulse_tasks()


## What to do right now, in a few words ("Find paper in the supply closet"). Shown in bold at
## the top of the tracker. "" clears it (the list alone shows).
func set_step(text: String) -> void:
	if text == _task_step_text:
		return
	_task_step_text = text
	if OS.is_debug_build():
		print("STEP ", text)   # dev runs: the step sequence can be read from a playthrough log
	task_step.text = text
	task_step.visible = text != ""
	if text != "":
		task_step.modulate.a = 0.0
		task_step.position.x = -14.0
		var tw := create_tween().set_parallel(true)
		tw.tween_property(task_step, "modulate:a", 1.0, 0.35)
		tw.tween_property(task_step, "position:x", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_pulse_tasks()


## Clear the tracker (chapter end, menus).
func clear_tasks() -> void:
	_objectives = []
	_task_step_text = ""
	task_step.text = ""
	for c in task_list.get_children():
		c.queue_free()


func _pulse_tasks() -> void:
	# A brief brighten so a change is noticed.
	var tw := create_tween()
	tw.tween_property(task_panel, "self_modulate", Color(1.35, 1.25, 1.1), 0.15)
	tw.tween_property(task_panel, "self_modulate", Color(1, 1, 1), 0.6)


## Kept for the pause menu: the tracker is always visible now, so this only pulses it.
func show_note(_duration := 6.0) -> void:
	_pulse_tasks()


func _tasks_should_show() -> bool:
	if _objectives.is_empty() and _task_step_text == "":
		return false
	if not bool(Game.settings.get("show_tasks", true)):
		return false
	if not crosshair.visible:      # gameplay HUD off: menus, cutscenes, endings
		return false
	if fade_rect.color.a > 0.4 or title_label.modulate.a > 0.05 or struggle_box.visible:
		return false
	return true


func _strike(s: String) -> String:
	var out := ""
	for ch in s:
		out += ch + "\u0336"
	return out


var _toast_tw: Tween
var _hint_tw: Tween
var _notif_tw: Tween


## What the hint, toast and banner were given, before button names were filled in: when the
## player switches between keyboard and controller they are filled in again.
var _hint_raw := ["", ""] # [keyboard text, controller text]
var _toast_raw := ""
var _notif_raw := ""


func _on_input_device_changed(pad: bool) -> void:
	if _hint_raw[0] != "":
		hint_label.text = Game.keys(_hint_raw[1] if pad and _hint_raw[1] != "" else _hint_raw[0])
	if _toast_raw != "":
		toast_label.text = Game.keys(_toast_raw)
	if _notif_raw != "":
		notif_body.text = Game.keys(_notif_raw)


func toast(text: String, duration := 3.0) -> void:
	_toast_raw = text
	toast_label.text = Game.keys(text)
	if _toast_tw:
		_toast_tw.kill()   # a newer toast: the old one's fade-out must not hide it early
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_toast_tw = tw
	tw.tween_property(toast_label, "modulate:a", 1.0, 0.3)
	tw.tween_interval(duration)
	tw.tween_property(toast_label, "modulate:a", 0.0, 0.6)


func hint(text: String, duration := 6.0) -> void:
	_hint_raw = [text, ""]
	hint_label.text = Game.keys(text)
	if _hint_tw:
		_hint_tw.kill()
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_STOP)
	_hint_tw = tw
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
	Game.settings["hints_seen"] = seen
	Game.save_settings() # quietly: a settings change would reset the render scale mid-chase
	hint(pad if Game.using_pad and pad != "" else keys, duration)
	_hint_raw = [keys, pad]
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
	if Game.settings.photosensitive:
		strength *= 0.4 # softer, and slower to fade in and out
		time *= 1.6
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


## `keys` is "Hold  E" for the hold-to-struggle setting, anything else for alternate presses.
func show_struggle(on: bool, keys := "", progress := 0.0) -> void:
	struggle_box.visible = on
	struggle_bar.value = progress * 100.0
	if not on:
		_struggle_last_progress = 0.0
		return
	var hold := keys.begins_with("Hold")
	var names: Array = ([Game.key_name("interact")]) if hold else (["LB", "RB"] if Game.using_pad else ["A", "D"])
	struggle_keys.text = "HOLD TO STRUGGLE" if hold else "STRUGGLE"
	for i in _struggle_caps.size():
		var cap := _struggle_caps[i]
		cap.visible = i < names.size()
		if cap.visible:
			(cap.get_child(0) as Label).text = names[i]
	# A press lights the key that was just hit and dims the other: the rhythm is the prompt.
	if progress > _struggle_last_progress + 0.001:
		_struggle_turn = (_struggle_turn + 1) % names.size()
		var cap := _struggle_caps[_struggle_turn]
		cap.scale = Vector2(0.9, 0.9)
		cap.pivot_offset = cap.size * 0.5
		var tw := create_tween()
		tw.tween_property(cap, "scale", Vector2.ONE, 0.12)
	_struggle_last_progress = progress
	for i in names.size():
		var sb := _struggle_caps[i].get_theme_stylebox("panel") as StyleBoxFlat
		var lit := hold or i != _struggle_turn
		sb.bg_color = Color(1, 1, 1, 0.85) if lit and not hold else Color(0, 0, 0, 0.45)
		(_struggle_caps[i].get_child(0) as Label).add_theme_color_override("font_color", Color(0.05, 0.05, 0.06) if lit and not hold else Color(1, 1, 1, 0.95))


func toggle_pause() -> void:
	var p := not get_tree().paused
	get_tree().paused = p
	pause_menu.visible = p
	Audio.set_paused(p)
	if p:
		Game.stop_rumble()
		pause_menu.call("opened")
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


var _lens_rect: ColorRect
var _lens_mat: ShaderMaterial
var _lens_on := false
var _lens_tw: Tween
var _lens_amt := 0.0


func _set_lens(v: float) -> void:
	_lens_amt = v
	_lens_mat.set_shader_parameter("amount", v if bool(Game.settings.get("screen_effects", true)) else 0.0)

## Raindrops gather on the view while Nora is out in the rain and dry off under cover.
func rain_lens(on: bool) -> void:
	if on == _lens_on or _lens_mat == null:
		return
	_lens_on = on
	if _lens_tw:
		_lens_tw.kill()
	_lens_rect.visible = true
	_lens_tw = create_tween()
	# tween_method, not tween_property: a shader parameter isn't a property the tween can find.
	_lens_tw.tween_method(_set_lens, _lens_amt, 1.0 if on else 0.0, 2.5 if on else 4.0)
	if not on:
		_lens_tw.tween_callback(func(): _lens_rect.visible = false)
