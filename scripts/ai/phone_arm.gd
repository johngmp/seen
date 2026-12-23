class_name PhoneArm
extends SkeletonModifier3D
## Lifts Evan's right arm so his hand holds his phone at his chest (STALKER-LOOK): a plain two-bone
## reach (upper arm, forearm) to `target`, elbow toward `pole`, then the wrist turned so the palm
## faces up toward his face. Runs last, after the animation and UncannyPose; `influence` eases it in.

var target: Node3D
var pole: Node3D
var _u := -1
var _l := -1
var _h := -1


func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null or target == null or influence <= 0.0:
		return
	if _u < 0:
		_u = sk.find_bone("RightUpperArm")
		_l = sk.find_bone("RightLowerArm")
		_h = sk.find_bone("RightHand")
		if _u < 0 or _l < 0 or _h < 0:
			return
	var inv := sk.global_transform.affine_inverse()
	var t := inv * target.global_position
	var p := inv * pole.global_position
	var s := sk.get_bone_global_pose(_u).origin
	var e0 := sk.get_bone_global_pose(_l).origin
	var w0 := sk.get_bone_global_pose(_h).origin
	var a := s.distance_to(e0)
	var b := e0.distance_to(w0)
	var to := t - s
	var d := clampf(to.length(), absf(a - b) + 0.001, a + b - 0.001)
	var dir := to.normalized()
	# Elbow: along the reach by the law of cosines, pushed off it toward the pole.
	var along := (a * a - b * b + d * d) / (2.0 * d)
	var h := sqrt(maxf(a * a - along * along, 0.0))
	var side := (p - s) - dir * (p - s).dot(dir)
	side = side.normalized() if side.length() > 0.0001 else Vector3.DOWN
	var elbow := s + dir * along + side * h
	var wrist := s + dir * d
	_aim(sk, _u, e0 - s, elbow - s)
	var e1 := sk.get_bone_global_pose(_l).origin
	var w1 := sk.get_bone_global_pose(_h).origin
	_aim(sk, _l, w1 - e1, wrist - e1)


## Turn bone i (in skeleton space) so its child direction `from` becomes `to`, by `influence`.
func _aim(sk: Skeleton3D, i: int, from: Vector3, to: Vector3) -> void:
	if from.length() < 0.0001 or to.length() < 0.0001:
		return
	var g := sk.get_bone_global_pose(i)
	var turn := Quaternion(from.normalized(), to.normalized())
	turn = Quaternion.IDENTITY.slerp(turn, influence)
	var new_basis := Basis(turn) * g.basis
	var parent := sk.get_bone_parent(i)
	var pb := sk.get_bone_global_pose(parent).basis if parent >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(i, (pb.inverse() * new_basis).get_rotation_quaternion())
