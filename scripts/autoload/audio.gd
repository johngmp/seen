extends Node
## Sound playback: one-shots (2D and 3D), named loops with fades, footsteps,
## and the intensity-driven drone layers ("fear emitter" mixing, DESIGN §12).
##
## Space and walls (the audio pass): the room reverb follows where Nora is standing, measured by
## a few rays from her head (open sky = outdoors; a tiled corridor rings, a carpeted office is
## dead, a station hall is long), and sounds placed in the world are muffled when a wall or a
## closed door stands between them and her, so his footsteps in the next room sound like the
## next room. Recorded sounds in sfx/ take precedence over the synthesized ones in synth/.

const SYNTH := "res://assets/audio/synth/%s.wav"
const SFX_OGG := "res://assets/audio/sfx/%s.ogg"
const SFX_WAV := "res://assets/audio/sfx/%s.wav"

## Files that should loop when played with loop().
const LOOPING := [
	"drone_office", "drone_dread", "drone_high", "hum_aircon", "buzz_fluorescent", "hum_vending",
	"elevator_motor", "muzak", "radio", "home_warm", "rain_loop", "rain_loop_2", "amb_loop_01",
	"heartbeat_slow", "heartbeat_fast", "ringtone", "city_amb", "rain_roof", "chase_pulse", "car_loop", "bus_loop",
	"train_ride", "tunnel_wind", "station_amb", "escalator_hum",
	"shower_drip", "tv_murmur", "cat_purr",
	"breath_uneasy", "breath_panic",
]

## Recorded steps are short and sharp next to the old synth thuds: per-set gain (dB) so they
## sit at the same perceived level.
## Level corrections per recording, measured in LUFS (tools: a mix review of full playthroughs), so
## the volumes written in the levels mean the same thing whichever file they play: the phone's buzz
## and the fluorescent hum were recorded far hotter than the rest, the heavy breathing far quieter.
## Volumes of -59 dB or less are "off" and stay off.
const TRIM := {
	"phone_vibrate": -10.0, "ringtone": -3.0, "unknown_alert": -3.0,
	"breathing_heavy": 14.0, "buzz_fluorescent": -6.0,
	"rat_squeak": -6.0, "plank_fall": -4.0, "shutter_roll": -4.0, "chain_rattle": -4.0,
	"shop_bell": -5.0, "turnstile": -5.0, "elevator_door": -5.0, "door_open": -4.0,
	"door_locked_jiggle": -5.0, "metal_09": -3.0, "elevator_ding": -3.0, "breath_slow": -4.0,
	"elevator_motor": -4.0, "escalator_hum": -4.0,
}


func _trimmed(name: String, volume_db: float) -> float:
	return volume_db if volume_db <= -59.0 else volume_db + float(TRIM.get(name, 0.0))


## A loop's volume as asked, plus its file's correction.
func _loop_db(p: Node, volume_db: float) -> float:
	return volume_db if volume_db <= -59.0 else volume_db + float(p.get_meta("trim", 0.0))


# Evan's heavy steps sit 4 dB over her own (10 here): a stalker she can hear a few paces back.
const STEP_GAIN := {"carpet": 6.0, "hard": 4.0, "wet": 4.0, "heavy": 10.0, "run": 4.0, "concrete": 16.0} # concrete's recordings are ~14 dB quieter
const STEPS := {
	"carpet": ["step_carpet_0", "step_carpet_1", "step_carpet_2", "step_carpet_3", "step_carpet_4", "step_carpet_5"],
	"hard": ["step_hard_0", "step_hard_1", "step_hard_2", "step_hard_3", "step_hard_4", "step_hard_5"],
	"concrete": ["step_hard_ext_1", "step_hard_ext_2", "step_hard_ext_3", "step_hard_ext_4", "step_hard_ext_5", "step_hard_ext_6"],
	"wet": ["step_wet_0", "step_wet_1", "step_wet_2", "step_wet_3", "step_wet_4", "step_wet_5"],
	"heavy": ["step_heavy_0", "step_heavy_1", "step_heavy_2", "step_heavy_3", "step_heavy_4", "step_heavy_5"],
	"run": ["step_run_0", "step_run_1", "step_run_2", "step_run_3", "step_run_4", "step_run_5"], # his running feet
}

var _cache := {}
var _loops := {} # id -> AudioStreamPlayer / AudioStreamPlayer3D
var _last_step := {}
var intensity := 0.0
var _intensity_target := 0.0
var drones_enabled := false

# Acoustics: current and target reverb, measured from the listener.
var _space_t := 0.0
var _space := {"room": 0.45, "damp": 0.6, "wet": 0.12, "pre": 20.0}
var _space_target := {"room": 0.45, "damp": 0.6, "wet": 0.12, "pre": 20.0}
var space_name := "" # a readable guess, for debugging: outdoors, small room, hall...
const _RAY_DIRS := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1),
	Vector3(0.707, 0, 0.707), Vector3(-0.707, 0, 0.707), Vector3(0.707, 0, -0.707), Vector3(-0.707, 0, -0.707),
	Vector3(0.6, 0.8, 0), Vector3(-0.6, 0.8, 0), Vector3(0, 0.8, 0.6), Vector3(0, 0.8, -0.6)]
# Occlusion: world-placed sounds and how muffled each is now (0 open .. 1 behind a wall).
var _placed: Array[AudioStreamPlayer3D] = []
var _occl_t := 0.0
## Collision layer of ceilings and other broad plates nobody stands on: seen only by audio rays.
const AUDIO_LAYER := 512
const OCCLUDED_HZ := 900.0
const OCCLUDED_DB := -7.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Body: her heartbeat and breath, inside her head. No room reverb and no muffle.
	for bus in ["Music", "SFX", "Ambience", "Stinger", "Phone", "Voice", "Body"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	# The room: a reverb on SFX whose size follows the space she is in (_update_space).
	var sfx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.45
		rv.damping = 0.6
		rv.wet = 0.12
		rv.dry = 1.0
		rv.spread = 0.8
		rv.hipass = 0.15
		AudioServer.add_bus_effect(sfx, rv)
	# Phone, voice and her own breathing are close to her ear: no room on them, but the same
	# inner muffle as everything else when she holds her breath.
	var amb := AudioServer.get_bus_index("Ambience")
	if AudioServer.get_bus_effect_count(amb) == 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000
		AudioServer.add_bus_effect(amb, lp)
		# A stinger pushes the world back for a moment (separate from duck_all's bus volume).
		var amp := AudioEffectAmplify.new()
		amp.volume_db = 0.0
		AudioServer.add_bus_effect(amb, amp)
	# Rain, traffic and weather go through "Exterior", which is muffled when Nora is indoors
	# (you hear the storm through glass, not beside you).
	if AudioServer.get_bus_index("Exterior") == -1:
		AudioServer.add_bus()
		var e := AudioServer.bus_count - 1
		AudioServer.set_bus_name(e, "Exterior")
		AudioServer.set_bus_send(e, "Ambience")
		var elp := AudioEffectLowPassFilter.new()
		elp.cutoff_hz = 20000
		AudioServer.add_bus_effect(e, elp)
	# The "inner" low-pass on the world's buses (holding her breath: the world goes far away while
	# her heartbeat, on Body, stays close).
	for bus in ["SFX", "Ambience", "Music"]:
		var bi := AudioServer.get_bus_index(bus)
		var inner := AudioEffectLowPassFilter.new()
		inner.cutoff_hz = 20500.0
		inner.resource_name = "inner"
		AudioServer.add_bus_effect(bi, inner)
	# Master: a gentle compressor so quiet tension and loud scares sit in one range on laptop
	# speakers, then a limiter so stingers, thunder and rain can't clip together.
	if AudioServer.get_bus_effect_count(0) == 0:
		var comp := AudioEffectCompressor.new()
		comp.threshold = -14.0
		comp.ratio = 2.5
		comp.attack_us = 8000.0
		comp.release_ms = 220.0
		comp.gain = 1.5
		AudioServer.add_bus_effect(0, comp)
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0 # room for lossy outputs (Bluetooth headphones) to stay clean
		AudioServer.add_bus_effect(0, lim)
	Game.apply_audio_settings()
	if OS.has_environment("SEEN_MIX_REC"):
		_mix_rec_start()


# ---------------------------------------------------------------- dev: record the final mix

## Dev: SEEN_MIX_REC=<folder> records what the player hears (after the limiter) in 20-second WAV
## pieces, for tools/check mix review. Each piece is announced with its start time on the same
## clock as the ALOG lines, so sounds can be matched to levels.
var _rec: AudioEffectRecord
var _rec_t0 := 0.0
var _mix_list_ms := 0


func _mix_rec_start() -> void:
	_rec = AudioEffectRecord.new()
	_rec.format = AudioStreamWAV.FORMAT_16_BITS
	AudioServer.add_bus_effect(0, _rec)
	_rec.set_recording_active(true)
	_rec_t0 = Time.get_ticks_msec() * 0.001


func _mix_rec_cut() -> void:
	var s := _rec.get_recording()
	_rec.set_recording_active(false)
	_rec.set_recording_active(true)
	var t1 := Time.get_ticks_msec() * 0.001
	if s:
		var sc := get_tree().current_scene
		var path := "%s/mix_%07.1f.wav" % [OS.get_environment("SEEN_MIX_REC"), _rec_t0]
		s.save_to_wav(path)
		print("MIXREC t0=%.2f t1=%.2f scene=%s file=%s" % [_rec_t0, t1, sc.name if sc else "-", path])
	_rec_t0 = t1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rec:
		_mix_rec_cut()


## Dev: SEEN_AUDIO_LOG=1 prints every sound with where her ear was, for tools/check sound review.
var _log_on := OS.has_environment("SEEN_AUDIO_LOG")
var _log_scene: Node = null


func _alog(what: String) -> void:
	if not _log_on:
		return
	var cam := _listener()
	var sc := get_tree().current_scene
	print("ALOG t=%.1f scene=%s %s%s" % [Time.get_ticks_msec() * 0.001, sc.name if sc else "-", what,
			(" ear=%s" % cam.global_position.snapped(Vector3.ONE * 0.1)) if cam and cam.is_inside_tree() else ""])


func _process(delta: float) -> void:
	if _rec and Time.get_ticks_msec() * 0.001 - _rec_t0 >= 20.0:
		_mix_rec_cut()
	if _rec and Time.get_ticks_msec() - _mix_list_ms >= 1000:
		# With the recorder on: once a second, every loop that can be heard and how loud it is set.
		_mix_list_ms = Time.get_ticks_msec()
		var live := []
		for id in _loops:
			var lp = _loops[id]
			if is_instance_valid(lp) and lp.playing and lp.volume_db > -45.0:
				var d := ""
				if lp is AudioStreamPlayer3D and _listener():
					d = "@%.0fm" % lp.global_position.distance_to(_listener().global_position)
				live.append("%s(%.0f%s)" % [id, lp.volume_db, d])
		_alog("MIX intensity=%.2f amb=%.0f %s" % [intensity, AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Ambience")), " ".join(live)])
	if get_tree().current_scene != _log_scene:
		_log_scene = get_tree().current_scene
		_reset_mix()
	if _log_on and _log_scene and not _log_scene.has_meta("alog_listed"):
		_log_scene.set_meta("alog_listed", true)
		var live := []
		for id in _loops:
			if is_instance_valid(_loops[id]):
				live.append("%s(%.0f)" % [id, _loops[id].volume_db])
		_alog("SCENE loops still playing: %s" % ", ".join(live))
	_update_space(delta)
	_update_occlusion(delta)
	intensity = move_toward(intensity, _intensity_target, delta * 0.35)
	if drones_enabled:
		_set_loop_volume("drone_low", lerp(-30.0, -10.0, clamp(intensity * 1.6, 0.0, 1.0)))
		_set_loop_volume("drone_dread", lerp(-60.0, -8.0, clamp((intensity - 0.25) * 1.6, 0.0, 1.0)))
		_set_loop_volume("drone_high", lerp(-60.0, -14.0, clamp((intensity - 0.6) * 2.5, 0.0, 1.0)))


# ---------------------------------------------------------------- streams

func stream(name: String) -> AudioStream:
	if _cache.has(name):
		return _cache[name]
	var s: AudioStream = null
	for pattern in [SFX_OGG, SFX_WAV, SYNTH]:
		var p: String = pattern % name
		if ResourceLoader.exists(p):
			s = load(p)
			break
	if s == null:
		push_warning("Missing sound: " + name)
		return null
	_cache[name] = s
	return s


func _make_looping(s: AudioStream) -> AudioStream:
	if s is AudioStreamWAV:
		var w := (s as AudioStreamWAV).duplicate() as AudioStreamWAV
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
		return w
	if s is AudioStreamOggVorbis:
		var o := (s as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		o.loop = true
		return o
	if s is AudioStreamMP3:
		var m := (s as AudioStreamMP3).duplicate() as AudioStreamMP3
		m.loop = true
		return m
	return s


# ---------------------------------------------------------------- one-shots

func play(name: String, volume_db := 0.0, pitch_var := 0.04, bus := "SFX") -> AudioStreamPlayer:
	if name == "phone_vibrate": # her phone buzzing in her pocket, in the player's hands too
		Game.rumble(0.5 if volume_db > -6.0 else 0.3, 0.0, 0.5)
	var s := stream(name)
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = _trimmed(name, volume_db)
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.bus = bus
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	_alog("PLAY %s vol=%.1f bus=%s" % [name, volume_db, bus])
	return p


func play_at(name: String, pos: Vector3, volume_db := 0.0, pitch_var := 0.05, max_distance := 40.0, bus := "SFX") -> AudioStreamPlayer3D:
	var s := stream(name)
	if s == null:
		return null
	var tree := get_tree()
	var parent: Node = tree.current_scene if tree.current_scene else self
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = _trimmed(name, volume_db)
	p.unit_size = 4.0
	p.max_distance = max_distance
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.bus = bus
	p.attenuation_filter_cutoff_hz = 9000
	parent.add_child(p)
	p.global_position = pos
	_track(p, p.volume_db, true)
	p.play()
	p.finished.connect(p.queue_free)
	if _log_on:
		var cam := _listener()
		var blocked := false
		if cam and cam.is_inside_tree():
			var to := p.global_position
			blocked = not _ray(cam.get_world_3d().direct_space_state, cam.global_position, to + (cam.global_position - to).normalized() * 0.35, _exclude()).is_empty()
		_alog("PLAY_AT %s vol=%.1f bus=%s at=%s maxd=%.0f unit=%.1f dist=%.1f%s" % [name, volume_db, bus, pos.snapped(Vector3.ONE * 0.1), max_distance, p.unit_size,
				cam.global_position.distance_to(pos) if cam and cam.is_inside_tree() else -1.0, " BLOCKED" if blocked else ""])
	return p


## Fade a one-shot out after `after` seconds (long recordings used as short moments).
func cut(p: Node, after: float, fade := 1.5) -> void:
	if p == null:
		return
	var tw := create_tween()
	tw.tween_interval(after)
	tw.tween_callback(func():
		if is_instance_valid(p):
			if p.has_meta("one_shot"):
				p.set_meta("one_shot", false) # walls keep muffling it, the fade owns its volume
			var t2 := create_tween()
			t2.tween_property(p, "volume_db", -60.0, fade)
			t2.tween_callback(p.queue_free))


func stinger(volume_db := 0.0) -> void:
	play("stinger", volume_db, 0.0, "Stinger")
	Game.rumble(0.6, 1.0, 0.45)
	push_world_back()


## A scare hits: the ambience drops 9 dB at once and comes back over two seconds, so the sting
## lands in a hole instead of on top of the rain.
func push_world_back(db := -9.0, back := 2.0) -> void:
	var amb := AudioServer.get_bus_index("Ambience")
	var amp := AudioServer.get_bus_effect(amb, 1) as AudioEffectAmplify
	if amp == null:
		return
	amp.volume_db = db
	var tw := _mix_tween()
	tw.tween_interval(0.25)
	tw.tween_property(amp, "volume_db", 0.0, back).set_trans(Tween.TRANS_SINE)


## Holding her breath (or another moment inside her head): the world muffles and recedes.
func set_inner(on: bool, time := 0.5) -> void:
	for bus in ["SFX", "Ambience", "Music"]:
		var bi := AudioServer.get_bus_index(bus)
		for k in AudioServer.get_bus_effect_count(bi):
			var f := AudioServer.get_bus_effect(bi, k)
			if f is AudioEffectLowPassFilter and f.resource_name == "inner":
				var tw := _mix_tween()
				tw.tween_property(f, "cutoff_hz", 1400.0 if on else 20500.0, time).set_trans(Tween.TRANS_SINE)
	var body := AudioServer.get_bus_index("Body")
	var tb := _mix_tween()
	tb.tween_method(func(v): AudioServer.set_bus_volume_db(body, v), AudioServer.get_bus_volume_db(body), 4.0 if on else 0.0, time)


func step(surface: String, pos = null, volume_db := 0.0) -> void:
	var list: Array = STEPS.get(surface, STEPS["hard"])
	var idx := randi() % list.size()
	if _last_step.get(surface, -1) == idx:
		idx = (idx + 1) % list.size()
	_last_step[surface] = idx
	# No two steps quite the same: a little level as well as pitch.
	var v: float = volume_db + STEP_GAIN.get(surface, 0.0) + randf_range(-1.5, 1.0)
	if pos == null:
		play(list[idx], v, 0.06)
	else:
		play_at(list[idx], pos, v, 0.06, 45.0 if surface == "run" else 30.0)


# ---------------------------------------------------------------- loops

func loop(id: String, name: String, volume_db := 0.0, fade := 1.0, bus := "Ambience") -> AudioStreamPlayer:
	if _loops.has(id) and is_instance_valid(_loops[id]):
		var existing = _loops[id]
		_fade(existing, _loop_db(existing, volume_db), fade)
		return existing if existing is AudioStreamPlayer else null
	var s := stream(name)
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = _make_looping(s)
	p.bus = bus
	p.set_meta("trim", float(TRIM.get(name, 0.0)))
	p.volume_db = -60.0 if fade > 0.0 else _loop_db(p, volume_db)
	add_child(p)
	p.play(randf() * max(0.0, s.get_length() - 0.5) if name.begins_with("rain") or name.begins_with("hum") else 0.0)
	_loops[id] = p
	if fade > 0.0:
		_fade(p, _loop_db(p, volume_db), fade)
	_alog("LOOP %s %s vol=%.1f bus=%s" % [id, name, volume_db, bus])
	return p


## A looping sound positioned in the world (e.g. a buzzing light, a vending machine).
func loop_at(id: String, name: String, pos: Vector3, volume_db := 0.0, max_distance := 20.0, bus := "Ambience") -> AudioStreamPlayer3D:
	stop_loop(id, 0.0)
	var s := stream(name)
	if s == null:
		return null
	var p := AudioStreamPlayer3D.new()
	p.stream = _make_looping(s)
	p.bus = bus
	p.set_meta("trim", float(TRIM.get(name, 0.0)))
	p.volume_db = _loop_db(p, volume_db)
	p.max_distance = max_distance
	p.unit_size = 3.0
	p.attenuation_filter_cutoff_hz = 12000
	var tree := get_tree()
	(tree.current_scene if tree.current_scene else self).add_child(p)
	p.global_position = pos
	# Loops keep their volume for fades; walls only take their top end.
	_track(p, p.volume_db, false)
	p.play(randf() * max(0.0, s.get_length() - 0.5))
	_loops[id] = p
	if _log_on:
		var cam := _listener()
		_alog("LOOP_AT %s %s vol=%.1f at=%s maxd=%.0f dist=%.1f" % [id, name, volume_db, pos.snapped(Vector3.ONE * 0.1), max_distance,
				cam.global_position.distance_to(pos) if cam and cam.is_inside_tree() else -1.0])
	return p


func stop_loop(id: String, fade := 1.0) -> void:
	if not _loops.has(id):
		return
	var p = _loops[id]
	_loops.erase(id)
	_alog("STOP %s" % id)
	if not is_instance_valid(p):
		return
	if fade <= 0.0:
		p.queue_free()
		return
	var tw := create_tween()
	tw.tween_property(p, "volume_db", -60.0, fade)
	tw.tween_callback(p.queue_free)


func stop_all_loops(fade := 1.0) -> void:
	for id in _loops.keys():
		stop_loop(id, fade)
	drones_enabled = false


func set_loop_volume(id: String, volume_db: float, fade := 0.5) -> void:
	if _loops.has(id) and is_instance_valid(_loops[id]):
		_fade(_loops[id], _loop_db(_loops[id], volume_db), fade)
		if _log_on and absf(float(_loops[id].get_meta("alog_vol", 999.0)) - volume_db) > 1.0:
			_loops[id].set_meta("alog_vol", volume_db)
			_alog("LOOPVOL %s vol=%.1f" % [id, volume_db])


func _set_loop_volume(id: String, volume_db: float) -> void:
	if _loops.has(id) and is_instance_valid(_loops[id]):
		_loops[id].volume_db = _loop_db(_loops[id], volume_db)


func _fade(p: Node, volume_db: float, time: float) -> void:
	if time <= 0.0:
		p.volume_db = volume_db
		return
	var tw := create_tween()
	tw.tween_property(p, "volume_db", volume_db, time)


## Silence the ambience for a moment before a scare (DESIGN §12.2, "silence before peaks").
## A new scene starts with the mix level: nothing ducked, muffled or pushed back from the last one
## (a catch while she held her breath used to carry the muffle into the restart).
var _mix_tweens: Array[Tween] = []


func _mix_tween() -> Tween:
	var tw := create_tween()
	_mix_tweens = _mix_tweens.filter(func(t): return t.is_valid())
	_mix_tweens.append(tw)
	return tw


## The pause menu holds every sound of the game where it is (rain, drones, a ringing phone, her
## breathing) and lets it carry on when play resumes. Sounds placed in the level already stop with
## the level; the menu's own clicks start after this and play.
func set_paused(on: bool) -> void:
	for c in get_children():
		if c is AudioStreamPlayer:
			(c as AudioStreamPlayer).stream_paused = on


func _reset_mix() -> void:
	set_paused(false)
	for t in _mix_tweens:
		if t.is_valid():
			t.kill()
	_mix_tweens.clear()
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Ambience"), 0.0)
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Body"), 0.0)
	Game.apply_audio_settings() # the Music bus back to its setting, whatever a level left it at
	for bus in ["SFX", "Ambience", "Music"]:
		var bi := AudioServer.get_bus_index(bus)
		for k in AudioServer.get_bus_effect_count(bi):
			var f := AudioServer.get_bus_effect(bi, k)
			if f is AudioEffectLowPassFilter and f.resource_name == "inner":
				f.cutoff_hz = 20500.0
			elif f is AudioEffectAmplify:
				f.volume_db = 0.0


func duck_all(to_db := -40.0, time := 0.6) -> void:
	var amb := AudioServer.get_bus_index("Ambience")
	var tw := _mix_tween()
	tw.tween_method(func(v): AudioServer.set_bus_volume_db(amb, v), AudioServer.get_bus_volume_db(amb), to_db, time)


func unduck_all(time := 2.0) -> void:
	var amb := AudioServer.get_bus_index("Ambience")
	var tw := _mix_tween()
	tw.tween_method(func(v): AudioServer.set_bus_volume_db(amb, v), AudioServer.get_bus_volume_db(amb), 0.0, time)


## Muffle the outside world: 20000 Hz is outdoors, about 900 Hz is "through a window".
func set_exterior_cutoff(hz: float, time := 0.8) -> void:
	var e := AudioServer.get_bus_index("Exterior")
	var f := AudioServer.get_bus_effect(e, 0) as AudioEffectLowPassFilter
	if time <= 0.0:
		f.cutoff_hz = hz
		return
	var tw := create_tween()
	tw.tween_property(f, "cutoff_hz", hz, time)


# ---------------------------------------------------------------- drones

func start_drones() -> void:
	drones_enabled = true
	loop("drone_low", "drone_office", -30.0, 2.0, "Music")
	loop("drone_dread", "drone_dread", -60.0, 0.0, "Music")
	loop("drone_high", "drone_high", -60.0, 0.0, "Music")


func set_intensity(v: float) -> void:
	_intensity_target = clamp(v, 0.0, 1.0)


# ---------------------------------------------------------------- space and walls

func _listener() -> Camera3D:
	var vp := get_viewport()
	return vp.get_camera_3d() if vp else null


func _ray(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, exclude: Array, mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask, exclude)
	q.hit_back_faces = false
	return space.intersect_ray(q)


func _exclude() -> Array:
	var p := get_tree().get_first_node_in_group("player")
	return [p.get_rid()] if p is CollisionObject3D else []


## Measure the space around her head four times a second and ease the reverb toward it.
func _update_space(delta: float) -> void:
	var k := 1.0 - exp(-delta / 0.9)
	for key in _space:
		_space[key] = lerpf(_space[key], _space_target[key], k)
	var sfx := AudioServer.get_bus_index("SFX")
	var rv := AudioServer.get_bus_effect(sfx, 0) as AudioEffectReverb
	if rv:
		rv.room_size = _space.room
		rv.damping = _space.damp
		rv.wet = _space.wet
		rv.predelay_msec = _space.pre
	_space_t -= delta
	if _space_t > 0.0:
		return
	_space_t = 0.25
	var cam := _listener()
	if cam == null or not cam.is_inside_tree() or cam.get_world_3d() == null:
		return
	var space := cam.get_world_3d().direct_space_state
	if space == null:
		return
	var ex := _exclude()
	var o := cam.global_position
	var up := _ray(space, o, o + Vector3(0, 30, 0), ex, 1 | AUDIO_LAYER)
	var dists: Array[float] = []
	var soft := 0
	var hits := 0
	var up_miss := 0
	for d in _RAY_DIRS:
		var h := _ray(space, o, o + d * 40.0, ex, 1 | AUDIO_LAYER)
		if h.is_empty() and d.y > 0.5:
			up_miss += 1
		if h:
			dists.append(o.distance_to(h.position))
			hits += 1
			if h.collider and h.collider.has_meta("surface") and str(h.collider.get_meta("surface")) == "carpet":
				soft += 1
		else:
			dists.append(40.0)
	var mean := 0.0
	var lo := 99.0
	var hi := 0.0
	for x in dists:
		mean += x
		lo = minf(lo, x)
		hi = maxf(hi, x)
	mean /= dists.size()
	var open := 1.0 - float(hits) / _RAY_DIRS.size()
	# No roof; or a roof with open air on several sides; or only a canopy overhead (the angled
	# rays up see sky past its edges): outdoors.
	if up.is_empty() or open >= 0.3 or up_miss >= 2:
		# Open sky. Some slap back off the buildings on a street, almost none in the open.
		var walls := clampf(1.0 - open, 0.0, 1.0)
		_space_target = {"room": 0.3 + 0.2 * walls, "damp": 0.8, "wet": 0.03 + 0.05 * walls, "pre": 35.0}
		if space_name != "outdoors" and OS.has_environment("SEEN_AUDIO_DBG"):
			print("AUDIO space outdoors walls %.2f" % walls)
		space_name = "outdoors"
		return
	var size := clampf((mean - 1.5) / 16.0, 0.0, 1.0)
	# Width across the narrowest pair of opposite rays: a corridor, a covered walkway or a
	# train carriage is long but narrow, and sounds like a corridor, not a hall.
	var width := 99.0
	for i in range(0, 8, 2):
		width = minf(width, dists[i] + dists[i + 1])
	if width < 4.0:
		size = minf(size, 0.42)
	var softness := float(soft) / maxf(1.0, hits)
	var wet := lerpf(0.06, 0.3, size) * (1.0 - 0.45 * softness)
	# A narrow corridor or stairwell rings more than its size says.
	if lo < 1.6 and hi > 9.0:
		wet += 0.05
	_space_target = {
		"room": lerpf(0.2, 0.93, size),
		"damp": clampf(lerpf(0.72, 0.3, size) + 0.2 * softness, 0.1, 0.95),
		"wet": clampf(wet, 0.04, 0.36),
		"pre": lerpf(8.0, 60.0, size),
	}
	var nm := "hall" if size > 0.6 else ("room" if size > 0.2 else "small room")
	if nm != space_name and OS.has_environment("SEEN_AUDIO_DBG"):
		print("AUDIO space %s mean %.1f open %.2f soft %.2f room %.2f wet %.2f at %s" % [nm, mean, open, softness, _space_target.room, _space_target.wet, o.snapped(Vector3.ONE)])
	space_name = nm


func _track(p: AudioStreamPlayer3D, volume_db: float, one_shot: bool) -> void:
	p.set_meta("base_db", volume_db)
	p.set_meta("base_hz", p.attenuation_filter_cutoff_hz)
	p.set_meta("one_shot", one_shot)
	p.set_meta("occl", -1.0)
	_placed.append(p)


## Ten times a second, check whether a wall stands between each placed sound and her ear.
func _update_occlusion(delta: float) -> void:
	_occl_t -= delta
	var check := _occl_t <= 0.0
	if check:
		_occl_t = 0.1
	var cam := _listener()
	var space: PhysicsDirectSpaceState3D = null
	if check and cam and cam.is_inside_tree() and cam.get_world_3d():
		space = cam.get_world_3d().direct_space_state
	var ex := _exclude() if space else []
	var keep: Array[AudioStreamPlayer3D] = []
	for p in _placed:
		if not is_instance_valid(p) or not p.is_inside_tree():
			continue
		keep.append(p)
		var occl: float = p.get_meta("occl")
		if space and p.playing:
			var to := p.global_position
			var from := cam.global_position
			var blocked := false
			if from.distance_to(to) < p.max_distance:
				# Aim a hair short of the source, so the wall it is mounted on doesn't count.
				var end := to + (from - to).normalized() * 0.35
				blocked = not _ray(space, from, end, ex).is_empty()
			var target := 1.0 if blocked else 0.0
			if OS.has_environment("SEEN_AUDIO_DBG") and occl >= 0.0 and (occl > 0.5) != (target > 0.5):
				print("AUDIO occlusion %s %s at %s" % [p.stream.resource_path.get_file(), "blocked" if blocked else "clear", to.snapped(Vector3.ONE * 0.1)])
			occl = target if occl < 0.0 else move_toward(occl, target, 0.35)
			p.set_meta("occl", occl)
		if occl < 0.0:
			continue
		var base_hz: float = p.get_meta("base_hz")
		p.attenuation_filter_cutoff_hz = lerpf(base_hz, OCCLUDED_HZ, occl)
		if p.get_meta("one_shot"):
			p.volume_db = float(p.get_meta("base_db")) + OCCLUDED_DB * occl
	_placed = keep
