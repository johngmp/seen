extends Node
## Dev tool: load a chapter at a checkpoint and photograph several views as the player sees them.
## Args: scene=res://... checkpoint=id out=DIR tag=name first=FRAMES
##   views=yaw,pitch[,x,y,z[,free]]|...   (no x,y,z = stay where the checkpoint put the player;
##   "free" = a camera at exactly x,y,z instead of the player)
var args := {}
var inst: Node
func _ready():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2: args[kv[0]] = kv[1]
	Game.new_game()
	Game.chapter = args.get("chapter", Game.chapter)
	Game.checkpoint = args.get("checkpoint", "prologue")
	Game.settings.content_note_seen = true
	if args.get("nostory", "") == "1":
		Game.flags["dev_no_story"] = true # build the level, run no beats
	if args.has("quality"):
		Game.settings.quality = int(args["quality"])
	Game.settings.hints_seen = ["move", "run", "sneak", "laptop", "phone", "hide", "camera", "look_back"]
	inst = load(args.scene).instantiate()
	get_tree().root.add_child.call_deferred(inst)
	(func(): get_tree().current_scene = inst).call_deferred()
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _run() -> void:
	await _frames(int(args.get("first", "240")))
	Hud.black(false)
	if args.has("call") and inst.has_method(args["call"]):
		inst.call(args["call"]) # e.g. _park_at_marlowe: bring a moving set piece into place
		await _frames(30)
	if args.get("struggle", "0") == "1":
		inst.get("player").struggle()
	if args.get("phone", "0") == "1":
		var ph = inst.get("player").phone
		ph.raise()
	if args.get("phone", "0") == "1" or args.get("struggle", "0") == "1":
		await get_tree().create_timer(1.2).timeout # let the raise / reach animation finish
	var out: String = args.get("out", "/tmp")
	var tag: String = args.get("tag", "t")
	var i := 0
	for v in String(args.get("views", "0,0")).split("|"):
		var p := v.split(",")
		var pl = inst.get("player")
		if pl:
			var pos: Vector3 = pl.global_position
			if p.size() >= 5:
				pos = Vector3(float(p[2]), float(p[3]), float(p[4]))
			if p.size() >= 6 and p[5] == "free":
				# A free camera at exactly this eye position (for close-ups the player can't stand at).
				var fc := Camera3D.new()
				inst.add_child(fc)
				fc.fov = pl.cam.fov
				fc.global_position = pos
				fc.rotation_degrees = Vector3(float(p[1]), float(p[0]), 0)
				fc.make_current()
				if args.get("lamp", "0") == "1":
					# Debug: a bright light at the camera so dark rooms can be inspected.
					var lamp := OmniLight3D.new()
					fc.add_child(lamp)
					lamp.omni_range = 6.0
					lamp.light_energy = 3.0
					lamp.shadow_enabled = true
			else:
				pl.place(pos, float(p[0]), float(p[1]))
		await _frames(int(args.get("settle", "45")))
		await RenderingServer.frame_post_draw
		var path := "%s/%s_%d.png" % [out, tag, i]
		get_viewport().get_texture().get_image().save_png(path)
		print("TOUR ", path, " at ", pl.global_position if pl else Vector3.ZERO)
		if args.get("stats", "0") == "1":
			_print_stats(tag, i, v)
		if pl and args.get("phone", "0") == "1":
			var c := get_viewport().get_camera_3d()
			print("TOUR phone raised ", pl.phone.raised, " mesh ", pl.phone._mesh_root.visible, " rel ", c.global_transform.affine_inverse() * pl.phone.global_position, " player cam ", c == pl.cam, " fps ", Engine.get_frames_per_second())
		i += 1
	get_tree().quit()


## Dev: render cost of this view (stats=1).
func _print_stats(tag: String, i: int, v: String) -> void:
	var vp := get_viewport()
	var V := Viewport.RENDER_INFO_TYPE_VISIBLE
	var S := Viewport.RENDER_INFO_TYPE_SHADOW
	var cam := vp.get_camera_3d()
	var planes := cam.get_frustum()
	var lit := 0
	var shad := 0
	var shad_omni := 0
	var shad_moving := 0
	for l in inst.find_children("*", "Light3D", true, false):
		var L := l as Light3D
		if not L.is_visible_in_tree() or L.light_energy <= 0.0:
			continue
		if L is DirectionalLight3D:
			lit += 1
			if L.shadow_enabled:
				shad += 1
			continue
		var r: float = (L as OmniLight3D).omni_range if L is OmniLight3D else (L as SpotLight3D).spot_range
		var inside := true
		for pl in planes:
			if pl.distance_to(L.global_position) > r:
				inside = false
				break
		if not inside:
			continue
		lit += 1
		if L.shadow_enabled:
			shad += 1
			if L is OmniLight3D:
				shad_omni += 1
	var mem := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0
	var vmem := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0
	print("PERF %s_%d view=%s objects=%d prims=%d draws=%d shadow_objects=%d shadow_draws=%d lights_in_view=%d shadowed=%d shadowed_omni=%d tex_mb=%.0f vid_mb=%.0f setup_ms=%.2f nodes=%d" % [
		tag, i, v,
		vp.get_render_info(V, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		vp.get_render_info(V, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
		vp.get_render_info(V, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		vp.get_render_info(S, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		vp.get_render_info(S, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		lit, shad, shad_omni, mem, vmem,
		RenderingServer.get_frame_setup_time_cpu(), get_tree().get_node_count()])
