extends Node
## Dev tool: build HomeBuild alone (no story) and capture views to check the look.
## Args: out=<dir> only=<a,b>
var level: HomeBuild
var shots: Array = []
var i := -1
var frame := 0
var out := "/tmp"
const PER := 26
const F := HomeBuild.F


func _ready():
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("only="): only = a.substr(5)
	Game.new_game()
	Game.chapter = "home"
	Game.checkpoint = "c4_start"
	Game.flags["dev_no_story"] = true
	Game.settings.content_note_seen = true
	level = HomeBuild.new()
	get_tree().root.add_child.call_deferred(level)
	(func(): get_tree().current_scene = level).call_deferred()
	var S = func(p: Vector3, f: Vector3):
		level.stalker.show_at(p, f, "Idle"); level.stalker.player = level.player; level.stalker.look_at_player = false
	var P = func(p: Vector3, yaw: float, pitch := 0.0, eye := -1.0):
		level.player.eye_override = eye; level.player.place(p, yaw, pitch)
	var dark = func(): level.set_power(false)
	var all := {
		"street": func(): P.call(HomeBuild.START, 0.0, 14.0),
		"facade": func(): P.call(Vector3(3.0, 0.05, 11.5), 8.0, 32.0),
		"lobby": func(): P.call(Vector3(-1.2, 0.05, -1.2), 35.0, -4.0),
		"mailbox": func(): P.call(Vector3(-3.6, 0.05, -5.0), 90.0, -8.0),
		"stairs": func(): P.call(Vector3(-5.6, 3.05, -9.3), 100.0, 12.0),
		"corridor": func(): P.call(Vector3(-3.8, F + 0.05, -9.25), -90.0, -2.0),
		"door4b": func(): P.call(Vector3(4.4, F + 0.05, -9.6), 180.0, 0.0),
		"hall": func(): level.door_4b.set_open_instant(true); P.call(Vector3(4.4, F + 0.05, -8.0), 180.0, -6.0),
		"hall_back": func(): P.call(Vector3(4.6, F + 0.05, -5.0), 5.0, -2.0),
		"living": func(): P.call(Vector3(0.8, F + 0.05, -0.8), -62.0, -8.0),
		"living2": func(): P.call(Vector3(5.6, F + 0.05, -0.7), 60.0, -10.0),
		"kitchen": func(): P.call(Vector3(3.0, F + 0.05, -1.0), 45.0, -12.0),
		"fridge": func(): level.set_fridge_photo(true); level.mugs.visible = true; P.call(Vector3(1.1, F + 0.05, -2.7), 30.0, -10.0),
		"bath": func(): P.call(Vector3(3.2, F + 0.05, -5.4), 41.0, -10.0),
		"bath_wet": func(): level.mirror_fog.visible = true; level.shower_wet.visible = true; P.call(Vector3(2.9, F + 0.05, -6.0), 30.0, -15.0),
		"mirror": func(): P.call(Vector3(2.8, F + 0.05, -7.2), 0.0, -5.0),
		"bed_door": func(): P.call(Vector3(5.2, F + 0.05, -3.8), -90.0, -4.0),
		"bedroom": func(): P.call(Vector3(7.0, F + 0.05, -6.8), -148.0, -10.0),
		"bedroom2": func(): P.call(Vector3(10.4, F + 0.05, -1.0), 60.0, -8.0),
		"wardrobe": func(): level.open_wardrobe(0.0); level.biscuit.visible = true; P.call(Vector3(7.8, F + 0.05, -5.6), -12.0, -12.0),
		"desk": func(): P.call(Vector3(7.6, F + 0.05, -2.3), 120.0, -20.0),
		"sightline": func(): level.close_wardrobe(0.0); P.call(Vector3(6.9, F + 0.05, -3.75), 27.6, -3.0),
		"under_bed": func(): S.call(Vector3(9.4, F, -2.9), Vector3(9.6, F, -4.4)); P.call(Vector3(9.95, F + 0.05, -4.4), 180.0, 0.0, 0.2),
		"tub_hide": func(): S.call(Vector3(1.0, F, -7.1), Vector3(1.0, F, -8.0)); P.call(Vector3(0.9, F + 0.05, -8.02), 180.0, 0.0, 0.55),
		"closet_hide": func(): S.call(Vector3(4.7, F, -7.3), Vector3(5.5, F, -7.3)); P.call(Vector3(5.75, F + 0.05, -7.3), 90.0, -4.0, 1.55),
		"sofa_hide": func(): S.call(Vector3(3.2, F, -0.8), Vector3(3.15, F, -2.45)); P.call(Vector3(3.15, F + 0.05, -2.45), -90.0, 0.0, 0.75),
		"dark_living": func(): level.stalker.hide_now(); dark.call(); P.call(Vector3(1.5, F + 0.05, -3.5), -130.0, -6.0),
		"dark_hall": func(): dark.call(); P.call(Vector3(6.9, F + 0.05, -3.75), 27.6, -3.0),
		"dark_bed": func(): dark.call(); P.call(Vector3(7.0, F + 0.05, -6.8), -148.0, -10.0),
		"lightning": func():
			dark.call()
			for ll in level.lightning_lights: ll.light_energy = level.lightning_energy
			S.call(Vector3(6.0, F, -3.8), Vector3(3.0, F, -3.0)); P.call(Vector3(1.5, F + 0.05, -3.5), -100.0, -4.0),
		"balcony": func():
			for ll2 in level.lightning_lights: ll2.light_energy = 0.0
			level.stalker.hide_now(); level.slide_balcony(true, 0.01); P.call(Vector3(9.9, F + 0.05, 0.6), 100.0, -30.0),
		"fire_escape": func(): P.call(Vector3(13.5, 0.05, 8.5), 32.0, 24.0),
		"lindqvist": func(): level.door_4c.set_open_instant(true); P.call(Vector3(4.4, F + 0.05, -9.0), 0.0, -4.0),
	}
	for k in all:
		if only == "" or only.split(",").has(k):
			shots.append([k, all[k]])


func _process(_d):
	frame += 1
	if frame < 30: return
	if frame == 30:
		Hud.black(false)
		Hud.fade_rect.color.a = 0.0
		Hud.set_gameplay_hud(false)
		level.gameplay = false
		level.player.frozen = true
	if i == -1 or (frame - 30) % PER == 0:
		if i >= 0:
			get_viewport().get_texture().get_image().save_png("%s/h_%s.png" % [out, shots[i][0]])
			print("SHOT ", shots[i][0])
		i += 1
		if i >= shots.size():
			get_tree().quit(); return
		shots[i][1].call()
