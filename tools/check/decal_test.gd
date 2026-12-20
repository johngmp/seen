extends Node
## Dev tool: render a wall and floor with decals to check projection and orientation.
func _ready():
	Hud.fade_rect.color.a = 0.0
	var root := Node3D.new()
	add_child(root)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.2, 0.2, 0.2)
	we.environment.ambient_light_color = Color(1, 1, 1)
	we.environment.ambient_light_energy = 0.6
	root.add_child(we)
	B.box(root, Vector3(6, 0.2, 6), Vector3(0, -0.1, 0), B.mat("terrazzo_tiles", 0.35), false)
	B.box(root, Vector3(6, 3, 0.3), Vector3(0, 1.5, -1.0), B.mat("long_white_tiles", 0.6), false)
	B.decal(root, "leak_012a_rust", Vector3(-1.2, 2.9 - 1.1, -0.84), Vector3(1.2, 0.3, 2.2), Vector3.BACK)
	B.decal(root, "graffiti_05", Vector3(1.0, 1.2, -0.84), Vector3(1.6, 0.3, 0.8), Vector3.BACK)
	B.decal(root, "leak_016a_grime", Vector3(0, 0.15, -0.84), Vector3(5.0, 0.4, 0.5), Vector3.BACK, Color(0.5, 0.5, 0.5, 0.7), PI)
	for k in 8:
		B.decal(root, "gum_001", Vector3(-1.5 + k * 0.4, 0.0, 0.8), Vector3(0.9, 0.1, 0.9), Vector3.UP, Color(0.5, 0.5, 0.48, 0.8))
	var l := OmniLight3D.new()
	l.position = Vector3(0, 2.5, 1.5)
	l.omni_range = 8
	root.add_child(l)
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0, 1.6, 3.2)
	cam.rotation_degrees = Vector3(-15, 0, 0)
	cam.current = true
	for i in 10:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/007729087505/scratchpad/decal_test.png")
	get_tree().quit()
