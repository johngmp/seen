extends Node
## Dev: what solid things are at a point? Lists each collider near the given points with its mesh,
## size and the model it belongs to.
## Run: godot --headless --path . res://tools/check/what_is.tscn -- scene=res://scenes/subway.tscn chapter=subway checkpoint=c3_marlowe pts=-18.4,1.7,-463.2;-25.2,-5.8,-439.5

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
	var space := inst.get_world_3d().direct_space_state
	for ps in String(args.get("pts", "")).split(";"):
		var c := ps.split(",")
		var p := Vector3(float(c[0]), float(c[1]), float(c[2]))
		var q := PhysicsShapeQueryParameters3D.new()
		var sp := SphereShape3D.new()
		sp.radius = float(args.get("r", "0.4"))
		q.shape = sp
		q.transform = Transform3D(Basis(), p)
		q.collision_mask = 0xFFFF
		print("WHAT at ", p)
		for r in space.intersect_shape(q, 12):
			var n := r.collider as Node
			var line := "   %s (%s) layer %d" % [n.get_path(), n.get_class(), (n as CollisionObject3D).collision_layer]
			var sh := (n as CollisionObject3D).shape_owner_get_shape(0, 0) if (n as CollisionObject3D).get_shape_owners().size() > 0 else null
			if sh is BoxShape3D:
				line += " box %s" % (sh as BoxShape3D).size
			elif sh:
				line += " %s" % sh.get_class()
			var up := n
			for k in 6:
				if up == null:
					break
				if up is MeshInstance3D and (up as MeshInstance3D).mesh:
					var m := (up as MeshInstance3D).mesh
					line += " mesh=%s aabb=%s" % [m.resource_path.get_file() if m.resource_path != "" else m.get_class(), m.get_aabb().size.snapped(Vector3.ONE * 0.01)]
					break
				if String(up.scene_file_path) != "":
					line += " model=%s" % up.scene_file_path.get_file()
					break
				up = up.get_parent()
			if n is Node3D:
				line += " at %s" % (n as Node3D).global_position.snapped(Vector3.ONE * 0.01)
			print(line)
	get_tree().quit()
