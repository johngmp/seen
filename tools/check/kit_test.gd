extends Node3D
## Dev tool: build a facade from the apartment kit and render it at night.
const K := "modular_urban_apartments_facade"
var f := 0
var out := "/tmp"
func _ready():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	Hud.black(false)
	Hud.set_gameplay_hud(false)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.02, 0.02, 0.03)
	e.ambient_light_color = Color(0.45, 0.5, 0.6)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_energy = 0.15
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new(); we.environment = e; add_child(we)
	B.box(self, Vector3(30, 0.1, 20), Vector3(6, -0.05, 6), B.mat("asphalt_02", 0.3))
	var cols := ["window_centered_large", "window_centered_small", "window_centered_double", "window_offset_small", "door_window_small"]
	for i in cols.size():
		for s in 3:
			var suf := "0%d" % (s + 1)
			var wall := "wall_%s_%s" % [cols[i], suf]
			var a := B.piece_aabb(K, wall)
			if a.size == Vector3.ZERO:
				print("missing ", wall)
				continue
			var ref := Vector3(a.position.x, a.position.y, a.end.z)
			var pos := Vector3(i * 3.0, 3.0 + s * 3.0, 0)
			B.piece(self, K, wall, ref, pos)
			var win := "%s_%s" % [cols[i], suf]
			if cols[i] == "door_window_small":
				win = "door_window_small_%s" % suf
			B.piece(self, K, win, ref, pos)
	var l := SpotLight3D.new(); add_child(l); l.position = Vector3(7, 7, 6); l.rotation_degrees = Vector3(-60, 0, 0)
	l.spot_range = 20; l.spot_angle = 50; l.light_energy = 6; l.light_color = Color(1, 0.7, 0.4); l.shadow_enabled = true
	var c := Camera3D.new(); add_child(c); c.look_at_from_position(Vector3(7.5, 1.7, 14), Vector3(7.5, 6, 0)); c.make_current()
func _process(_d):
	f += 1
	if f == 40:
		get_viewport().get_texture().get_image().save_png(out + "/kit.png")
		get_tree().quit()
