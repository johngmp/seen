class_name Mirror
extends MeshInstance3D
## A planar reflection on a shop window (DESIGN §7.2: "Reflection"). A camera mirrored across the
## glass renders the street with an off-axis frustum matching the pane, and the pane shows that
## image over the dim shop interior. It only renders while the player is near and facing it.

const SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never;
uniform sampler2D reflection : source_color, filter_linear;
uniform float strength = 0.55;
uniform vec3 tint = vec3(0.85, 0.9, 1.0);
void fragment() {
	vec3 r = texture(reflection, vec2(1.0 - UV.x, UV.y)).rgb * tint;
	// Stronger at grazing angles, like real glass.
	float fres = 0.6 + 0.4 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = r;
	ALPHA = strength * fres;
}
"""

var size := Vector2(4, 2.4)
var active_range := 16.0
var player_cam: Camera3D
var vp: SubViewport
var cam: Camera3D
var mat: ShaderMaterial


## A mirror pane centred at `center`, facing +Z rotated by rot_y degrees.
static func make(parent: Node3D, center: Vector3, pane: Vector2, rot_y := 0.0) -> Mirror:
	var m := Mirror.new()
	m.size = pane
	parent.add_child(m)
	m.position = center
	m.rotation.y = deg_to_rad(rot_y)
	return m


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = size
	mesh = q
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vp = SubViewport.new()
	var aspect := size.x / size.y
	vp.size = Vector2i(int(520 * aspect), 520)
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(vp)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_FRUSTUM
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.cull_mask = 1 | 2
	cam.far = 120.0
	vp.add_child(cam)
	var sh := Shader.new()
	sh.code = SHADER
	mat = ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("reflection", vp.get_texture())
	material_override = mat


func _process(_delta: float) -> void:
	if not is_instance_valid(player_cam):
		var p := get_tree().get_first_node_in_group("player")
		if p and p.get("cam"):
			player_cam = p.cam
		return
	vp.world_3d = get_viewport().find_world_3d()
	var gt := global_transform
	var local := gt.affine_inverse() * player_cam.global_position
	var near_enough := local.z > 0.2 and local.length() < active_range
	var facing := -player_cam.global_basis.z.dot(gt.basis.z) < 0.2
	var on := near_enough and facing and is_visible_in_tree()
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if not on:
		return
	# Mirror the eye across the pane (local z = 0) and look straight through the pane.
	var eye := Vector3(local.x, local.y, -local.z)
	cam.global_transform = gt * Transform3D(Basis(Vector3.UP, PI), eye)
	cam.near = max(0.05, local.z)
	cam.size = size.y
	# Off-axis: the pane centre relative to the eye, in the camera's frame (x flips with the turn).
	cam.frustum_offset = Vector2(local.x, -local.y)
