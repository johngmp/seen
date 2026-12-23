extends Node3D
## Look check for the stalker: renders Evan alone at night, the way the player meets him.
##   -- out=DIR tag=NAME [hood=0] [anim=Idle] [t=0.4] [phone=1] [key=10] [shots=lamp,close,back,dark]
var args := {}
var st: Stalker

func _ready() -> void:
	Hud.fade_rect.color.a = 0.0
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_run.call_deferred()

func _lamp(root: Node, pos: Vector3, energy: float, col := Color(1.0, 0.82, 0.6), angle := 55.0) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = pos
	l.light_energy = energy
	l.light_color = col
	l.spot_range = 14.0
	l.spot_angle = angle
	l.spot_attenuation = 0.8
	l.shadow_enabled = true
	root.add_child(l)
	l.look_at(Vector3(pos.x, 0, pos.z) + Vector3(0.01, 0, 0.01))
	return l

func _run() -> void:
	var root := Node3D.new()
	add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.018, 0.025)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.34, 0.45)
	env.ambient_light_energy = 0.12
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.09, 0.12)
	env.fog_density = 0.02
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(40, 40); floor.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.16, 0.16, 0.17); fm.roughness = 0.35
	floor.material_override = fm
	root.add_child(floor)
	var wall := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = Vector3(30, 6, 0.3); wall.mesh = bm
	var wm := StandardMaterial3D.new(); wm.albedo_color = Color(0.3, 0.26, 0.22); wm.roughness = 0.9
	wall.material_override = wm
	wall.position = Vector3(0, 3, -3.0)
	root.add_child(wall)
	# A street lamp just in front of him and above, and one far behind him.
	var key := _lamp(root, Vector3(0.9, 3.6, 2.2), float(args.get("key", "10.0")))
	key.look_at(Vector3(0, 1.5, 0))
	var back := _lamp(root, Vector3(-0.5, 4.0, -2.2), 6.0, Color(0.75, 0.85, 1.0), 40.0)

	if args.has("dark"):
		Stalker.CLOTH_DARK = float(args.dark)
	st = Stalker.new()
	root.add_child(st)
	if args.has("kind"):
		st._make_model(args.kind)
	st.set_physics_process(false)
	st.set_process(false)
	if args.get("hood", "1") == "0":
		st.set_hood(false)
	st.show_at(Vector3.ZERO, Vector3(0, 0, 5), args.get("anim", "Idle"))
	if args.has("t"):
		st.anim.seek(float(args.t), true)
		st.anim.pause()
	if args.get("phone", "0") == "1":
		st.phone_out(true, true)
	var cam := Camera3D.new()
	cam.fov = 70.0
	root.add_child(cam)
	var out: String = args.get("out", "/tmp")
	var tag: String = args.get("tag", "evan")
	var shots := {
		"lamp": [Vector3(0.3, 1.62, 4.0), Vector3(0, 1.2, 0), 70.0],
		"close": [Vector3(0.15, 1.62, 1.3), Vector3(0, 1.55, 0), 55.0],
		"mid": [Vector3(0.2, 1.62, 2.3), Vector3(0, 1.4, 0), 55.0],
		"side": [Vector3(2.2, 1.6, 1.6), Vector3(0, 1.2, 0), 60.0],
		"far": [Vector3(0.5, 1.62, 11.0), Vector3(0, 1.1, 0), 70.0],
	}
	for s in args.get("shots", "lamp,close,side,far").split(","):
		var d: Array = shots[s]
		cam.position = d[0]
		cam.fov = d[2]
		cam.look_at(d[1])
		st.look_target.global_position = cam.global_position
		st.look_mod.influence = 1.0
		for i in 20:
			st._update_phone(1.0 / 60.0)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if args.has("dbg"):
			var sk := st.skeleton
			print("DBG hand ", (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightHand"))).origin, " lower ", (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightLowerArm"))).origin, " upper ", (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightUpperArm"))).origin, " target ", st._phone_target.global_position, " infl ", st._phone_ik.influence, " active ", st._phone_ik.active)
			print("DBG mods ", sk.get_children().map(func(c): return c.get_class()),)
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, tag, s])
		print("SHOT ", s)
	get_tree().quit()
