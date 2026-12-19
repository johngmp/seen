extends SceneTree
## Print each model's overall size and offset: godot --headless --path . --script res://tools/check/sizes.gd -- slug [slug...]
func _init() -> void:
	for slug in OS.get_cmdline_user_args():
		var ps: PackedScene = load("res://assets/models/%s/%s.gltf" % [slug, slug])
		var n: Node3D = ps.instantiate()
		var a := AABB()
		var first := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var t := Transform3D()
			var cur: Node = mi
			while cur != n and cur != null:
				t = (cur as Node3D).transform * t
				cur = cur.get_parent()
			var b: AABB = t * (mi as MeshInstance3D).get_aabb()
			a = b if first else a.merge(b)
			first = false
		print(slug, "  min=", a.position.snapped(Vector3.ONE * 0.01), "  size=", a.size.snapped(Vector3.ONE * 0.01))
		n.free()
	quit()
