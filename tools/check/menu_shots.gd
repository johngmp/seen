extends Node
## Screenshots of the menu pages: Controls, Settings (scrolled to the end), the pause menu's
## Controls.   -- out=DIR
var out := "/tmp"

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	Game.settings.content_note_seen = true
	Game.settings.brightness_set = true
	Game.settings.show_fps = true
	var menu: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child.call_deferred(menu)
	await get_tree().create_timer(3.0).timeout
	var mm: Node = menu if menu.has_method("_show_page") else menu.find_children("*", "", true, false).filter(func(n): return n.has_method("_show_page"))[0]
	mm._show_page(mm._page("Controls", HelpText.CONTROLS))
	await _shot("menu_controls")
	mm._show_page(mm._settings)
	var sc: ScrollContainer = mm._settings.find_children("*", "ScrollContainer", true, false)[0]
	await get_tree().process_frame
	sc.scroll_vertical = 100000
	await _shot("menu_settings_end")
	menu.queue_free()
	await get_tree().process_frame
	Hud.pause_menu.visible = true
	Hud.pause_menu._open_controls()
	await _shot("pause_controls")
	get_tree().quit()

func _shot(n: String) -> void:
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	print("SHOT ", n)
