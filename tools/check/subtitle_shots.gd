extends Node
## Renders each subtitle style mid-animation and settled, over a dark frame.
## Args: out=DIR
var out := "/tmp"
func _ready():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.1, 0.12)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	var cl := CanvasLayer.new(); cl.layer = -1; add_child(cl); cl.add_child(bg)
	Hud.black(false)
	var lines := [
		["nora", "That's not a smoke detector. That's a lens.", "Nora", false],
		["hushed", "(whispering) There's a man in my apartment. 31 Marlowe Court, 4B. Please.", "Nora", false],
		["shout", "Not that way, love! Back door!", "Clerk", false],
		["evan", "I took my shoes off. I didn't want to wake your neighbours.", "Evan", false],
		["caption", "", "", true],
		["officer_bg", "Apartment's clear, ma'am. Balcony door was open. He went down the fire escape.", "Officer", false],
	]
	for l in lines:
		Hud.clear_subtitles()
		Game.settings.subtitle_bg = l[0] == "officer_bg"
		if l[3]:
			Hud.caption("footsteps on the stairs below, coming up", 4.0)
			Hud.subtitle("Come on. Come on...", 4.0, "Nora")
		else:
			Hud.subtitle(l[1], 6.0, l[2])
		await get_tree().create_timer(0.45).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/sub_%s_mid.png" % [out, l[0]])
		await get_tree().create_timer(2.6).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/sub_%s_end.png" % [out, l[0]])
	get_tree().quit()
