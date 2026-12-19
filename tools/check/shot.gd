extends Node
## Dev tool: open a scene, optionally move the player, wait, and save screenshots.
## Args after "--": scene=res://... frames=120 out=/path.png checkpoint=id pos=x,y,z yaw=deg pitch=deg
## shots=frame:path;frame:path  call=method (called on the level after load)
var args := {}
var frame := 0
var inst: Node

func _ready():
	for a in OS.get_cmdline_user_args():
		var kv = a.split("=", true, 1)
		if kv.size() == 2: args[kv[0]] = kv[1]
	if args.has("checkpoint"):
		Game.new_game()
		Game.checkpoint = args.checkpoint
	if args.has("quality"):
		Game.settings.quality = int(args.quality)
	Game.settings.content_note_seen = args.get("note", "1") == "1"
	var ps: PackedScene = load(args.get("scene", "res://scenes/main.tscn"))
	inst = ps.instantiate()
	get_tree().root.add_child.call_deferred(inst)
	(func(): get_tree().current_scene = inst).call_deferred()

func _process(_d):
	frame += 1
	if frame == 3 and args.has("pos") and inst.get("player"):
		var p = args.pos.split(",")
		inst.player.place(Vector3(float(p[0]), float(p[1]), float(p[2])), float(args.get("yaw", "0")), float(args.get("pitch", "0")))
	if frame == 3 and args.get("black", "0") == "0":
		Hud.black(false)
	if frame == 3 and args.has("call"):
		for c in args.call.split(";"):
			inst.call(c)
	var shots: Array = []
	if args.has("shots"):
		for s in args.shots.split(";"):
			var kv = s.split(":", true, 1)
			shots.append([int(kv[0]), kv[1]])
	else:
		shots.append([int(args.get("frames", "120")), args.get("out", "/tmp/shot.png")])
	for s in shots:
		if frame == s[0]:
			var img := get_viewport().get_texture().get_image()
			img.save_png(s[1])
			print("SHOT ", s[1])
	var last := 0
	for s in shots: last = max(last, s[0])
	if frame > last:
		get_tree().quit()
