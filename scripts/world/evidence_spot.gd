class_name EvidenceSpot
extends Marker3D
## A place in the world that counts as evidence when photographed with the phone camera
## (DESIGN §5). The spot must be in frame, near the centre, close enough and not blocked.

@export var evidence_id := ""
@export var max_distance := 3.0
@export var active := true

static var all: Array[EvidenceSpot] = []


static func create(parent: Node3D, id: String, pos: Vector3, dist := 3.0) -> EvidenceSpot:
	var e := EvidenceSpot.new()
	e.evidence_id = id
	e.max_distance = dist
	parent.add_child(e)
	e.position = pos
	return e


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


## Is this spot clearly visible from the given camera?
func visible_from(cam: Camera3D) -> bool:
	if not active or Game.has_evidence(evidence_id):
		return false
	var p := global_position
	if cam.global_position.distance_to(p) > max_distance:
		return false
	if not cam.is_position_in_frustum(p):
		return false
	var screen := cam.unproject_position(p)
	var vp := cam.get_viewport().get_visible_rect().size
	var off := (screen / vp - Vector2(0.5, 0.5)).abs()
	if off.x > 0.3 or off.y > 0.3:
		return false
	var space := cam.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, p)
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	return hit.is_empty() or hit.position.distance_to(p) < 0.25
