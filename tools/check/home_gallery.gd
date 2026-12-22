extends Node
## Dev tool: build Chapter 4 (no story) and capture a set of views to check the look.
## Args: out=<dir> only=<a,b>
var level: Node
var shots: Array = []
var i := -1
var frame := 0
var out := "/tmp"
const PER := 26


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
	level = load("res://scenes/home.tscn").instantiate()
	get_tree().root.add_child.call_deferred(level)
	(func(): get_tree().current_scene = level).call_deferred()
	var F := 9.0
	var win_base := {}
	var flash = func(k: float):
		# The peak of home.gd's _lightning(): HomeBuild's lightning lights at full energy and the
		# window lights at 15x (both back to normal with k = 0).
		var ll = level.get("lightning_lights")
		if ll:
			for l in ll: l.light_energy = float(level.get("lightning_energy")) * k * float(l.get_meta("flash_scale", 1.0))
		var wl = level.get("window_lights")
		if wl:
			for l in wl:
				if not win_base.has(l): win_base[l] = l.light_energy
				l.light_energy = win_base[l] * (1.0 + 14.0 * k)
	var power = func(on: bool):
		if level.has_method("set_power"): level.set_power(on)
		flash.call(0.0)
	var him = func(p: Vector3, face: Vector3, anim := "Idle"):
		level.stalker.show_at(p, face, anim); level.stalker.player = level.player; level.stalker.look_at_player = true
	var away = func(): level.stalker.hide_now(); power.call(true)
	var lamps_off = func():
		for li in 3: level.set_lamp(li, false)
	var wrong = func(on: bool):
		# Wave 2's wrong details shown (on) or as she left them.
		if on:
			for id in level.DETAIL_ORDER: level._show_detail(id)
			return
		level.toothbrush2.visible = false; level.set_toilet_seat(false); level.bed_made.visible = true
		level.bed_slept.visible = false; level.gown_hook.visible = true; level.gown_chair.visible = false
	var all := {
		"street": func(): away.call(); look(Vector3(-2.5, 0.05, 9.0), Vector3(-2.5, 6.0, 0.0)),
		"facade": func(): look(Vector3(4.0, 0.05, 12.0), Vector3(4.0, 8.0, 0.0)),
		"lobby": func(): look(Vector3(1.2, 0.05, -1.0), Vector3(-5.0, 1.3, -5.5)),
		"mailbox": func(): look(Vector3(-3.9, 0.05, -5.0), Vector3(-4.95, 1.3, -5.0)),
		"stairs": func(): look(Vector3(-6.0, 3.05, -9.3), Vector3(-8.0, 4.6, -13.0)),
		"corridor": func(): look(Vector3(-4.2, F + 0.05, -9.25), Vector3(6.0, F + 1.3, -9.25)),
		"door_4b": func(): look(Vector3(4.4, F + 0.05, -9.7), Vector3(4.4, F + 1.2, -8.5)),
		"hall": func(): look(Vector3(4.4, F + 0.05, -8.0), Vector3(4.4, F + 1.2, -3.0)),
		"hall_back": func(): look(Vector3(4.4, F + 0.05, -5.2), Vector3(4.4, F + 1.3, -8.5)),
		"living": func(): look(Vector3(0.9, F + 0.05, -4.1), Vector3(6.4, F + 1.0, -1.2)),
		"living_tv": func(): look(Vector3(2.6, F + 0.05, -2.3), Vector3(6.4, F + 1.0, -2.3)),
		"kitchen": func(): look(Vector3(3.2, F + 0.05, -1.0), Vector3(0.3, F + 1.0, -4.3)),
		"dining": func(): look(Vector3(5.6, F + 0.05, -3.8), Vector3(1.5, F + 0.8, -0.8)),
		"bath": func(): look(Vector3(3.2, F + 0.05, -5.4), Vector3(0.8, F + 1.2, -8.1)),
		"bath_mirror": func(): look(Vector3(2.8, F + 0.05, -6.6), Vector3(2.8, F + 1.5, -8.5)),
		"bedroom": func(): look(Vector3(6.9, F + 0.05, -0.9), Vector3(10.6, F + 0.8, -4.6)),
		"bed_side": func(): look(Vector3(7.4, F + 0.05, -6.6), Vector3(10.0, F + 0.6, -2.0)),
		"desk": func(): look(Vector3(8.0, F + 0.05, -1.8), Vector3(6.5, F + 0.9, -1.5)),
		"closet": func(): look(Vector3(8.4, F + 0.05, -5.6), Vector3(8.4, F + 1.2, -8.4)),
		"balcony": func(): look(Vector3(9.7, F + 0.05, 0.7), Vector3(9.7, 2.0, 6.0)),
		"window_view": func(): look(Vector3(4.5, F + 0.05, -1.2), Vector3(4.5, F + 0.5, 6.0)),
		"hunt_dark": func(): power.call(false); look(Vector3(1.0, F + 0.05, -0.8), Vector3(6.0, F + 1.0, -4.5)),
		"hunt_him": func(): power.call(false); him.call(Vector3(4.4, F, -6.0), Vector3(4.4, F, -1.0)); look(Vector3(3.6, F + 0.05, -1.2), Vector3(4.4, F + 1.5, -6.0)),
		"hunt_bed": func(): power.call(false); him.call(Vector3(8.0, F, -3.0), Vector3(9.5, F, -4.4)); look(Vector3(7.6, F + 0.05, -6.4), Vector3(8.0, F + 1.3, -3.0)),
		# The hunt's lightning frame: the bedroom doorway lit for an instant, him in it.
		"hunt_lightning": func(): power.call(false); flash.call(1.0); him.call(Vector3(6.9, F, -3.8), Vector3(9.6, F, -2.0), "Walk_Formal"); look(Vector3(9.6, F + 0.05, -2.0), Vector3(6.9, F + 1.4, -3.8)),
		"hunt_lightning_living": func(): power.call(false); flash.call(1.0); level.stalker.hide_now(); look(Vector3(0.8, F + 0.05, -0.8), Vector3(6.0, F + 1.0, -4.0)),
		"ep_door_4c": func(): power.call(true); level.stalker.hide_now(); look(Vector3(4.4, F + 0.05, -8.9), Vector3(4.4, F + 1.1, -10.0)),
		"ep_window": func(): power.call(true); him.call(Vector3(9.7, F, -0.5), Vector3(9.7, F, 5.0)); look(Vector3(9.0, 0.05, 11.0), Vector3(9.7, F + 1.5, 0.0)),
		"ep_street": func(): level.stalker.hide_now(); look(Vector3(-1.0, 0.05, 7.5), Vector3(6.0, 1.5, 4.0)),
		# The scare pass (docs/SCARE-PASS.md): wave 2's intimate wrong details, before and after.
		"wd_before_bath": func(): away.call(); wrong.call(false); look(Vector3(2.4, F + 0.05, -6.9), Vector3(3.0, F + 0.95, -8.3)),
		"wd_bath": func(): away.call(); wrong.call(true); look(Vector3(2.4, F + 0.05, -6.9), Vector3(3.0, F + 0.95, -8.3)),
		"wd_toilet": func(): away.call(); wrong.call(true); look(Vector3(1.7, F + 0.05, -5.5), Vector3(0.35, F + 0.5, -6.0)),
		"wd_before_bed": func(): away.call(); wrong.call(false); look(Vector3(8.1, F + 0.05, -2.2), Vector3(9.8, F + 0.6, -4.2)),
		"wd_bed": func(): away.call(); wrong.call(true); look(Vector3(8.1, F + 0.05, -2.2), Vector3(9.8, F + 0.6, -4.2)),
		"wd_gown_hook": func(): away.call(); wrong.call(false); look(Vector3(8.3, F + 0.05, -3.6), Vector3(6.6, F + 1.3, -5.05)),
		"wd_gown_chair": func(): away.call(); wrong.call(true); look(Vector3(8.6, F + 0.05, -2.9), Vector3(7.4, F + 0.5, -1.45)),
		"fridge_ajar": func(): away.call(); wrong.call(false); level.set_fridge_ajar(true, 0.01); look(Vector3(3.4, F + 0.05, -1.4), Vector3(0.5, F + 0.9, -3.9)),
		"fridge_ajar_dark": func(): away.call(); lamps_off.call(); level.set_fridge_ajar(true, 0.01); look(Vector3(3.4, F + 0.05, -1.4), Vector3(0.5, F + 0.9, -3.9)),
		# The coat on the hall hook: in the dark, in the flash that makes it a man, in the next one.
		"coat_dark": func(): level.set_fridge_ajar(false, 0.01); power.call(false); level.stalker.hide_now(); look(Vector3(4.6, F + 0.05, -3.4), Vector3(3.84, F + 1.4, -7.45)),
		"coat_man": func(): power.call(false); level.player.cam.cull_mask |= 32; level._coat_silhouette(true); flash.call(1.0); look(Vector3(4.6, F + 0.05, -3.4), Vector3(3.84, F + 1.4, -7.45)),
		"coat_real": func(): power.call(false); level._coat_silhouette(false); flash.call(1.0); look(Vector3(4.6, F + 0.05, -3.4), Vector3(3.84, F + 1.4, -7.45)),
		"coat_man_far": func(): power.call(false); level._coat_silhouette(true); flash.call(1.0); look(Vector3(4.2, F + 0.05, -1.0), Vector3(3.84, F + 1.4, -7.45)),
		# The TV turning itself on, showing his camera's view of her from behind.
		"tv_on": func(): level._coat_silhouette(false); power.call(false); level.stalker.hide_now(); look(Vector3(2.9, F + 0.05, -2.5), Vector3(6.25, F + 1.1, -2.3)); level.debug_tv(2),
		"tv_close": func(): look(Vector3(4.9, F + 0.05, -2.3), Vector3(6.25, F + 1.1, -2.3)),
		# The peephole: empty, covered, pulling away, and in the hunt with the corridor dark.
		"peep_empty": func(): level._tv_off(); power.call(true); level.debug_peephole("empty"),
		"peep_covered": func(): level._peep_close(); level.debug_peephole("covered", 0.0),
		"peep_pull": func(): level._peep_close(); level.debug_peephole("covered", 0.3),
		"peep_dark": func(): level._peep_close(); power.call(false); level.debug_peephole("dark"),
	}
	for k in all:
		if only == "" or only.split(",").has(k):
			shots.append([k, all[k]])


## Place the player at `from` looking at `to`.
func look(from: Vector3, to: Vector3):
	var d := to - (from + Vector3(0, 1.6, 0))
	level.player.place(from, rad_to_deg(atan2(-d.x, -d.z)), rad_to_deg(atan2(d.y, Vector2(d.x, d.z).length())))
	if level.get("rain") and level.has_method("rain_follow"):
		level.rain_follow()


func _process(_d):
	frame += 1
	if frame < 30: return
	if frame == 30:
		Hud.black(false)
		Hud.fade_rect.color.a = 0.0
		Hud.set_gameplay_hud(false)
		Hud.set_objectives([], 0.0)
		Hud.note_panel.visible = false # the sticky note would sit over every shot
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
