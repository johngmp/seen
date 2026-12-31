class_name Phone
extends Node3D
## Nora's phone (DESIGN §5, §10): messages, camera (rear and front, "selfie view"),
## evidence photos and screenshots, and the flashlight. It is a real 3D phone in her hand
## whose screen shows a live UI rendered into a SubViewport.

signal reply_sent(thread_id: String, text: String)
signal raised_changed(raised: bool)
signal photo_taken(evidence_id: String)
signal message_received(thread_id: String)

const UI_SIZE := Vector2i(540, 1170)
const SCREEN_W := 0.0705
const SCREEN_H := 0.1528
const RAISED_POS := Vector3(0.068, -0.058, -0.168) # held low and to the right, as a real phone is
const RAISED_ROT := Vector3(6.0, -10.0, -4.0)
## The "Larger phone" setting: closer and nearer the middle, so its text is easier to read.
const RAISED_POS_LARGE := Vector3(0.042, -0.02, -0.13)
const RAISED_ROT_LARGE := Vector3(3.0, -5.0, -2.0)
const LOWERED_POS := Vector3(0.17, -0.42, -0.25)
const LOWERED_ROT := Vector3(-55.0, -15.0, 10.0)

const HAND_POS := Vector3(0.058, -0.06, -0.022) # the wrist, low on the right behind the phone
const HAND_FINGERS := Vector3(-1.0, 0.45, 0.0) # across the back, to curl round the left edge
var _hand: Node3D

const BLUE := Color(0.13, 0.48, 1.0)
const GREY := Color(0.2, 0.2, 0.22)
const BG := Color(0.055, 0.06, 0.07) # dark mode, not a black hole

var player: Node3D
var player_cam: Camera3D
var raised := false
var locked_raised := false
var locked_lowered := false
var app := "messages"
var facing := "rear"
var battery := 0.64
var flashlight_on := false
var flashlight_disabled := false
var flashlight: SpotLight3D
var screen_light: OmniLight3D

var ui_vp: SubViewport
var cam_vp: SubViewport
var phone_cam: Camera3D
var _cam_rect: TextureRect
var _cam_mat: ShaderMaterial
var _cam_overlay: Label
var _cam_hint: Label
var _evidence_hint: Label
var _flash_rect: ColorRect

var threads := {}
var thread_order: Array[String] = []
var current_thread := ""
var _pending_reply := {} # thread -> text
var _reply_ready := 0.0 # msec time from which a tap on the reply registers (shaking hands)
var _sending := false
var _tremor_t := 0.0

var _root: Control
var _time_label: Label
var _battery_label: Label
var _messages_view: Control
var _camera_view: Control
var _header_name: Label
var _header_number: Label
var _scroll: ScrollContainer
var _bubbles: VBoxContainer
var _reply_bar: PanelContainer
var _reply_label: Label
var _tabs: HBoxContainer
var _typing_bubble: Control
var _mesh_root: Node3D


func setup(p: Node3D, cam: Camera3D) -> void:
	player = p
	player_cam = cam


func _ready() -> void:
	Game.input_device_changed.connect(_on_input_device_changed)
	_build_mesh()
	_build_ui()
	_build_camera()
	_build_lights()
	position = LOWERED_POS
	rotation_degrees = LOWERED_ROT
	_mesh_root.visible = false
	Game.clock_changed.connect(func(t): _time_label.text = t.replace(" AM", "").replace(" PM", ""))
	_time_label.text = Game.clock_text().replace(" AM", "").replace(" PM", "")


func _process(delta: float) -> void:
	# Camera follows the player's view; the front camera looks behind her.
	if app == "camera" and raised and is_instance_valid(player_cam):
		var t := player_cam.global_transform
		if facing == "front":
			t.basis = t.basis.rotated(t.basis.y.normalized(), PI)
			t.origin += player_cam.global_basis.x * 0.08 + Vector3(0, 0.02, 0)
		phone_cam.global_transform = t
		var any := false
		if Game.settings.evidence_prompts and facing == "rear":
			for e in EvidenceSpot.all:
				if e.visible_from(phone_cam):
					any = true
					break
		_evidence_hint.visible = any
		_cam_overlay.text = "%s   ●  %s" % [Game.clock_text(), "FRONT" if facing == "front" else "REAR"]
	if flashlight_on:
		battery = max(0.0, battery - delta / (9.0 * 60.0))
		if battery <= 0.0:
			set_flashlight(false)
	_battery_label.text = "%d%%" % int(battery * 100)
	screen_light.light_energy = lerp(screen_light.light_energy, 0.25 if raised else 0.0, delta * 6.0)
	_tremor(delta)


## How badly her hands shake, 0–1 (SCARE-PASS item 6): nothing until menace or fear is high.
func shake_amount() -> float:
	return smoothstep(0.45, 0.95, maxf(Hud.fear, Hud.menace))


## The phone trembles in her hand when he is close. Off with camera shake off.
func _tremor(delta: float) -> void:
	var f := shake_amount() if (raised and Game.settings.camera_shake) else 0.0
	if f <= 0.0:
		_mesh_root.position = _mesh_root.position.lerp(Vector3.ZERO, clampf(delta * 10.0, 0.0, 1.0))
		_mesh_root.rotation = _mesh_root.rotation.lerp(Vector3.ZERO, clampf(delta * 10.0, 0.0, 1.0))
		return
	_tremor_t += delta
	var t := _tremor_t
	# Layered sines, not noise: a hand tremor is a fast, uneven wobble.
	var x := sin(t * 23.0) * 0.6 + sin(t * 37.0 + 1.3) * 0.4
	var y := sin(t * 29.0 + 0.7) * 0.6 + sin(t * 41.0 + 2.1) * 0.4
	_mesh_root.position = Vector3(x, y, 0.0) * 0.0018 * f
	_mesh_root.rotation = Vector3(y * 0.012, 0.0, x * 0.02) * f


# ---------------------------------------------------------------- building

func _mat(color: Color, rough := 0.35, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.no_depth_test = true # always drawn over the world, like a first-person viewmodel
	m.render_priority = 10
	return m


func _build_mesh() -> void:
	_mesh_root = Node3D.new()
	add_child(_mesh_root)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(SCREEN_W + 0.006, SCREEN_H + 0.007, 0.0085)
	body.mesh = bm
	body.material_override = _mat(Color(0.05, 0.05, 0.06), 0.25, 0.6)
	body.position = Vector3(0, 0, -0.0045)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.layers = 4
	_mesh_root.add_child(body)
	var screen := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(SCREEN_W, SCREEN_H)
	screen.mesh = qm
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.no_depth_test = true
	sm.render_priority = 11
	sm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	screen.material_override = sm
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	screen.layers = 4
	_mesh_root.add_child(screen)
	screen.set_meta("mat", sm)
	# (No fingers: they read as pink capsules. A dark case edge instead.)
	for side in []:
		var f := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.0085
		cm.height = 0.05
		f.mesh = cm
		f.material_override = _mat(Color(0.55, 0.4, 0.33), 0.6)
		f.position = Vector3(side * (SCREEN_W * 0.5 + 0.004), -0.035 if side > 0 else -0.01, -0.004)
		f.rotation_degrees = Vector3(0, 0, 8.0 * side)
		f.layers = 4
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mesh_root.add_child(f)
	_mesh_root.set_meta("screen", screen)
	# Her right hand round the phone's back: the palm against it, fingers running up and left to
	# curl over the far edge, thumb along the near one, the coat cuff at the wrist. A posed cut of
	# her own model (tools/make_hand.py), exported in a wrist frame that glTF turns Y-up: in Godot
	# x is the thumb side, -z the fingers, +y the palm.
	var hs: PackedScene = load("res://assets/characters/people/nora_hand.glb")
	if hs:
		var hand: Node3D = hs.instantiate()
		_mesh_root.add_child(hand)
		var fingers := HAND_FINGERS.normalized()
		var palm := Vector3(0, 0, 1) # facing the phone's back, toward her
		palm = (palm - fingers * palm.dot(fingers)).normalized()
		hand.basis = Basis(fingers.cross(palm), palm, -fingers)
		hand.position = HAND_POS
		for mi in hand.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).layers = 4
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hand = hand


func _build_ui() -> void:
	ui_vp = SubViewport.new()
	ui_vp.size = UI_SIZE
	ui_vp.transparent_bg = false
	ui_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	ui_vp.disable_3d = true
	ui_vp.gui_disable_input = true
	add_child(ui_vp)
	var screen: MeshInstance3D = _mesh_root.get_meta("screen")
	var sm: StandardMaterial3D = screen.get_meta("mat")
	sm.albedo_texture = ui_vp.get_texture()

	_root = Control.new()
	_root.size = Vector2(UI_SIZE)
	ui_vp.add_child(_root)
	var bg := ColorRect.new()
	bg.color = BG
	bg.size = Vector2(UI_SIZE)
	_root.add_child(bg)
	# Her wallpaper, dimmed behind the thread: a dusk gradient with soft bokeh, a photo she took.
	var grad := Gradient.new()
	grad.set_color(0, Color(0.09, 0.08, 0.16))
	grad.set_color(1, Color(0.2, 0.09, 0.1))
	grad.add_point(0.55, Color(0.12, 0.1, 0.2))
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0.2, 0.0)
	gt.fill_to = Vector2(0.8, 1.0)
	gt.width = 64
	gt.height = 128
	var wall := TextureRect.new()
	wall.texture = gt
	wall.size = Vector2(UI_SIZE)
	wall.stretch_mode = TextureRect.STRETCH_SCALE
	wall.modulate = Color(1, 1, 1, 0.85)
	_root.add_child(wall)
	var br := RandomNumberGenerator.new()
	br.seed = 52
	for i in 14:
		var dot := Panel.new()
		var st := StyleBoxFlat.new()
		var rad := br.randf_range(30.0, 90.0)
		st.bg_color = Color(1.0, br.randf_range(0.6, 0.85), br.randf_range(0.4, 0.6), br.randf_range(0.03, 0.08))
		st.set_corner_radius_all(int(rad))
		dot.add_theme_stylebox_override("panel", st)
		dot.size = Vector2(rad, rad) * 2.0
		dot.position = Vector2(br.randf_range(-40, UI_SIZE.x), br.randf_range(UI_SIZE.y * 0.45, UI_SIZE.y)) - dot.size * 0.5
		_root.add_child(dot)

	# Status bar
	_time_label = _lbl("9:51", 30, Hud.font_bold)
	_time_label.position = Vector2(46, 22)
	_root.add_child(_time_label)
	_battery_label = _lbl("64%", 26, Hud.font_bold)
	_battery_label.position = Vector2(UI_SIZE.x - 120, 24)
	_root.add_child(_battery_label)
	var notch := Panel.new()
	var nsb := StyleBoxFlat.new()
	nsb.bg_color = Color(0, 0, 0)
	nsb.set_corner_radius_all(22)
	notch.add_theme_stylebox_override("panel", nsb)
	notch.position = Vector2(UI_SIZE.x / 2 - 70, 18)
	notch.size = Vector2(140, 40)
	_root.add_child(notch)

	# Messages
	_messages_view = Control.new()
	_messages_view.position = Vector2(0, 80)
	_messages_view.size = Vector2(UI_SIZE.x, UI_SIZE.y - 80)
	_root.add_child(_messages_view)
	var header := ColorRect.new()
	header.color = Color(0.07, 0.07, 0.08)
	header.size = Vector2(UI_SIZE.x, 150)
	_messages_view.add_child(header)
	_tabs = HBoxContainer.new()
	_tabs.position = Vector2(24, 8)
	_tabs.add_theme_constant_override("separation", 10)
	_messages_view.add_child(_tabs)
	_header_name = _lbl("", 44, Hud.font_bold)
	_header_name.position = Vector2(0, 52)
	_header_name.size = Vector2(UI_SIZE.x, 50)
	_header_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_messages_view.add_child(_header_name)
	_header_number = _lbl("", 24, Hud.font_regular, Color(1, 1, 1, 0.5))
	_header_number.position = Vector2(0, 100)
	_header_number.size = Vector2(UI_SIZE.x, 34)
	_header_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_messages_view.add_child(_header_number)
	_scroll = ScrollContainer.new()
	_scroll.position = Vector2(0, 156)
	_scroll.size = Vector2(UI_SIZE.x, UI_SIZE.y - 80 - 156 - 120)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_messages_view.add_child(_scroll)
	_bubbles = VBoxContainer.new()
	_bubbles.custom_minimum_size = Vector2(UI_SIZE.x, 0)
	_bubbles.add_theme_constant_override("separation", 10)
	_scroll.add_child(_bubbles)
	_reply_bar = PanelContainer.new()
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = Color(0.13, 0.13, 0.15)
	rsb.set_corner_radius_all(32)
	rsb.content_margin_left = 26; rsb.content_margin_right = 26
	rsb.content_margin_top = 16; rsb.content_margin_bottom = 16
	rsb.border_color = Color(1, 1, 1, 0.12)
	rsb.set_border_width_all(2)
	_reply_bar.add_theme_stylebox_override("panel", rsb)
	_reply_bar.position = Vector2(20, UI_SIZE.y - 80 - 110)
	_reply_bar.size = Vector2(UI_SIZE.x - 40, 84)
	_reply_label = _lbl("Message", 32, Hud.font_regular, Color(1, 1, 1, 0.35))
	_reply_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reply_label.custom_minimum_size = Vector2(UI_SIZE.x - 100, 0)
	_reply_bar.add_child(_reply_label)
	_messages_view.add_child(_reply_bar)

	# Camera
	_camera_view = Control.new()
	_camera_view.size = Vector2(UI_SIZE)
	_camera_view.visible = false
	_root.add_child(_camera_view)
	_cam_rect = TextureRect.new()
	_cam_rect.position = Vector2(0, 80)
	_cam_rect.size = Vector2(UI_SIZE.x, 960)
	_cam_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_cam_mat = ShaderMaterial.new()
	_cam_mat.shader = load("res://shaders/phone_camera.gdshader")
	_cam_rect.material = _cam_mat
	_camera_view.add_child(_cam_rect)
	_cam_overlay = _lbl("", 24, Hud.font_bold, Color(1, 0.85, 0.2, 0.95))
	_cam_overlay.position = Vector2(30, 96)
	_camera_view.add_child(_cam_overlay)
	_evidence_hint = _lbl("◎  Evidence in frame — take a photo", 24, Hud.font_bold, Color(1, 1, 1, 0.95))
	_evidence_hint.position = Vector2(0, 980)
	_evidence_hint.size = Vector2(UI_SIZE.x, 40)
	_evidence_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_evidence_hint.visible = false
	_camera_view.add_child(_evidence_hint)
	var shutter := Panel.new()
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = Color(1, 1, 1)
	ssb.set_corner_radius_all(48)
	ssb.border_color = Color(0, 0, 0)
	ssb.set_border_width_all(6)
	shutter.add_theme_stylebox_override("panel", ssb)
	shutter.size = Vector2(96, 96)
	shutter.position = Vector2(UI_SIZE.x / 2 - 48, 1040)
	_camera_view.add_child(shutter)
	_cam_hint = _lbl("", 20, Hud.font_regular, Color(1, 1, 1, 0.55))
	_cam_hint.position = Vector2(0, 1140 - 4)
	_cam_hint.size = Vector2(UI_SIZE.x, 30)
	_cam_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_camera_view.add_child(_cam_hint)
	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1, 1, 1, 0)
	_flash_rect.size = Vector2(UI_SIZE)
	_root.add_child(_flash_rect)


func _build_camera() -> void:
	cam_vp = SubViewport.new()
	cam_vp.size = Vector2i(360, 640)
	cam_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	cam_vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(cam_vp)
	phone_cam = Camera3D.new()
	phone_cam.fov = 70.0
	phone_cam.near = 0.05
	phone_cam.cull_mask = 1 | 2 # world + characters, never the phone itself
	# Its own exposure settings, so the background blur the level adds while the phone is up
	# never reaches the photos (same auto-exposure as the player's eye, no depth of field).
	var ca := CameraAttributesPractical.new()
	ca.auto_exposure_enabled = true
	ca.auto_exposure_scale = 0.35
	ca.auto_exposure_speed = 0.6
	ca.auto_exposure_min_sensitivity = 50.0
	ca.auto_exposure_max_sensitivity = 400.0
	phone_cam.attributes = ca
	cam_vp.add_child(phone_cam)
	_cam_rect.texture = cam_vp.get_texture()


func _build_lights() -> void:
	flashlight = SpotLight3D.new()
	flashlight.light_color = Color(1.0, 0.97, 0.92)
	flashlight.light_energy = 0.0
	flashlight.spot_range = 16.0
	flashlight.spot_angle = 32.0
	flashlight.spot_angle_attenuation = 1.6
	flashlight.shadow_enabled = true
	flashlight.light_volumetric_fog_energy = 0.6
	flashlight.visible = false
	screen_light = OmniLight3D.new()
	screen_light.light_color = Color(0.75, 0.82, 1.0)
	screen_light.light_energy = 0.0
	screen_light.omni_range = 0.9
	screen_light.position = Vector3(0, 0, 0.1)
	add_child(screen_light)


func attach_flashlight(cam: Camera3D) -> void:
	cam.add_child(flashlight)
	flashlight.position = Vector3(0.14, -0.2, -0.1)
	flashlight.rotation_degrees = Vector3(2, 1.5, 0)


func _lbl(text: String, size: int, font: Font, color := Color(1, 1, 1)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


# ---------------------------------------------------------------- raise / lower

func toggle() -> void:
	if raised:
		lower()
	else:
		raise()


func raise() -> void:
	if raised or locked_lowered:
		return
	raised = true
	_mesh_root.visible = true
	_fumble_delay()
	ui_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	Audio.play("misc_04", -22.0, 0.1)
	Hud.hide_notification()
	if current_thread == "" and thread_order.size() > 0:
		open_thread(thread_order[0])
	_mark_read(current_thread)
	var tw := create_tween().set_parallel(true)
	var big := bool(Game.settings.get("phone_large", false))
	tw.tween_property(self, "position", RAISED_POS_LARGE if big else RAISED_POS, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "rotation_degrees", RAISED_ROT_LARGE if big else RAISED_ROT, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	Hud.set_phone_up(true)
	raised_changed.emit(true)


func lower() -> void:
	if not raised or locked_raised:
		return
	raised = false
	if app == "camera":
		_set_app("messages")
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position", LOWERED_POS, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "rotation_degrees", LOWERED_ROT, 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(func():
		if not raised:
			_mesh_root.visible = false
			ui_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED)
	Hud.set_phone_up(false)
	raised_changed.emit(false)


func handle_action(action: String) -> void:
	match action:
		"phone":
			toggle()
		"flashlight":
			set_flashlight(not flashlight_on)
		"phone_camera":
			if not raised:
				raise()
				_set_app("camera")
			else:
				_set_app("messages" if app == "camera" else "camera")
		"phone_flip":
			if raised and app == "camera":
				facing = "front" if facing == "rear" else "rear"
				_cam_mat.set_shader_parameter("front", 1.0 if facing == "front" else 0.0)
				Audio.play("switch_02", -16.0)
		"phone_primary", "interact":
			if not raised:
				return
			if app == "camera":
				take_photo()
			elif _pending_reply.has(current_thread):
				_send_pending()
			elif action == "phone_primary":
				_screenshot()
		"phone_scroll_up":
			_scroll.scroll_vertical -= 120
		"phone_scroll_down":
			_scroll.scroll_vertical += 120
		"phone_next_thread":
			if raised and app == "messages" and thread_order.size() > 1:
				var i := thread_order.find(current_thread)
				open_thread(thread_order[(i + 1) % thread_order.size()])


func _set_app(a: String) -> void:
	app = a
	_messages_view.visible = a == "messages"
	_camera_view.visible = a == "camera"
	cam_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if a == "camera" else SubViewport.UPDATE_DISABLED
	if a == "camera":
		_cam_hint.text = "%s  photo     %s  flip     %s  close" % [Game.key_name("phone_primary", true), Game.key_name("phone_flip"), Game.key_name("phone_camera", true)]
		phone_cam.make_current()
		cam_vp.world_3d = get_viewport().find_world_3d()
		_cam_mat.set_shader_parameter("front", 1.0 if facing == "front" else 0.0)
	Audio.play("switch_01", -18.0)


func set_flashlight(on: bool) -> void:
	if on and (battery <= 0.0 or flashlight_disabled):
		Audio.play("switch_01", -12.0)
		return
	flashlight_on = on
	flashlight.visible = on
	flashlight.light_energy = 5.5 if on else 0.0
	Audio.play("switch_01", -10.0)


# ---------------------------------------------------------------- messages

## `his`: messages on this thread get his alert (the "unknown" thread always does).
func add_thread(id: String, display_name: String, number: String, evidence_id := "", his := false) -> void:
	if threads.has(id):
		return
	threads[id] = {"name": display_name, "number": number, "messages": [], "unread": 0, "evidence": evidence_id, "his": his or id == "unknown"}
	thread_order.append(id)
	_refresh_tabs()
	if current_thread == "":
		open_thread(id)


func open_thread(id: String) -> void:
	if id != current_thread:
		_fumble_delay()
	current_thread = id
	var t: Dictionary = threads[id]
	_header_name.text = t.name
	_header_number.text = t.number
	for c in _bubbles.get_children():
		c.queue_free()
	_typing_bubble = null
	for m in t.messages:
		_add_bubble(m)
	_mark_read(id)
	_update_reply_bar()
	_refresh_tabs()
	_scroll_to_end()


func _refresh_tabs() -> void:
	for c in _tabs.get_children():
		c.queue_free()
	for id in thread_order:
		var t: Dictionary = threads[id]
		var txt: String = t.name.split(" ")[0]
		if t.unread > 0:
			txt += "  •"
		var l := _lbl(txt, 24, Hud.font_bold if id == current_thread else Hud.font_regular,
			Color(1, 1, 1, 0.95) if id == current_thread else Color(1, 1, 1, 0.4))
		_tabs.add_child(l)
	if thread_order.size() > 1:
		_tabs.add_child(_lbl("   %s ▸" % Game.key_name("phone_next_thread"), 24, Hud.font_regular, Color(1, 1, 1, 0.35)))


func _mark_read(id: String) -> void:
	if id != "" and threads.has(id):
		threads[id].unread = 0


## Restore a message without sound (checkpoint restore and prologue history).
func add_history(id: String, from_me: bool, text: String, image: Texture2D = null, status := "") -> void:
	var m := {"me": from_me, "text": text, "image": image, "status": status}
	threads[id].messages.append(m)
	if id == current_thread:
		_add_bubble(m)
		_scroll_to_end()


func receive(id: String, text: String, image: Texture2D = null, typing := 0.0) -> void:
	if typing > 0.0 and raised and current_thread == id:
		_show_typing(true)
		await get_tree().create_timer(typing, false).timeout
		_show_typing(false)
	var m := {"me": false, "text": text, "image": image, "status": ""}
	threads[id].messages.append(m)
	Audio.play("phone_vibrate", -8.0, 0.0, "Phone")
	if is_his(id):
		play_alert(id)
	if raised and current_thread == id:
		if not is_his(id):
			play_alert(id)
		_add_bubble(m)
		_scroll_to_end()
	else:
		threads[id].unread += 1
		var body := text if text != "" else "Sent a photo"
		Hud.notify(threads[id].name, body)
		_refresh_tabs()
	message_received.emit(id)


## Is this one of his threads (Unknown, or marked with mark_his)?
func is_his(id: String) -> bool:
	return threads.has(id) and threads[id].get("his", false)


func mark_his(id: String, on := true) -> void:
	if threads.has(id):
		threads[id]["his"] = on


## The message alert for a thread (SCARE-PASS item 2). His is its own: a soft two-note tone,
## detuned and sagging flat, and it sounds even with the phone in her pocket, so the sound alone
## comes to mean him. Everyone else keeps the normal chime (heard with the thread open).
## Also callable on its own: the alert with no message behind it.
func play_alert(id := "unknown") -> void:
	if is_his(id) or (id == "unknown" and not threads.has(id)):
		Audio.play("unknown_alert", -9.0 if raised else -13.0, 0.0, "Phone")
	else:
		Audio.play("msg_in", -12.0, 0.0, "Phone")


func send(id: String, text: String) -> void:
	var m := {"me": true, "text": text, "image": null, "status": "Delivered"}
	threads[id].messages.append(m)
	# Only the latest of my messages shows a status line.
	for old in threads[id].messages:
		if old != m and old.me:
			old.status = ""
	Audio.play("msg_out", -12.0, 0.0, "Phone")
	if id == current_thread:
		open_thread(id)


func set_last_status(id: String, status: String) -> void:
	var msgs: Array = threads[id].messages
	for i in range(msgs.size() - 1, -1, -1):
		if msgs[i].me:
			msgs[i].status = status
			break
	if id == current_thread:
		open_thread(id)


## Show a status line under the latest received message (Chapter 4 epilogue: "See you soon." → Seen).
func set_received_status(id: String, status: String) -> void:
	var msgs: Array = threads[id].messages
	for i in range(msgs.size() - 1, -1, -1):
		if not msgs[i].me:
			msgs[i].status = status
			msgs[i]["show_status"] = true
			break
	if id == current_thread:
		open_thread(id)


## Offer a reply; the player sends it by pressing E / left click with the phone up.
func offer_reply(id: String, text: String) -> void:
	_pending_reply[id] = text
	_fumble_delay()
	_update_reply_bar()
	if not raised:
		Hud.hint("Press {phone} to raise your phone")


## Her hands are shaking: a reply she can see won't take a tap straight away.
func _fumble_delay() -> void:
	var f := shake_amount()
	_reply_ready = Time.get_ticks_msec() + (lerpf(300.0, 600.0, f) if f > 0.0 else 0.0)


func _send_pending() -> void:
	if _sending:
		return
	var wait_ms := _reply_ready - Time.get_ticks_msec()
	if wait_ms > 0.0:
		# The tap doesn't take at first. It goes through once her thumb finds the button.
		_sending = true
		var id0 := current_thread
		_reply_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
		await get_tree().create_timer(wait_ms / 1000.0).timeout
		_sending = false
		if not _pending_reply.has(id0) or current_thread != id0:
			_update_reply_bar()
			return
	var text: String = _pending_reply[current_thread]
	var id := current_thread
	_pending_reply.erase(id)
	send(id, text)
	_update_reply_bar()
	reply_sent.emit(id, text)


func _update_reply_bar() -> void:
	if _pending_reply.has(current_thread):
		_reply_label.text = _pending_reply[current_thread] + "      ⏎ " + Game.key_name("interact")
		_reply_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	else:
		_reply_label.text = "Message"
		_reply_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.3))


func _show_typing(on: bool) -> void:
	if on and _typing_bubble == null:
		_typing_bubble = _bubble_box(false, "•••", null)
		_bubbles.add_child(_typing_bubble)
		_scroll_to_end()
	elif not on and _typing_bubble:
		_typing_bubble.queue_free()
		_typing_bubble = null


func _add_bubble(m: Dictionary) -> void:
	_bubbles.add_child(_bubble_box(m.me, m.text, m.image))
	if m.status != "" and (m.me or m.get("show_status", false)):
		var s := _lbl(m.status, 26, Hud.font_regular, Color(1, 1, 1, 0.55))
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if m.me else HORIZONTAL_ALIGNMENT_LEFT
		s.custom_minimum_size = Vector2(UI_SIZE.x - 40, 0)
		_bubbles.add_child(s)


func _bubble_box(me: bool, text: String, image: Texture2D) -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(UI_SIZE.x, 0)
	row.alignment = BoxContainer.ALIGNMENT_END if me else BoxContainer.ALIGNMENT_BEGIN
	var pad_l := Control.new(); pad_l.custom_minimum_size = Vector2(18, 0)
	var pad_r := Control.new(); pad_r.custom_minimum_size = Vector2(18, 0)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = BLUE if me else GREY
	sb.set_corner_radius_all(30)
	sb.content_margin_left = 24; sb.content_margin_right = 24
	sb.content_margin_top = 14; sb.content_margin_bottom = 16
	if image:
		sb.content_margin_left = 6; sb.content_margin_right = 6
		sb.content_margin_top = 6; sb.content_margin_bottom = 6
		sb.bg_color = Color(0.12, 0.12, 0.13)
	panel.add_theme_stylebox_override("panel", sb)
	if image:
		var tr := TextureRect.new()
		tr.texture = image
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.custom_minimum_size = Vector2(340, 440)
		panel.add_child(tr)
	else:
		var l := _lbl(text, 40, Hud.font_regular)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var w := Hud.font_regular.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
		l.custom_minimum_size = Vector2(min(w + 4.0, 400.0), 0)
		panel.add_child(l)
	if me:
		row.add_child(panel); row.add_child(pad_r)
	else:
		row.add_child(pad_l); row.add_child(panel)
	return row


func _scroll_to_end() -> void:
	await get_tree().process_frame
	if not is_inside_tree():
		return # the level was left (quit, restart) in the meantime
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


# ---------------------------------------------------------------- photos

func take_photo() -> void:
	Audio.play("camera_shutter", -4.0, 0.0, "Phone")
	_flash_rect.color.a = 0.9
	create_tween().tween_property(_flash_rect, "color:a", 0.0, 0.35)
	var got := ""
	if facing == "rear":
		for e in EvidenceSpot.all:
			if e.visible_from(phone_cam):
				got = e.evidence_id
				break
	if got != "" and Game.add_evidence(got):
		Hud.toast("Evidence saved: %s  (%d / %d)" % [Game.EVIDENCE_NAMES.get(got, got), Game.evidence.size(), Game.EVIDENCE_TOTAL])
		photo_taken.emit(got)
	else:
		Hud.toast("Photo saved", 1.5)
		photo_taken.emit("")


func _screenshot() -> void:
	var ev: String = threads.get(current_thread, {}).get("evidence", "")
	_flash_rect.color.a = 0.8
	create_tween().tween_property(_flash_rect, "color:a", 0.0, 0.3)
	Audio.play("camera_shutter", -8.0, 0.0, "Phone")
	if ev != "" and Game.add_evidence(ev):
		Hud.toast("Screenshot saved as evidence (%d / %d)" % [Game.evidence.size(), Game.EVIDENCE_TOTAL])
	else:
		Hud.toast("Screenshot saved", 1.5)


func _on_input_device_changed(_pad: bool) -> void:
	_update_reply_bar()
	_refresh_tabs()
	if app == "camera":
		_cam_hint.text = "%s  photo     %s  flip     %s  close" % [Game.key_name("phone_primary", true), Game.key_name("phone_flip"), Game.key_name("phone_camera", true)]


func _exit_tree() -> void:
	Hud.set_phone_up(false)
