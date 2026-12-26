class_name Person
extends RefCounted
## The game's people: realistic MakeHuman characters (CC0, built by tools/make_characters.py)
## animated with the Quaternius Universal Animation Library. Every model and both
## animation packs are imported with a humanoid BoneMap, so they share bone names
## (Hips, Head, LeftHand...) and one animation library plays on all of them.

const SOURCES := ["res://assets/characters/UAL1_Standard.glb", "res://assets/characters/UAL2_Standard.glb"]
const LOOPING := ["Idle", "Walk", "Walk_Formal", "Jog_Fwd", "Sprint", "Crouch_Idle", "Crouch_Fwd",
	"Sitting_Idle", "Idle_Talking", "Sitting_Talking", "Idle_Torch", "Idle_TalkingPhone", "Idle_FoldArms"]
const HAIR := ["ponytail", "bob", "short", "long", "afro", "braid"]

static var _lib: AnimationLibrary


## Every animation from both packs, keyed by name (UAL1 wins on a clash).
static func library() -> AnimationLibrary:
	if _lib:
		return _lib
	_lib = AnimationLibrary.new()
	for p in SOURCES:
		var s: Node = load(p).instantiate()
		var ap: AnimationPlayer = s.find_child("AnimationPlayer", true, false)
		for n in ap.get_animation_list():
			if _lib.has_animation(n) or n == "RESET":
				continue
			var a: Animation = ap.get_animation(n).duplicate()
			for t in range(a.get_track_count() - 1, -1, -1):
				var path := String(a.track_get_path(t))
				if not path.begins_with("%GeneralSkeleton") or path.contains("leaf"):
					a.remove_track(t)
			if n in LOOPING:
				a.loop_mode = Animation.LOOP_LINEAR
			_lib.add_animation(n, a)
		s.free()
	return _lib


## A person ready to animate: the model's root, with a child "AnimationPlayer" and
## its skeleton reachable as get_node("%GeneralSkeleton"). Faces +Z.
static func make(kind: String) -> Node3D:
	var m: Node3D = load("res://assets/characters/people/%s.glb" % kind).instantiate()
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	m.add_child(ap)
	ap.add_animation_library("", library())
	fix_materials(m, 1.0, kind.begins_with("evan"))
	return m


static func skeleton_of(m: Node) -> Skeleton3D:
	return m.find_child("GeneralSkeleton", true, false) as Skeleton3D


static func player_of(m: Node) -> AnimationPlayer:
	return m.get_node("AnimationPlayer") as AnimationPlayer


## Godot-side touches the GLB can't carry: soft hair cards, skin that lets light
## through, and cloth that isn't shiny.
## skin_light < 1 darkens the skin: the face deep inside a hood reads as shadow.
## rim: a faint edge light on the clothes, so a dark coat still reads as a shape at night.
static func fix_materials(m: Node, skin_light := 1.0, rim := false) -> void:
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		var n := String(mi.name).to_lower()
		for s in mesh.get_surface_count():
			var src := mesh.surface_get_material(s) as StandardMaterial3D
			if src == null:
				continue
			var mat := src.duplicate() as StandardMaterial3D
			mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
			if n.contains("eyebrow") or n.contains("eyelash"):
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat.roughness = 0.9
				(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			elif HAIR.any(func(h): return n.contains(h)):
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
				mat.alpha_scissor_threshold = 0.5
				mat.cull_mode = BaseMaterial3D.CULL_DISABLED
				mat.roughness = 0.78
				mat.metallic_specular = 0.3
			elif n.contains("high-poly") or n.contains("low-poly"):
				# The cornea is mapped to a see-through patch of the texture.
				mat.roughness = 0.12
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				mat.alpha_scissor_threshold = 0.5
			elif n.contains("teeth"):
				mat.roughness = 0.4
			if n == "human_x":
				mat.subsurf_scatter_enabled = true
				mat.subsurf_scatter_strength = 0.35
				mat.subsurf_scatter_skin_mode = true
				mat.roughness = 0.58
				mat.metallic_specular = 0.45
				if skin_light < 1.0:
					mat.albedo_color = Color(skin_light, skin_light * 0.95, skin_light * 0.95)
					mat.subsurf_scatter_strength = 0.1
					mat.metallic_specular = 0.2
			elif not (n.contains("high-poly") or n.contains("teeth") or HAIR.any(func(h): return n.contains(h))
					or n.contains("eyebrow") or n.contains("eyelash")):
				mat.roughness = maxf(mat.roughness, 0.85)
				mat.metallic = 0.0
				if rim:
					mat.rim_enabled = true
					mat.rim = 0.45
					mat.rim_tint = 0.2
			(mi as MeshInstance3D).set_surface_override_material(s, mat)
