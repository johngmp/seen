class_name SightingPoint
extends Marker3D
## A hand-placed spot where the director may show him (DESIGN §9.4).

var tag := "end_of_corridor"
var enabled := true
var last_used := 0.0
var light_zone: LightZone


static func create(parent: Node3D, pos: Vector3, tag_: String, zone: LightZone = null) -> SightingPoint:
	var p := SightingPoint.new()
	p.tag = tag_
	p.light_zone = zone
	parent.add_child(p)
	p.global_position = pos
	p.add_to_group("sighting_point")
	return p
