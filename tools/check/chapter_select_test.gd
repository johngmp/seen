extends Node
## Chapter select: the menu page with Chapters 1-3 reached, then starting Chapter 3 from it.
## Args: out=DIR
var out := "/tmp"
func _ready():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	Game.settings.content_note_seen = true
	Game.settings.brightness_set = true
	Game.settings.chapters_reached = ["office", "street", "subway"]
	var menu: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(menu)
	await get_tree().create_timer(2.5).timeout
	var page: Control = menu._make_chapters()
	menu._show_page(page)
	await get_tree().create_timer(0.6).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/chapters.png")
	# Starting a chapter replaces the current scene: make the menu current so this node survives.
	get_tree().current_scene = menu
	Game.start_chapter("subway")
	await get_tree().create_timer(12.0).timeout
	var s := get_tree().current_scene
	var ok := s != null and s.scene_file_path == "res://scenes/subway.tscn" and Game.checkpoint == "c3_start" and Game.evidence.is_empty()
	print("CHAPTERSEL scene=%s checkpoint=%s evidence=%d %s" % [s.scene_file_path if s else "-", Game.checkpoint, Game.evidence.size(), "PASS" if ok else "FAIL"])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/chapter3_start.png")
	get_tree().quit()
