extends Node
## Sound playback: one-shots (2D and 3D), named loops with fades, footsteps,
## and the intensity-driven drone layers ("fear emitter" mixing, DESIGN §12).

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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for bus in ["Music", "SFX", "Ambience", "Stinger", "Phone", "Voice"]:
		if AudioServer.get_bus_index(bus) == -1:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, "Master")
	# A gentle reverb on SFX helps interiors feel like real rooms.
	var sfx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx) == 0:
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.45
		rv.damping = 0.6
		rv.wet = 0.12
		rv.dry = 1.0
		AudioServer.add_bus_effect(sfx, rv)
	var amb := AudioServer.get_bus_index("Ambience")
	if AudioServer.get_bus_effect_count(amb) == 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20000
		AudioServer.add_bus_effect(amb, lp)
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
	# A limiter on the master bus keeps stingers, thunder and rain from clipping together.
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -0.5
		AudioServer.add_bus_effect(0, lim)
	Game.apply_audio_settings()


func _process(delta: float) -> void:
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
	for pattern in [SYNTH, SFX_OGG, SFX_WAV]:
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
	var s := stream(name)
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.bus = bus
	add_child(p)
	p.play()
	p.finished.connect(p.queue_free)
	return p


func play_at(name: String, pos: Vector3, volume_db := 0.0, pitch_var := 0.05, max_distance := 40.0, bus := "SFX") -> AudioStreamPlayer3D:
	var s := stream(name)
	if s == null:
		return null
	var tree := get_tree()
	var parent: Node = tree.current_scene if tree.current_scene else self
	var p := AudioStreamPlayer3D.new()
	p.stream = s
	p.volume_db = volume_db
	p.unit_size = 4.0
	p.max_distance = max_distance
	p.pitch_scale = 1.0 + randf_range(-pitch_var, pitch_var)
	p.bus = bus
	p.attenuation_filter_cutoff_hz = 9000
	parent.add_child(p)
	p.global_position = pos
	p.play()
	p.finished.connect(p.queue_free)
	return p


func stinger(volume_db := 0.0) -> void:
	play("stinger", volume_db, 0.0, "Stinger")


func step(surface: String, pos = null, volume_db := 0.0) -> void:
	var list: Array = STEPS.get(surface, STEPS["hard"])
	var idx := randi() % list.size()
	if _last_step.get(surface, -1) == idx:
		idx = (idx + 1) % list.size()
	_last_step[surface] = idx
	if pos == null:
		play(list[idx], volume_db, 0.06)
	else:
		play_at(list[idx], pos, volume_db, 0.06, 45.0 if surface == "run" else 30.0)


# ---------------------------------------------------------------- loops

func loop(id: String, name: String, volume_db := 0.0, fade := 1.0, bus := "Ambience") -> AudioStreamPlayer:
	if _loops.has(id) and is_instance_valid(_loops[id]):
		var existing = _loops[id]
		_fade(existing, volume_db, fade)
		return existing if existing is AudioStreamPlayer else null
	var s := stream(name)
	if s == null:
		return null
	var p := AudioStreamPlayer.new()
	p.stream = _make_looping(s)
	p.bus = bus
	p.volume_db = -60.0 if fade > 0.0 else volume_db
	add_child(p)
	p.play(randf() * max(0.0, s.get_length() - 0.5) if name.begins_with("rain") or name.begins_with("hum") else 0.0)
	_loops[id] = p
	if fade > 0.0:
		_fade(p, volume_db, fade)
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
	p.volume_db = volume_db
	p.max_distance = max_distance
	p.unit_size = 3.0
	var tree := get_tree()
	(tree.current_scene if tree.current_scene else self).add_child(p)
	p.global_position = pos
	p.play(randf() * max(0.0, s.get_length() - 0.5))
	_loops[id] = p
	return p


func stop_loop(id: String, fade := 1.0) -> void:
	if not _loops.has(id):
		return
	var p = _loops[id]
	_loops.erase(id)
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
		_fade(_loops[id], volume_db, fade)


func _set_loop_volume(id: String, volume_db: float) -> void:
	if _loops.has(id) and is_instance_valid(_loops[id]):
		_loops[id].volume_db = volume_db


func _fade(p: Node, volume_db: float, time: float) -> void:
	if time <= 0.0:
		p.volume_db = volume_db
		return
	var tw := create_tween()
	tw.tween_property(p, "volume_db", volume_db, time)


## Silence the ambience for a moment before a scare (DESIGN §12.2, "silence before peaks").
func duck_all(to_db := -40.0, time := 0.6) -> void:
	var amb := AudioServer.get_bus_index("Ambience")
	var tw := create_tween()
	tw.tween_method(func(v): AudioServer.set_bus_volume_db(amb, v), AudioServer.get_bus_volume_db(amb), to_db, time)


func unduck_all(time := 2.0) -> void:
	var amb := AudioServer.get_bus_index("Ambience")
	var tw := create_tween()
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
