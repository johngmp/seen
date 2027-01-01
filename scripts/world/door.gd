class_name Door
extends Node3D
## A hinged door. The panel swings away from whoever opens it.
## Built in code: Door.create(parent, hinge_pos, width, height, material, facing_deg).

signal opened
signal closed

var locked := false
var locked_message := "It's locked."
var is_open := false
var width := 0.9
var pivot: Node3D
var body: AnimatableBody3D
var interact: Interactable
var open_sound := "door_open_handle"
var close_sound := "door_close_01"
var _swing_sign := 1.0


static var _riding_mats := {}


## A texture laid on in world space stays put while the door swings through it, so the grain
## slides across the panel. Give the door the same material laid on the door itself.
static func _riding(mat: Material) -> Material:
	if not (mat is BaseMaterial3D and (mat as BaseMaterial3D).uv1_world_triplanar):
		return mat
	if not _riding_mats.has(mat):
		var m := (mat as BaseMaterial3D).duplicate() as BaseMaterial3D
		m.uv1_world_triplanar = false
		_riding_mats[mat] = m
	return _riding_mats[mat]


static func create(parent: Node3D, hinge: Vector3, w: float, h: float, mat: Material, facing_deg := 0.0, handle_mat: Material = null) -> Door:
	var d := Door.new()
	d.width = w
	parent.add_child(d)
	d.position = hinge
	d.rotation_degrees.y = facing_deg
	d.pivot = Node3D.new()
	d.add_child(d.pivot)
	d.body = AnimatableBody3D.new()
	d.body.sync_to_physics = false
	d.pivot.add_child(d.body)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w - 0.02, h - 0.02, 0.045)
	mi.mesh = bm
	mi.material_override = _riding(mat)
	mi.position = Vector3(w * 0.5, h * 0.5, 0)
	d.body.add_child(mi)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = bm.size
	cs.shape = shape
	cs.position = mi.position
	d.body.add_child(cs)
	d.body.set_meta("surface", "hard")
	# Lever handles on both sides.
	for side in [-1.0, 1.0]:
		var hm := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.13, 0.018, 0.018)
		hm.mesh = cm
		hm.position = Vector3(w - 0.12, 1.02, side * 0.055)
		if handle_mat:
			hm.material_override = handle_mat
		d.body.add_child(hm)
	d.interact = Interactable.create(d.body, Vector3(w, h, 0.12), Vector3(w * 0.5, h * 0.5, 0), "Open")
	d.interact.used.connect(d._on_used)
	return d


func _on_used(player: Node) -> void:
	if locked:
		Audio.play_at("door_locked_jiggle", global_position + global_basis.x * width, -4.0)
		Hud.subtitle(locked_message, 2.0)
		return
	if is_open:
		close()
	else:
		# Swing away from the player.
		# A positive angle turns the panel toward local -Z, so open it to the side she isn't on
		# (it used to swing into her face and shove her off the doorway).
		var local := to_local(player.global_position)
		_swing_sign = 1.0 if local.z > 0.0 else -1.0
		open()


func open(angle := 95.0, time := 0.9) -> void:
	if is_open:
		return
	is_open = true
	interact.prompt = "Close"
	Audio.play_at(open_sound, global_position + global_basis.x * width * 0.8, -6.0)
	var tw := create_tween()
	tw.tween_property(pivot, "rotation_degrees:y", angle * _swing_sign, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	opened.emit()


func close(time := 0.8) -> void:
	if not is_open:
		return
	is_open = false
	interact.prompt = "Open"
	var tw := create_tween()
	tw.tween_property(pivot, "rotation_degrees:y", 0.0, time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): Audio.play_at(close_sound, global_position + global_basis.x * width * 0.8, -4.0))
	closed.emit()


## Open or close without sound (used when restoring a checkpoint).
func set_open_instant(open_state: bool, angle := 95.0) -> void:
	is_open = open_state
	pivot.rotation_degrees.y = angle if open_state else 0.0
	interact.prompt = "Close" if open_state else "Open"
