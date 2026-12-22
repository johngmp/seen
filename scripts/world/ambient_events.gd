class_name AmbientEvents
extends Node
## Things that happen far away: thunder (with a lightning flash through the windows), a siren
## somewhere across the city, a dog. Random, rare, never during a scripted moment that silences
## the world (Audio.duck_all), and never twice in a row.

var level: Level
var flash: DirectionalLight3D
var outdoor := false
var _next := 0.0
var _last := ""
var _base_bg := 1.0


static func attach(lvl: Level, is_outdoor: bool) -> AmbientEvents:
	var a := AmbientEvents.new()
	a.name = "AmbientEvents"
	a.level = lvl
	a.outdoor = is_outdoor
	lvl.add_child(a)
	return a


func _ready() -> void:
	flash = DirectionalLight3D.new()
	flash.name = "Lightning"
	flash.light_color = Color(0.75, 0.82, 1.0)
	flash.light_energy = 0.0
	flash.shadow_enabled = true
	flash.rotation_degrees = Vector3(-38, 165, 0)
	flash.visible = false
	level.add_child(flash)
	if level.env:
		_base_bg = level.env.background_energy_multiplier
	_next = randf_range(25.0, 45.0)


func _process(delta: float) -> void:
	if not level.is_gameplay():
		return
	_next -= delta
	if _next > 0.0:
		return
	_next = randf_range(40.0, 90.0)
	var options := ["thunder", "thunder", "siren", "dog"] if outdoor else ["thunder", "thunder", "siren"]
	options.erase(_last)
	var pick: String = options[randi() % options.size()]
	_last = pick
	var cam := level.get_viewport().get_camera_3d()
	var here := cam.global_position if cam else Vector3.ZERO
	match pick:
		"thunder":
			lightning()
		"siren":
			var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
			Audio.play_at("siren_far", here + dir * 30.0 + Vector3(0, 8, 0), -14.0 if outdoor else -22.0, 0.03, 80.0, "Exterior")
		"dog":
			var dir2 := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
			Audio.play_at("dog_far", here + dir2 * 25.0, -16.0, 0.08, 60.0, "Exterior")


## A double flash, then the thunder a moment later, quieter the further away the strike.
func lightning() -> void:
	var far := randf() < 0.5
	flash.visible = true
	var peak := (1.4 if outdoor else 0.9) * (0.5 if far else 1.0)
	var t := create_tween()
	t.tween_property(flash, "light_energy", peak, 0.04)
	t.tween_property(flash, "light_energy", 0.1, 0.08)
	t.tween_property(flash, "light_energy", peak * 0.7, 0.05)
	t.tween_property(flash, "light_energy", 0.0, 0.35)
	t.tween_callback(func(): flash.visible = false)
	if level.env:
		var e := create_tween()
		e.tween_property(level.env, "background_energy_multiplier", _base_bg * 6.0, 0.04)
		e.tween_property(level.env, "background_energy_multiplier", _base_bg, 0.5)
	var delay := randf_range(1.2, 3.5) if far else randf_range(0.3, 1.0)
	get_tree().create_timer(delay, false).timeout.connect(func():
		if far:
			Audio.play("thunder_far", -12.0 if outdoor else -16.0, 0.06, "Exterior")
		else:
			Audio.play("thunder_roll", -8.0 if outdoor else -13.0, 0.04, "Exterior"))
