class_name Vehicle
extends Node3D
## A bus or car that drives along the street with headlights, lit windows and an engine sound.
## Built from boxes: it is only ever seen moving past in the rain, at night.

var kind := "car"
var length := 4.4
var lights: Array[Light3D] = []
var _sound: AudioStreamPlayer3D
var driving := false


static func make(parent: Node3D, vehicle_kind: String, body_col := Color(0.18, 0.2, 0.22)) -> Vehicle:
	var v := Vehicle.new()
	v.kind = vehicle_kind
	parent.add_child(v)
	v._build(body_col)
	v.visible = false
	return v


func _build(body_col: Color) -> void:
	var paint := B.color(body_col, 0.25, 0.5)
	var dark := B.color(Color(0.02, 0.02, 0.025), 0.3)
	var tyre := B.color(Color(0.03, 0.03, 0.03), 0.8)
	var glass := B.color(Color(0.03, 0.035, 0.04), 0.05, 0.3)
	if kind == "bus":
		length = 11.5
		B.box(self, Vector3(length, 2.6, 2.5), Vector3(0, 1.75, 0), B.color(Color(0.75, 0.74, 0.7), 0.35, 0.3), false)
		# Lit window band down both sides, people-shaped gaps optional.
		var win := B.emissive(Color(1.0, 0.92, 0.75), 1.6)
		B.box(self, Vector3(length - 2.6, 1.0, 2.52), Vector3(-0.5, 2.25, 0), win, false)
		B.box(self, Vector3(0.05, 1.4, 2.2), Vector3(length * 0.5 + 0.01, 2.0, 0), glass, false)
		B.box(self, Vector3(length, 0.35, 2.52), Vector3(0, 0.62, 0), B.color(Color(0.55, 0.12, 0.1), 0.4, 0.3), false)
		# Destination sign
		B.box(self, Vector3(0.04, 0.28, 1.6), Vector3(length * 0.5 + 0.03, 2.85, 0), B.emissive(Color(1.0, 0.55, 0.1), 2.5), false)
		for x in [-3.6, 3.4]:
			for z in [-1.2, 1.2]:
				var w := B.cylinder(self, 0.5, 0.3, Vector3(x, 0.5, z), tyre)
				w.rotation.x = PI * 0.5
	else:
		length = 4.4
		B.box(self, Vector3(length, 0.7, 1.8), Vector3(0, 0.65, 0), paint, false)
		B.box(self, Vector3(2.3, 0.55, 1.65), Vector3(-0.2, 1.25, 0), glass, false)
		B.box(self, Vector3(2.2, 0.05, 1.6), Vector3(-0.2, 1.53, 0), paint, false)
		for x in [-1.35, 1.35]:
			for z in [-0.82, 0.82]:
				var w := B.cylinder(self, 0.33, 0.24, Vector3(x, 0.33, z), tyre)
				w.rotation.x = PI * 0.5
	# Headlights (front is +X) and tail lights.
	var hx := length * 0.5
	for z in [-0.7, 0.7]:
		B.box(self, Vector3(0.05, 0.14, 0.3), Vector3(hx + 0.01, 0.75, z), B.emissive(Color(1, 0.96, 0.85), 6.0), false)
		B.box(self, Vector3(0.05, 0.12, 0.25), Vector3(-hx - 0.01, 0.8, z), B.emissive(Color(1, 0.05, 0.02), 4.0), false)
	var beam := SpotLight3D.new()
	beam.light_color = Color(1, 0.95, 0.85)
	beam.light_energy = 9.0
	beam.spot_range = 28.0
	beam.spot_angle = 32.0
	beam.shadow_enabled = false
	add_child(beam)
	beam.position = Vector3(hx + 0.2, 0.8, 0)
	beam.rotation_degrees = Vector3(-6, -90, 0)
	lights.append(beam)
	var glow := OmniLight3D.new()
	glow.light_color = Color(1.0, 0.85, 0.6) if kind == "bus" else Color(1, 0.2, 0.1)
	glow.light_energy = 1.5 if kind == "bus" else 0.6
	glow.omni_range = 6.0 if kind == "bus" else 3.0
	add_child(glow)
	glow.position = Vector3(0 if kind == "bus" else -hx - 0.5, 1.6 if kind == "bus" else 0.8, 0)
	lights.append(glow)
	var shade := dark
	B.box(self, Vector3(length * 0.96, 0.08, 1.7), Vector3(0, 0.12, 0), shade, false)


## Drive from x0 to x1 along the lane at z. Direction comes from the sign of x1 - x0.
func drive(x0: float, x1: float, z: float, speed := 11.0, y := 0.0) -> void:
	driving = true
	visible = true
	rotation.y = 0.0 if x1 > x0 else PI
	position = Vector3(x0, y, z)
	if _sound == null:
		_sound = AudioStreamPlayer3D.new()
		_sound.bus = "SFX"
		_sound.max_distance = 80.0
		_sound.unit_size = 6.0
		_sound.volume_db = -9.0 # passing close: heard over the rain, still under the scares
		add_child(_sound)
	_sound.stream = Audio._make_looping(Audio.stream("bus_loop" if kind == "bus" else "car_loop"))
	var t := absf(x1 - x0) / speed
	var tw := create_tween()
	tw.tween_property(self, "position:x", x1, t)
	_sound.play()
	_doppler_on()
	await tw.finished
	_sound.stop()
	visible = false
	driving = false


## Drive through a list of points (turning to face each leg), then disappear.
func drive_path(points: Array, speed := 10.0, y := 0.0) -> void:
	if points.size() < 2:
		return
	driving = true
	visible = true
	position = Vector3(points[0].x, y, points[0].z)
	if _sound == null:
		_sound = AudioStreamPlayer3D.new()
		_sound.bus = "SFX"
		_sound.max_distance = 80.0
		_sound.unit_size = 6.0
		_sound.volume_db = -9.0 # passing close: heard over the rain, still under the scares
		add_child(_sound)
	_sound.stream = Audio._make_looping(Audio.stream("bus_loop" if kind == "bus" else "car_loop"))
	_sound.play()
	_doppler_on()
	for i in range(1, points.size()):
		var a: Vector3 = position
		var b := Vector3(points[i].x, y, points[i].z)
		var d := b - a
		if d.length() < 0.01:
			continue
		var yaw := atan2(-d.z, d.x)
		var tw := create_tween().set_parallel()
		tw.tween_property(self, "rotation:y", rotation.y + angle_difference(rotation.y, yaw), 0.6 if i > 1 else 0.01)
		tw.tween_property(self, "position", b, d.length() / speed)
		await tw.finished
	_sound.stop()
	visible = false
	driving = false


## The engine note bends as the car passes. Switched on a couple of frames after the car is
## placed at its start, so the jump there doesn't count as speed.
func _doppler_on() -> void:
	_sound.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_DISABLED
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(_sound):
		_sound.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
