extends Node
## Dev tool: build the street and capture a set of views to check the look.
## Args: out=<dir> only=<a,b>
var level: Node
var shots: Array = []
var i := -1
var frame := 0
var out := "/tmp"
const PER := 24

func _ready():
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("only="): only = a.substr(5)
	Game.new_game()
	Game.chapter = "street"
	Game.checkpoint = "c2_choice"
	Game.flags["dev_no_story"] = true
	Game.settings.content_note_seen = true
	level = load("res://scenes/street.tscn").instantiate()
	get_tree().root.add_child.call_deferred(level)
	(func(): get_tree().current_scene = level).call_deferred()
	var S = func(p, f, anim := "Idle"):
		level.stalker.show_at(p, f, anim); level.stalker.player = level.player; level.stalker.look_at_player = true
	var all := {
		"start": func(): level.stalker.hide_now(); level.player.place(Vector3(-11, 0, 1.2), -90, 2),
		"west_view": func(): level.player.place(Vector3(40, 0, 2.0), 90, 0),
		"bridal": func(): S.call(Vector3(27.6, 0, 16.6), Vector3(27, 0, 2.6)); level.player.place(Vector3(27, 0, 2.6), 0, -2),
		"shelter": func(): level.stalker.hide_now(); level.player.place(Vector3(58, 0, 2.6), -90, 0),
		"alley": func(): level.player.place(Vector3(83.5, 0, -5.0), 0, 0),
		"store_ext": func(): S.call(level.ACROSS, Vector3(128, 0, 0)); level.player.place(Vector3(118.5, 0, 9.0), -25, 2),
		"store_int": func(): level.player.place(Vector3(133.5, 0, -2.0), 100, -6),
		"store_window": func(): S.call(level.ACROSS, Vector3(124, 0, -1.5)); level.player.place(Vector3(125.0, 0, -1.6), 180, 0),
		"bay": func(): S.call(level.TRUCK + Vector3(-3.6, 0, -2.1), Vector3(128, 0, -19.5), "Walk_Formal"); level.player.place(Vector3(128, 0, -19.6), 10, 0),
		"lot": func(): level.stalker.hide_now(); level.player.place(Vector3(162, 0, -37), -125, 0),
		"halden": func(): level.player.place(Vector3(186.5, 0, -19.0), 180, 0),
		"station": func(): S.call(Vector3(184.6, 0, 2.0), Vector3(178, -2, 2)); level.player.place(Vector3(178.5, -1.9, 2.0), -90, 8),
		"across": func():
			S.call(level.ACROSS, Vector3(level.ACROSS.x, 0, 0)); level.stalker.phone_out(true, true)
			level.player.place(level.ACROSS + Vector3(-3.0, 0, -6.5), -155, 6),
		"stalker_lamp": func():
			S.call(Vector3(43.5, 0, 7.8), Vector3(40, 0, 2)); level.player.place(Vector3(40, 0, 2.0), -148, 4)
			await get_tree().create_timer(0.5).timeout
			var st = level.stalker
			var cam: Camera3D = get_viewport().get_camera_3d()
			print("DBG vis=", st.is_visible_in_tree(), " pos=", st.global_position, " mode=", st.mode, " inview=", cam.is_position_in_frustum(st.global_position + Vector3(0, 1, 0)), " screen=", cam.unproject_position(st.global_position + Vector3(0, 1, 0)), " model=", st.model.global_position, " meshes=", st.model.find_children("*", "MeshInstance3D", true, false).size()),
		"clerk": func(): level.player.place(level.COUNTER + Vector3(2.5, 0, 0.0), 90, -4),
		"works": func(): level.stalker.hide_now(); level.player.place(Vector3(134, 0, 2.0), -90, 0),
		"bus_man": func(): level.stalker.hide_now(); level._stop_man.visible = true; level.player.place(Vector3(62.5, 0, 2.4), -90, -2),
		"bus_man_turned": func():
			level.stalker.hide_now(); level._stop_man.visible = true; level.player.place(Vector3(66.5, 0, 2.2), -90, -4)
			level._stop_turned = true; level._stop_look.influence = 1.0,
		"bus_man_past": func():
			level.stalker.hide_now(); level._stop_man.visible = true; level.player.place(Vector3(75.0, 0, 2.2), 95, -4)
			level._stop_turned = true; level._stop_look.influence = 1.0,
		"parked_car": func():
			level.stalker.hide_now(); level.set_car_light(level.parked_cars[0], true)
			level.player.place(Vector3(44.0, 0, 3.0), -120, -6),
		"parked_car_off": func():
			level.set_car_light(level.parked_cars[0], false)
			level.player.place(Vector3(44.0, 0, 3.0), -120, -6),
		"stalker_front": func():
			S.call(Vector3(43.5, 0, 6.2), Vector3(41, 0, 2.6)); level.stalker.watch(level.player)
			level.player.place(Vector3(41, 0, 2.6), -150, 6),
	}
	for k in all:
		if only == "" or only.split(",").has(k):
			shots.append([k, all[k]])

func _process(_d):
	frame += 1
	if frame < 30: return
	if frame == 30:
		Hud.black(false)
		Hud.set_gameplay_hud(false)
		level.gameplay = false
		level.player.frozen = true
	if i == -1 or (frame - 30) % PER == 0:
		if i >= 0:
			get_viewport().get_texture().get_image().save_png("%s/s_%s.png" % [out, shots[i][0]])
			print("SHOT ", shots[i][0])
		i += 1
		if i >= shots.size():
			get_tree().quit(); return
		shots[i][1].call()
