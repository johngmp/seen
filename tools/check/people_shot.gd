extends Node3D
## Renders people for a look check: tools/check/people_shot.gd -- out=DIR kinds=nora,evan anim=Idle t=0.5
var args := {}
func _ready() -> void:
	Hud.fade_rect.color.a = 0.0
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	_run.call_deferred()

func _run() -> void:
	var root := Node3D.new()
	add_child(root)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.37, 0.42)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); floor.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.25, 0.25, 0.26); fm.roughness = 0.8
	floor.material_override = fm
	root.add_child(floor)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 35, 0); key.light_energy = 1.6; key.shadow_enabled = true
	key.light_color = Color(1.0, 0.95, 0.88)
	root.add_child(key)
	var rim := SpotLight3D.new()
	rim.position = Vector3(-1.5, 2.6, -2.0); rim.light_energy = 6.0; rim.spot_range = 8; rim.spot_angle = 40
	rim.light_color = Color(0.7, 0.8, 1.0)
	root.add_child(rim)
	rim.look_at(Vector3(0, 1.4, 0))
	var kinds: PackedStringArray = args.get("kinds", "nora").split(",")
	var anim: String = args.get("anim", "Idle")
	var x := -(kinds.size() - 1) * 0.45
	var people := []
	for k in kinds:
		var m := Person.make(k)
		root.add_child(m)
		m.position.x = x
		x += 0.9
		var ap := Person.player_of(m)
		ap.play(anim)
		ap.seek(float(args.get("t", "0.4")), true)
		ap.pause()
		people.append(m)
	if args.has("list"):
		print("ANIMS ", Person.library().get_animation_list())
	var cam := Camera3D.new()
	root.add_child(cam)
	var w := maxf(kinds.size() * 0.9, 1.2)
	var out: String = args.get("out", "/tmp")
	var shots := {"full": [Vector3(0.4, 1.1, 1.0 + w * 1.6), Vector3(0, 0.95, 0), 40.0],
		"face": [Vector3(people[0].position.x + 0.3, 1.55, 0.95), Vector3(people[0].position.x, 1.5, 0), 22.0],
		"back": [Vector3(-0.6, 1.3, -1.2 - w * 1.4), Vector3(0, 0.95, 0), 40.0]}
	for s in args.get("shots", "full,face").split(","):
		var d: Array = shots[s]
		cam.position = d[0]
		cam.fov = d[2]
		cam.look_at(d[1])
		for i in 8:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, "_".join(kinds), s])
		print("SHOT ", s)
	get_tree().quit()
