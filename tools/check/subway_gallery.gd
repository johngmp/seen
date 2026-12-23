extends Node
## Dev tool: build the subway chapter and capture a set of views to check the look.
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
	Game.chapter = "subway"
	Game.checkpoint = "c3_start"
	Game.flags["dev_no_story"] = true
	Game.settings.content_note_seen = true
	level = load("res://scenes/subway.tscn").instantiate()
	get_tree().root.add_child.call_deferred(level)
	(func(): get_tree().current_scene = level).call_deferred()
	var R: Vector3 = SubwayBuild.RIDE
	var S = func(p, f, anim := "Idle"):
		level.stalker.show_at(p, f, anim); level.stalker.player = level.player; level.stalker.look_at_player = true
	var ride = func():
		level.marlowe.visible = false; level.stop_station.visible = false; level.place_tunnel()
	var at_marlowe = func():
		level.marlowe.position.x = 0.0; level.marlowe.visible = true; level.stop_station.visible = false; level.place_tunnel(); level.marlowe_mood()
	var all := {
		"hall": func(): level.stalker.hide_now(); level.player.place(level.START, 0, 0),
		"gates": func(): level.player.place(Vector3(-0.3, 0, -8.3), 35, -30),
		"esc_top": func(): level.player.place(Vector3(-2.3, 0, -16.0), 0, -18),
		"esc_bottom": func(): level.player.place(Vector3(0.5, -7, -31.5), 180, 22),
		"platform": func(): level.player.place(Vector3(10, -7, -38.0), 100, -2),
		"man": func(): S.call(level.MAN_SPOT, level.MAN_SPOT + Vector3(0, 0, -3)); level.stalker.look_at_player = false; level.player.place(Vector3(-3, -7, -38.5), 20, -3),
		"train_p1": func():
			level.stalker.hide_now(); level.train_p1.visible = true; level.train_p1.position.x = 0.0; level.train_p1.open_doors(1.0, false); level.player.place(Vector3(4.6, -7, -37.2), 15, -4),
		"train_in": func(): level.player.place(Vector3(-0.5, -7, -42.5), -90, 0),
		"ride_seat": func(): ride.call(); S.call(R + Vector3(-0.5, 0, 0), R + level.SEAT); level.player.eye_override = 1.2; level.player.place(R + level.SEAT, -90, -2),
		"ride_close": func(): ride.call(); S.call(R + Vector3(-7.35, 0, 0), R + level.SEAT); level.stalker.phone_out(true, true); level.player.place(R + level.SEAT, -90, 0),
		"ride_window": func(): ride.call(); level.stalker.hide_now(); level.player.place(R + level.SEAT, -10, 0),
		"sleeper_far": func(): ride.call(); level.stalker.hide_now(); level.player.eye_override = 1.2; level.player.place(R + level.SEAT, 75, -4),
		"sleeper_close": func(): ride.call(); level.stalker.hide_now(); level.player.eye_override = -1.0; level.player.place(R + Vector3(Train.car_x(2) - 5.4, 0, 0.1), 105, -22),
		"stop": func():
			level.set_stop_name("Cardew Rd"); level.stop_station.position.x = 0.0; level.stop_station.visible = true; level.place_tunnel(); level.ride_train.open_doors(-1.0, false); level.player.eye_override = -1.0; level.player.place(R + Vector3(-11.5, 0, 0.4), 30, -2),
		"m_platform": func(): at_marlowe.call(); level.player.place(R + Vector3(-10, 0, -4.2), 95, 0),
		"m_passage": func(): level.player.place(R + Vector3(-25.5, 0, -7.5), 0, 0),
		"m_gates": func(): level.player.place(R + Vector3(-25.2, 0, -16.5), 0, -5),
		"m_esc": func(): level.player.place(R + Vector3(-23.0, 0, -21.8), 0, 22),
		"m_concourse": func(): S.call(R + Vector3(-23, 7, -37.5), R + Vector3(-18, 7, -44)); level.player.place(R + Vector3(-25.5, 7, -38.0), -40, -4),
		"m_hide": func(): S.call(R + Vector3(-14.4, 7, -41.6), R + level.M_HIDE); level.player.place(R + level.M_HIDE, -150, 0); level.player._set_crouch(true),
		"m_exit": func(): level.stalker.hide_now(); level.player._set_crouch(false); level.player.place(R + Vector3(-27.5, 7, -46.0), 0, 0),
		"m_street": func(): level.m_rain.emitting = true; level.player.place(R + Vector3(level.M_GATE_EXIT_X, level.M_STREET_Y, -60.0), 0, 10),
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
			get_viewport().get_texture().get_image().save_png("%s/s_%s.png" % [out, shots[i][0]])
			print("SHOT ", shots[i][0])
		i += 1
		if i >= shots.size():
			get_tree().quit(); return
		shots[i][1].call()
