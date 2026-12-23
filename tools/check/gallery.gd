extends Node
## Dev tool: build the office and capture a set of views to check the look.
var level: Node
var shots: Array = []
var i := -1
var frame := 0
var out := "/tmp"

func _ready():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	Game.new_game()
	Game.checkpoint = "c1_getout"
	Game.settings.content_note_seen = true
	level = load("res://scenes/office.tscn").instantiate()
	get_tree().root.add_child.call_deferred(level)
	(func(): get_tree().current_scene = level).call_deferred()
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("only="): only = a.substr(5)
	var all := {
		"openplan": func(): _zones(true); level.player.place(Vector3(8.5, 0, 12.5), -75, -4),
		"nora_desk": func(): _zones(true); level.player.place(Vector3(18.4, 0, 7.4), -15, -22),
		"corridor12": func():
			level.player.place(level.CAR12 + Vector3(-1.2, 0, 0), -90, 0)
			for d in level.cars["12"].doors: d.position.z = -0.76 if d == level.cars["12"].doors[0] else 0.76
			level.stalker.show_at(level.CAR12 + Vector3(21, 0, 0), level.CAR12, "Idle")
			level.stalker.player = level.player; level.stalker.look_at_player = true
			level.stalker.phone_out(true, true),
		"stalker_close": func():
			level.player.place(level.CARL + Vector3(6, 0, 0), -90, 4)
			level.stalker.show_at(level.CARL + Vector3(9.0, 0, 0.6), level.CARL + Vector3(6, 0, 0), "Idle")
			level.stalker.player = level.player; level.stalker.look_at_player = true,
		"cctv": func():
			level.set_cctv_active(true)
			level.stalker.show_at(level.NORA_DESK + Vector3(0.05, -0.75, 0.62), level.NORA_DESK + Vector3(0, -0.75, 0), "Idle")
			level.stalker.look_point = level.cctv_cams[3].global_position
			level.player.place(Vector3(10.5, level.F13, 5.6), 180, 8),
		"stairs": func(): level.player.place(Vector3(5.2, 0.05, 6.5), 200, -30),
		"lobby": func(): level.stalker.hide_now(); level.player.place(level.CARL + Vector3(1.5, 0, 2), -80, 3),
		"kitchen": func(): level.player.place(Vector3(5.2, 0, 14.6), 130, -5),
		"elevator_lobby": func(): level.player.place(Vector3(7.0, 0, 21.0), 120, 0),
		"staff_board": func(): level.player.place(Vector3(4.0, 0, 17.6), 0, 0),
		"copier": func(): level.player.place(Vector3(34.6, 0, 12.0), -120, -8),
		"lobby_back": func(): level.stalker.hide_now(); level.player.place(level.CARL + Vector3(18.5, 0, 1.2), 90, -12),
		"kitchen_notice": func(): level.player.place(Vector3(2.2, 0, 13.9), 90, 4),
		"evac": func(): _zones(true); level.player.place(Vector3(7.3, 0, 9.0), 90, 0),
		"turned_chair": func(): _zones(true); level.player.place(Vector3(22.5, 0, 8.0), 36, -15),
		"chair_corridor": func():
			_zones(true); level.stalker.hide_now(); level._turn_chair(); level._chair_turned = false
			level.player.place(Vector3(22.5, 0, 8.0), 36, -15),
		"motion_light": func():
			for z in level.zones.values(): z.force(false, false)
			level.stalker.hide_now()
			level.player.place(Vector3(36, 0, 8.5), 90, 0)
			await get_tree().create_timer(0.2).timeout
			var z = level._far_dark_zone()
			print("MOTION zone ", z.name if z else "none")
			if z: z.force(true, false),
		"stalker_front": func():
			_zones(true)
			level.player.place(level.CARL + Vector3(6, 0, 0), -90, 2)
			level.stalker.show_at(level.CARL + Vector3(9.5, 0, 0.2), level.CARL + Vector3(6, 0, 0), "Idle")
			level.stalker.watch(level.player),
		"evan_unhooded": func():
			level.player.place(level.CARL + Vector3(6, 0, 0), -90, 4)
			level.stalker.show_at(level.CARL + Vector3(8.0, 0, 0.3), level.CARL + Vector3(6, 0, 0), "Idle")
			level.stalker.set_hood(false)
			level.stalker.player = level.player; level.stalker.look_at_player = true,
	}
	for k in all:
		if only == "" or only.split(",").has(k):
			shots.append([k, all[k]])

func _zones(on):
	for z in level.zones.values(): z.force(on, true)

func _process(_d):
	frame += 1
	if frame < 30: return
	if frame == 30:
		Hud.black(false)
		var img: Image = level._photo_image
		if img: img.save_png(out + "/g_photo_nora.png")
		var t = level.photo_tower_tex.get_image()
		if t: t.save_png(out + "/g_photo_tower.png")
	if i == -1 or frame % 40 == 0:
		if i >= 0:
			get_viewport().get_texture().get_image().save_png("%s/g_%s.png" % [out, shots[i][0]])
			print("SHOT ", shots[i][0])
		i += 1
		if i >= shots.size():
			get_tree().quit(); return
		shots[i][1].call()
		frame = 1 if frame % 40 != 0 else frame
