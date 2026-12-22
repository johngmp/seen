class_name LightZone
extends Area3D
## A motion-sensor lighting zone (DESIGN §7.1). Lights switch off after `timeout` seconds
## with no movement inside the zone, and flicker back on when the player moves in it.

signal switched(on: bool)

@export var zone_name := "A"
@export var timeout := 25.0

var lights: Array[Light3D] = []
var panel_material: StandardMaterial3D # shared emissive material of this zone's ceiling panels
var is_on := true
var locked := false # scripts can hold a zone on or off
var _idle := 0.0
var _player: Node3D
var _player_inside := false
var _energy := {}


static func create(parent: Node3D, name_: String, center: Vector3, size: Vector3) -> LightZone:
	var z := LightZone.new()
	z.zone_name = name_
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	z.add_child(cs)
	parent.add_child(z)
	z.position = center
	z.panel_material = StandardMaterial3D.new()
	z.panel_material.albedo_color = Color(0.92, 0.94, 0.96)
	z.panel_material.emission_enabled = true
	z.panel_material.emission = Color(0.86, 0.92, 1.0)
	z.panel_material.emission_energy_multiplier = 3.2
	z.panel_material.roughness = 0.4
	return z


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 # the player is on layer 2
	monitoring = true
	body_entered.connect(func(b): if b is Player: _player = b; _player_inside = true)
	body_exited.connect(func(b): if b is Player: _player_inside = false)


func add_light(l: Light3D) -> void:
	lights.append(l)
	_energy[l] = l.light_energy


func _physics_process(delta: float) -> void:
	if locked:
		return
	var moving := false
	if _player_inside and is_instance_valid(_player):
		moving = _player.velocity.length() > 0.15 or _player.get("busy_moving") == true
	if moving:
		_idle = 0.0
		if not is_on:
			switch_on()
	else:
		_idle += delta
		if is_on and _idle >= timeout:
			switch_off()


func switch_on(flicker := true) -> void:
	if is_on:
		return
	is_on = true
	_idle = 0.0
	switched.emit(true)
	if lights.size() > 0:
		Audio.play_at("lights_on", lights[0].global_position, -10.0)
	if flicker and not Game.settings.photosensitive:
		for i in 3:
			_apply(i % 2 == 0)
			await get_tree().create_timer(randf_range(0.04, 0.12), false).timeout
	_apply(true)


func switch_off() -> void:
	if not is_on:
		return
	is_on = false
	switched.emit(false)
	if lights.size() > 0:
		Audio.play_at("tick_relay", lights[0].global_position, -6.0)
	var tw := create_tween()
	tw.tween_method(_set_level, 1.0, 0.0, 0.6)


func force(on: bool, hold := false) -> void:
	locked = hold
	if on:
		switch_on()
	else:
		switch_off()
	_idle = 0.0


func set_instant(on: bool) -> void:
	is_on = on
	_idle = 0.0
	_apply(on)


func _apply(on: bool) -> void:
	_set_level(1.0 if on else 0.0)


func _set_level(v: float) -> void:
	for l in lights:
		if is_instance_valid(l):
			l.light_energy = _energy.get(l, 1.0) * v
			l.visible = v > 0.01
	if panel_material:
		panel_material.emission_energy_multiplier = 3.2 * v
		panel_material.albedo_color = Color(0.92, 0.94, 0.96) * (0.35 + 0.65 * v)
