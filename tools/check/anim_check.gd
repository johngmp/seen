extends Node
## Animation facts for the characters: which animations exist, how fast each gait really
## moves (from the planted foot sliding back), whether the hips drift (root motion that
## would pop on loop), and whether each loop's last frame matches its first.

const GAITS := ["Walk", "Walk_Formal", "Jog_Fwd", "Sprint", "Crouch_Fwd", "Walk_Carry", "Jog_Fwd_Loop"]

func _ready():
	var m := Person.make("evan")
	add_child(m)
	var sk := Person.skeleton_of(m)
	var ap := Person.player_of(m)
	var names := ap.get_animation_list()
	print("ANIMS ", " ".join(names))
	var feet := []
	for n in ["LeftFoot", "RightFoot", "LeftToes", "RightToes"]:
		feet.append(sk.find_bone(n))
	var hips := sk.find_bone("Hips")
	var only: String = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("only="):
			only = arg.substr(5)
	for a in names:
		if only != "" and not a in only.split(","):
			continue
		var an := ap.get_animation(a)
		var L := an.length
		ap.play(a)
		var samples := 600
		var lowest := [INF, INF]
		var pos := []
		for i in samples + 1:
			ap.seek(L * i / samples, true)
			sk.force_update_all_bone_transforms() if sk.has_method("force_update_all_bone_transforms") else null
			var fl := sk.get_bone_global_pose(feet[0]).origin
			var fr := sk.get_bone_global_pose(feet[1]).origin
			var hp := sk.get_bone_global_pose(hips).origin
			pos.append([fl, fr, hp, sk.get_bone_global_pose(feet[2]).origin, sk.get_bone_global_pose(feet[3]).origin])
			lowest[0] = minf(lowest[0], fl.y)
			lowest[1] = minf(lowest[1], fr.y)
		# planted foot speed: mean horizontal speed while that foot is within 2.5 cm of its lowest
		# Ground contact: the foot (ankle) within 3 cm of its lowest, the toes down too. Speed = distance the planted toes
		# slide back over each whole contact, divided by its time (the body's speed over the ground).
		var dist := 0.0
		var time := 0.0
		for f in 2:
			var low := INF
			var tlow := INF
			for i in samples + 1:
				low = minf(low, pos[i][f].y)
				tlow = minf(tlow, pos[i][f + 3].y)
			var start := -1
			for i in samples + 1:
				var down: bool = pos[i][f].y < low + 0.03 and pos[i][f + 3].y < tlow + 0.03
				if down and start < 0:
					start = i
				if (not down or i == samples) and start >= 0:
					var e := i - 1 if not down else i
					if e - start >= 2:
						dist += absf(pos[e][f].z - pos[start][f].z)
						time += (e - start) * L / samples
					start = -1
		var sp := dist / time if time > 0.0 else 0.0
		var cnt := roundi(time / L * 100.0)
		var drift: Vector3 = pos[samples][2] - pos[0][2]
		var loop_gap := 0.0
		for f in 2:
			loop_gap = maxf(loop_gap, (pos[samples][f] - pos[0][f]).length())
		print("ANIM %-22s len %.2f loop %d ground_speed %.2f m/s (contact %d%%) hips_drift %s loop_gap %.3f" % [a, L, an.loop_mode, sp, cnt, drift.snapped(Vector3.ONE * 0.01), loop_gap])
	get_tree().quit()
