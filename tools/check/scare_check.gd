extends Node
## Dev tool: exercises the scare pass (docs/SCARE-PASS.md) headless, one level at a time, and
## prints PASS/FAIL lines: the between-beats moments, the stalker's watch mode, his alert,
## the false alarms, the stumble and the look-back surge.
## Args: level=office|street|subway scale=<time scale>
var args := {}
var level: Node
var fails := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			args[kv[0]] = kv[1]
	Game.new_game()
	Game.settings.content_note_seen = true
	Engine.time_scale = float(args.get("scale", "2"))
	var which: String = args.get("level", "office")
	match which:
		"office":
			Game.checkpoint = "c1_start"
		"street":
			Game.chapter = "street"
			Game.checkpoint = "c2_start"
		"subway":
			Game.chapter = "subway"
			Game.checkpoint = "c3_start"
	level = load("res://scenes/%s.tscn" % which).instantiate()
	get_tree().root.add_child.call_deferred(level)
	(func() -> void: get_tree().current_scene = level).call_deferred()
	_run.call_deferred(which)


func ok(cond: bool, what: String) -> void:
	print("SCARE %s %s" % ["PASS" if cond else "FAIL", what])
	if not cond:
		fails += 1


func secs(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout


func _run(which: String) -> void:
	await secs(4.0)
	await call("_" + which)
	await _common()
	print("SCARE done, failures: %d" % fails)
	get_tree().quit()


func _common() -> void:
	var st: Stalker = level.stalker
	var pl: Player = level.player
	var ph: Phone = level.phone
	# Watch mode: still, head only.
	st.show_at(pl.global_position + Vector3(6, 0, 0), pl.global_position)
	st.watch(pl)
	await secs(0.6)
	var p0 := st.global_position
	ok(st.mode == Stalker.Mode.WATCH and st.anim.speed_scale == 0.0, "watch mode is frozen")
	await secs(1.5)
	var moved := Vector2(st.global_position.x - p0.x, st.global_position.z - p0.z).length()
	ok(moved < 0.01, "watch mode doesn't move (%.3f m)" % moved)
	st.hide_now()
	ok(st.anim.speed_scale == 1.0, "hide_now restores the animation")
	# His alert.
	ok(ph.is_his("unknown"), "unknown is his")
	ph.play_alert("unknown")
	ok(ResourceLoader.exists("res://assets/audio/synth/unknown_alert.wav"), "unknown_alert exists")
	# Nerve: shaking and the fumble delay.
	Hud.fear = 1.0
	ok(ph.shake_amount() > 0.9, "phone shakes at high fear")
	ph.raise()
	await secs(0.2)
	Hud.fear = 1.0
	ph._fumble_delay()
	var wait_ms: int = ph._reply_ready - Time.get_ticks_msec()
	ok(wait_ms > 150 and wait_ms <= 600, "reply delay %d ms" % wait_ms)
	ph.lower()
	Hud.fear = 0.0
	# Stumble.
	pl.stumble()
	await secs(0.1)
	ok(pl._stumble > 0.0, "stumble slows her")
	await secs(1.0)
	ok(pl._stumble <= 0.0, "stumble wears off")


func _office() -> void:
	var d: Director = level.director
	var pl: Player = level.player
	# Chair: far from her desk, looking away.
	pl.place(Vector3(38, 0, 13.5), -90.0)
	await secs(0.5)
	var r0: float = level.nora_chair.rotation.y
	ok(level._chair_fits(), "chair moment fits when she's away")
	level._turn_chair()
	ok(absf(level.nora_chair.rotation.y - r0) > 0.5, "chair turned toward the corridor (%.2f -> %.2f)" % [r0, level.nora_chair.rotation.y])
	# Motion light: a dark zone far off in view.
	for z in level.zones.values():
		(z as LightZone).force(false, false)
	pl.place(Vector3(36, 0, 8.5), 90.0)
	await secs(0.5)
	var zone: LightZone = level._far_dark_zone()
	ok(zone != null, "a far dark zone is in view")
	if zone:
		await level._motion_light()
		ok(zone.is_on, "motion light came on (%s)" % zone.name)
	# The pool itself: quiet long enough, between beats, plays something.
	d.between_beats = true
	d.quiet = 999.0
	d._moments.clear()
	var fired := [""]
	d.add_moment("probe", func() -> bool: return true, func() -> void: fired[0] = "probe")
	d.moment_played.connect(func(id: String) -> void: fired[0] = id, CONNECT_ONE_SHOT)
	await secs(0.3)
	ok(fired[0] == "probe", "director plays a moment after quiet")
	d.quiet = 999.0
	d.stalker.show_at(pl.global_position + Vector3(-12, 0, 0))
	d.stalker.chase(pl, 6.0)
	d.add_moment("probe2", func() -> bool: return true, func() -> void: fired[0] = "probe2")
	await secs(0.3)
	ok(fired[0] != "probe2", "no moment during a chase")
	d.stalker.hide_now()


func _street() -> void:
	var pl: Player = level.player
	# The bus-stop man turns his head when she comes close, and isn't Evan.
	var man: Npc = level._stop_man
	ok(man != null and man.visible, "bus-stop man is there")
	pl.place(Vector3(58, 0, 2.6), 90.0)
	await secs(1.0)
	ok(not level._stop_turned, "he doesn't turn while she's far")
	pl.place(Vector3(66.0, 0, 2.4), 90.0)
	await secs(2.0)
	ok(level._stop_turned and level._stop_look.influence > 0.5, "he looks round at her")
	# The parked car's dome light.
	var car: Dictionary = level.parked_cars[0]
	var c: Vector3 = (car.node as Node3D).global_position
	pl.place(Vector3(c.x - 2.0, 0, ROAD_SAFE_Z), 90.0)
	pl.velocity = Vector3(1.5, 0, 0)
	ok(level._car_light_fits(), "car light fits as she passes")
	level._car_light()
	await secs(0.8)
	ok(car.on, "dome light on")
	await secs(5.0)
	ok(not car.on, "dome light off again")
	# The chase moments: look-back surge.
	var st: Stalker = level.stalker
	pl.place(Vector3(150, 0, -38.5), -90.0)
	st.show_at(Vector3(135, 0, -38.5))
	st.chase(pl, 6.5)
	st.begin_chase_moments()
	await secs(1.0)
	var d0 := st.global_position.distance_to(pl.global_position)
	pl.looked_back.emit()
	await get_tree().physics_frame
	var d1 := st.global_position.distance_to(pl.global_position)
	ok(st._surged, "look-back surge used (%.1f -> %.1f m)" % [d0, d1])
	st.end_chase_moments()
	st.hide_now()

const ROAD_SAFE_Z := 2.4


func _subway() -> void:
	var pl: Player = level.player
	var sl: Npc = level._sleeper
	ok(sl != null and is_instance_valid(sl), "sleeper is on the train")
	var sk := sl.skeleton
	var hb := sk.find_bone("Head")
	var att: Node3D = sk.find_children("*", "BoneAttachment3D", false, false)[0]
	var up := att.global_basis.y.normalized()
	var fw := (sk.global_basis * sk.get_bone_global_pose(hb).basis).z.normalized()
	print("SCARE sleeper head up=%s fwd=%s mods=%s" % [up, fw, sk.get_children().map(func(c: Node) -> String: return c.get_class())])
	ok(up.angle_to(Vector3.UP) > deg_to_rad(20.0), "sleeper's head lolls (%.0f deg)" % rad_to_deg(up.angle_to(Vector3.UP)))
	# Tunnel lamps, from the platform.
	pl.place(Vector3(10, SubwayBuild.LOW_Y + 0.05, -38.5), -90.0)
	await secs(0.5)
	ok(level._lamps_fit(), "lamps moment fits on the platform")
	var lamps: Array = level.tunnel_lamps[0] + level.tunnel_lamps[1]
	ok(lamps.size() == 6, "six tunnel lamps stored")
	level._lamps_out()
	await secs(1.6)
	var dark := 0
	for l in lamps:
		if not (l[1] as OmniLight3D).visible:
			dark += 1
	ok(dark >= 1, "lamps going out (%d dark)" % dark)
	await secs(8.0)
	dark = 0
	for l in lamps:
		if not (l[1] as OmniLight3D).visible:
			dark += 1
	ok(dark == 0, "lamps back on")
