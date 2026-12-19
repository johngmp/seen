class_name Npc
extends Node3D
## A background person (DESIGN §7.2: pedestrians, Mrs. Okafor). The same Quaternius mannequin as
## the stalker, dressed with simple shapes: a coat or top, hair or a hood, and an optional umbrella.
## Walks a loop of waypoints in straight lines, or stands and plays one animation.

const MODEL := preload("res://assets/characters/UAL1_Standard.glb")

var anim: AnimationPlayer
var skeleton: Skeleton3D
var model: Node3D
var path: Array = [] # Vector3 waypoints
var speed := 1.25
var loop_path := true
var walking := false
var _i := 0
var _anim_name := ""


## skin, top: colours. hair: "bun", "short", "hood", "scarf" or "". umbrella: carry one.
static func make(parent: Node, pos: Vector3, skin: Color, top: Color, hair := "short", umbrella := false, hair_col := Color(0.08, 0.06, 0.05)) -> Npc:
	var n := Npc.new()
	parent.add_child(n)
	n.global_position = pos
	n._dress(skin, top, hair, umbrella, hair_col)
	return n


func _dress(skin: Color, top: Color, hair: String, umbrella: bool, hair_col: Color) -> void:
	model = MODEL.instantiate()
	add_child(model)
	skeleton = model.find_child("Skeleton3D", true, false)
	anim = model.find_child("AnimationPlayer", true, false)
	for a in ["Idle", "Walk", "Walk_Formal"]:
		if anim.has_animation(a):
			anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	var skin_m := B.color(skin, 0.75)
	var top_m := B.color(top, 0.9)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mm := mi as MeshInstance3D
		for s in mm.mesh.get_surface_count():
			mm.set_surface_override_material(s, skin_m)
	# Torso, hips and upper arms covered by the top (a coat to the knee).
	_attach("DEF-spine.002", _capsule(0.19, 0.62, top_m), Vector3(0, 0.02, 0), Vector3(1.12, 1.0, 0.82))
	_attach("DEF-hips", _cylinder(0.19, 0.27, 0.62, top_m), Vector3(0, -0.2, 0), Vector3(1, 1, 0.8))
	for side in ["L", "R"]:
		_attach("DEF-upper_arm.%s" % side, _capsule(0.06, 0.34, top_m), Vector3(0, 0.14, 0))
		_attach("DEF-forearm.%s" % side, _capsule(0.052, 0.3, top_m), Vector3(0, 0.12, 0))
	var hm := B.color(hair_col, 0.75)
	match hair:
		"bun":
			_attach("DEF-head", _sphere(0.122, hm), Vector3(0, 0.1, -0.02))
			_attach("DEF-head", _sphere(0.07, hm), Vector3(0, 0.15, -0.12))
		"short":
			_attach("DEF-head", _sphere(0.12, hm), Vector3(0, 0.11, -0.02), Vector3(1, 0.8, 1))
		"hood":
			_attach("DEF-head", _sphere(0.15, top_m), Vector3(0, 0.08, -0.03), Vector3(1, 1.1, 1.1))
		"scarf":
			_attach("DEF-head", _sphere(0.135, hm), Vector3(0, 0.09, -0.02), Vector3(1, 1.05, 1.05))
			_attach("DEF-neck", _capsule(0.075, 0.18, hm), Vector3(0, 0.02, -0.01))
	if umbrella:
		var u := Node3D.new()
		add_child(u)
		u.position = Vector3(0.05, 0, 0.05)
		var canopy := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.02
		cm.bottom_radius = 0.55
		cm.height = 0.28
		canopy.mesh = cm
		canopy.material_override = B.color(Color(0.04, 0.04, 0.05), 0.35)
		u.add_child(canopy)
		canopy.position.y = 2.05
		B.cylinder(u, 0.008, 0.95, Vector3(0, 1.55, 0), B.color(Color(0.1, 0.1, 0.1), 0.4))


func _attach(bone: String, mesh: MeshInstance3D, offset: Vector3, scl := Vector3.ONE) -> void:
	if skeleton.find_bone(bone) < 0:
		mesh.queue_free()
		return
	var ba := BoneAttachment3D.new()
	ba.bone_name = bone
	skeleton.add_child(ba)
	ba.add_child(mesh)
	mesh.position = offset
	mesh.scale = scl


func _capsule(r: float, h: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	mi.mesh = c
	mi.material_override = m
	return mi


func _cylinder(rt: float, rb: float, h: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	mi.mesh = c
	mi.material_override = m
	return mi


func _sphere(r: float, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	mi.mesh = s
	mi.material_override = m
	return mi


func play(a: String, blend := 0.3) -> void:
	if a == _anim_name or not anim.has_animation(a):
		return
	_anim_name = a
	anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	anim.play(a, blend)


func face(point: Vector3) -> void:
	var d := point - global_position
	d.y = 0
	if d.length() > 0.01:
		rotation.y = atan2(d.x, d.z)


## Walk the waypoints, from the first. With loop_path off, stop (and hide) at the end.
func walk(points: Array, spd := 1.25, looping := true) -> void:
	path = points
	speed = spd
	loop_path = looping
	_i = 0
	if not path.is_empty():
		global_position = path[0]
		_i = 1 % path.size()
	walking = true
	visible = true
	play("Walk")


func _process(delta: float) -> void:
	if not walking or path.size() < 2:
		return
	var goal: Vector3 = path[_i]
	var to := goal - global_position
	to.y = 0
	var step := speed * delta
	if to.length() <= step:
		global_position = Vector3(goal.x, global_position.y, goal.z)
		_i += 1
		if _i >= path.size():
			if loop_path:
				_i = 0
				global_position = path[0]
			else:
				walking = false
				visible = false
				return
	else:
		global_position += to.normalized() * step
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), clamp(delta * 6.0, 0.0, 1.0))
	if anim.current_animation == "Walk":
		anim.speed_scale = speed / 1.3
