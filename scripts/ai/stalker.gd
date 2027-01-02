class_name Stalker
extends CharacterBody3D
## The man in the grey coat (DESIGN §4, §9): Evan, a MakeHuman character in a long charcoal
## coat with the hood up (see Person). Moves on the navigation mesh, hears and sees the
## player, and turns his head toward her.
##
## His face is visible, and a little wrong (docs/STALKER-LOOK.md): a faint fixed smile, eyes too
## wide and too pale with pinpoint pupils, waxy skin, his head never quite level, arms that hang
## still when he walks, and legs held too straight when he stands. Each is small; together they
## read as "something is wrong" before the player can say what. His clothes stay near-black, so at
## a distance he is still a dark shape. In glimpses he stands dead still and turns only his head
## (watch()).
## In the chases he closes in the first time she looks back, and she can stumble once (item 10).

signal reached
signal caught_player
signal lost_player


enum Mode { ABSENT, IDLE, WALK, APPROACH, CHASE, SEARCH, WATCH }

## How dark his clothes are (albedo multiplier) and how far the hood's shadow darkens his face.
static var CLOTH_DARK := 0.42
const HOODED_SKIN := 0.1
## Watch mode: how fast his head turns to follow her (degrees per second).
const WATCH_TURN := 32.0

var mode := Mode.ABSENT
var player: Player
var skeleton: Skeleton3D
var anim: AnimationPlayer
var agent: NavigationAgent3D
var look_mod: LookAtModifier3D
var uncanny: UncannyPose
var look_target: Node3D
var model: Node3D

var walk_speed := 1.1
var chase_gap := 6.0
var chase_speed_scale := 1.0
var catch_distance := 0.95
var stunned := 0.0
var look_at_player := false
## Set while his collision is off (sitting on her bed): no gravity, so he can't fall through.
var pinned := false
var look_point = null # a fixed world point to look at, overrides look_at_player
var footsteps := true
var _goal := Vector3.ZERO
var _use_nav := true
var _step_t := 0.0
## Ground speed (m/s) of each gait at normal playback, measured from the planted foot
## (tools/check/anim_check). Playing a gait at speed / this keeps his feet from sliding.
const GAIT_SPEED := {"Walk_Formal": 1.24, "Jog_Fwd": 6.0, "Sprint": 10.5}
## Slowest a run may play: below this the legs look slow-motion, so a little slide is better.
const MIN_RUN_RATE := 0.6
## Off while a level moves him itself (a tween, not his velocity): then the gait isn't picked
## from his speed, which reads as zero, and the walk the level chose keeps playing.
var auto_gait := true
var _anim_name := ""
var _last_seen := 0.0
var _hood_up := true
var _watch_dir := Vector3.FORWARD
var _watch_turn := WATCH_TURN
# Chase moments (item 10): once per chase, reset by begin_chase_moments().
var chase_moments := false
var _surged := false
var _stumbled := false
var _chase_t := 0.0
var _since_surge := 99.0

# His phone (STALKER-LOOK): when he stands and watches at the moments he is texting her, he holds
# a phone at his chest and its cold light comes up from below onto his face. Turned on by the level
# with phone_out(true); put away whenever he moves or goes.
var _phone_on := false
var _phone: Node3D
var _phone_light: SpotLight3D
var _phone_spill: OmniLight3D
var _phone_screen: StandardMaterial3D
var _phone_ik: PhoneArm
var _phone_target: Node3D
var _phone_pole: Node3D
var _phone_w := 0.0 # 0..1, how far the phone is up
var _phone_pulse := 0.0
var _phone_t := 0.0
const PHONE_GLOW := Color(0.72, 0.84, 1.0)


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
	shape_materials(model, kind.begins_with("evan") and not kind.ends_with("bare"), false)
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
	uncanny = UncannyPose.new()
	skeleton.add_child(uncanny)
	var feet := FootPlant.new()
	feet.body = self
	skeleton.add_child(feet)
	_make_phone_ik()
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


## Make him a shape (item 1): near-black, rough cloth; with the hood up, a face in shadow (dark,
## no sheen, no rim) and eyes that are only a wet glint: dark, but very smooth and specular,
## so a light in front of him puts a tiny catchlight in each eye and nothing else does.
## With the hood down (the reveal) only the clothes change: his face is his own.
static func shape_materials(m: Node, hooded: bool, face_hidden := true) -> void:
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name).to_lower()
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if hooded and not face_hidden and n.contains("hood"):
			# The hood's rim would throw a ragged shadow-map smear across his eyes; without it the hood
			# still frames the face and the lamp above still leaves the brow darker.
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for s in mesh.get_surface_count():
			var mat := (mi as MeshInstance3D).get_surface_override_material(s) as StandardMaterial3D
			if mat == null:
				continue
			if n.contains("high-poly"):
				if not face_hidden:
					# Eyes that are a little too wet: they catch every light.
					mat.roughness = 0.02
					mat.clearcoat_enabled = true
					mat.clearcoat = 1.0
					mat.clearcoat_roughness = 0.0
				elif hooded:
					mat.albedo_color = Color(0.05, 0.05, 0.055)
					mat.roughness = 0.03
					mat.metallic_specular = 1.0
					mat.clearcoat_enabled = true
					mat.clearcoat = 1.0
					mat.clearcoat_roughness = 0.02
			elif n == "human_x":
				if not face_hidden:
					# Waxy: pale, a little grey, too even, with a faint sheen and none of the warmth
					# light usually finds under skin.
					var c := mat.albedo_color
					mat.albedo_color = Color(0.82, 0.8, 0.8)
					# Hooded, the model carries the hood's shadow in its vertex colours (make_characters.py).
					mat.vertex_color_use_as_albedo = hooded
					mat.subsurf_scatter_enabled = false
					mat.roughness = 0.42
					mat.metallic_specular = 0.6
				elif hooded:
					mat.albedo_color = Color(HOODED_SKIN, HOODED_SKIN * 0.93, HOODED_SKIN * 0.92)
					mat.subsurf_scatter_enabled = false
					mat.metallic_specular = 0.05
					mat.roughness = 0.95
			elif n.contains("teeth") or n.contains("eyebrow") or n.contains("eyelash"):
				if hooded and face_hidden:
					mat.albedo_color = Color(0.08, 0.08, 0.08, mat.albedo_color.a)
			else:
				# Coat, hood, sweater, gloves, trousers, boots: near-black and matte.
				var c := mat.albedo_color
				mat.albedo_color = Color(c.r * CLOTH_DARK, c.g * CLOTH_DARK, c.b * CLOTH_DARK, c.a)
				mat.roughness = 1.0
				mat.metallic_specular = 0.2
				# A trace of edge light, so in the dark he is a silhouette, not a hole, and the hood
				# reads as cloth around his head (with the face hidden it kept none: it outlined the face).
				mat.rim_enabled = not (n.contains("hood") and face_hidden)
				mat.rim = 0.18
				mat.rim_tint = 0.0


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


func current_animation() -> String:
	return _anim_name


func show_at(pos: Vector3, face_point = null, animation := "Idle") -> void:
	global_position = pos
	velocity = Vector3.ZERO
	if face_point != null:
		face(face_point)
	visible = true
	process_mode = Node.PROCESS_MODE_INHERIT
	mode = Mode.IDLE
	play(animation, 0.0)
	if uncanny:
		uncanny.leg_straight = 0.6 if animation == "Idle" else 0.0


func hide_now() -> void:
	visible = false
	auto_gait = true
	mode = Mode.ABSENT
	phone_out(false, true)
	if anim.speed_scale == 0.0:
		anim.speed_scale = 1.0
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
	Hud.hint_once("run", "Hold {sprint} to run.   Hold {look_back} to look behind you.", "Hold the left trigger to run.   Hold the right stick in to look behind you.", 4.0)


func stop() -> void:
	mode = Mode.IDLE
	velocity = Vector3.ZERO
	if anim.speed_scale == 0.0:
		anim.speed_scale = 1.0


## Still and watching (item 1): he stands completely still, mid-breath, and only his head turns,
## slowly, to follow her. Ends with stop(), hide_now() or any other mode.
func watch(p: Player, turn_deg_per_s := WATCH_TURN) -> void:
	player = p
	_watch_turn = turn_deg_per_s
	velocity = Vector3.ZERO
	look_point = null
	look_at_player = true
	var head := global_position + Vector3(0, 1.6, 0)
	_watch_dir = global_basis.z.normalized()
	look_target.global_position = head + _watch_dir * 4.0
	play("Idle", 0.2)
	mode = Mode.WATCH
	if uncanny:
		uncanny.leg_straight = 0.6
	await get_tree().create_timer(0.25, false).timeout
	if mode == Mode.WATCH:
		anim.speed_scale = 0.0 # no breathing, no sway: nobody stands that still


## Start the chase moments for a new chase (item 10): the first look back finds him closer, and
## once, if he is far enough back to be fair, she stumbles.
func begin_chase_moments() -> void:
	chase_moments = true
	_surged = false
	_stumbled = false
	_chase_t = 0.0
	_since_surge = 99.0
	if is_instance_valid(player) and not player.looked_back.is_connected(_on_looked_back):
		player.looked_back.connect(_on_looked_back)


func end_chase_moments() -> void:
	chase_moments = false


## A softer chase once the silent assist would apply (DESIGN §11.4): no surprises.
func _assisted() -> bool:
	return Game.settings.chase_assist and Game.catches_here >= 3


## The first time she looks back, he is nearer than the gap rule allows. She is still turning, so
## he is never seen moving; the rubber band then lets him ease back to the normal gap.
func _on_looked_back() -> void:
	if not chase_moments or _surged or mode != Mode.CHASE or stunned > 0.0 or not visible:
		return
	if not is_instance_valid(player) or _assisted() or is_seen_by(player.cam):
		return
	var dist := global_position.distance_to(player.global_position)
	var want := clampf(minf(dist, chase_gap) - 2.6, 4.0, dist)
	if dist - want < 1.0 or dist > 18.0:
		return
	var path := agent.get_current_navigation_path()
	var pos := global_position
	var left := dist - want
	for i in range(1, path.size()):
		var seg: Vector3 = path[i] - pos
		seg.y = 0.0
		var l := seg.length()
		if l < 0.001:
			continue
		if l >= left:
			pos += seg / l * left
			left = 0.0
			break
		pos += seg
		left -= l
	if left > 0.5:
		return # no path to slide along: leave him where he is
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.9, 0), pos + Vector3(0, 0.9, 0), 1)
	if not space.intersect_ray(q).is_empty():
		return
	_surged = true
	_since_surge = 0.0
	global_position = Vector3(pos.x, global_position.y, pos.z)
	reset_physics_interpolation()
	Audio.step("run", global_position + Vector3(0, 0.1, 0), 6.0)


## Knock him back from a point (she broke free of him) by up to dist metres, stopping short of any
## wall or furniture behind him: a straight shove used to put him inside walls, or through them.
func shove(from: Vector3, dist: float) -> void:
	var dir := global_position - from
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = -global_basis.z
		dir.y = 0.0
	dir = dir.normalized()
	var radius := 0.3
	for c in get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is CapsuleShape3D:
			radius = ((c as CollisionShape3D).shape as CapsuleShape3D).radius
	var space := get_world_3d().direct_space_state
	var allowed := dist
	for h in [0.35, 0.9, 1.5]:
		for side in [-1.0, 0.0, 1.0]:
			var off: Vector3 = dir.cross(Vector3.UP) * float(side) * radius * 0.8
			var a: Vector3 = global_position + Vector3(0, float(h), 0) + off
			var q := PhysicsRayQueryParameters3D.create(a, a + dir * (dist + radius + 0.05))
			q.collision_mask = 1
			q.exclude = [get_rid()]
			var r := space.intersect_ray(q)
			if not r.is_empty():
				allowed = minf(allowed, a.distance_to(r.position) - radius - 0.05)
	global_position += dir * maxf(0.0, allowed)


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
	_update_phone(delta)
	# Head look-at
	var want := 1.0 if (look_at_player and is_instance_valid(player)) or look_point != null else 0.0
	if look_point != null:
		look_target.global_position = look_point
	elif want > 0.0:
		look_target.global_position = player.cam.global_position
	if mode == Mode.WATCH and look_point == null and want > 0.0:
		# Head only, and slowly: ease the look direction toward her at a fixed turn rate.
		var head := global_position + Vector3(0, 1.6, 0)
		var to := (player.cam.global_position - head).normalized()
		var ang := _watch_dir.angle_to(to)
		var step := deg_to_rad(_watch_turn) * delta
		if ang > 0.0001:
			_watch_dir = _watch_dir.slerp(to, minf(1.0, step / ang)).normalized()
		look_target.global_position = head + _watch_dir * 4.0
	look_mod.influence = move_toward(look_mod.influence, want, delta * (0.6 if mode == Mode.WATCH else 1.5))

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
			_chase_moments_step(delta)

	velocity.x = lerp(velocity.x, target_vel.x, clamp(delta * 6.0, 0.0, 1.0))
	velocity.z = lerp(velocity.z, target_vel.z, clamp(delta * 6.0, 0.0, 1.0))
	if mode == Mode.WATCH:
		velocity.x = 0.0 # not a sway, not a shuffle
		velocity.z = 0.0
	velocity.y = 0.0 if (pinned or is_on_floor()) else velocity.y - 9.8 * delta
	# Seated, he stays put: his body overlaps the seat, and sliding would push him off it until
	# he sat on air.
	if mode == Mode.IDLE and _anim_name.begins_with("Sitting"):
		velocity = Vector3.ZERO
	else:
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


## One stumble per chase (item 10), and only when he is far enough back that it can't cost her.
func _chase_moments_step(delta: float) -> void:
	_chase_t += delta
	_since_surge += delta
	if not chase_moments or _stumbled or _assisted() or not is_instance_valid(player):
		return
	if _chase_t < 6.0 or _since_surge < 4.0:
		return
	var dist := global_position.distance_to(player.global_position)
	if dist < maxf(chase_gap + 2.5, 9.0) or not player.can_stumble():
		return
	if randf() < delta * 0.35:
		_stumbled = true
		player.stumble()


func _animate(hs: float) -> void:
	if hs > 0.4 and _phone_on:
		phone_out(false)
	if stunned > 0.0 or mode == Mode.WATCH or not auto_gait:
		return
	# A little overlap between gaits, so a speed hovering at a boundary doesn't flick between two.
	var walking := _anim_name == "Walk_Formal"
	var running := _anim_name == "Jog_Fwd" or _anim_name == "Sprint"
	if hs < (0.1 if walking or running else 0.2):
		if _anim_name in ["Walk", "Walk_Formal", "Jog_Fwd", "Sprint"]:
			play("Idle", 0.35)
	elif hs < (1.8 if walking else 1.5) and not (running and hs > 1.3):
		play("Walk_Formal", 0.3, hs / GAIT_SPEED["Walk_Formal"])
	elif hs < (7.0 if _anim_name != "Sprint" else 6.5):
		play("Jog_Fwd", 0.25, clampf(hs / GAIT_SPEED["Jog_Fwd"], MIN_RUN_RATE, 1.3))
	else:
		play("Sprint", 0.2, clampf(hs / GAIT_SPEED["Sprint"], MIN_RUN_RATE, 1.3))
	# Walking, his arms hang almost still; running, they pump (dead arms at a sprint look comic).
	if uncanny:
		uncanny.arm_damp = move_toward(uncanny.arm_damp, 0.75 if hs < 1.6 else 0.15, 0.05)
		uncanny.leg_straight = move_toward(uncanny.leg_straight, 0.6 if hs < 0.15 else 0.0, 0.06)


func _footsteps(hs: float, delta: float) -> void:
	if not footsteps or hs < 0.3:
		_step_t = 0.0
		return
	# One step per half cycle of the gait he is playing, so each sound lands with a footfall.
	var gait_anim := _anim_name if _anim_name in GAIT_SPEED else "Walk_Formal"
	var half: float = anim.get_animation(gait_anim).length * 0.5
	_step_t += delta * maxf(anim.speed_scale, 0.1)
	if _step_t >= half:
		_step_t -= half
		if hs >= 3.0:
			# Running: louder and heavier than his walk, so she hears how close he is (item 10).
			Audio.step("run", global_position + Vector3(0, 0.1, 0), 4.0)
		else:
			Audio.step("heavy", global_position, -4.0 if hs < 2.0 else 2.0)


# ---------------------------------------------------------------- his phone

## Hold the phone up at his chest, its light on his face (or put it away). `now` skips the ease.
func phone_out(on: bool, now := false) -> void:
	_phone_on = on
	if now:
		_phone_w = 1.0 if on else 0.0
	if on:
		var ph := _her_phone()
		if ph and not ph.message_received.is_connected(_on_her_message):
			ph.message_received.connect(_on_her_message)


func is_phone_out() -> bool:
	return _phone_on


func _her_phone() -> Phone:
	var p := player if is_instance_valid(player) else get_tree().get_first_node_in_group("player") as Player
	return p.phone if p else null


## A text from him lands on her phone: his screen flares as he sends it.
func _on_her_message(id: String) -> void:
	var ph := _her_phone()
	if _phone_on and ph and ph.is_his(id):
		_phone_pulse = 1.0


func _make_phone_ik() -> void:
	if _phone_target == null:
		# Where the hand holds it, in his own space (+Z is his front, -X his right): low at the
		# chest, a forearm's length out. The pole keeps the elbow down at his side.
		_phone_target = Node3D.new()
		_phone_target.position = Vector3(-0.05, 1.4, 0.3)
		add_child(_phone_target)
		_phone_pole = Node3D.new()
		_phone_pole.position = Vector3(-0.45, 0.7, -0.25)
		add_child(_phone_pole)
		_phone = Node3D.new()
		_phone.top_level = true
		add_child(_phone)
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.071, 0.148, 0.008)
		body.mesh = bm
		var dark := StandardMaterial3D.new()
		dark.albedo_color = Color(0.03, 0.03, 0.035)
		dark.roughness = 0.35
		body.material_override = dark
		_phone.add_child(body)
		var scr := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.064, 0.138)
		scr.mesh = qm
		scr.position = Vector3(0, 0, 0.0045)
		_phone_screen = StandardMaterial3D.new()
		_phone_screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_phone_screen.albedo_color = PHONE_GLOW
		scr.material_override = _phone_screen
		scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_phone.add_child(scr)
		for m in [body, scr]:
			m.layers = 2
		# A narrow cone from the screen to his eyes, so it comes up from below onto his chin,
		# nose and brow and nowhere much else (not his coat).
		_phone_light = SpotLight3D.new()
		_phone_light.light_color = PHONE_GLOW
		_phone_light.spot_range = 1.0
		_phone_light.spot_angle = 30.0
		_phone_light.spot_angle_attenuation = 1.6
		_phone_light.spot_attenuation = 1.2
		_phone_light.light_specular = 0.7
		_phone_light.shadow_enabled = false
		# Pointing out of the screen (the phone's +Z, toward his eyes): a light points down its -Z.
		_phone_light.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 0.01))
		_phone.add_child(_phone_light)
		# And a little spill onto the glove that holds it, so the phone reads as a phone.
		_phone_spill = OmniLight3D.new()
		_phone_spill.light_color = PHONE_GLOW
		_phone_spill.omni_range = 0.22
		_phone_spill.light_specular = 0.3
		_phone_spill.position = Vector3(0, -0.02, 0.03)
		_phone.add_child(_phone_spill)
		_phone.visible = false
	_phone_ik = PhoneArm.new()
	_phone_ik.target = _phone_target
	_phone_ik.pole = _phone_pole
	skeleton.add_child(_phone_ik)
	_phone_ik.influence = _phone_w


func _update_phone(delta: float) -> void:
	if _phone == null:
		return
	_phone_w = move_toward(_phone_w, 1.0 if _phone_on else 0.0, delta / 0.6)
	var w := smoothstep(0.0, 1.0, _phone_w)
	if is_instance_valid(_phone_ik):
		_phone_ik.influence = w
	if uncanny:
		# The arm that holds it must not be pulled back down to hang.
		uncanny.arm_damp = minf(uncanny.arm_damp, 0.75 * (1.0 - w))
	_phone.visible = w > 0.02
	if not _phone.visible:
		return
	# The phone rides the hand (PhoneArm puts the wrist on _phone_target; bone poses read here are
	# from before the arm is lifted, so place it from the target): held at its lower end, screen
	# turned up to his face.
	var fwd := global_basis.z.normalized()
	var head := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	var pos := _phone_target.global_position + fwd * 0.04 + Vector3(0, 0.06, 0)
	var eye := head.origin + Vector3(0, 0.07, 0) + fwd * 0.08
	var n := (eye - pos).normalized()
	var up := (fwd + Vector3(0, 0.25, 0)).normalized()
	up = (up - n * up.dot(n)).normalized()
	_phone.global_transform = Transform3D(Basis(up.cross(n), up, n), pos)
	# A screen being read: slight, slow changes in brightness, and a flare when he sends.
	_phone_t += delta
	_phone_pulse = move_toward(_phone_pulse, 0.0, delta / 0.5)
	var flick := 0.9 + 0.06 * sin(_phone_t * 1.7) + 0.04 * sin(_phone_t * 5.3)
	var e := w * (flick + 0.7 * _phone_pulse)
	_phone_light.light_energy = 0.9 * e
	_phone_spill.light_energy = 0.5 * e
	_phone_screen.albedo_color = PHONE_GLOW * (0.35 + 0.65 * e)
