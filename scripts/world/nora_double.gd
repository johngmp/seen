class_name NoraDouble
## A stand-in body for Nora, used only when a camera other than her own must see her
## (photos he takes of her). It sits on its own render layer, so the player's view never
## shows it.

const LAYER := 8


## Nora's body (Person "nora", or "nora_desk" without her coat), posed on one frame
## of an animation and put on the double's render layer.
static func build(parent: Node3D, anim_name: String, kind := "nora", anim_pos := 0.3) -> Node3D:
	var nora := Person.make(kind)
	parent.add_child(nora)
	var anim := Person.player_of(nora)
	if anim.has_animation(anim_name):
		anim.play(anim_name)
		anim.seek(anim_pos, true)
		anim.pause()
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
	var nora := build(owner, "Walk", "nora", 0.35)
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
