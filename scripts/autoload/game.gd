extends Node
## Global game state: settings, input map, save data, evidence, the story clock and scene changes.

signal evidence_added(id: String, count: int)
signal settings_changed
signal clock_changed(text: String)

const SAVE_PATH := "user://save.json"
const SETTINGS_PATH := "user://settings.json"
const EVIDENCE_TOTAL := 8

const EVIDENCE_NAMES := {
	"ticket_note": "IT ticket note on Nora's laptop",
	"webcam_popup": "Remote support popup",
	"staff_board": "Defaced staff board (E. Marsh)",
	"shift_email": "Fake 'shift cancelled' email",
	"spoofed_text": "Text from a spoofed number",
	"lanyard": "Dropped staff lanyard",
	"hidden_camera": "Hidden camera",
	"nora_folder": "The NORA folder",
}

var settings := {
	"mouse_sensitivity": 0.12,
	"invert_y": false,
	"fov": 75.0,
	"head_bob": true,
	"camera_shake": true,
	"subtitles": true,
	"photosensitive": false,
	"master_volume": 1.0,
	"music_volume": 0.8,
	"stinger_volume": 1.0,
	"struggle_hold": false,
	"chase_assist": true,
	"evidence_prompts": true,
	"quality": 1, # 0 Low, 1 Medium, 2 High
	"content_note_seen": false,
	"brightness": 1.0,
	"brightness_set": false,
}

var chapter := ""
var checkpoint := ""
var evidence := {}
var flags := {}
var catches_here := 0

## Story clock in minutes after midnight of the previous day (e.g. 21*60+58 = 9:58 PM).
var clock_minutes := 21.0 * 60.0 + 51.0
var clock_running := false
var clock_rate := 1.0 / 25.0 # story minutes per real second while running


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	load_settings()


func _process(delta: float) -> void:
	if clock_running and not get_tree().paused:
		var before := int(clock_minutes)
		clock_minutes += delta * clock_rate
		if int(clock_minutes) != before:
			clock_changed.emit(clock_text())


# ---------------------------------------------------------------- clock

func set_clock(h: int, m: int) -> void:
	var v := float(h * 60 + m)
	if v > clock_minutes or abs(v - clock_minutes) > 60.0:
		clock_minutes = v
	clock_changed.emit(clock_text())


func clock_text() -> String:
	var total := int(clock_minutes) % (24 * 60)
	var h := total / 60
	var m := total % 60
	var suffix := "AM" if h < 12 else "PM"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m, suffix]


# ---------------------------------------------------------------- evidence

func add_evidence(id: String) -> bool:
	if evidence.has(id):
		return false
	evidence[id] = true
	evidence_added.emit(id, evidence.size())
	save_game()
	return true


func has_evidence(id: String) -> bool:
	return evidence.has(id)


# ---------------------------------------------------------------- save / load

func new_game() -> void:
	chapter = "office"
	checkpoint = "prologue"
	evidence = {}
	flags = {}
	catches_here = 0
	clock_minutes = 21.0 * 60.0 + 51.0


func reach_checkpoint(id: String) -> void:
	if id != checkpoint:
		catches_here = 0
	checkpoint = id
	save_game()
	Hud.show_saving()


func save_game() -> void:
	var data := {
		"chapter": chapter, "checkpoint": checkpoint, "evidence": evidence,
		"flags": flags, "clock": clock_minutes,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return false
	chapter = data.get("chapter", "office")
	checkpoint = data.get("checkpoint", "prologue")
	evidence = data.get("evidence", {})
	flags = data.get("flags", {})
	clock_minutes = data.get("clock", clock_minutes)
	return true


func chapter_scene(ch: String) -> String:
	match ch:
		"office":
			return "res://scenes/office.tscn"
		"street":
			return "res://scenes/street.tscn"
		"subway":
			return "res://scenes/subway.tscn"
		"home":
			return "res://scenes/home.tscn"
	return "res://scenes/main.tscn"


func continue_game() -> void:
	if load_game():
		go_to(chapter_scene(chapter))


## Restart the current level from the last checkpoint (used after being caught).
func restart_from_checkpoint() -> void:
	catches_here += 1
	go_to(chapter_scene(chapter), 0.4)


func go_to(path: String, fade_time := 1.0) -> void:
	get_tree().paused = false
	await Hud.fade_out(fade_time)
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	Hud.fade_in(fade_time)


# ---------------------------------------------------------------- settings

func set_setting(key: String, value) -> void:
	settings[key] = value
	save_settings()
	apply_audio_settings()
	settings_changed.emit()


func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(settings))


func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var data = JSON.parse_string(FileAccess.open(SETTINGS_PATH, FileAccess.READ).get_as_text())
		if typeof(data) == TYPE_DICTIONARY:
			for k in data:
				settings[k] = data[k]
	apply_audio_settings()


func apply_audio_settings() -> void:
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(master, linear_to_db(max(0.0001, settings.master_volume)))
	var music := AudioServer.get_bus_index("Music")
	if music >= 0:
		AudioServer.set_bus_volume_db(music, linear_to_db(max(0.0001, settings.music_volume)))
	var sting := AudioServer.get_bus_index("Stinger")
	if sting >= 0:
		AudioServer.set_bus_volume_db(sting, linear_to_db(max(0.0001, settings.stinger_volume)))


## Apply the graphics preset to an Environment and the viewport.
func apply_quality(env: Environment, allow_sdfgi := true) -> void:
	var q: int = settings.quality
	env.ssao_enabled = q >= 1
	env.ssr_enabled = q >= 1
	env.ssil_enabled = q >= 1
	env.sdfgi_enabled = q >= 2 and allow_sdfgi
	env.volumetric_fog_enabled = env.volumetric_fog_enabled and q >= 1
	env.glow_enabled = true
	env.adjustment_enabled = true
	env.adjustment_brightness = float(settings.get("brightness", 1.0))
	var vp := get_viewport()
	vp.use_taa = q >= 1
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 0 else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.scaling_3d_scale = 0.77 if q == 0 else 1.0
	RenderingServer.directional_shadow_atlas_set_size(2048 if q == 0 else 4096, true)
	vp.positional_shadow_atlas_size = 2048 if q == 0 else 4096


# ---------------------------------------------------------------- input

func _setup_input() -> void:
	_key("move_forward", [KEY_W, KEY_UP])
	_key("move_back", [KEY_S, KEY_DOWN])
	_key("move_left", [KEY_A, KEY_LEFT])
	_key("move_right", [KEY_D, KEY_RIGHT])
	_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_axis("look_up", JOY_AXIS_RIGHT_Y, -1.0)
	_axis("look_down", JOY_AXIS_RIGHT_Y, 1.0)
	_axis("look_left", JOY_AXIS_RIGHT_X, -1.0)
	_axis("look_right", JOY_AXIS_RIGHT_X, 1.0)
	_key("sprint", [KEY_SHIFT]); _axis("sprint", JOY_AXIS_TRIGGER_LEFT, 1.0)
	_key("slow_walk", [KEY_CTRL]); _joy("slow_walk", JOY_BUTTON_LEFT_STICK)
	_key("crouch", [KEY_C]); _joy("crouch", JOY_BUTTON_B)
	_key("interact", [KEY_E]); _joy("interact", JOY_BUTTON_A)
	_key("phone", [KEY_TAB]); _joy("phone", JOY_BUTTON_Y)
	_key("flashlight", [KEY_F]); _joy("flashlight", JOY_BUTTON_DPAD_UP)
	_mouse("phone_camera", MOUSE_BUTTON_RIGHT); _axis("phone_camera", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_key("phone_flip", [KEY_R]); _joy("phone_flip", JOY_BUTTON_X)
	_mouse("phone_primary", MOUSE_BUTTON_LEFT); _joy("phone_primary", JOY_BUTTON_RIGHT_SHOULDER)
	_mouse("phone_scroll_up", MOUSE_BUTTON_WHEEL_UP); _joy("phone_scroll_up", JOY_BUTTON_DPAD_LEFT)
	_mouse("phone_scroll_down", MOUSE_BUTTON_WHEEL_DOWN); _joy("phone_scroll_down", JOY_BUTTON_DPAD_RIGHT)
	_key("phone_next_thread", [KEY_X]); _joy("phone_next_thread", JOY_BUTTON_LEFT_SHOULDER)
	_key("hold_breath", [KEY_SPACE]); _joy("hold_breath", JOY_BUTTON_X)
	_key("look_back", [KEY_Q]); _joy("look_back", JOY_BUTTON_RIGHT_STICK)
	_key("struggle_a", [KEY_A, KEY_LEFT]); _joy("struggle_a", JOY_BUTTON_LEFT_SHOULDER)
	_key("struggle_b", [KEY_D, KEY_RIGHT]); _joy("struggle_b", JOY_BUTTON_RIGHT_SHOULDER)
	_key("pause", [KEY_ESCAPE]); _joy("pause", JOY_BUTTON_START)
	_key("skip", [KEY_ENTER, KEY_SPACE]); _joy("skip", JOY_BUTTON_A)


func _ensure(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.25)


func _key(action: String, keys: Array) -> void:
	_ensure(action)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)


func _joy(action: String, button: int) -> void:
	_ensure(action)
	var e := InputEventJoypadButton.new()
	e.button_index = button
	InputMap.action_add_event(action, e)


func _axis(action: String, axis: int, value: float) -> void:
	_ensure(action)
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = value
	InputMap.action_add_event(action, e)


func _mouse(action: String, button: int) -> void:
	_ensure(action)
	var e := InputEventMouseButton.new()
	e.button_index = button
	InputMap.action_add_event(action, e)
