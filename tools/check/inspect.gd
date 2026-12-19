extends SceneTree
## Print each model's top-level pieces and their sizes: godot --headless --path . --script res://tools/check/inspect.gd -- slug [slug...]

func _init() -> void:
	for slug in OS.get_cmdline_user_args():
		var ps: PackedScene = load("res://assets/models/%s/%s.gltf" % [slug, slug])
		var root := ps.instantiate()
		print("== ", slug)
		_walk(root, 0, Transform3D.IDENTITY)
		root.free()
	quit()


func _walk(n: Node, depth: int, xf: Transform3D) -> void:
	var t := xf
	if n is Node3D:
		t = xf * (n as Node3D).transform
	if n is MeshInstance3D:
		var a: AABB = t * (n as MeshInstance3D).get_aabb()
		print("  ".repeat(depth), n.name, "  pos=", a.position.snapped(Vector3.ONE * 0.01), " size=", a.size.snapped(Vector3.ONE * 0.01))
	elif depth <= 2:
		print("  ".repeat(depth), n.name, " (", n.get_class(), ")")
	for c in n.get_children():
		_walk(c, depth + 1, t)
