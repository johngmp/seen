extends SceneTree
## Print every mesh piece of a model with its size and position: godot --headless --path . --script res://tools/check/pieces.gd -- slug [slug...]
func _init() -> void:
	for slug in OS.get_cmdline_user_args():
		var ps: PackedScene = load("res://assets/models/%s/%s.gltf" % [slug, slug])
		var n: Node3D = ps.instantiate()
		var out := []
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var t := Transform3D()
			var cur: Node = mi
			while cur != n and cur != null:
				t = (cur as Node3D).transform * t
				cur = cur.get_parent()
			var b: AABB = t * (mi as MeshInstance3D).get_aabb()
			out.append("%s size=%s at=%s" % [mi.name, b.size.snapped(Vector3.ONE * 0.01), b.position.snapped(Vector3.ONE * 0.01)])
		print(slug, ":\n  ", "\n  ".join(out))
		n.free()
	quit()
