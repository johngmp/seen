extends Node
## Global game state: settings, input map, save data, evidence, the story clock and scene changes.

signal evidence_added(id: String, count: int)
signal settings_changed
signal clock_changed(text: String)
## The last input switched between keyboard/mouse and a controller: button names on screen follow.
signal input_device_changed(pad: bool)

const SAVE_PATH := "user://save.json"
const SETTINGS_PATH := "user://settings.json"
const EVIDENCE_TOTAL := 8

const EVIDENCE_NAMES := {
	"ticket_note": "IT ticket note on Nora's laptop",
	"webcam_popup": "Remote support popup",
	"staff_board": "Defaced staff board (E. Marsh)",
	"shift_email": "Fake 'shift canceled' email",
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
	"subtitle_scale": 1.0,
	"subtitle_bg": false,
	"subtitle_anim": true,
	"screen_effects": true, # film grain, lens fringing and dirt, hurt blur, pulsing vignette, rain on the lens
	"chapters_reached": [],
	"photosensitive": false,
	"master_volume": 1.0,
	"music_volume": 0.8,
	"stinger_volume": 1.0,
	"struggle_hold": false,
	"key_binds": {}, # action -> physical keycode, for the keys the player has changed
	"mono_audio": false,
	"vibration": true, # controller rumble
	"phone_large": false, # hold the phone closer, for bigger text
	"toggle_holds": false, # run, walk quietly and hold breath: press once to start, again to stop
	"hud_text_scale": 1.0, # prompts, hints, pop-ups and the task list
	"chase_assist": true,
	"evidence_prompts": true,
	"quality": 1, # 0 Low, 1 Medium, 2 High
	"content_note_seen": false,
	"brightness": 1.0,
	"brightness_set": false,
	"window_mode": 0, # 0 fullscreen, 1 borderless window, 2 windowed
	"vsync": true,
	"fps_cap": 0, # 0 = none
	"render_scale": 1.0,
	"adaptive_res": true, # lower the render resolution by itself when the frame rate drops
	"show_fps": false,
	"show_tasks": true,
	"playtest_log": true,
	"hints_seen": [],
}

## Last device used: control hints name the controller's buttons when it's a gamepad.
var using_pad := false

var chapter := ""
var checkpoint := ""
var evidence := {}
var flags := {}
var catches_here := 0
## The run as it was when the current checkpoint was reached: {"chapter", "checkpoint", "evidence",
## "flags"}. Restarting from the checkpoint (caught, or the pause menu) and Continue go back to it, so
## evidence and story flags picked up after the checkpoint are not kept.
var checkpoint_state := {}
## Flags that are not per-run progress and survive a rollback to the checkpoint.
const KEEP_FLAGS := ["completed"]

## Story clock in minutes after midnight of the previous day (e.g. 21*60+58 = 9:58 PM).
var clock_minutes := 21.0 * 60.0 + 51.0
var clock_running := false
var clock_rate := 1.0 / 25.0 # story minutes per real second while running
## The story's fixed moments (DESIGN.md, In-story clock), in minutes. Between two of them the clock
## runs, but it never reaches the next one on its own: a slow player can't arrive home at 11:50
## and miss the 11:42 blackout. Each beat sets its own time with set_clock.
const CLOCK_BEATS := [1311, 1312, 1318, 1324, 1329, 1332, 1335, 1337, 1344, 1349, 1351,
	1358, 1364, 1373, 1382, 1389, 1401, 1406, 1411, 1414, 1420, 1422, 1431, 1449]
var clock_cap := INF


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_input()
	var first_run := not FileAccess.file_exists(SETTINGS_PATH)
	load_settings()
	if first_run:
		pick_graphics_for_this_machine()
	apply_display(true)


func _input(event: InputEvent) -> void:
	var was := using_pad
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		using_pad = true
	elif event is InputEventKey or event is InputEventMouseButton:
		using_pad = false
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).screen_relative.length() > 6.0:
		using_pad = false # a real push of the mouse, not a tremor of the desk
	if using_pad != was:
		input_device_changed.emit(using_pad)


func _process(delta: float) -> void:
	_adapt_resolution(delta)
	if clock_running and not get_tree().paused:
		var before := int(clock_minutes)
		clock_minutes = minf(clock_minutes + delta * clock_rate, clock_cap)
		if int(clock_minutes) != before:
			clock_changed.emit(clock_text())


# ---------------------------------------------------------------- clock

## Jump to a story beat: exactly this time, and the clock then runs until just short of the next beat.
func set_clock(h: int, m: int) -> void:
	clock_minutes = float(h * 60 + m)
	clock_cap = INF
	for b in CLOCK_BEATS:
		if b > clock_minutes:
			clock_cap = b - 0.5
			break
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
	Playtest.event("evidence " + id)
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
	_snapshot()


func reach_checkpoint(id: String) -> void:
	if id != checkpoint:
		catches_here = 0
	var fresh := id != checkpoint or not _state_matches()
	checkpoint = id
	if fresh:
		_snapshot()
	save_game()
	Hud.show_saving()
	Playtest.checkpoint(id)


const SAVE_VERSION := 1
const SAVE_BACKUP := "user://save.bak.json"


## Written to a new file first and then swapped in, with the last good save kept as a backup, so
## a crash or power cut in the middle of saving can't leave nothing to continue from.
func save_game() -> void:
	var data := {
		"version": SAVE_VERSION,
		"chapter": chapter, "checkpoint": checkpoint, "evidence": evidence,
		"flags": flags, "clock": clock_minutes, "checkpoint_state": checkpoint_state,
		"catches": catches_here,
	}
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data))
	f.close()
	if _read_save(tmp).is_empty():
		return # didn't write properly (disk full?): keep the save that's there
	if _read_save(SAVE_PATH).size() > 0:
		DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_PATH), ProjectSettings.globalize_path(SAVE_BACKUP))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(SAVE_PATH))


## A save file's contents, or {} if it's missing or unreadable.
func _read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or not data.has("chapter") or not data.has("checkpoint"):
		return {}
	return data


## The save Continue would load: the main one, or the backup if the main one is damaged.
func _best_save() -> Dictionary:
	var d := _read_save(SAVE_PATH)
	return d if d.size() > 0 else _read_save(SAVE_BACKUP)


func has_save() -> bool:
	return _best_save().size() > 0


## Where Continue picks up, for the main menu: [chapter title, checkpoint], or [] when the save
## holds a finished game (Continue would only replay the ending) or there is none.
func save_summary() -> Array:
	var d := _best_save()
	if d.is_empty() or (d.get("flags", {}) as Dictionary).get("completed", false):
		return []
	for c in CHAPTERS:
		if c[0] == d.get("chapter"):
			return ["%s · %s" % [c[2], c[3]], str(d.get("checkpoint"))]
	return ["", str(d.get("checkpoint"))]


func load_game() -> bool:
	var data := _best_save()
	if data.is_empty():
		return false
	chapter = data.get("chapter", "office")
	checkpoint = data.get("checkpoint", "prologue")
	evidence = data.get("evidence", {})
	flags = data.get("flags", {})
	clock_minutes = data.get("clock", clock_minutes)
	var cs = data.get("checkpoint_state", {})
	checkpoint_state = cs if typeof(cs) == TYPE_DICTIONARY else {}
	catches_here = int(data.get("catches", 0))
	if CHAPTERS.map(func(c): return c[0]).find(chapter) < 0:
		chapter = "office" # a damaged or hand-edited save: start over rather than fail
		checkpoint = "prologue"
	rollback_to_checkpoint()
	return true


func _snapshot() -> void:
	checkpoint_state = {
		"chapter": chapter, "checkpoint": checkpoint,
		"evidence": evidence.duplicate(true), "flags": flags.duplicate(true),
	}


func _state_matches() -> bool:
	return checkpoint_state.get("checkpoint", "") == checkpoint and checkpoint_state.get("chapter", "") == chapter


## Undo what was picked up since the checkpoint was reached (evidence and story flags). Without a
## record of this checkpoint (an older save) nothing changes.
func rollback_to_checkpoint(save := true) -> void:
	if not _state_matches():
		return
	var keep := {}
	for k in KEEP_FLAGS:
		if flags.has(k):
			keep[k] = flags[k]
	var ev = checkpoint_state.get("evidence", {})
	var fl = checkpoint_state.get("flags", {})
	evidence = (ev as Dictionary).duplicate(true) if typeof(ev) == TYPE_DICTIONARY else {}
	flags = (fl as Dictionary).duplicate(true) if typeof(fl) == TYPE_DICTIONARY else {}
	flags.merge(keep, true)
	if save:
		save_game()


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


func continue_game() -> bool:
	if load_game():
		go_to(chapter_scene(chapter))
		return true
	return false


## Restart the current level from the last checkpoint: after being caught (counts toward the chase
## assist), or from the pause menu. Evidence and flags go back to how they were at the checkpoint.
func restart_from_checkpoint(was_caught := true) -> void:
	if was_caught:
		catches_here += 1
	Playtest.restarted("caught" if was_caught else "pause menu")
	rollback_to_checkpoint()
	go_to(chapter_scene(chapter), 0.4 if was_caught else 0.6)


var transitioning := false


func go_to(path: String, fade_time := 1.0) -> void:
	if transitioning:
		return # a second press during the fade
	transitioning = true
	# The old scene stays frozen while the screen fades (Hud and Audio keep running), so nothing
	# can happen in a level that is being left: no grab, no checkpoint reached behind the fade.
	get_tree().paused = true
	await Hud.fade_out(fade_time)
	get_tree().paused = false
	get_tree().change_scene_to_file(path)
	await get_tree().process_frame
	await get_tree().process_frame
	transitioning = false
	Hud.fade_in(fade_time)


# ---------------------------------------------------------------- settings

func set_setting(key: String, value) -> void:
	settings[key] = value
	save_settings()
	apply_audio_settings()
	if key in ["window_mode", "vsync", "fps_cap"]:
		apply_display()
	settings_changed.emit()


## Window mode, vsync and frame-rate cap (render scale goes with the quality preset).
func apply_display(startup := false) -> void:
	if DisplayServer.get_name() == "headless":
		return
	# At startup the project already opens fullscreen; only a changed choice needs applying.
	var wm := int(settings.get("window_mode", 0))
	if startup and wm == 0:
		wm = -1
	match wm:
		-1:
			pass
		0:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				var s := DisplayServer.screen_get_size()
				DisplayServer.window_set_size(Vector2i(int(s.x * 0.75), int(s.y * 0.75)))
				DisplayServer.window_set_position((s - DisplayServer.window_get_size()) / 2)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if settings.get("vsync", true) else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(settings.get("fps_cap", 0))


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
	apply_key_binds()


func apply_audio_settings() -> void:
	# Mono: both ears hear everything (for players who hear with one ear, or one earbud).
	var mi := AudioServer.get_bus_index("Master")
	var have := -1
	for i in AudioServer.get_bus_effect_count(mi):
		if AudioServer.get_bus_effect(mi, i) is AudioEffectStereoEnhance:
			have = i
	if bool(settings.get("mono_audio", false)) and have < 0:
		var fx := AudioEffectStereoEnhance.new()
		fx.pan_pullout = 0.0 # 0 folds left and right together
		AudioServer.add_bus_effect(mi, fx)
	elif not bool(settings.get("mono_audio", false)) and have >= 0:
		AudioServer.remove_bus_effect(mi, have)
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
	# Render resolution: the biggest single lever on frame rate. Below 100% it's upscaled with a
	# temporal upscaler (MetalFX on a Mac running Metal, FSR 2.2 elsewhere), which keeps far more
	# fine detail than FSR 1. Both bring their own anti-aliasing, so TAA is off while they run.
	_adapt_scale = clampf(float(settings.get("render_scale", 1.0)), 0.5, 1.0)
	_adapt_low = 0
	_adapt_high = 0
	_set_render_scale(_adapt_scale)
	RenderingServer.directional_shadow_atlas_set_size(2048 if q == 0 else 4096, true)
	vp.positional_shadow_atlas_size = 2048 if q == 0 else 4096


func _set_render_scale(rs: float) -> void:
	var vp := get_viewport()
	var q: int = settings.quality
	vp.use_taa = q >= 1
	if rs < 0.99 and q >= 1:
		var metal := RenderingServer.get_current_rendering_driver_name() == "metal"
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if metal else Viewport.SCALING_3D_MODE_FSR2
		vp.use_taa = false
	elif rs < 0.99:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
	else:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = rs


## First launch only: a preset to suit the graphics chip, so the game doesn't open too heavy on a
## laptop. Everything stays changeable in Settings.
func pick_graphics_for_this_machine() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var choice := graphics_for(RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_type(),
		DisplayServer.screen_get_size().x)
	settings.quality = choice.quality
	settings.render_scale = choice.render_scale
	save_settings()
	print("GRAPHICS first run: %s -> quality %d, render %.2f" % [RenderingServer.get_video_adapter_name(), choice.quality, choice.render_scale])


static func graphics_for(adapter: String, type: int, screen_w: int) -> Dictionary:
	var a := adapter.to_lower()
	var big := screen_w > 2200 # Retina and 4K screens: upscale rather than render every pixel
	if type == RenderingDevice.DEVICE_TYPE_CPU or type == RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU or a.contains("llvmpipe") or a.contains("swiftshader"):
		return {"quality": 0, "render_scale": 0.6}
	if a.contains("apple"):
		var strong := a.contains("pro") or a.contains("max") or a.contains("ultra")
		return {"quality": 1, "render_scale": (0.75 if strong else 0.6) if big else (1.0 if strong else 0.8)}
	if type == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU:
		return {"quality": 0, "render_scale": 0.7 if big else 0.85}
	return {"quality": 1, "render_scale": 0.8 if big else 1.0}


# Adaptive resolution: if the frame rate stays well under the target, render fewer pixels (the
# upscaler fills them back in); when there is headroom again, climb back to the chosen resolution.
const ADAPT_FLOOR := 0.55
const ADAPT_WINDOW := 1.5
var _adapt_scale := 1.0
var _adapt_t := 0.0
var _adapt_frames := 0
var _adapt_low := 0
var _adapt_high := 0
var _adapt_grace := 0.0


## Called on a level load: shader compiles and streaming make the first seconds slow.
func adapt_grace(seconds := 6.0) -> void:
	_adapt_grace = seconds
	_adapt_t = 0.0
	_adapt_frames = 0


func _adapt_resolution(delta: float) -> void:
	# Off for recorded clips and dev render tools (they run far below real time on purpose).
	if not settings.get("adaptive_res", true) or DisplayServer.get_name() == "headless" or get_tree().paused \
			or Engine.get_write_movie_path() != "" or OS.get_environment("SEEN_NO_ADAPT") != "":
		return
	if not (get_tree().current_scene is Level):
		return
	if _adapt_grace > 0.0:
		_adapt_grace -= delta
		return
	_adapt_t += delta
	_adapt_frames += 1
	if _adapt_t < ADAPT_WINDOW:
		return
	var fps := _adapt_frames / _adapt_t
	_adapt_t = 0.0
	_adapt_frames = 0
	var target := 60.0
	if int(settings.get("fps_cap", 0)) > 0:
		target = minf(target, float(settings.fps_cap))
	var s := adapt_step(_adapt_scale, fps, target, float(settings.get("render_scale", 1.0)))
	if s != _adapt_scale:
		Playtest.event("adaptive resolution %d%% -> %d%% (%.0f fps)" % [roundi(_adapt_scale * 100.0), roundi(s * 100.0), fps])
		_adapt_scale = s
		_set_render_scale(s)


## One step of the controller: returns the new scale. Two slow windows in a row step down (bigger
## steps when far off), four comfortable ones step back up, never past the player's own choice.
func adapt_step(scale: float, fps: float, target: float, ceiling: float) -> float:
	if fps < target * 0.85:
		_adapt_low += 1
		_adapt_high = 0
		if _adapt_low >= 2:
			_adapt_low = 0
			return maxf(ADAPT_FLOOR, scale - (0.1 if fps < target * 0.6 else 0.05))
	elif fps > target * 0.97:
		_adapt_high += 1
		_adapt_low = 0
		if _adapt_high >= 4 and scale < ceiling - 0.001:
			_adapt_high = 0
			return minf(ceiling, scale + 0.05)
	else:
		_adapt_low = 0
		_adapt_high = 0
	return scale


# ---------------------------------------------------------------- input

## What each action is called on screen: [keyboard and mouse, controller].
const KEY_NAMES := {
	"interact": ["E", "A"], "phone": ["Tab", "Y"], "flashlight": ["F", "D-pad up"],
	"phone_camera": ["right-click", "right trigger"], "phone_primary": ["left-click", "RB"],
	"phone_flip": ["R", "X"], "phone_next_thread": ["X", "LB"], "hold_breath": ["Space", "X"],
	"crouch": ["C", "B"], "slow_walk": ["Ctrl", "left stick (click)"], "sprint": ["Shift", "left trigger"],
	"look_back": ["Q", "right stick (click)"], "pause": ["Esc", "Start"],
	"struggle": ["A and D", "LB and RB"],
	"move_forward": ["W", "left stick"], "move_back": ["S", "left stick"],
	"move_left": ["A", "left stick"], "move_right": ["D", "left stick"],
}


## Keyboard actions the player can move to other keys (Settings), with their default key, extra
## keys that always stay, and the name shown in Settings.
const REBINDABLE := [
	["move_forward", KEY_W, [KEY_UP], "Move forward"],
	["move_back", KEY_S, [KEY_DOWN], "Move back"],
	["move_left", KEY_A, [KEY_LEFT], "Move left (and struggle)"],
	["move_right", KEY_D, [KEY_RIGHT], "Move right (and struggle)"],
	["interact", KEY_E, [], "Use, open, pick up"],
	["sprint", KEY_SHIFT, [], "Run"],
	["slow_walk", KEY_CTRL, [], "Walk quietly"],
	["crouch", KEY_C, [], "Crouch"],
	["look_back", KEY_Q, [], "Look behind you"],
	["hold_breath", KEY_SPACE, [], "Hold your breath"],
	["flashlight", KEY_F, [], "Flashlight"],
	["phone", KEY_TAB, [], "Phone: raise / lower"],
	["phone_flip", KEY_R, [], "Flip to the front camera"],
	["phone_next_thread", KEY_X, [], "Next message thread"],
]


## Controller rumble (off in Settings, and only while a controller is in use).
func rumble(weak: float, strong: float, time: float) -> void:
	if not using_pad or not bool(settings.get("vibration", true)):
		return
	for d in Input.get_connected_joypads():
		Input.start_joy_vibration(d, weak, strong, time)


func stop_rumble() -> void:
	for d in Input.get_connected_joypads():
		Input.stop_joy_vibration(d)


func bound_key(action: String) -> int:
	for r in REBINDABLE:
		if r[0] == action:
			return int(settings.get("key_binds", {}).get(action, r[1]))
	return KEY_NONE


func physical_key_text(k: int) -> String:
	match k:
		KEY_CTRL: return "Ctrl"
		KEY_SHIFT: return "Shift"
		KEY_SPACE: return "Space"
		KEY_TAB: return "Tab"
		KEY_ALT: return "Alt"
	var shown: int = KEY_NONE if DisplayServer.get_name() == "headless" else DisplayServer.keyboard_get_keycode_from_physical(k)
	return OS.get_keycode_string(shown if shown != KEY_NONE else k)


## Move an action to another key. A key already used by another action swaps over to this one's
## old key, so nothing is ever left without a key.
func rebind(action: String, key: int) -> void:
	var binds: Dictionary = settings.get("key_binds", {}).duplicate()
	var old := bound_key(action)
	for r in REBINDABLE:
		if r[0] != action and bound_key(r[0]) == key:
			binds[r[0]] = old
	binds[action] = key
	for r in REBINDABLE: # keep only keys that differ from the default
		if binds.has(r[0]) and int(binds[r[0]]) == r[1]:
			binds.erase(r[0])
	settings["key_binds"] = binds
	apply_key_binds()
	save_settings()
	settings_changed.emit()


func reset_key_binds() -> void:
	settings["key_binds"] = {}
	apply_key_binds()
	save_settings()
	settings_changed.emit()


func apply_key_binds() -> void:
	for r in REBINDABLE:
		var keys: Array = [bound_key(r[0])]
		for extra in r[2]:
			if not keys.has(extra):
				keys.append(extra)
		_set_keys(r[0], keys)
	# Struggling alternates the left and right movement keys (and the arrows).
	_set_keys("struggle_a", [bound_key("move_left"), KEY_LEFT])
	_set_keys("struggle_b", [bound_key("move_right"), KEY_RIGHT])


func _set_keys(action: String, keys: Array) -> void:
	_ensure(action)
	for e in InputMap.action_get_events(action):
		if e is InputEventKey:
			InputMap.action_erase_event(action, e)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)


## The key or button for an action on the device the player last used (`pad` 0 forces the
## keyboard name, 1 the controller's).
func key_name(action: String, cap := false, pad := -1) -> String:
	var pair: Array = KEY_NAMES.get(action, [action, action])
	var on_pad := using_pad if pad < 0 else pad == 1
	var n: String = pair[1 if on_pad else 0]
	if not on_pad:
		if action == "struggle":
			n = "%s and %s" % [physical_key_text(bound_key("move_left")), physical_key_text(bound_key("move_right"))]
		elif bound_key(action) != KEY_NONE:
			n = physical_key_text(bound_key(action))
	return n.substr(0, 1).to_upper() + n.substr(1) if cap else n


## Fills in {action} (or {Action}, capitalized) with that action's key or button.
func keys(text: String) -> String:
	if settings.get("toggle_holds", false):
		# "Press once instead of holding" is on: these become single presses.
		for a in ["{interact}", "{Interact}", "{hold_breath}", "{Hold_breath}", "{sprint}", "{Sprint}", "{slow_walk}", "{Slow_walk}"]:
			text = text.replace("Hold " + a, "Press " + a)
		text = text.replace("Hold the left trigger to run", "Press the left trigger to run")
	if not "{" in text:
		return text
	var re := RegEx.create_from_string("\\{([A-Za-z_]+)\\}")
	var out := text
	for m in re.search_all(text):
		var tok := m.get_string(1)
		var action := tok.to_lower()
		if KEY_NAMES.has(action):
			out = out.replace(m.get_string(), key_name(action, tok.substr(0, 1) != tok.substr(0, 1).to_lower()))
	return out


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


# ---------------------------------------------------------------- chapter select

## Chapters in order: id, first checkpoint, number, title (as on the title cards).
const CHAPTERS := [
	["office", "prologue", "Chapter 1", "Overtime"],
	["street", "c2_start", "Chapter 2", "The Walk"],
	["subway", "c3_start", "Chapter 3", "Last Train"],
	["home", "c4_start", "Chapter 4", "Home"],
]


## Remember (in settings, across new games) that the player has reached this chapter.
func mark_chapter_reached(ch: String) -> void:
	var reached: Array = settings.get("chapters_reached", [])
	if not reached.has(ch):
		reached.append(ch)
		settings["chapters_reached"] = reached
		save_settings()


func chapter_reached(ch: String) -> bool:
	return ch == "office" or (settings.get("chapters_reached", []) as Array).has(ch)


## Start a chapter from its beginning. Evidence starts empty, as on a fresh run.
func start_chapter(ch: String) -> void:
	for c in CHAPTERS:
		if c[0] == ch:
			new_game()
			chapter = ch
			checkpoint = c[1]
			flags["from_chapter_select"] = true
			_snapshot() # a restart or Continue goes back to the chapter's start
			save_game()
			Playtest.event("chapter select: " + ch)
			go_to(chapter_scene(ch))
			return
