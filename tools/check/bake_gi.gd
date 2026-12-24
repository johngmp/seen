extends Node
## Dev tool: bake each level's bounce light and save it to assets/gi/ (needs a real renderer:
## run with a display, not --headless).  godot --path . res://tools/check/bake_gi.tscn -- bake_gi
var levels := [["office", "c1_tired"], ["home", "c4_home"]]
var i := 0
var inst: Node
var n := 0
func _ready():
	_load()
func _load():
	Game.new_game()
	Game.settings.content_note_seen = true
	Game.chapter = levels[i][0]
	Game.checkpoint = levels[i][1]
	inst = load("res://scenes/%s.tscn" % levels[i][0]).instantiate()
	add_child(inst)
	n = 0
func _process(_d):
	n += 1
	if n < 3:
		return
	for vg in inst.voxel_gis:
		var path := "res://assets/gi/%s.res" % vg.get_meta("key")
		var e := ResourceSaver.save(vg.data, path)
		print("BAKE saved ", path, " err ", e)
	inst.queue_free()
	i += 1
	if i >= levels.size():
		get_tree().quit()
	else:
		_load.call_deferred()
