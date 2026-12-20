class_name NoraDouble
## A stand-in body for Nora, used only when a camera other than her own must see her
## (photos he takes of her). It sits on its own render layer, so the player's view never
## shows it.

const MODEL := preload("res://assets/characters/UAL1_Standard.glb")
const LAYER := 8


static func build(parent: Node3D, anim_name: String, outfit: Color, anim_pos := 0.3) -> Node3D:
	var nora: Node3D = MODEL.instantiate()
	parent.add_child(nora)
	var anim: AnimationPlayer = nora.find_child("AnimationPlayer", true, false)
	if anim and anim.has_animation(anim_name):
		anim.play(anim_name)
		anim.seek(anim_pos, true)
		anim.pause()
	var sk: Skeleton3D = nora.find_child("Skeleton3D", true, false)
	var hairm := StandardMaterial3D.new()
	hairm.albedo_color = Color(0.09, 0.06, 0.05)
	hairm.roughness = 0.7
	var ba := BoneAttachment3D.new()
	ba.bone_name = "DEF-head"
	sk.add_child(ba)
	var hair := MeshInstance3D.new()
	var hs := SphereMesh.new()
	hs.radius = 0.125
	hs.height = 0.25
	hair.mesh = hs
	hair.material_override = hairm
	ba.add_child(hair)
	hair.position = Vector3(0, 0.1, -0.02)
	var fall := MeshInstance3D.new()
	var fc := CapsuleMesh.new()
	fc.radius = 0.09
	fc.height = 0.34
	fall.mesh = fc
	fall.material_override = hairm
	ba.add_child(fall)
	fall.position = Vector3(0, -0.02, -0.07)
	fall.scale = Vector3(1.3, 1.0, 0.6)
	var torso_ba := BoneAttachment3D.new()
	torso_ba.bone_name = "DEF-spine.002"
	sk.add_child(torso_ba)
	var coat := MeshInstance3D.new()
	var tc := CapsuleMesh.new()
	tc.radius = 0.18
	tc.height = 0.8
	coat.mesh = tc
	coat.scale = Vector3(1.15, 1.0, 0.85)
	coat.position = Vector3(0, -0.12, 0)
	torso_ba.add_child(coat)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = outfit
	cloth.roughness = 0.85
	for mi in nora.find_children("*", "MeshInstance3D", true, false):
		var mm := mi as MeshInstance3D
		if mm.mesh and mm != hair and mm != fall:
			for s in mm.mesh.get_surface_count():
				mm.set_surface_override_material(s, cloth)
	_set_layer(nora, LAYER)
	return nora


static func _set_layer(n: Node, l: int) -> void:
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = l
	for c in n.get_children():
		_set_layer(c, l)


## Render one frame from `from` looking at `at`, with Nora's double at `nora_pos` facing
## `nora_yaw`. Returns the photo as an ImageTexture (awaitable).
static func photo(owner: Node3D, from: Vector3, at: Vector3, nora_pos: Vector3, nora_yaw: float, size := Vector2i(540, 720), fov := 28.0, exposure := 1.8) -> ImageTexture:
	if DisplayServer.get_name() == "headless":
		await owner.get_tree().process_frame
		return null # no renderer, so frame_post_draw never fires
	var vp := SubViewport.new()
	vp.size = size
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	owner.add_child(vp)
	var cam := Camera3D.new()
	cam.fov = fov
	cam.cull_mask = 1 | LAYER
	var ca := CameraAttributesPractical.new()
	ca.exposure_multiplier = exposure
	cam.attributes = ca
	vp.add_child(cam)
	cam.look_at_from_position(from, at, Vector3.UP)
	var nora := build(owner, "Walk", Color(0.13, 0.13, 0.15), 0.35)
	nora.global_position = nora_pos
	nora.rotation.y = nora_yaw
	for i in 3:
		await owner.get_tree().process_frame
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	nora.queue_free()
	vp.queue_free()
	if img == null or img.is_empty():
		return null # headless runs have no renderer
	return ImageTexture.create_from_image(img)
