extends Node3D
## Dev tool: render the stalker from the front and side to check his look.
var s: Stalker
var f := 0
var out := "/tmp"
func _ready():
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	Hud.black(false)
	Hud.set_gameplay_hud(false)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.3, 0.3, 0.32)
	e.ambient_light_color = Color(0.5, 0.5, 0.5)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	var we := WorldEnvironment.new(); we.environment = e; add_child(we)
	var floor_ := B.box(self, Vector3(10, 0.1, 10), Vector3(0, -0.05, 0), B.color(Color(0.4, 0.4, 0.4)))
	var l := DirectionalLight3D.new(); add_child(l); l.rotation_degrees = Vector3(-40, 30, 0); l.shadow_enabled = true
	s = Stalker.new(); add_child(s)
	s.show_at(Vector3.ZERO, Vector3(0, 0, 5), "Idle")
	var target := Node3D.new(); add_child(target)
	var c1 := Camera3D.new(); add_child(c1); c1.look_at_from_position(Vector3(0, 1.5, 3.2), Vector3(0, 1.1, 0)); c1.make_current()
	var vp := SubViewport.new(); vp.size = Vector2i(640, 720); add_child(vp); vp.world_3d = get_viewport().find_world_3d()
	var c2 := Camera3D.new(); vp.add_child(c2); c2.look_at_from_position(Vector3(3.2, 1.5, 0), Vector3(0, 1.1, 0))
	set_meta("vp", vp)
func _process(_d):
	f += 1
	if f == 30:
		var p := Player.new()
		add_child(p)
		p.place(Vector3(1.5, 0, 3.0), 0)
		p.cam.clear_current()
		s.player = p
		s.look_at_player = true
	if f == 70:
		get_viewport().get_texture().get_image().save_png(out + "/st_front.png")
		get_meta("vp").get_texture().get_image().save_png(out + "/st_side.png")
		get_tree().quit()
