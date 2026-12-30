extends Node
## Playtest log: quietly records how a playthrough goes, so the first real playtests can be read
## back afterwards. One readable text file per session in user://playtest/ (on a Mac:
## ~/Library/Application Support/Godot/app_userdata/SEEN/playtest/), rewritten after every event:
## the machine, a table per chapter (time played, catches, restarts, frame rate and hitches), and a
## timed list of what happened. Turn it off in Settings.

const DIR := "user://playtest"

var _path := ""
var _started := 0.0
var _events: Array[String] = []
var _chapters := {}   # chapter -> {time, catches, restarts, frames, slow, hitch, worst_fps, checkpoints}
var _order: Array[String] = []
var _window_t := 0.0
var _window_frames := 0
var _dirty := false
var _save_t := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_started = Time.get_ticks_msec() / 1000.0
	if OS.has_environment("SEEN_SANITY"):   # dev: the gameplay fault monitor for automated runs
		add_child(load("res://scripts/dev/sanity.gd").new())


func enabled() -> bool:
	return bool(Game.settings.get("playtest_log", true))


func folder() -> String:
	return ProjectSettings.globalize_path(DIR)


func _ensure_file() -> void:
	if _path != "":
		return
	DirAccess.make_dir_recursive_absolute(DIR)
	var t := Time.get_datetime_dict_from_system()
	_path = "%s/session_%04d-%02d-%02d_%02d-%02d-%02d.txt" % [DIR, t.year, t.month, t.day, t.hour, t.minute, t.second]


func _ch(c: String) -> Dictionary:
	if not _chapters.has(c):
		_chapters[c] = {"time": 0.0, "catches": 0, "restarts": 0, "frames": 0, "slow": 0, "hitch": 0,
			"worst_fps": 999.0, "fps_sum": 0.0, "fps_n": 0, "checkpoints": []}
		_order.append(c)
	return _chapters[c]


func _in_level() -> bool:
	var s := get_tree().current_scene
	return s is Level and not get_tree().paused


func _process(delta: float) -> void:
	if not enabled() or not _in_level() or Game.chapter == "":
		return
	var c := _ch(Game.chapter)
	c.time += delta
	c.frames += 1
	if delta > 1.0 / 30.0:
		c.slow += 1
	if delta > 0.1:
		c.hitch += 1
	_window_t += delta
	_window_frames += 1
	if _window_t >= 1.0:
		var fps := _window_frames / _window_t
		c.fps_sum += fps
		c.fps_n += 1
		# Skip the first seconds of a chapter: loading and shader compiles are not gameplay.
		if c.time > 8.0:
			c.worst_fps = minf(c.worst_fps, fps)
		_window_t = 0.0
		_window_frames = 0
	_save_t += delta
	if _dirty and _save_t > 5.0:
		_write()


## Something happened worth knowing about. `what` is short ("caught", "checkpoint c2_shop").
func event(what: String) -> void:
	if not enabled():
		return
	var s := int(Time.get_ticks_msec() / 1000.0 - _started)
	_events.append("[%02d:%02d:%02d]  %-7s %-12s %s" % [s / 3600, (s / 60) % 60, s % 60,
		Game.chapter, Game.checkpoint, what])
	_dirty = true
	_write()


func chapter_loaded() -> void:
	if not enabled():
		return
	_window_t = 0.0
	_window_frames = 0
	event("level loaded")


func checkpoint(id: String) -> void:
	if not enabled():
		return
	var c := _ch(Game.chapter)
	if not c.checkpoints.has(id):
		c.checkpoints.append(id)
	event("checkpoint " + id)


func caught(where: Vector3) -> void:
	if not enabled():
		return
	_ch(Game.chapter).catches += 1
	event("caught at (%.1f, %.1f, %.1f)" % [where.x, where.y, where.z])


func restarted(why: String) -> void:
	if not enabled():
		return
	_ch(Game.chapter).restarts += 1
	event("restart from checkpoint (%s)" % why)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		if enabled() and _path != "":
			event("game closed")


func _fmt_time(t: float) -> String:
	return "%d:%02d" % [int(t) / 60, int(t) % 60]


func _write() -> void:
	_dirty = false
	_save_t = 0.0
	_ensure_file()
	var L: Array[String] = []
	L.append("SEEN playtest log, version %s" % ProjectSettings.get_setting("application/config/version", "?"))
	L.append("Machine: %s / %s / %s" % [OS.get_model_name(), OS.get_processor_name(), RenderingServer.get_video_adapter_name()])
	L.append("OS: %s %s   Screen: %s   Window: %s" % [OS.get_name(), OS.get_version(),
		DisplayServer.screen_get_size(), get_viewport().get_visible_rect().size])
	L.append("Settings: quality %s, render scale %d%%, vsync %s, fps cap %s, chase assist %s, brightness %.2f" % [
		["Low", "Medium", "High"][int(Game.settings.quality)], int(100.0 * float(Game.settings.get("render_scale", 1.0))),
		Game.settings.get("vsync", true), Game.settings.get("fps_cap", 0), Game.settings.chase_assist,
		float(Game.settings.get("brightness", 1.0))])
	L.append("")
	L.append("%-8s %8s %8s %9s %8s %10s %9s %s" % ["Chapter", "Played", "Caught", "Restarts", "Avg fps", "Worst 1s", "Hitches", "Checkpoints reached"])
	var total := 0.0
	for c in _order:
		var d: Dictionary = _chapters[c]
		total += d.time
		var avg: float = d.fps_sum / d.fps_n if d.fps_n > 0 else 0.0
		var worst: String = "-" if d.worst_fps > 998.0 else "%d" % int(d.worst_fps)
		L.append("%-8s %8s %8d %9d %8d %10s %9d %s" % [c, _fmt_time(d.time), d.catches, d.restarts, int(avg),
			worst, d.hitch, ", ".join(d.checkpoints)])
	L.append("%-8s %8s" % ["Total", _fmt_time(total)])
	L.append("(Played = time in the chapter, not paused. Hitches = frames over 0.1 s. Worst 1s = lowest")
	L.append(" frame rate over any one second, after the first 8 s of the chapter.)")
	L.append("")
	L.append("Events:")
	L.append_array(_events)
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(L) + "\n")
