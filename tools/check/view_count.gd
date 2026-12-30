extends Node
## Dev: what fills a view? Counts drawable objects in the camera's frustum (no occlusion), grouped.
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
	var pl = inst.get("player")
	var yaw := float(args.get("yaw", "0"))
	pl.place(pl.global_position, yaw, -5.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var cam: Camera3D = pl.cam
	var planes := cam.get_frustum()
	var groups := {}
	var total := 0
	for g in inst.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		var ab := gi.global_transform * gi.get_aabb()
		var c := ab.get_center()
		var r := ab.size.length() * 0.5
		var inside := true
		for p in planes:
			if p.distance_to(c) > r:
				inside = false
				break
		if not inside:
			continue
		var d := cam.global_position.distance_to(c)
		if gi.visibility_range_end > 0.0 and d > gi.visibility_range_end:
			continue
		var surf := 1
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
			surf = (gi as MeshInstance3D).mesh.get_surface_count()
		var bucket := "near" if d < 25.0 else ("mid" if d < 60.0 else "far")
		if bucket == "far":
			var sz := ab.size.length()
			var em := false
			if gi is MeshInstance3D:
				var m = gi.material_override if gi.material_override else ((gi as MeshInstance3D).get_active_material(0) if (gi as MeshInstance3D).mesh and (gi as MeshInstance3D).mesh.get_surface_count() > 0 else null)
				em = m is BaseMaterial3D and (m.emission_enabled or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED)
			bucket = "far size<%s%s" % ["1" if sz < 1.0 else ("2" if sz < 2.0 else ("4" if sz < 4.0 else ("8" if sz < 8.0 else "big"))), " GLOW" if em else ""]
		var key := ""
		var up: Node = gi
		for k in 4:
			if up == null: break
			if String(up.scene_file_path) != "":
				key = up.scene_file_path.get_file()
				break
			up = up.get_parent()
		if key.ends_with("street.tscn") and bucket == "far size<1":
			var mm = gi.material_override if gi.material_override else ((gi as MeshInstance3D).get_active_material(0) if gi is MeshInstance3D and (gi as MeshInstance3D).mesh else null)
			key = "%s mat=%s parent=%s" % [gi.get_class(), mm.get_class() if mm else "none", gi.get_parent().name]
		if key == "":
			key = "%s %s" % [gi.get_class(), ((gi as MeshInstance3D).mesh.get_class() if gi is MeshInstance3D and (gi as MeshInstance3D).mesh else "")]
		var kk := "%s | %s" % [key, bucket]
		groups[kk] = groups.get(kk, 0) + surf
		total += surf
	var rows := []
	for k in groups: rows.append([groups[k], k])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	print("VIEW total draws ~%d" % total)
	for r in rows.slice(0, 30): print("VIEW %5d %s" % [r[0], r[1]])
	get_tree().quit()
