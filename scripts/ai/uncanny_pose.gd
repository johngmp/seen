class_name UncannyPose
extends SkeletonModifier3D
## Small wrongnesses in how Evan holds himself (STALKER-LOOK). Runs after the animation and the head
## look-at, so it works on top of whatever he is doing:
##   - his head sits a few degrees off level, all the time, whatever he looks at;
##   - his arms barely swing when he walks: each arm is pulled toward a slow average of its own motion,
##     which is the arm simply hanging;
##   - standing, his legs straighten and close: he stands too straight, like someone told to stand still.

## Head roll, degrees (positive tips the head toward his left shoulder).
@export var head_tilt := 7.0
## 0 = arms swing as animated, 1 = they hang dead still.
var arm_damp := 0.75
## 0 = legs as animated, 1 = straight down (the rest pose). Raised only while he stands.
var leg_straight := 0.0
const LEGS := ["LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]
const ARMS := ["LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm", "LeftHand", "RightHand"]
var _avg := {}
var _ids := {}


func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if _ids.is_empty():
		for b in ARMS + LEGS + ["Head"]:
			_ids[b] = sk.find_bone(b)
	var k := 1.0 - exp(-delta / 1.2)
	for b in ARMS:
		var i: int = _ids[b]
		if i < 0:
			continue
		var q := sk.get_bone_pose_rotation(i)
		var a: Quaternion = _avg.get(b, q)
		a = a.slerp(q, k).normalized()
		_avg[b] = a
		if arm_damp > 0.0:
			sk.set_bone_pose_rotation(i, q.slerp(a, arm_damp * influence).normalized())
	if leg_straight > 0.0:
		for b in LEGS:
			var i: int = _ids[b]
			if i >= 0:
				var rest := sk.get_bone_rest(i).basis.get_rotation_quaternion()
				sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i).slerp(rest, leg_straight * influence).normalized())
	var h: int = _ids["Head"]
	if h >= 0 and head_tilt != 0.0:
		var q := sk.get_bone_pose_rotation(h)
		# Roll about the head's own forward axis (+Z in this rig's bone space).
		var roll := Quaternion(Vector3(0, 0, 1), deg_to_rad(head_tilt) * influence)
		sk.set_bone_pose_rotation(h, (q * roll).normalized())
