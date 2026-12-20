class_name Stalker
extends CharacterBody3D
## The man in the grey coat (DESIGN §4, §9): Evan, a MakeHuman character in a long charcoal
## coat with the hood up (see Person). Moves on the navigation mesh, hears and sees the
## player, and turns his head toward her.

signal reached
signal caught_player
signal lost_player


enum Mode { ABSENT, IDLE, WALK, APPROACH, CHASE, SEARCH }

var mode := Mode.ABSENT
var player: Player
var skeleton: Skeleton3D
var anim: AnimationPlayer
var agent: NavigationAgent3D
var look_mod: LookAtModifier3D
var look_target: Node3D
var model: Node3D

var walk_speed := 1.1
var chase_gap := 6.0
var chase_speed_scale := 1.0
var catch_distance := 0.95
var stunned := 0.0
var look_at_player := false
var look_point = null # a fixed world point to look at, overrides look_at_player
var footsteps := true
var _goal := Vector3.ZERO
var _use_nav := true
var _step_t := 0.0
var _anim_name := ""
var _last_seen := 0.0
var _hood_up := true


func _ready() -> void:
	collision_layer = 16
	collision_mask = 1
	add_to_group("stalker")

	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.85
	var cs := CollisionShape3D.new()
	cs.shape = cap
	cs.position.y = 0.925
	add_child(cs)

	look_target = Node3D.new()
	add_child(look_target)
	look_target.top_level = true
	_make_model("evan")

	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.5
	agent.target_desired_distance = 0.4
	agent.radius = 0.35
	agent.height = 1.85
	add_child(agent)

	play("Idle")
	hide_now()


func _make_model(kind: String) -> void:
	var influence := 0.0
	if model:
		influence = look_mod.influence
		model.queue_free()
	model = Person.make(kind)
	add_child(model)
	skeleton = Person.skeleton_of(model)
	anim = Person.player_of(model)
	_set_layers(model, 2)
	look_mod = LookAtModifier3D.new()
	look_mod.bone_name = "Head"
	look_mod.forward_axis = SkeletonModifier3D.BONE_AXIS_PLUS_Z
	look_mod.primary_rotation_axis = Vector3.AXIS_Y
	look_mod.use_angle_limitation = true
	look_mod.primary_limit_angle = deg_to_rad(140)
	look_mod.secondary_limit_angle = deg_to_rad(70)
	look_mod.duration = 0.6
	look_mod.influence = influence
	skeleton.add_child(look_mod)
	look_mod.target_node = look_mod.get_path_to(look_target)
	if _anim_name != "":
		var a := _anim_name
		_anim_name = ""
		play(a, 0.0)


## The reveal (DESIGN §7.5): the hood falls back and it's Evan.
func set_hood(up: bool) -> void:
	if up == _hood_up:
		return
	_hood_up = up
	_make_model("evan" if up else "evan_bare")


func _attach(bone: String, node: Node3D, offset: Vector3) -> void:
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skeleton.add_child(ba)
	node.position = offset
	ba.add_child(node)


func _set_layers(n: Node, l: int) -> void:
	if n is VisualInstance3D:
		n.layers = l
	if n is GeometryInstance3D:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	for c in n.get_children():
		_set_layers(c, l)


# ---------------------------------------------------------------- control

func play(a: String, blend := 0.3, speed := 1.0) -> void:
	if a == _anim_name:
		anim.speed_scale = speed
		return
	_anim_name = a
	anim.play(a, blend)
	anim.speed_scale = speed


func show_at(pos: Vector3, face_point = null, animation := "Idle") -> void:
	global_position = pos
	velocity = Vector3.ZERO
	if face_point != null:
		face(face_point)
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	mode = Mode.IDLE
	play(animation, 0.0)


func hide_now() -> void:
	visible = false
	mode = Mode.ABSENT
	velocity = Vector3.ZERO
	look_mod.influence = 0.0
	look_at_player = false
	look_point = null


func face(point: Vector3) -> void:
	var d := point - global_position
	d.y = 0
	if d.length() > 0.01:
		rotation.y = atan2(d.x, d.z)


## Walk to a point (no navigation if use_nav is false: straight line). Emits `reached`.
func walk_to(point: Vector3, speed := 1.1, use_nav := true) -> void:
	_goal = point
	walk_speed = speed
	_use_nav = use_nav
	if use_nav:
		agent.target_position = point
	mode = Mode.WALK


func approach(p: Player, speed := 1.1) -> void:
	player = p
	walk_speed = speed
	mode = Mode.APPROACH


func chase(p: Player, gap := 6.0) -> void:
	player = p
	chase_gap = gap
	mode = Mode.CHASE


func stop() -> void:
	mode = Mode.IDLE
	velocity = Vector3.ZERO


func stun(t := 2.0) -> void:
	stunned = t
	play("Hit_Chest", 0.1)


func is_seen_by(cam: Camera3D, max_dist := 60.0) -> bool:
	if not visible:
		return false
	var head := global_position + Vector3(0, 1.6, 0)
	var chest := global_position + Vector3(0, 1.2, 0)
	if cam.global_position.distance_to(chest) > max_dist:
		return false
	if cam.is_position_behind(chest):
		return false
	var sp := cam.unproject_position(chest)
	var vs := cam.get_viewport().get_visible_rect().size
	if sp.x < -20 or sp.y < -20 or sp.x > vs.x + 20 or sp.y > vs.y + 20:
		return false
	var space := get_world_3d().direct_space_state
	for target in [head, chest]:
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, target, 1)
		if space.intersect_ray(q).is_empty():
			return true
	return false


func _physics_process(delta: float) -> void:
	if not visible:
		return
	# Head look-at
	var want := 1.0 if (look_at_player and is_instance_valid(player)) or look_point != null else 0.0
	if look_point != null:
		look_target.global_position = look_point
	elif want > 0.0:
		look_target.global_position = player.cam.global_position
	look_mod.influence = move_toward(look_mod.influence, want, delta * 1.5)

	if stunned > 0.0:
		stunned -= delta
		velocity = Vector3.ZERO
		return

	var target_vel := Vector3.ZERO
	match mode:
		Mode.WALK:
			var next := agent.get_next_path_position() if _use_nav else _goal
			var to := next - global_position
			to.y = 0
			var remaining := (_goal - global_position)
			remaining.y = 0
			if remaining.length() < 0.35 or (_use_nav and agent.is_navigation_finished()):
				mode = Mode.IDLE
				reached.emit()
			else:
				target_vel = to.normalized() * walk_speed
		Mode.APPROACH:
			if is_instance_valid(player):
				var to := player.global_position - global_position
				to.y = 0
				face(player.global_position)
				if to.length() <= catch_distance:
					mode = Mode.IDLE
					caught_player.emit()
				else:
					target_vel = to.normalized() * walk_speed
		Mode.CHASE:
			target_vel = _chase_velocity()

	velocity.x = lerp(velocity.x, target_vel.x, clamp(delta * 6.0, 0.0, 1.0))
	velocity.z = lerp(velocity.z, target_vel.z, clamp(delta * 6.0, 0.0, 1.0))
	velocity.y = 0.0 if is_on_floor() else velocity.y - 9.8 * delta
	move_and_slide()

	var hs := Vector2(velocity.x, velocity.z).length()
	if hs > 0.15:
		var yaw_t := atan2(velocity.x, velocity.z)
		if mode != Mode.APPROACH:
			rotation.y = lerp_angle(rotation.y, yaw_t, clamp(delta * 8.0, 0.0, 1.0))
	_animate(hs)
	_footsteps(hs, delta)


func _chase_velocity() -> Vector3:
	if not is_instance_valid(player):
		return Vector3.ZERO
	agent.target_position = player.global_position
	var next := agent.get_next_path_position()
	var to := next - global_position
	to.y = 0
	var dist := global_position.distance_to(player.global_position)
	if dist <= catch_distance:
		mode = Mode.IDLE
		caught_player.emit()
		return Vector3.ZERO
	# Rubber band (§9.3): match the player's top speed, a bit faster when far, slower when close.
	var base := Player.SPRINT * chase_speed_scale
	var spd: float = base + clamp((dist - chase_gap) * 0.35, -1.2, 1.6)
	if player.velocity.length() < 0.5:
		spd = base + 0.6 # stopping is a mistake
	return to.normalized() * max(spd, 1.5)


func _animate(hs: float) -> void:
	if stunned > 0.0:
		return
	if hs < 0.15:
		if _anim_name in ["Walk", "Walk_Formal", "Jog_Fwd", "Sprint"]:
			play("Idle", 0.35)
	elif hs < 1.6:
		play("Walk_Formal", 0.3, hs / 1.25)
	elif hs < 3.3:
		play("Jog_Fwd", 0.25, hs / 3.0)
	else:
		play("Sprint", 0.2, hs / 5.0)


func _footsteps(hs: float, delta: float) -> void:
	if not footsteps or hs < 0.3:
		_step_t = 0.0
		return
	_step_t += delta * hs
	var stride := 0.75 if hs < 2.0 else 1.0
	if _step_t >= stride:
		_step_t = 0.0
		Audio.step("heavy", global_position, -4.0 if hs < 2.0 else 2.0)
