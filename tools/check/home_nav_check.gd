extends Node
## Dev tool: build HomeBuild and check the stalker can path from the lobby to every room of 4B.
var level: HomeBuild
var frame := 0


func _ready():
	Game.new_game()
	Game.chapter = "home"
	Game.flags["dev_no_story"] = true
	Game.settings.content_note_seen = true
	level = HomeBuild.new()
	get_tree().root.add_child.call_deferred(level)


func _process(_d):
	frame += 1
	if frame != 20:
		return
	var F := HomeBuild.F
	var map := level.get_world_3d().navigation_map
	var from := Vector3(-2.5, 0, -5)
	var targets := {"stair_top": Vector3(-6.0, F, -9.2), "corridor": Vector3(2.0, F, -9.25), "hall": Vector3(4.4, F, -6.0),
		"bath": Vector3(2.0, F, -6.5), "kitchen": Vector3(1.3, F, -3.0), "living": Vector3(5.0, F, -3.7), "alcove": Vector3(5.6, F, -5.5),
		"bedroom": Vector3(8.2, F, -6.6), "bed_side": Vector3(9.4, F, -2.9), "tub_check": Vector3(1.0, F, -7.1), "closet_check": Vector3(4.2, F, -7.3),
		"sofa_check": Vector3(3.2, F, -0.8), "balcony": Vector3(9.8, F, 0.8)}
	var fails := 0
	for k in targets:
		var to: Vector3 = targets[k]
		var path := NavigationServer3D.map_get_path(map, from, to, true)
		var end := path[path.size() - 1] if path.size() > 0 else Vector3.INF
		var ok := path.size() > 0 and end.distance_to(to) < 0.6
		if not ok:
			fails += 1
		print("NAV %s %s points=%d end=%s" % [k, "ok" if ok else "FAIL", path.size(), str(end)])
	for k2 in ["bed", "tub", "hall_closet", "sofa"]:
		var spot: Dictionary = level.hide_spots[k2]
		var lk: Vector3 = spot["look"]
		var cp := NavigationServer3D.map_get_closest_point(map, lk)
		print("LOOK %s %s dist=%.2f" % [k2, str(cp), cp.distance_to(lk)])
	for pp in level.patrol_points:
		var cp2 := NavigationServer3D.map_get_closest_point(map, pp)
		if cp2.distance_to(pp) > 0.3:
			print("PATROL off-mesh ", pp, " -> ", cp2)
	print("NAV done, fails: ", fails)
	get_tree().quit()
