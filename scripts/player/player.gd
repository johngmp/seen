class_name Player
extends CharacterBody3D
## Nora, first person (DESIGN §10). Movement speeds, stamina and adrenaline, footsteps by
## surface, interaction (press or hold), the phone, look-back, hold breath, struggle and hurt.

signal noise(pos: Vector3, radius: float)
signal interacted(target: Node)
signal struggle_finished
signal stepped(surface: String, speed: float)
signal looked_back

const WALK := 1.8
const SLOW := 1.0
const SPRINT := 4.3
const CROUCH := 0.9
const JOG := 3.2
const HURT_SPRINT := 3.6
const STAND_EYE := 1.62
const CROUCH_EYE := 1.0
const REACH := 2.2

var head: Node3D
var cam: Camera3D
var phone: Phone
var ray: RayCast3D
var shape: CollisionShape3D
var capsule: CapsuleShape3D

## Control locks. `frozen` blocks moving and looking; `move_locked` blocks only moving.
var frozen := false
var move_locked := false
var look_locked := false
var can_sprint := true
var speed_scale := 1.0
var adrenaline := false
var busy_moving := false # set by scripted actions so light zones treat her as moving
var hidden := false
var _axis_held := {}
var eye_override := -1.0 # e.g. seated eye height

var stamina := 1.0
var _exhausted := false
var _sprint_time := 0.0
var hurt_time := 0.0
var crouching := false
var holding_breath := false
var breath := 1.0

var yaw := 0.0
var pitch := 0.0
var _look_back := 0.0
var _bob_phase := 0.0
var _step_dist := 0.0
var _shake := 0.0
var _shake_offset := Vector3.ZERO
var _eye := STAND_EYE
var _breathing_heavy := false
var _stumble := 0.0 # seconds left of a stumble (SCARE-PASS item 10)
var _dip := 0.0
var _fear_breath: Array = [null, null] # the uneasy and panicked breath loops (item 6)

var _target: Interactable
var _hold := 0.0
var _hold_released := true

var _struggling := false
var _struggle_progress := 0.0
var _struggle_last := ""
var _struggle_hold := 0.0
var _forced_look_tween: Tween


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.3
	floor_max_angle = deg_to_rad(50)
	add_to_group("player")

	capsule = CapsuleShape3D.new()
	capsule.radius = 0.3
	capsule.height = 1.7
	shape = CollisionShape3D.new()
	shape.shape = capsule
	shape.position.y = 0.85
	add_child(shape)

	head = Node3D.new()
	head.position.y = STAND_EYE
	add_child(head)
	cam = Camera3D.new()
	cam.near = 0.03
	cam.far = 400.0
	cam.fov = Game.settings.fov
	cam.cull_mask = 1 | 2 | 4 # world, characters, first-person (phone)
	head.add_child(cam)
	cam.make_current()

	ray = RayCast3D.new()
	ray.target_position = Vector3(0, 0, -REACH)
	ray.collision_mask = 1 | Interactable.LAYER
	ray.collide_with_areas = true
	ray.collide_with_bodies = true
	ray.add_exception(self)
	cam.add_child(ray)

	phone = Phone.new()
	phone.setup(self, cam)
	cam.add_child(phone)
	phone.attach_flashlight(cam)

	yaw = rotation.y
	rotation = Vector3.ZERO
	Game.settings_changed.connect(func(): cam.fov = Game.settings.fov)


## Place the player and point the view (degrees).
func place(pos: Vector3, yaw_deg: float, pitch_deg := 0.0) -> void:
	global_position = pos
	yaw = deg_to_rad(yaw_deg)
	pitch = deg_to_rad(pitch_deg)
	velocity = Vector3.ZERO
	_apply_look()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if not frozen and not look_locked:
			var s: float = Game.settings.mouse_sensitivity * 0.01
			yaw -= event.relative.x * s
			var inv := -1.0 if Game.settings.invert_y else 1.0
			pitch = clamp(pitch - event.relative.y * s * inv, deg_to_rad(-85), deg_to_rad(85))
		return
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if not get_tree().paused:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if _struggling:
		_struggle_input(event)
		return
	if frozen:
		return
	for a in ["phone", "flashlight", "phone_camera", "phone_flip", "phone_scroll_up", "phone_scroll_down", "phone_next_thread"]:
		if event is InputEventJoypadMotion and event.is_action(a):
			# A trigger sends motion events the whole time it is held: act once per pull.
			if event.is_action_released(a):
				_axis_held.erase(a)
				continue
			if _axis_held.has(a) or not event.is_action_pressed(a):
				continue
			_axis_held[a] = true
		elif not event.is_action_pressed(a):
			continue
		if a == "phone_flip" and hidden:
			continue # on a controller, holding your breath shares this button
		phone.handle_action(a)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("phone_primary") and phone.raised and not phone.has_meta("ringing"):
		phone.handle_action("phone_primary")
		return
	if event.is_action_pressed("interact"):
		if phone.raised and phone._pending_reply.has(phone.current_thread):
			phone.handle_action("interact")
			_hold_released = false
			return
		_hold_released = true
	if event.is_action_pressed("crouch"):
		_set_crouch(not crouching)


func _physics_process(delta: float) -> void:
	if not frozen and not look_locked:
		# Right stick: a round dead zone (no snapping to straight lines) and a curve, so small
		# movements aim finely and a full push still turns quickly.
		var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.14)
		if stick != Vector2.ZERO:
			stick = stick.normalized() * pow(stick.length(), 1.8)
			var s: float = Game.settings.mouse_sensitivity * 2.2 * delta * 10.0
			yaw -= stick.x * s
			pitch = clamp(pitch - stick.y * s * (-1.0 if Game.settings.invert_y else 1.0), deg_to_rad(-85), deg_to_rad(85))

	# Look back (Q): a quick glance over the shoulder while held.
	var want_back := 1.0 if (Input.is_action_pressed("look_back") and not frozen and not _struggling) else 0.0
	if want_back > 0.0 and Input.is_action_just_pressed("look_back"):
		looked_back.emit()
	_look_back = move_toward(_look_back, want_back, delta / 0.35)

	_move(delta)
	_camera_feel(delta)
	_apply_look()
	_interaction(delta)
	_breath_and_hurt(delta)


func _apply_look() -> void:
	rotation.y = yaw
	var back := smoothstep(0.0, 1.0, _look_back)
	head.rotation = Vector3(pitch * (1.0 - back * 0.6), deg_to_rad(155.0) * back, 0)


func _set_crouch(on: bool) -> void:
	if not on:
		# Only stand if there is room above.
		var q := PhysicsShapeQueryParameters3D.new()
		var s := _stand_shape()
		q.shape = s
		q.transform = Transform3D(Basis(), global_position + Vector3(0, 0.85, 0))
		q.collision_mask = 1
		q.exclude = [get_rid()]
		if get_world_3d().direct_space_state.intersect_shape(q, 1).size() > 0:
			return
	crouching = on
	capsule.height = 1.1 if on else 1.7
	shape.position.y = capsule.height * 0.5


func _stand_shape() -> CapsuleShape3D:
	var c := CapsuleShape3D.new()
	c.radius = 0.28
	c.height = 1.66
	return c


## A held action, or with "toggle instead of holding" on, one that each press turns on or off.
var _toggled := {}
var _hold_auto := false
var _toggle_frame := {}
func held(action: String) -> bool:
	if not Game.settings.get("toggle_holds", false):
		return Input.is_action_pressed(action)
	var f := Engine.get_physics_frames() if Engine.is_in_physics_frame() else Engine.get_process_frames()
	if Input.is_action_just_pressed(action) and _toggle_frame.get(action, -1) != f:
		_toggle_frame[action] = f
		_toggled[action] = not _toggled.get(action, false)
	return _toggled.get(action, false)


func release_toggle(action: String) -> void:
	_toggled[action] = false


func current_speed_cap() -> float:
	if crouching:
		return CROUCH
	if held("slow_walk"):
		return SLOW
	return WALK


func _move(delta: float) -> void:
	if frozen:
		velocity = Vector3.ZERO
		return
	var input := Vector2.ZERO
	if not frozen and not move_locked and not _struggling:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var dir := (Basis(Vector3.UP, yaw) * Vector3(input.x, 0, input.y))
	if dir.length() > 1.0:
		dir = dir.normalized()

	var target_speed := current_speed_cap()
	var sprinting := false
	if input.length() < 0.3 or crouching:
		release_toggle("sprint") # a toggled run ends when she stops
	var wants_sprint := held("sprint") and can_sprint and not crouching and input.y < 0.2 and input.length() > 0.3
	if wants_sprint and not _exhausted:
		sprinting = true
		target_speed = HURT_SPRINT if hurt_time > 0.0 else SPRINT
	elif wants_sprint and _exhausted and adrenaline:
		target_speed = JOG
	target_speed *= speed_scale
	if _stumble > 0.0:
		_stumble = max(0.0, _stumble - delta)
		target_speed *= 0.45

	# Stamina (§10): 6 s, recovers in 8 s; adrenaline 25 s and twice as fast.
	if sprinting and velocity.length() > 1.0:
		stamina -= delta / (25.0 if adrenaline else 6.0)
		_sprint_time += delta
		if stamina <= 0.0:
			stamina = 0.0
			_exhausted = true
	else:
		_sprint_time = max(0.0, _sprint_time - delta * 0.5)
		stamina = min(1.0, stamina + delta / (4.0 if adrenaline else 8.0))
		if _exhausted and stamina > 0.35:
			_exhausted = false

	var hv := Vector3(velocity.x, 0, velocity.z)
	var accel := 10.0 if dir.length() > 0.01 else 12.0
	hv = hv.lerp(dir * target_speed, clamp(accel * delta, 0.0, 1.0))
	velocity.x = hv.x
	velocity.z = hv.z
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	else:
		velocity.y = -0.5
	move_and_slide()

	# Footsteps and noise.
	var speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and speed > 0.3:
		_step_dist += speed * delta
		var stride := 0.62 if speed < 2.0 else (0.8 if speed < 3.5 else 0.95)
		_bob_phase += speed * delta / stride * PI
		if _step_dist >= stride:
			_step_dist = 0.0
			var vol := -14.0 if speed < 1.2 else (-8.0 if speed < 2.5 else -2.0)
			var surf := _floor_surface()
			Audio.step(surf, null, vol)
			stepped.emit(surf, speed)
			var radius := 2.0 if speed < 1.2 else (6.0 if speed < 2.5 else 15.0)
			noise.emit(global_position, radius)
	else:
		_step_dist = 0.6


func _floor_surface() -> String:
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		if c.get_normal().y > 0.6:
			var col := c.get_collider()
			if col and col.has_meta("surface"):
				return col.get_meta("surface")
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.2, 0), global_position + Vector3(0, -0.4, 0), 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit and hit.collider.has_meta("surface"):
		return hit.collider.get_meta("surface")
	return "hard"


func _camera_feel(delta: float) -> void:
	var target_eye := CROUCH_EYE if crouching else STAND_EYE
	if eye_override > 0.0:
		target_eye = eye_override
	_eye = lerp(_eye, target_eye, clamp(delta * 8.0, 0.0, 1.0))
	var speed := Vector2(velocity.x, velocity.z).length()
	var bob := Vector3.ZERO
	if Game.settings.head_bob and is_on_floor():
		var amt: float = clamp(speed / SPRINT, 0.0, 1.0)
		bob.y = sin(_bob_phase * 2.0) * 0.035 * amt
		bob.x = cos(_bob_phase) * 0.025 * amt
	# Breathing sway grows with exertion.
	var exert := 1.0 - stamina
	# Advance the breath by its own rate each frame. (sin(clock * rate) made the phase race whenever
	# the rate changed, e.g. while stamina recovered after a sprint: a fast camera shudder that grew
	# the longer the game had been running.)
	_breath_phase = fmod(_breath_phase + delta * (1.4 + exert * 2.5), TAU)
	bob.y += sin(_breath_phase) * (0.004 + exert * 0.012)
	if _shake > 0.0 and Game.settings.camera_shake:
		_shake = max(0.0, _shake - delta * 1.5)
		_shake_offset = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * _shake * 0.05
	else:
		_shake_offset = Vector3.ZERO
	# A stumble: the view drops and comes back up (gentler with camera shake off).
	_dip = move_toward(_dip, 0.0, delta * 0.5)
	bob.y -= sin(clampf(_dip / 0.6, 0.0, 1.0) * PI) * (0.14 if Game.settings.camera_shake else 0.05)
	_reach_t = move_toward(_reach_t, 0.0, delta * 1.6)
	head.position = Vector3(0, _eye, 0) + bob + _shake_offset + _reach * sin(_reach_t * PI)


var _reach := Vector3.ZERO
var _reach_t := 0.0
var _breath_phase := 0.0


func shake(amount := 0.6) -> void:
	_shake = max(_shake, amount)
	Game.rumble(clampf(amount * 0.5, 0.0, 1.0), clampf(amount * 0.8, 0.0, 1.0), 0.12 + amount * 0.25)


## Can she stumble right now? Only at a full sprint on open ground, never mid-action.
func can_stumble() -> bool:
	return (is_on_floor() and not frozen and not move_locked and not hidden and not _struggling
		and _stumble <= 0.0 and Vector2(velocity.x, velocity.z).length() > 3.6)


## A stumble mid-chase (item 10): a camera dip, a gasp and half a second at under half speed.
func stumble() -> void:
	_stumble = 0.5
	_dip = 0.6
	pitch = clamp(pitch - deg_to_rad(6.0), deg_to_rad(-85), deg_to_rad(85))
	Audio.play("gasp", -4.0, 0.06, "Body")
	Audio.step(_floor_surface(), null, 0.0)
	shake(0.25)


func _interaction(delta: float) -> void:
	var t: Interactable = null
	if not frozen and not _struggling:
		ray.force_raycast_update()
		var c := ray.get_collider()
		if c is Interactable and c.enabled and c.prompt != "":
			if cam.global_position.distance_to(ray.get_collision_point()) <= c.max_distance:
				t = c
	if t != _target:
		_target = t
		_hold = 0.0
		_hold_auto = false
	if _target == null:
		Hud.set_prompt("", 0.0, false)
		return
	var pressed := Input.is_action_pressed("interact") and _hold_released
	if _target.hold_time <= 0.0:
		Hud.set_prompt(Game.key_name("interact") + "   " + _target.prompt, 0.0, true)
		if Input.is_action_just_pressed("interact") and _hold_released:
			_use(_target)
	else:
		# Toggle mode: one press starts the action and it fills by itself (press again to stop).
		if Game.settings.get("toggle_holds", false) and Input.is_action_just_pressed("interact") and _hold_released:
			_hold_auto = not _hold_auto
		if _hold_auto:
			pressed = true
		if pressed:
			_hold += delta / _target.hold_time
			busy_moving = true
			_target.hold_progress.emit(_hold)
			if _hold >= 1.0:
				_hold = 0.0
				_hold_auto = false
				busy_moving = false
				_hold_released = false
				_use(_target)
				if _target == null:
					return # a one-shot action is done: no prompt left to draw
		else:
			if _hold > 0.0:
				busy_moving = false
			_hold = 0.0
		var verb := "Press " if Game.settings.get("toggle_holds", false) else "Hold "
		Hud.set_prompt(verb + Game.key_name("interact") + "   " + _target.prompt, _hold, true)
	if not Input.is_action_pressed("interact"):
		_hold_released = true


func _use(t: Interactable) -> void:
	# She leans in to what she reaches for: the view dips a little toward it and back.
	var to := t.global_position - head.global_position
	var flat := Vector3(to.x, 0.0, to.z)
	if flat.length() > 0.05:
		_reach = (global_basis.inverse() * flat.normalized()) * 0.07
		_reach.y = clampf(to.y, -0.6, 0.2) * 0.08
		_reach_t = 1.0
	t.use(self)
	interacted.emit(t)
	if t.one_shot or not t.enabled:
		_target = null
		Hud.set_prompt("", 0.0, false)


## Her breath follows menace (item 6): shallow and quick when he is near, ragged when he is close.
## Silent while she runs (the heavy breathing covers it), holds her breath or fights him off.
func _breath_fear(delta: float) -> void:
	var f: float = maxf(Hud.menace, Hud.fear)
	if _breathing_heavy or holding_breath or _struggling:
		f = 0.0
	var vols := [
		lerpf(-34.0, -15.0, clampf((f - 0.3) / 0.35, 0.0, 1.0)) if f > 0.3 else -80.0,
		lerpf(-34.0, -11.0, clampf((f - 0.62) / 0.33, 0.0, 1.0)) if f > 0.62 else -80.0,
	]
	var names := ["breath_uneasy", "breath_panic"]
	for i in 2:
		var p = _fear_breath[i]
		if vols[i] > -79.0:
			if p == null or not is_instance_valid(p):
				p = Audio.loop("fear_breath_%d" % i, names[i], -60.0, 0.0, "Body")
				_fear_breath[i] = p
			if p:
				p.volume_db = move_toward(p.volume_db, vols[i], delta * 12.0)
		elif p != null and is_instance_valid(p):
			p.volume_db = move_toward(p.volume_db, -60.0, delta * 20.0)
			if p.volume_db <= -59.0:
				Audio.stop_loop("fear_breath_%d" % i, 0.0)
				_fear_breath[i] = null


func _breath_and_hurt(delta: float) -> void:
	_breath_fear(delta)
	var heavy := (_sprint_time > 4.0 or _exhausted) and not holding_breath
	if heavy != _breathing_heavy:
		_breathing_heavy = heavy
		if heavy:
			Audio.loop("player_breath", "breathing_heavy", -10.0, 0.6, "Body")
		else:
			Audio.stop_loop("player_breath", 2.5)
	if hurt_time > 0.0:
		hurt_time = max(0.0, hurt_time - delta)
		Hud.hurt = clamp(hurt_time / 15.0, 0.0, 1.0)
		if hurt_time <= 0.0:
			Audio.stop_loop("heartbeat", 3.0)
	# Hold breath while hiding (§10): up to 8 s, then a loud gasp. Fear shortens it (to about
	# 5.6 s with him right there): her body won't do what she tells it to.
	if not hidden:
		release_toggle("hold_breath")
	if hidden and held("hold_breath") and breath > 0.0:
		if not holding_breath:
			holding_breath = true
			Audio.duck_all(-12.0, 0.5)
			Audio.set_inner(true, 0.6)
		breath -= delta / (8.0 * lerpf(1.0, 0.7, clampf(maxf(Hud.menace, Hud.fear), 0.0, 1.0)))
		if breath <= 0.0:
			breath = 0.0
			release_toggle("hold_breath")
			holding_breath = false
			Audio.unduck_all(0.5)
			Audio.set_inner(false, 0.2)
			Audio.play("breathing_heavy", 0.0, 0.04, "Body")
			noise.emit(global_position, 8.0)
	else:
		if holding_breath:
			holding_breath = false
			Audio.unduck_all(1.0)
			Audio.set_inner(false, 0.8)
		breath = min(1.0, breath + delta / 6.0)


# ---------------------------------------------------------------- scripted helpers

## Turn the view toward a world point over `time` seconds.
func look_toward(point: Vector3, time := 0.8) -> void:
	var to := point - cam.global_position
	var target_yaw := atan2(-to.x, -to.z)
	var target_pitch := atan2(to.y, Vector2(to.x, to.z).length())
	# Shortest way round.
	var dy := wrapf(target_yaw - yaw, -PI, PI)
	if _forced_look_tween:
		_forced_look_tween.kill()
	_forced_look_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_forced_look_tween.tween_property(self, "yaw", yaw + dy, time)
	_forced_look_tween.tween_property(self, "pitch", target_pitch, time)
	await _forced_look_tween.finished


func set_hurt(seconds := 15.0) -> void:
	hurt_time = seconds
	Audio.loop("heartbeat", "heartbeat_fast", -6.0, 0.3, "Body")


## First catch in an encounter (§11): alternate two keys (or hold) to break free.
func struggle() -> void:
	_struggling = true
	_struggle_progress = 0.0
	_struggle_last = ""
	_struggle_hold = 0.0
	velocity = Vector3.ZERO
	if phone.raised:
		phone.lower()
	shake(1.0)
	Hud.fear = 1.0
	Audio.loop("struggle_breath", "breathing_heavy", 0.0, 0.1, "SFX")
	Hud.show_struggle(true, _struggle_keys(), 0.0)
	_grab_hands(true)
	await struggle_finished
	_grab_hands(false)
	Hud.show_struggle(false)
	Audio.stop_loop("struggle_breath", 1.5)
	set_hurt(15.0)


## His gloved hands come up into her view and clutch at her while she fights him off (a posed
## cut of his own model, tools/make_hand.py; in Godot x is the thumb side, -z the fingers, +y the
## palm). The left is the right one mirrored.
var _hands: Array[Node3D] = []
func _grab_hands(on: bool) -> void:
	if not on:
		for h in _hands:
			if is_instance_valid(h):
				var tw := h.create_tween()
				tw.tween_property(h, "position", h.position + Vector3(0, -0.35, 0.1), 0.25).set_ease(Tween.EASE_IN)
				tw.tween_callback(h.queue_free)
		_hands.clear()
		return
	var hs: PackedScene = load("res://assets/characters/people/evan_hand.glb")
	if hs == null:
		return
	var fingers := Vector3(-0.5, 0.7, -0.5).normalized() # in, up and away: the forearm leaves the frame low
	var palm := Vector3(0.1, 0.0, 1.0) # toward her
	palm = (palm - fingers * palm.dot(fingers)).normalized()
	var b := Basis(fingers.cross(palm), palm, -fingers)
	var wrist := Vector3(0.27, -0.26, -0.34)
	var mirror := Basis.from_scale(Vector3(-1, 1, 1))
	for side in [1, -1]:
		var h: Node3D = hs.instantiate()
		cam.add_child(h)
		h.basis = b if side == 1 else mirror * b
		var p := wrist if side == 1 else mirror * wrist
		h.position = p + Vector3(0, -0.3, 0.1)
		h.set_meta("rest", p)
		for mi in h.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).layers = 4
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# As dark as he looks in the world: black leather gloves, charcoal wool.
			var glove := String(mi.name).to_lower().contains("glove")
			for si in (mi as MeshInstance3D).mesh.get_surface_count():
				var src := (mi as MeshInstance3D).mesh.surface_get_material(si) as StandardMaterial3D
				if src:
					var dm := src.duplicate() as StandardMaterial3D
					dm.albedo_color = src.albedo_color * Color(0.22, 0.22, 0.24) if glove else src.albedo_color * Color(0.4, 0.4, 0.42)
					dm.roughness = 0.42 if glove else 0.9
					(mi as MeshInstance3D).set_surface_override_material(si, dm)
		var tw := h.create_tween()
		tw.tween_property(h, "position", p, 0.12 + 0.05 * float(side < 0)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		_hands.append(h)


## What the struggle prompt asks for, on the device in use and with the player's own keys.
func _struggle_keys() -> String:
	if Game.settings.struggle_hold:
		return "Hold  " + Game.key_name("interact", true)
	if Game.using_pad:
		return "Mash  LB  /  RB"
	return "Mash  %s  /  %s" % [Game.key_name("move_left", true), Game.key_name("move_right", true)]


func _struggle_input(event: InputEvent) -> void:
	if Game.settings.struggle_hold:
		return # handled in _process via held key
	for a in ["struggle_a", "struggle_b"]:
		if event.is_action_pressed(a) and a != _struggle_last:
			_struggle_last = a
			_struggle_progress += 0.1
			shake(0.5)
			Audio.play("hit_02", -18.0, 0.15)
			Hud.show_struggle(true, _struggle_keys(), _struggle_progress)
			if _struggle_progress >= 1.0:
				_end_struggle()


func _process(delta: float) -> void:
	if _struggling:
		var t := Time.get_ticks_msec() * 0.001
		for i in _hands.size():
			var h := _hands[i]
			if is_instance_valid(h) and h.has_meta("rest"):
				var pull := (1.0 - _struggle_progress) * 0.05 # he lets go as she wins
				var rest: Vector3 = h.get_meta("rest")
				h.position = h.position.lerp(rest + Vector3(sin(t * 23.0 + i * 2.0) * 0.012, cos(t * 19.0 + i) * 0.01 + pull * sin(t * 7.0 + i), -pull), clampf(delta * 18.0, 0.0, 1.0))
	if _struggling and Game.settings.struggle_hold:
		if Input.is_action_pressed("interact"):
			_struggle_progress += delta / 2.0
			shake(0.3)
			Hud.show_struggle(true, _struggle_keys(), _struggle_progress)
			if _struggle_progress >= 1.0:
				_end_struggle()


func _end_struggle() -> void:
	if not _struggling:
		return
	_struggling = false
	Audio.play("slam_01", -6.0)
	shake(0.8)
	struggle_finished.emit()
