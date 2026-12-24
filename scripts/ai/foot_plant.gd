class_name FootPlant
extends SkeletonModifier3D
## Plants Evan's feet on stairs and slopes. Each foot's ground is found by a ray straight down;
## the hips drop so the lower foot can reach its step, and the higher leg bends (a two-bone solve,
## knee kept toward the way it already bends) to set its foot on the step above. Each foot keeps
## the angle the animation gave it. On flat ground nothing changes.

var body: CollisionObject3D # Evan's own collider, which the rays ignore
const LEGS := [["LeftUpperLeg", "LeftLowerLeg", "LeftFoot"], ["RightUpperLeg", "RightLowerLeg", "RightFoot"]]
const REACH := 0.45 # the most a foot is moved, up or down (a tall stair step is 0.2)
var _ids: Array = []
var _hips := -1
var _off: Array[float] = [0.0, 0.0] # smoothed per-foot offsets, metres
var _drop := 0.0


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or influence <= 0.0 or not sk.is_inside_tree():
		return
	if _ids.is_empty():
		for leg in LEGS:
			var ids := []
			for n in leg:
				ids.append(sk.find_bone(n))
			if ids.has(-1):
				return
			_ids.append(ids)
		_hips = sk.find_bone("Hips")
		if _hips < 0:
			return
	var space := sk.get_world_3d().direct_space_state
	var xf := sk.global_transform
	var inv := xf.affine_inverse()
	var base_y: float = (body.global_position.y if body else xf.origin.y)
	var k := clampf(delta * 14.0, 0.0, 1.0)
	# 1. Where each foot should be: its animated height above the floor, over the floor below it.
	for i in 2:
		var foot: Vector3 = xf * sk.get_bone_global_pose(_ids[i][2]).origin
		var want := 0.0
		var q := PhysicsRayQueryParameters3D.create(Vector3(foot.x, base_y + REACH, foot.z), Vector3(foot.x, base_y - REACH, foot.z), 1)
		if body:
			q.exclude = [body.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			want = clampf(hit.position.y - base_y, -REACH, REACH)
		_off[i] = lerpf(_off[i], want, k)
	var drop := minf(minf(_off[0], _off[1]), 0.0)
	_drop = lerpf(_drop, drop, k)
	if absf(_off[0]) < 0.01 and absf(_off[1]) < 0.01:
		return
	var up_local := (inv.basis * Vector3.UP).normalized()
	var m2s := (inv.basis * Vector3.UP).length() # metres to skeleton units
	# 2. The hips come down for the lower foot.
	var feet_rot := []
	for i in 2:
		feet_rot.append(sk.get_bone_global_pose(_ids[i][2]).basis)
	var hg := sk.get_bone_global_pose(_hips)
	var hp := sk.get_bone_parent(_hips)
	var pgx := sk.get_bone_global_pose(hp) if hp >= 0 else Transform3D.IDENTITY
	var new_origin := hg.origin + up_local * _drop * m2s * influence
	sk.set_bone_pose_position(_hips, pgx.affine_inverse() * new_origin)
	# 3. Each foot to its own floor.
	for i in 2:
		var ids: Array = _ids[i]
		var s: Vector3 = sk.get_bone_global_pose(ids[0]).origin
		var e0: Vector3 = sk.get_bone_global_pose(ids[1]).origin
		var w0: Vector3 = sk.get_bone_global_pose(ids[2]).origin
		var lift: float = (_off[i] - _drop) * m2s * influence
		var t := w0 + up_local * lift
		var a := s.distance_to(e0)
		var b := e0.distance_to(w0)
		var to := t - s
		var d := clampf(to.length(), absf(a - b) + 0.001, a + b - 0.001)
		var dir := to.normalized()
		var bend := e0 - (s + w0) * 0.5
		if bend.length() < 0.001:
			bend = inv.basis * body.global_basis.z if body else Vector3(0, 0, 1)
		var side := bend - dir * bend.dot(dir)
		side = side.normalized() if side.length() > 0.0001 else Vector3(0, 0, 1)
		var along := (a * a - b * b + d * d) / (2.0 * d)
		var h := sqrt(maxf(a * a - along * along, 0.0))
		var knee := s + dir * along + side * h
		var ankle := s + dir * d
		_aim(sk, ids[0], e0 - s, knee - s)
		var e1: Vector3 = sk.get_bone_global_pose(ids[1]).origin
		var w1: Vector3 = sk.get_bone_global_pose(ids[2]).origin
		_aim(sk, ids[1], w1 - e1, ankle - e1)
		# The foot keeps its animated angle (otherwise it tilts with the shin).
		var fp: int = sk.get_bone_parent(ids[2])
		var fpb := sk.get_bone_global_pose(fp).basis
		sk.set_bone_pose_rotation(ids[2], (fpb.inverse() * feet_rot[i]).get_rotation_quaternion())


func _aim(sk: Skeleton3D, i: int, from: Vector3, to: Vector3) -> void:
	if from.length() < 0.0001 or to.length() < 0.0001:
		return
	var g := sk.get_bone_global_pose(i)
	var turn := Quaternion(from.normalized(), to.normalized())
	var new_basis := Basis(turn) * g.basis
	var parent := sk.get_bone_parent(i)
	var pb := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(i, (pb.inverse() * new_basis).get_rotation_quaternion())
