extends Node
## Dev tool: compile every script (with autoloads present) and optionally run a scene for N frames.
func _ready():
	var bad := 0
	bad += _scan("res://scripts")
	print("CHECK done, failures: ", bad)
	get_tree().quit()
func _scan(d) -> int:
	var bad := 0
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".gd"):
			var s = load(d + "/" + f)
			if s == null or not s.can_instantiate():
				print("FAILED ", d, "/", f)
				bad += 1
	for sub in DirAccess.get_directories_at(d):
		bad += _scan(d + "/" + sub)
	return bad
