extends Node
## Dev check: lighting problems in a chapter.
## Run: godot --headless --path . res://tools/check/light_check.tscn -- scene=res://scenes/home.tscn chapter=home checkpoint=c4_start
## Reports:
##   LEAK    a light whose shadows are off reaching, through a wall, floor or ceiling, a place the
##           player can stand (navmesh) with noticeable strength. (Shadowed lights are blocked by walls.)
##   BURIED  a light whose centre is inside solid geometry.
##   SOURCE  a light with no visible mesh within 0.7 m (light from nowhere) - often a deliberate fill.
##   DEAD    an emissive (glowing) fixture with no light within 2.5 m (looks on, lights nothing).
##   STATS   lights, shadowed lights, and the most shadowed lights reaching one spot.

var args := {}
var space: PhysicsDirectSpaceState3D
var nav_map: RID
var inst: Node3D
const LEAK_MIN := 0.06      # strength (energy x falloff) on the far side worth reporting


func _ready():
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	Game.new_game()
	Game.settings.content_note_seen = true
	Game.chapter = args.get("chapter", "office")
	Game.checkpoint = args.get("checkpoint", "c1_start")
	inst = load(args.get("scene", "res://scenes/office.tscn")).instantiate()
	add_child(inst)
	for i in 4:
		await get_tree().physics_frame
	await get_tree().create_timer(3.0, true).timeout
	process_mode = Node.PROCESS_MODE_ALWAYS
	space = inst.get_world_3d().direct_space_state
	nav_map = inst.get_world_3d().navigation_map

	var lights: Array = []
	for n in inst.find_children("*", "Light3D", true, false):
		if n is DirectionalLight3D or _moving(n):
			continue
		var l := n as Light3D
		if not l.is_visible_in_tree() or l.light_energy <= 0.01:
			continue
		lights.append(l)
	var shadowed := 0
	for l: Light3D in lights:
		if l.shadow_enabled:
			shadowed += 1
	var flagged := 0
	for l: Light3D in lights:
		for r in _check_light(l):
			flagged += 1
			print(r)
	for r in _dead_fixtures(lights):
		flagged += 1
		print(r)
	print("STATS lights %d, shadowed %d, most shadowed reaching one spot %d" % [lights.size(), shadowed, _max_overlap(lights)])
	print("LIGHT done, flagged %d" % flagged)
	get_tree().quit()


func _moving(n: Node) -> bool:
	var p := n
	while p:
		if p is CharacterBody3D or p is Skeleton3D or p is RigidBody3D or p is VehicleBody3D:
			return true
		if p.name in ["Player", "Phone", "Stalker"]:
			return true
		p = p.get_parent()
	return false


func _range(l: Light3D) -> float:
	return (l as OmniLight3D).omni_range if l is OmniLight3D else (l as SpotLight3D).spot_range


func _desc(l: Light3D) -> String:
	var p := l.global_position
	return "%s %s (%s) at (%.2f, %.2f, %.2f) energy %.2f range %.1f%s" % [
		"omni" if l is OmniLight3D else "spot", l.name, l.get_parent().name, p.x, p.y, p.z,
		l.light_energy, _range(l), " shadow" if l.shadow_enabled else ""]


## Strength a light gives at distance d (roughly Godot's falloff: inverse square, faded to 0 at range).
func _strength(l: Light3D, d: float) -> float:
	var r := _range(l)
	if d >= r:
		return 0.0
	var fade := pow(1.0 - pow(d / r, 4.0), 2.0)
	return l.light_energy * fade / maxf(d * d, 1.0)


func _check_light(l: Light3D) -> Array:
	var out := []
	var p := l.global_position
	# Buried: inside a solid body.
	var q := PhysicsPointQueryParameters3D.new()
	q.position = p
	for h in space.intersect_point(q, 8):
		if _solid(h.collider):
			out.append("BURIED %s inside %s" % [_desc(l), _name(h.collider)])
			break
	# Source: a visible mesh near the light.
	if not _mesh_near(p, 0.7):
		out.append("SOURCE %s: no fixture within 0.7 m" % _desc(l))
	# Leak: only lights without shadows pass through walls.
	if not l.shadow_enabled:
		var r := _range(l)
		var dirs := _dirs(96)
		var worst := 0.0
		var worst_at := Vector3.ZERO
		var worst_wall := ""
		var hits := 0
		for d: Vector3 in dirs:
			if l is SpotLight3D:
				var fwd := -l.global_transform.basis.z.normalized()
				if fwd.angle_to(d) > deg_to_rad((l as SpotLight3D).spot_angle):
					continue
			var dist := 0.6
			while dist < r * 0.85:
				var t := p + d * dist
				dist += maxf(0.5, dist * 0.25)
				var s := _strength(l, p.distance_to(t))
				if s < LEAK_MIN:
					continue
				if not _walkable(t):
					continue
				var wall := _blocked(p, t)
				if wall == "":
					continue
				hits += 1
				if s > worst:
					worst = s
					worst_at = t
					worst_wall = wall
		if worst > 0.0:
			out.append("LEAK %s: through %s to (%.1f, %.1f, %.1f), strength %.2f, %d spots" % [_desc(l), worst_wall, worst_at.x, worst_at.y, worst_at.z, worst, hits])
	return out


## Is t open air where the player could be (near the navmesh, at body height, not inside a solid)?
func _walkable(t: Vector3) -> bool:
	var c := NavigationServer3D.map_get_closest_point(nav_map, t)
	if Vector2(c.x, c.z).distance_to(Vector2(t.x, t.z)) > 0.4:
		return false
	var up := t.y - c.y
	if up < 0.3 or up > 2.2:
		return false
	var q := PhysicsPointQueryParameters3D.new()
	q.position = t
	for h in space.intersect_point(q, 4):
		if _solid(h.collider):
			return false
	return true


## The name of the first opaque wall between a and b, or "" if light gets through.
func _blocked(a: Vector3, b: Vector3) -> String:
	var ex: Array[RID] = []
	for i in 6:
		var rq := PhysicsRayQueryParameters3D.create(a, b)
		rq.exclude = ex
		var h := space.intersect_ray(rq)
		if h.is_empty():
			return ""
		if _solid(h.collider) and _opaque(h.collider):
			return _name(h.collider)
		ex.append(h.rid)
	return ""


func _solid(c: Object) -> bool:
	return c is StaticBody3D or c is AnimatableBody3D


## A wall that stops light: it has a visible, non-transparent mesh (not glass, not an invisible blocker).
func _opaque(c: Object) -> bool:
	var mi := _mesh_of(c)
	if mi == null or not mi.is_visible_in_tree():
		return false
	var mat: Material = mi.material_override if mi.material_override else (mi.get_active_material(0) if mi.mesh else null)
	if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return false
	# A pole, rail or pipe (thin in two directions) is not a wall: its own shadow is fine.
	var sz := (mi.global_transform * mi.get_aabb()).size
	var thin := int(sz.x < 0.35) + int(sz.y < 0.35) + int(sz.z < 0.35)
	return thin < 2


func _mesh_of(c: Object) -> MeshInstance3D:
	var n := c as Node
	if n.get_parent() is MeshInstance3D:
		return n.get_parent()
	for ch in n.get_children():
		if ch is MeshInstance3D:
			return ch
	var p := n.get_parent()
	while p and not (p is MeshInstance3D) and p != inst:
		for ch in p.get_children():
			if ch is MeshInstance3D:
				return ch
		p = p.get_parent()
	return null


func _name(c: Object) -> String:
	var n := c as Node3D
	var mi := _mesh_of(c)
	var sz := ""
	if mi and mi.mesh is BoxMesh:
		var bs: Vector3 = (mi.mesh as BoxMesh).size
		sz = " box %.2fx%.2fx%.2f" % [bs.x, bs.y, bs.z]
	return "%s at (%.1f, %.1f, %.1f)%s" % [n.get_parent().name if n.get_parent() else n.name, n.global_position.x, n.global_position.y, n.global_position.z, sz]


func _mesh_near(p: Vector3, r: float) -> bool:
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var a: AABB = m.global_transform * m.get_aabb()
		if maxf(a.size.x, maxf(a.size.y, a.size.z)) > 3.0:
			continue   # structure, not a fixture
		if a.grow(r).has_point(p):
			return true
	return false


func _dead_fixtures(lights: Array) -> Array:
	var out := []
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_visible_in_tree() or _moving(m):
			continue
		var mat: Material = m.material_override if m.material_override else m.get_active_material(0)
		if not (mat is BaseMaterial3D) or not (mat as BaseMaterial3D).emission_enabled:
			continue
		var bm := mat as BaseMaterial3D
		var e := bm.emission_energy_multiplier * bm.emission.get_luminance()
		if e < 0.8:
			continue
		var a: AABB = m.global_transform * m.get_aabb()
		if maxf(a.size.x, maxf(a.size.y, a.size.z)) > 2.5 or a.size.length() < 0.05:
			continue
		var c := a.get_center()
		var lit := false
		for l in lights:
			if (l as Light3D).global_position.distance_to(c) < 2.5:
				lit = true
				break
		if not lit:
			out.append("DEAD glowing %s (%s) at (%.2f, %.2f, %.2f) emission %.1f: no light within 2.5 m" % [m.name, m.get_parent().name, c.x, c.y, c.z, e])
	return out


func _max_overlap(lights: Array) -> int:
	var best := 0
	for a: Light3D in lights:
		if not a.shadow_enabled:
			continue
		var n := 0
		for b: Light3D in lights:
			if b.shadow_enabled and a.global_position.distance_to(b.global_position) < _range(a) + _range(b):
				n += 1
		best = maxi(best, n)
	return best


func _dirs(n: int) -> Array:
	var out := []
	var ga := PI * (3.0 - sqrt(5.0))
	for i in n:
		var y := 1.0 - (i + 0.5) / n * 2.0
		var rad := sqrt(1.0 - y * y)
		out.append(Vector3(cos(ga * i) * rad, y, sin(ga * i) * rad))
	return out
