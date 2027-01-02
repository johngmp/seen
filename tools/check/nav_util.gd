class_name CheckNav
extends RefCounted
## Dev checks: make sure a loaded chapter has a navmesh over everywhere she can walk.
## Most chapters bake one when they load (on a thread, for some). The subway bakes only the chase
## area, once the train arrives, and is too big to bake whole in one go: it is baked here in tiles,
## each its own region on the same map, with the level's own settings.

const TILE := 60.0


static func ensure(inst: Node3D) -> void:
	var tree := inst.get_tree()
	var regions := inst.find_children("*", "NavigationRegion3D", true, false)
	for i in 20:
		if _ready(regions):
			return
		await tree.create_timer(0.5, true).timeout
	for r in regions:
		var reg := r as NavigationRegion3D
		while reg.is_baking():
			await tree.create_timer(0.5, true).timeout
	if _ready(regions) or regions.is_empty():
		return
	var reg := regions[0] as NavigationRegion3D
	var nm: NavigationMesh = reg.navigation_mesh.duplicate()
	nm.filter_baking_aabb = AABB()
	var src := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nm, src, reg)
	var bounds := src.get_bounds()
	var x := bounds.position.x
	while x < bounds.end.x:
		var z := bounds.position.z
		while z < bounds.end.z:
			var tile_nm: NavigationMesh = nm.duplicate()
			# Tiles meet edge to edge, so the map joins them (edge connections).
			tile_nm.filter_baking_aabb = AABB(Vector3(x, bounds.position.y - 1.0, z), Vector3(TILE, bounds.size.y + 2.0, TILE))
			NavigationServer3D.bake_from_source_geometry_data(tile_nm, src)
			if tile_nm.get_polygon_count() > 0:
				var t := NavigationRegion3D.new()
				t.name = "CheckNavTile"
				t.navigation_mesh = tile_nm
				reg.get_parent().add_child(t)
				t.global_transform = reg.global_transform
			z += TILE
		x += TILE
	NavigationServer3D.map_set_edge_connection_margin(inst.get_world_3d().navigation_map, 0.6)
	for i in 8:
		await tree.physics_frame


static func _ready(regions: Array) -> bool:
	for r in regions:
		var reg := r as NavigationRegion3D
		if reg.navigation_mesh and reg.navigation_mesh.get_polygon_count() > 0 and not reg.is_baking():
			return true
	return false
