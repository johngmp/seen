extends Node
## Dev: list every light in a chapter (type, range, energy, shadows, where, which node made it).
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
	for l in inst.find_children("*", "Light3D", true, false):
		var L := l as Light3D
		var r := 0.0
		if L is OmniLight3D: r = (L as OmniLight3D).omni_range
		elif L is SpotLight3D: r = (L as SpotLight3D).spot_range
		print("LIGHT %s r=%.1f e=%.2f shadow=%s vis=%s fade=%s at=%s parent=%s" % [L.get_class().replace("Light3D", ""), r, L.light_energy, L.shadow_enabled, L.is_visible_in_tree(), L.distance_fade_enabled, L.global_position.snapped(Vector3.ONE * 0.1), L.get_parent().name])
	get_tree().quit()
