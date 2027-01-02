class_name Npc
extends Node3D
## A background person (DESIGN §7.2: pedestrians, Mrs. Okafor): one of the MakeHuman
## characters (see Person), with an optional umbrella.
## Walks a loop of waypoints in straight lines, or stands and plays one animation.

var anim: AnimationPlayer
var skeleton: Skeleton3D
var model: Node3D
var path: Array = [] # Vector3 waypoints
var speed := 1.25
var loop_path := true
var walking := false
var _i := 0
var _anim_name := ""
## Ground speed (m/s) of the Walk animation at normal playback (tools/check/anim_check).
const WALK_SPEED := 1.3


## kind: a Person (tools/make_characters.py), e.g. "man_a", "clerk". umbrella: carry one.
static func make(parent: Node, pos: Vector3, kind: String, umbrella := false) -> Npc:
	var n := Npc.new()
	parent.add_child(n)
	n.global_position = pos
	n._dress(kind, umbrella)
	return n


func _dress(kind: String, umbrella: bool) -> void:
	model = Person.make(kind)
	add_child(model)
	skeleton = Person.skeleton_of(model)
	anim = Person.player_of(model)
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


func play(a: String, blend := 0.3) -> void:
	if a == _anim_name or not anim.has_animation(a):
		return
	_anim_name = a
	anim.speed_scale = 1.0 # a walk's playback rate mustn't carry over to what comes next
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
		anim.speed_scale = speed / WALK_SPEED
