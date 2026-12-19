class_name Stalker
extends CharacterBody3D
## The man in the grey coat (DESIGN §4, §9). A Quaternius UAL mannequin dressed in a long
## coat and hood, built from rigid pieces attached to bones. Moves on the navigation mesh,
## hears and sees the player, and turns his head toward her.

signal reached
signal caught_player
signal lost_player

const MODEL := preload("res://assets/characters/UAL1_Standard.glb")
## Which way the head bone's local Z points: +1 forward, -1 backward.
const FACE := 1.0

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
var _coat_mat: StandardMaterial3D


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

	model = MODEL.instantiate()
	model.scale = Vector3.ONE * 1.04
	add_child(model)
	skeleton = model.find_child("Skeleton3D", true, false)
	anim = model.find_child("AnimationPlayer", true, false)
	for a in ["Idle", "Walk", "Walk_Formal", "Jog_Fwd", "Sprint", "Crouch_Idle", "Crouch_Fwd"]:
		if anim.has_animation(a):
			anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	_dress()
	_set_layers(model, 2)

	look_target = Node3D.new()
	add_child(look_target)
	look_target.top_level = true
	look_mod = LookAtModifier3D.new()
	look_mod.bone_name = "DEF-head"
	look_mod.forward_axis = SkeletonModifier3D.BONE_AXIS_PLUS_Z if FACE > 0.0 else SkeletonModifier3D.BONE_AXIS_MINUS_Z
	look_mod.primary_rotation_axis = Vector3.AXIS_Y
	look_mod.use_angle_limitation = true
	look_mod.primary_limit_angle = deg_to_rad(140)
	look_mod.secondary_limit_angle = deg_to_rad(70)
	look_mod.duration = 0.6
	look_mod.influence = 0.0
	skeleton.add_child(look_mod)
	look_mod.target_node = look_mod.get_path_to(look_target)

	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.5
	agent.target_desired_distance = 0.4
	agent.radius = 0.35
	agent.height = 1.85
	add_child(agent)

	play("Idle")
	hide_now()


## Coat, hood, face shadow, gloves. All rigid pieces on bones: cheap but reads well as a
## silhouette, which is how he is shown for most of the game.
func _dress() -> void:
	_coat_mat = StandardMaterial3D.new()
	_coat_mat.albedo_color = Color(0.11, 0.115, 0.13)
	_coat_mat.roughness = 0.92
	_coat_mat.rim_enabled = true
	_coat_mat.rim = 0.35
	_coat_mat.rim_tint = 0.3
	var wool := load("res://assets/textures/fabric_pattern_07/fabric_pattern_07_normal.jpg")
	if wool:
		_coat_mat.normal_enabled = true
		_coat_mat.normal_texture = wool
		_coat_mat.normal_scale = 0.4
		_coat_mat.uv1_scale = Vector3(6, 6, 6)
	var body: MeshInstance3D = skeleton.find_child("Mannequin", true, false)
	if body:
		for i in body.mesh.get_surface_count():
			body.set_surface_override_material(i, _coat_mat)
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.01, 0.01, 0.012)
	black.roughness = 1.0
	var glove := StandardMaterial3D.new()
	glove.albedo_color = Color(0.03, 0.03, 0.035)
	glove.roughness = 0.5

	# Long coat skirt from the hips to mid-calf.
	var skirt := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.2
	cm.bottom_radius = 0.33
	cm.height = 0.82
	cm.radial_segments = 24
	skirt.mesh = cm
	skirt.material_override = _coat_mat
	skirt.scale = Vector3(1.0, 1.0, 0.8)
	_attach("DEF-hips", skirt, Vector3(0, -0.34, 0.0))
	# Coat body over the chest and shoulders.
	var torso := MeshInstance3D.new()
	var tm := CapsuleMesh.new()
	tm.radius = 0.21
	tm.height = 0.68
	torso.mesh = tm
	torso.material_override = _coat_mat
	torso.scale = Vector3(1.22, 1.0, 0.8)
	_attach("DEF-spine.002", torso, Vector3(0, 0.06, 0))
	# Hood: a tall shell over the head, with a black hollow where the face is.
	var hood := MeshInstance3D.new()
	var hm := CapsuleMesh.new()
	hm.radius = 0.145
	hm.height = 0.4
	hood.mesh = hm
	hood.material_override = _coat_mat
	hood.scale = Vector3(1.0, 1.0, 1.08)
	_attach("DEF-head", hood, Vector3(0, 0.09, -FACE * 0.03))
	hood.rotation.x = -FACE * 0.25
	var face := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.1
	fm.height = 0.2
	face.mesh = fm
	face.material_override = black
	face.scale = Vector3(0.82, 1.1, 0.45)
	_attach("DEF-head", face, Vector3(0, 0.07, FACE * 0.1))
	for side in ["L", "R"]:
		var g := MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = 0.055
		gm.height = 0.13
		g.mesh = gm
		g.material_override = glove
		_attach("DEF-hand." + side, g, Vector3(0, 0.06, 0))
		for part in [["DEF-forearm." + side, 0.075, 0.3], ["DEF-upper_arm." + side, 0.085, 0.3]]:
			var sleeve := MeshInstance3D.new()
			var sm := CylinderMesh.new()
			sm.top_radius = part[1]
			sm.bottom_radius = part[1] + 0.005
			sm.height = part[2]
			sleeve.mesh = sm
			sleeve.material_override = _coat_mat
			_attach(part[0], sleeve, Vector3(0, 0.13, 0))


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
