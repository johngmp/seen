extends SceneTree
## Prints each model's local AABB and its root children: --script tools/check/measure.gd -- slug,slug
var _done := false

func _process(_d: float) -> bool:
	if _done:
		return true
	_done = true
	var slugs: PackedStringArray = OS.get_cmdline_user_args()[0].split(",")
	for s in slugs:
		var ps: PackedScene = load("res://assets/models/%s/%s.gltf" % [s, s])
		if ps == null:
			print(s, " MISSING"); continue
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
		var kids := []
		for c in n.get_children(): kids.append(String(c.name))
		print("%s pos=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f) kids=%s" % [s, a.position.x, a.position.y, a.position.z, a.size.x, a.size.y, a.size.z, ", ".join(kids).left(200)])
		n.free()
	quit()
	return true
