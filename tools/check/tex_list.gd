extends Node
## Dev: textures a chapter uses, biggest first, with an estimate of their video memory.
var args := {}
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	Game.chapter = args.get("chapter", "office")
	Game.checkpoint = args.get("checkpoint", "c1_start")
	var inst: Node3D = load(args.get("scene", "res://scenes/office.tscn")).instantiate()
	get_tree().root.add_child.call_deferred(inst)
	for i in 10:
		await get_tree().physics_frame
	await get_tree().create_timer(1.0).timeout
	var texs := {}
	for n in inst.find_children("*", "GeometryInstance3D", true, false):
		var mats := []
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var mi := n as MeshInstance3D
			for i in mi.mesh.get_surface_count():
				mats.append(mi.get_active_material(i))
		if (n as GeometryInstance3D).material_override:
			mats.append((n as GeometryInstance3D).material_override)
		for m in mats:
			if m is BaseMaterial3D:
				for p in ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture", "ao_texture", "emission_texture", "orm_texture"]:
					var t = m.get(p)
					if t is Texture2D and t.resource_path != "":
						texs[t.resource_path] = t
			elif m is ShaderMaterial:
				for u in (m as ShaderMaterial).shader.get_shader_uniform_list() if (m as ShaderMaterial).shader else []:
					var t = (m as ShaderMaterial).get_shader_parameter(u.name)
					if t is Texture2D and t.resource_path != "":
						texs[t.resource_path] = t
	for d in inst.find_children("*", "Decal", true, false):
		for t in [(d as Decal).texture_albedo, (d as Decal).texture_normal, (d as Decal).texture_orm, (d as Decal).texture_emission]:
			if t and t.resource_path != "":
				texs[t.resource_path] = t
	var rows := []
	var total := 0.0
	for k in texs:
		var t: Texture2D = texs[k]
		var mb := t.get_width() * t.get_height() * 1.0 * 1.33 / 1048576.0  # BC3/BC7-ish, with mipmaps
		rows.append([mb, k, t.get_width(), t.get_height()])
		total += mb
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("TEX total %.0f MB in %d textures" % [total, rows.size()])
	for r in rows.slice(0, 25):
		print("TEX %.1f MB %dx%d %s" % [r[0], r[2], r[3], r[1]])
	get_tree().quit()
