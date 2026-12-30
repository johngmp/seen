extends OfficeBuild
## Chapter 1, "Overtime", and the prologue, "Seen" (DESIGN §7.0–7.1). The beats run as one
## coroutine; each checkpoint restores the room's state so a restart starts mid-chapter.

const ORDER := ["prologue", "c1_start", "c1_tired", "c1_getout", "c1_lobby", "c1_end"]
const SEATED_EYE := 1.2

var phone: Phone
var _image_layer: CanvasLayer
var _sighting_points: Array = []
var _in_kitchen := false
var _meme_sent := false
var _stairs_footsteps := false
var _printing_done := false
var _ev_timer := 0.0
var _ev_hinted := {}
var _chair_turned := false


func _start() -> void:
	phone = player.phone
	Game.chapter = "office"
	if Game.checkpoint == "" or not ORDER.has(Game.checkpoint):
		Game.checkpoint = "prologue"
	_ambience()
	_threads()
	_sightings()
	_wire_interactables()
	director.add_moment("chair", _chair_fits, _turn_chair)
	director.add_moment("motion_light", _motion_light_fits, _motion_light)
	var cp := Game.checkpoint
	_restore(cp)
	_step_for(cp)
	if cp == "c1_end":
		await _end_card()
		return
	# After each beat: if the level was left meanwhile (restart from checkpoint, quit), stop here.
	# A beat still running in a level that has just been taken out of the tree can end early, and
	# without these checks the chapter carried on to its next checkpoint and the end card.
	if cp == "prologue":
		await _prologue()
		if not is_inside_tree():
			return
		checkpoint("c1_start")
	if ORDER.find(Game.checkpoint) <= ORDER.find("c1_start"):
		await _wave1_and_2()
		if not is_inside_tree():
			return
		checkpoint("c1_tired")
	if ORDER.find(Game.checkpoint) <= ORDER.find("c1_tired"):
		await _wave3()
		if not is_inside_tree():
			return
		checkpoint("c1_getout")
	if ORDER.find(Game.checkpoint) <= ORDER.find("c1_getout"):
		await _wave4()
		if not is_inside_tree():
			return
		checkpoint("c1_lobby")
	await _lobby()
	if not is_inside_tree():
		return
	Game.reach_checkpoint("c1_end")
	await _end_card()


func _process(_delta: float) -> void:
	if not is_instance_valid(player):
		return
	var p := player.global_position
	# Kitchenette: the safe room. A text from Jess the first time you come in after the photo.
	var inside := p.x < 6.0 and p.z > 8.0 and p.z < 16.0 and p.y > -1.0
	if inside != _in_kitchen:
		_in_kitchen = inside
		director.safe_room = inside
		if inside:
			Audio.set_intensity(0.0)
			if Game.flags.get("photo_seen", false) and not _meme_sent:
				_meme_sent = true
				_send_meme()
	laptop_ui.clock.text = Game.clock_text()
	# Teach evidence photos the first time something worth keeping is in view.
	_ev_timer -= _delta
	if _ev_timer <= 0.0 and gameplay and not phone.raised:
		_ev_timer = 0.5
		for e in EvidenceSpot.all:
			if e.visible_from(player.cam) and not _ev_hinted.has(e.evidence_id):
				_ev_hinted[e.evidence_id] = true
				if _ev_hinted.size() == 1:
					Hud.hint("That's worth keeping. {Phone_camera} to open the phone camera, {phone_primary} to take a photo.", 8.0)
				else:
					Hud.hint("Evidence: take a photo ({phone_camera}, then {phone_primary}).", 4.0)
				break


# ---------------------------------------------------------------- setup

func _ambience() -> void:
	Audio.stop_all_loops(0.3)
	Audio.loop("aircon", "hum_aircon", -13.0, 2.0)
	Audio.set_exterior_cutoff(1100.0, 0.0)
	Audio.loop("rain", "rain_loop", -14.0, 2.0, "Exterior")
	Audio.loop("rain2", "rain_loop_2", -23.0, 2.0, "Exterior")
	Audio.loop_at("vending", "hum_vending", Vector3(5.5, 1.0, 15.0), -5.0, 12.0)
	Audio.loop_at("radio", "radio", radio_pos, -9.0, 8.0)
	Audio.loop_at("fridge", "hum_vending", Vector3(0.5, 1.0, 14.6), -13.0, 5.0)
	Audio.loop_at("copier_buzz", "buzz_fluorescent", Vector3(37.0, 2.6, 13.5), -18.0, 6.0)
	Audio.loop_at("stair_buzz", "buzz_fluorescent", Vector3(5.0, 2.6, 2.5), -16.0, 7.0)
	Audio.loop_at("sec_buzz", "buzz_fluorescent", Vector3(10.5, F13 + 2.6, 3.5), -14.0, 8.0)
	# The kitchen clock: the loudest thing in an empty office.
	Audio.loop_at("clock_tick", "clock_tick", Vector3(0.15, 2.3, 13.3), -13.0, 6.0)
	if not has_node("AmbientEvents"):
		AmbientEvents.attach(self, false)
	Audio.start_drones()
	Audio.set_intensity(0.0)


func _threads() -> void:
	phone.add_thread("jess", "Jess", "+1 (555) 0134")
	phone.add_thread("unknown", "Unknown", "No Caller ID")


func _sightings() -> void:
	var pts := [
		[Vector3(32.5, 0, 1.6), "end_of_corridor", "F"],
		[Vector3(33.0, 0, 15.6), "end_of_corridor", "E"],
		[Vector3(37.0, 0, 6.0), "through_glass", ""],
		[Vector3(23.0, 0, 21.5), "through_glass", ""],
		[Vector3(10.6, 0, 1.4), "end_of_corridor", "B"],
		[Vector3(7.2, 0, 15.2), "end_of_corridor", "A"],
	]
	for p in pts:
		var z: LightZone = zones.get(p[2]) if p[2] != "" else null
		_sighting_points.append(SightingPoint.create(self, p[0], p[1], z))
	director.points.clear()
	for sp in _sighting_points:
		director.points.append(sp)
	director.glimpse_min_interval = 35.0


func _wire_interactables() -> void:
	interact.radio.used.connect(func(_p):
		var on: bool = interact.radio.prompt == "Turn radio on"
		Audio.set_loop_volume("radio", -9.0 if on else -80.0, 0.3)
		Audio.play_at("switch_02", radio_pos, -8.0)
		interact.radio.prompt = "Turn radio off" if on else "Turn radio on")
	interact.closet_switch.used.connect(func(_p):
		var l: OmniLight3D = get_node("ClosetLight")
		l.light_energy = 0.0 if l.light_energy > 0.0 else 1.0
		Audio.play_at("switch_01", Vector3(32.2, 1.3, 17.0), -8.0))
	# The elevator call button in the lobby
	interact.call = Interactable.create(self, Vector3(0.2, 0.3, 0.2), Vector3(0.15, 1.15, CAR14.z + 0.85), "Call elevator")
	interact.call.used.connect(func(_p):
		if Game.flags.get("elevator_on", false):
			return
		Audio.play_at("switch_01", Vector3(0.15, 1.15, CAR14.z + 0.85), -10.0)
		Hud.subtitle("Out of service. Of course.", 2.5, "Nora"))
	interact.call2 = Interactable.create(self, Vector3(0.2, 0.3, 0.2), Vector3(0.15, 1.15, 23.25), "Call elevator")
	interact.call2.used.connect(func(_p):
		Audio.play_at("switch_01", Vector3(0.15, 1.15, 23.25), -10.0)
		Hud.subtitle("This one's been broken since I started.", 2.5, "Nora"))
	for c in cars.values():
		c.button.max_distance = 2.6


## Put the room, the phone and the player in the state of checkpoint `cp`.
func _restore(cp: String) -> void:
	var i := ORDER.find(cp)
	# Phone history
	if i >= 1:
		_history_prologue()
	if i >= 2:
		phone.add_history("unknown", false, "You look tired. You should go home.")
	if i >= 5:
		phone.add_history("unknown", false, "Jess is right. Don't take the shortcut.")
	if Game.flags.get("meme", false):
		_meme_sent = true
		phone.add_history("jess", false, "", meme_tex)
		phone.add_history("jess", false, "this is biscuit when you're late")
	# Room state
	for z in zones.values():
		z.set_instant(false)
	stalker.hide_now()
	match cp:
		"prologue", "c1_start":
			_clock(21, 51 if cp == "prologue" else 58)
			_sit()
		"c1_tired":
			_clock(22, 12)
			Game.flags["photo_seen"] = true
			report_stack.visible = true
			nora_chair.rotation_degrees.y = 180.0
			player.place(NORA_CHAIR + Vector3(0.6, 0, 0.9), 20.0)
			zones["C"].set_instant(true)
			_set_objectives(2)
		"c1_getout", "c1_lobby", "c1_end":
			_clock(22, 24 if cp == "c1_getout" else 29)
			Game.flags["photo_seen"] = true
			nora_chair.position = NORA_CHAIR + Vector3(1.0, 0.0, 0.5) # where he rolled it
			nora_chair.rotation_degrees.y = 200.0
			_desk_violated(true)
			player.place(NORA_CHAIR + Vector3(0.6, 0, 1.2), 20.0)
			zones["C"].set_instant(true)
			_set_objectives(3)
			Game.flags["elevator_on"] = true
			elevator_screen.text = "14"
			elevator_screen.modulate = Color(1.0, 0.6, 0.2)
			if cp != "c1_getout":
				player.place(CARL + Vector3(1.5, 0, 0), -90.0)
				for d in cars["L"].doors:
					d.position.z = -0.76 if d == cars["L"].doors[0] else 0.76
	Game.clock_running = cp != "prologue"
	if cp != "prologue":
		Hud.black(false)
		gameplay = true


## The step shown when a chapter starts at checkpoint `cp` (each beat then moves it on).
func _step_for(cp: String) -> void:
	match cp:
		"prologue":
			Hud.set_step("")
		"c1_start":
			Hud.set_step("Finish the report on your laptop")
		"c1_tired":
			Hud.set_step("Take the fire stairs down to 13")
		"c1_getout":
			Hud.set_step("Call the elevator")
		"c1_lobby":
			Hud.set_step("Get out of the building")
		"c1_end":
			Hud.set_step("")


func _history_prologue() -> void:
	phone.add_history("jess", false, "Still at work?? It's FRIDAY")
	phone.add_history("jess", true, "Q4 report. last one I swear")
	phone.add_history("jess", false, "you said that in October")
	phone.add_history("jess", false, "don't take the shortcut home. love you")
	phone.add_history("jess", true, "❤️", null, "Read 9:52 PM")
	phone.add_history("unknown", false, "", photo_tower_tex)
	phone.add_history("unknown", true, "who is this?", null, "Seen 11:42 PM")


# ---------------------------------------------------------------- between beats (item 7)

## The aisle west of her desk, toward the stairs and the lifts.
const CORRIDOR := Vector3(8.0, 0.0, 8.5)


## Her chair, while she is far from it and can't see it, turns to face the corridor.
func _chair_fits() -> bool:
	if player.global_position.y < -1.0 or player.global_position.distance_to(NORA_CHAIR) < 12.0:
		return false
	var look := NORA_CHAIR + Vector3(0, 0.8, 0)
	if player.cam.is_position_in_frustum(look):
		return false
	var to := CORRIDOR - nora_chair.position
	var want := atan2(-to.x, -to.z)
	return absf(angle_difference(nora_chair.rotation.y, want)) > deg_to_rad(50.0)


func _turn_chair() -> void:
	var to := CORRIDOR - nora_chair.position
	nora_chair.rotation.y = atan2(-to.x, -to.z)
	_chair_turned = true
	# When she comes back and sees it, the seat settles, as if someone had just got up.
	while is_inside_tree() and _chair_turned:
		var d := player.global_position.distance_to(nora_chair.global_position)
		if d < 4.0 and player.cam.is_position_in_frustum(nora_chair.global_position + Vector3(0, 0.6, 0)):
			Audio.play_at("wood_squeak_01", nora_chair.global_position, -22.0, 0.1, 8.0)
			_chair_turned = false
		await get_tree().physics_frame


## A motion-sensor zone at the far end of the floor switches on. Nobody is there.
func _motion_light_fits() -> bool:
	return _far_dark_zone() != null


func _far_dark_zone() -> LightZone:
	if player.global_position.y < -1.0:
		return null
	var best: LightZone = null
	var best_ang := 999.0
	var cam := player.cam
	for z in zones.values():
		var zone: LightZone = z
		if zone.is_on or zone.locked:
			continue
		var c := zone.global_position
		if Vector2(c.x - player.global_position.x, c.z - player.global_position.z).length() < 16.0:
			continue
		var ang := rad_to_deg((-cam.global_basis.z).angle_to((c - cam.global_position).normalized()))
		if ang < best_ang:
			best_ang = ang
			best = zone
	return best if best_ang < 70.0 else null


func _motion_light() -> void:
	var zone := _far_dark_zone()
	if zone == null:
		return
	if zone.lights.size() > 0:
		Audio.play_at("tick_relay", zone.lights[0].global_position, -4.0, 0.05, 40.0)
	await wait(0.25)
	zone.force(true, false)
	await wait(2.0)


func _clock(h: int, mi: int) -> void:
	Game.clock_minutes = h * 60.0 + mi
	Game.clock_changed.emit(Game.clock_text())


func _sit() -> void:
	player.place(NORA_CHAIR + Vector3(0, 0, -0.05), 0.0, -18.0)
	player.eye_override = SEATED_EYE
	player.move_locked = true
	var b := nora_chair.get_node_or_null("Blocker")
	if b:
		b.process_mode = Node.PROCESS_MODE_DISABLED


func _stand() -> void:
	player.move_locked = false
	player.busy_moving = true
	var tw := create_tween()
	tw.tween_property(player, "eye_override", Player.STAND_EYE, 0.8).set_trans(Tween.TRANS_SINE)
	await tw.finished
	player.eye_override = -1.0
	player.busy_moving = false
	Audio.play_at("wood_squeak_01", NORA_CHAIR, -12.0)
	var tw2 := create_tween()
	tw2.tween_property(nora_chair, "position", NORA_CHAIR + Vector3(0, 0, 0.35), 0.5)
	await wait(1.0)
	_chair_solid_when_clear()


## Make the chair solid again only once she has stepped clear of it: turning it on while she
## stands against it wedges her between it and the desk, unable to move.
func _chair_solid_when_clear() -> void:
	while is_instance_valid(player) and Vector2(player.global_position.x - nora_chair.global_position.x, player.global_position.z - nora_chair.global_position.z).length() < 0.65:
		await get_tree().physics_frame
	var b := nora_chair.get_node_or_null("Blocker")
	if b:
		b.process_mode = Node.PROCESS_MODE_INHERIT


func _set_objectives(stage: int) -> void:
	# 0 start, 1 report done, 2 printed, 3 get out, 4 out
	var items := [
		["Finish Q4 report", stage >= 1, false],
		["Print it", stage >= 2, false],
		["Leave it on your desk for Dana", false, stage >= 3],
	]
	if stage == 2:
		items.append(["Find the guard (13th floor)", false, false])
	if stage >= 3:
		items.append(["Get out", stage >= 4, false])
	else:
		items.append(["Go home", false, false])
	Hud.set_objectives(items)


# ---------------------------------------------------------------- prologue

func _prologue() -> void:
	gameplay = false
	Hud.black(true)
	Hud.set_gameplay_hud(false)
	player.look_locked = true
	await wait(1.5)
	Audio.play("phone_vibrate", -4.0, 0.0, "Phone")
	await wait(1.6)
	Audio.play("phone_vibrate", -4.0, 0.0, "Phone")
	await wait(0.8)
	phone.raise()
	phone.locked_raised = true
	phone.add_history("jess", false, "Still at work?? It's FRIDAY")
	Hud.fade_in(2.5)
	await wait(2.5)
	Hud.hint("Press {interact} to reply", 5.0)
	Hud.set_step("Reply to Jess")
	phone.offer_reply("jess", "Q4 report. last one I swear")
	await _await_reply("jess")
	Game.set_clock(21, 52)
	await wait(1.2)
	await phone.receive("jess", "you said that in October", null, 1.6)
	await wait(1.4)
	await phone.receive("jess", "don't take the shortcut home. love you", null, 2.2)
	await wait(0.6)
	phone.offer_reply("jess", "❤️")
	await _await_reply("jess")
	await wait(1.2)
	phone.set_last_status("jess", "Read 9:52 PM")
	await wait(2.4)
	Game.set_clock(21, 58)
	phone.receive("unknown", "", photo_tower_tex)
	await wait(2.2)
	Hud.hint("Press {phone_next_thread} to switch conversations", 5.0)
	Hud.set_step("Open the new message")
	var t := 0.0
	while phone.current_thread != "unknown" and t < 6.0:
		await get_tree().process_frame
		t += step_dt(false)
	if phone.current_thread != "unknown":
		phone.open_thread("unknown")
	await wait(2.5)
	Hud.set_step("Reply to the unknown number")
	phone.offer_reply("unknown", "who is this?")
	await _await_reply("unknown")
	Hud.set_step("")
	await wait(2.0)
	phone.set_last_status("unknown", "Seen 11:42 PM")
	Audio.play("low_hit", -10.0, 0.0, "Stinger")
	Audio.set_intensity(0.35)
	await wait(3.5)
	phone.locked_raised = false
	phone.lower()
	await wait(0.8)
	await Hud.fade_out(1.2)
	Audio.set_intensity(0.0)
	await Hud.title_card("SEEN", "Chapter 1  ·  Overtime", 2.0)
	player.look_locked = false
	Hud.set_gameplay_hud(true)
	Game.clock_running = true
	gameplay = true
	Hud.fade_in(2.0)


func _await_reply(thread: String) -> void:
	while true:
		var r = await phone.reply_sent
		if r[0] == thread:
			return


# ---------------------------------------------------------------- waves 1 and 2

func _wave1_and_2() -> void:
	Hud.black(false)
	_set_objectives(0)
	Hud.set_step("Finish the report on your laptop")
	# Wave 1: finish the report (hold to type).
	interact.laptop.enabled = true
	interact.laptop.one_shot = true
	interact.laptop.hold_progress.connect(func(f):
		laptop_ui.progress.value = 94.0 + 6.0 * clamp(f, 0.0, 1.0)
		laptop_ui.status.text = "%d%% complete" % int(laptop_ui.progress.value))
	_typing_watch()
	# Never await before the laptop's `used` below: it is already usable, and a quick player
	# would use it while we waited.
	var laptop_hint := func():
		if not _printing_done:
			Hud.hint("Hold {interact} on the laptop to finish the report", 8.0)
	if Hud.hint_once("move", "W A S D to move, mouse to look.   Esc pauses (and lists the controls).",
			"Left stick to move, right stick to look.   Start pauses (and lists the controls).", 5.0):
		get_tree().create_timer(5.5, false).timeout.connect(laptop_hint)
	else:
		laptop_hint.call()
	await interact.laptop.used
	Audio.stop_loop("typing", 0.1)
	laptop_ui.progress.value = 100
	laptop_ui.status.text = "Saved.  Sending to printer (14F Copier Room)…"
	Audio.play_at("msg_out", NORA_DESK, -14.0)
	Game.set_clock(22, 4)
	await wait(1.0)
	whisper("Finally.", 2.0)
	await _stand()
	_set_objectives(1)
	Hud.set_step("Check the printer in the copier room")
	await wait(1.5)
	whisper("Printer's in the copier room. Other end of the floor.", 3.5)
	Hud.hint("Lights here are on motion sensors. Keep moving and they stay on.", 7.0)
	director.between_beats = true

	# Copier room: out of paper; paper in the supply closet next door.
	interact.printer.enabled = true
	interact.printer.prompt = "Check the printer"
	await interact.printer.used
	director.between_beats = false
	await director.finish_moment()
	Audio.play_at("tick_relay", Vector3(39.3, 1.0, 13.5), -6.0)
	Hud.subtitle("PAPER OUT · TRAY 1", 2.5)
	await wait(0.6)
	whisper("Out of paper. There's some in the supply closet.", 3.0)
	interact.printer.enabled = false
	interact.paper.enabled = true
	Hud.set_step("Get paper from the supply closet")
	await interact.paper.used
	Audio.play("paper_02", -6.0)
	paper_ream.get_child(2).visible = false
	interact.paper.enabled = false
	interact.printer.prompt = "Load paper"
	interact.printer.enabled = true
	Hud.set_step("Load the paper into the printer")
	await interact.printer.used
	interact.printer.enabled = false
	Audio.play_at("paper_01", Vector3(39.3, 0.4, 13.5), -4.0)
	await wait(0.6)

	# Wave 2: printing. Zone F switches on at the far end of the floor.
	Audio.loop_at("printer", "printer", Vector3(39.3, 1.0, 13.5), -6.0, 12.0, "SFX")
	_printing_done = false
	Hud.set_step("Wait for the pages to print")
	_print_pages(14.0)
	await wait(4.0)
	zones["F"].force(true, true)
	Audio.play_at("lights_on", Vector3(29, 2.6, 4), -2.0, 0.0, 40.0)
	Audio.set_intensity(0.2)
	await wait(1.6)
	whisper("...Hello?", 2.0)
	var looked := await _zone_f_check()
	while not _printing_done:
		await get_tree().physics_frame
	Audio.stop_loop("printer", 0.3)
	if not looked:
		zones["F"].locked = false
		zones["F"].switch_off()
	# The last page.
	interact.printer.prompt = "Take the pages"
	interact.printer.enabled = true
	Hud.set_step("Take the pages from the printer")
	await interact.printer.used
	interact.printer.enabled = false
	for c in printer_out.get_children():
		c.queue_free()
	Audio.play("paper_03", -4.0)
	Game.set_clock(22, 9)
	# Chair turned while she was away (out of sight).
	nora_chair.rotation_degrees.y = 180.0
	nora_chair.position = NORA_CHAIR + Vector3(0.1, 0, 0.5)
	await _show_image(photo_nora_tex, "The last page.", true)
	Game.flags["photo_seen"] = true
	Audio.play("riser", -6.0, 0.0, "Stinger")
	Audio.set_intensity(0.45)
	await wait(1.0)
	whisper("That's... me. That's tonight.", 3.0)
	_set_objectives(2)
	director.set_mode(Director.Mode.GLIMPSE)

	# Back at the desk: the chair faces the room. The webcam light is on.
	interact.desk_drop = Interactable.create(self, Vector3(1.2, 0.3, 0.6), NORA_DESK + Vector3(-0.3, 0.05, 0.12), "Put the report down")
	interact.desk_drop.one_shot = true
	Hud.set_step("Take the report back to your desk")
	await until_near(NORA_DESK, 2.4)
	webcam_led.material_override.emission_energy_multiplier = 6.0
	laptop_ui.popup.visible = true
	var spot := EvidenceSpot.create(self, "webcam_popup", NORA_DESK + Vector3(0.1, 0.13, -0.15), 1.8)
	Audio.play_at("msg_in", NORA_DESK, -16.0)
	Audio.set_intensity(0.5)
	await wait(1.0)
	whisper("Remote support...? At ten at night?", 3.0)
	await _until_looked_at(NORA_DESK + Vector3(0, 0.12, -0.15), 1.6, 4.0, 25.0)
	await wait(2.5)
	laptop_ui.popup.visible = false
	webcam_led.material_override.emission_energy_multiplier = 0.0
	spot.queue_free()
	Audio.play_at("tick_relay", NORA_DESK, -12.0)
	if interact.desk_drop.enabled:
		Hud.hint("Put the report down on your desk", 5.0)
		await interact.desk_drop.used
	interact.desk_drop.queue_free()
	Hud.set_step("")
	report_stack.visible = true
	Audio.play("paper_01", -6.0)
	await wait(2.0)
	await phone.receive("unknown", "You look tired. You should go home.")
	Audio.play("low_hit", -14.0, 0.0, "Stinger")
	Game.set_clock(22, 12)


func _typing_watch() -> void:
	var typing := false
	while interact.laptop.enabled:
		var now: bool = player._target == interact.laptop and player._hold > 0.0
		if now != typing:
			typing = now
			if now:
				Audio.loop_at("typing", "typing", NORA_DESK, -8.0, 6.0, "SFX")
			else:
				Audio.stop_loop("typing", 0.1)
		await get_tree().physics_frame


func _print_pages(duration: float) -> void:
	var n := 7
	for i in n:
		var page := B.box(printer_out, Vector3(0.21, 0.002, 0.297), Vector3(0, i * 0.003, -0.15), m.paper, false)
		var tw := create_tween()
		tw.tween_property(page, "position:z", 0.06, duration / n * 0.8)
		await wait(duration / n)
	_printing_done = true


func _zone_f_check() -> bool:
	# Wait up to 40 s for the player to go and look at zone F.
	var t := 0.0
	var turned := false
	while t < 40.0:
		var d := player.global_position.distance_to(Vector3(29.3, 0, 4.25))
		if d < 13.0 and not turned and zone_f_chair:
			turned = true
			Audio.play_at("wood_squeak_01", zone_f_chair.global_position, -6.0, 0.1, 25.0)
			var tw := create_tween()
			tw.tween_property(zone_f_chair, "rotation:y", zone_f_chair.rotation.y + 2.4, 6.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if d < 5.0:
			await wait(3.0)
			zones["F"].locked = false
			return true
		await get_tree().physics_frame
		t += step_dt()
	return turned


## Wait until the player has looked at `point` from within `dist` for `need` seconds (or timeout).
func _until_looked_at(point: Vector3, dist: float, need: float, timeout: float) -> void:
	var seen := 0.0
	var t := 0.0
	while seen < need and t < timeout:
		var cam := player.cam
		var to := point - cam.global_position
		if to.length() < dist and (-cam.global_basis.z).angle_to(to.normalized()) < 0.35:
			seen += step_dt()
		await get_tree().physics_frame
		t += step_dt()


func _send_meme() -> void:
	await wait(3.0)
	Game.flags["meme"] = true
	await phone.receive("jess", "", meme_tex)
	await wait(1.5)
	await phone.receive("jess", "this is biscuit when you're late", null, 1.2)


# ---------------------------------------------------------------- wave 3: proof

func _wave3() -> void:
	director.set_mode(Director.Mode.GLIMPSE)
	director.between_beats = true
	Hud.set_step("Take the fire stairs down to 13")
	await wait(2.0)
	whisper("Okay. I'm getting the guard. He's on thirteen.", 3.0)
	_set_objectives(2)
	# The elevator's "out of service", so: the fire stairs.
	await until_near(Vector3(3.0, 0, 4.0), 3.5)
	director.between_beats = false
	await director.finish_moment()
	director.set_mode(Director.Mode.ABSENT)
	# Halfway down, one flight up, a door clicks shut.
	await _until_below(-1.2)
	await wait(0.4)
	Audio.play_at("door_close_02", Vector3(2.0, 3.8, 7.0), -2.0, 0.0, 30.0)
	Hud.caption("a door closes somewhere above", 2.5)
	Audio.set_intensity(0.5)
	_footsteps_above()
	await _until_below(F13 + 0.5)
	set_cctv_active(true)
	Game.set_clock(22, 15)
	Hud.set_step("Find the guard at the security desk")
	# Security desk on 13
	await until_near(Vector3(10.5, F13, 5.5), 3.0)
	_stairs_footsteps = false
	whisper("Marcus? ...His coffee's still warm.", 3.0)
	Audio.set_intensity(0.3)
	# The man at her desk on feed 4.
	# He has rolled her chair aside to stand where she sits (it used to stand inside him).
	nora_chair.position = NORA_CHAIR + Vector3(1.0, 0.0, 0.5)
	nora_chair.rotation_degrees.y = 35.0
	stalker.show_at(NORA_DESK + Vector3(0.05, -0.75, 0.75), NORA_DESK + Vector3(0, -0.75, 0), "Idle")
	stalker.look_point = NORA_DESK + Vector3(0, -0.1, -0.05)
	stalker.footsteps = false
	interact.cctv4.enabled = true
	Hud.set_step("Check the security monitors")
	await interact.cctv4.used
	interact.cctv4.enabled = false
	Game.set_clock(22, 17)
	await _cctv_zoom()
	whisper("He's at my desk. He's at my desk.", 3.0)
	Audio.loop("heartbeat", "heartbeat_fast", -8.0, 1.0, "Body")
	# Nothing chases. The panic is the player's own.
	jess_photo.rotation_degrees.x = -88.0
	jess_photo.position.y -= 0.05
	_desk_violated(true)
	nora_chair.rotation_degrees.y = 200.0
	Hud.set_step("Go back up to your desk")
	await _until_above(-0.5)
	Audio.stop_loop("heartbeat", 4.0)
	await until_near(NORA_DESK, 3.0)
	await wait(0.8)
	Audio.play("low_hit", -12.0, 0.0, "Stinger")
	whisper("My report's gone. And that... that's my wallpaper now.", 3.5)
	Game.set_clock(22, 24)
	await wait(2.5)
	_set_objectives(3)
	Game.flags["elevator_on"] = true
	elevator_screen.text = "14"
	elevator_screen.modulate = Color(1.0, 0.6, 0.2)
	Audio.play_at("elevator_ding", CAR14, -8.0, 0.0, 40.0)
	await wait(1.0)
	whisper("The elevator's back on. Get out. Just get out.", 3.0)
	Hud.set_step("Call the elevator")


func _desk_violated(on: bool) -> void:
	if not on:
		return
	report_stack.visible = false
	laptop_ui.window.visible = false
	laptop_ui.popup.visible = false
	laptop_ui.wallpaper.texture = photo_nora_tex
	laptop_ui.wallpaper.visible = true
	jess_photo.rotation_degrees.x = -88.0


func _footsteps_above() -> void:
	# Heavy steps one flight up that stop when she stops.
	_stairs_footsteps = true
	var t := 0.0
	while _stairs_footsteps and t < 18.0:
		var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.5
		if moving:
			Audio.step("concrete", Vector3(2.5, player.global_position.y + 3.6, 6.9), -6.0)
		await wait(0.62)
		t += 0.62
	_stairs_footsteps = false


func _until_below(y: float) -> void:
	while player.global_position.y > y:
		await get_tree().physics_frame


func _until_above(y: float) -> void:
	while player.global_position.y < y:
		await get_tree().physics_frame


func _cctv_zoom() -> void:
	player.frozen = true
	var layer := CanvasLayer.new()
	layer.layer = 15
	add_child(layer)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(bg)
	var tr := TextureRect.new()
	tr.texture = cctv_vps[3].get_texture()
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/cctv_canvas.gdshader")
	tr.material = mat
	layer.add_child(tr)
	var lbl := Label.new()
	lbl.text = "CAM 04  14F OPEN PLAN C      FRI  " + Game.clock_text()
	lbl.add_theme_font_override("font", Hud.font_bold)
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.position = Vector2(260, 120)
	layer.add_child(lbl)
	cctv_cams[3].fov = 78.0
	var tw := create_tween()
	tw.tween_property(cctv_cams[3], "fov", 34.0, 3.0).set_trans(Tween.TRANS_SINE)
	await wait(3.6)
	# He slowly looks up, into the camera.
	stalker.look_mod.duration = 2.5
	stalker.look_point = cctv_cams[3].global_position
	Audio.set_intensity(0.8)
	Audio.play("drone_high", -10.0, 0.0, "Stinger")
	await wait(3.2)
	Hud.fear = 1.0
	mat.set_shader_parameter("static_amount", 1.0)
	Audio.play("low_hit", -2.0, 0.0, "Stinger")
	cctv_screens[3].material_override.set_shader_parameter("static_amount", 1.0)
	await wait(0.6)
	layer.queue_free()
	stalker.hide_now()
	stalker.look_mod.duration = 0.6
	stalker.footsteps = true
	player.frozen = false
	Audio.set_intensity(0.6)


# ---------------------------------------------------------------- wave 4: the elevator

func _wave4() -> void:
	director.set_mode(Director.Mode.GLIMPSE)
	var c14: Dictionary = cars["14"]
	interact.call.prompt = "Call elevator"
	Hud.set_step("Call the elevator")
	director.between_beats = true
	await interact.call.used
	director.between_beats = false
	await director.finish_moment()
	director.set_mode(Director.Mode.ABSENT)
	Audio.play_at("switch_01", Vector3(0.15, 1.15, CAR14.z + 0.85), -10.0)
	await wait(2.5)
	Audio.play_at("elevator_ding", CAR14, -4.0)
	elevator_screen.text = "14  ▼"
	await car_doors(c14, true)
	c14.button.prompt = "Press L"
	c14.button.enabled = true
	Hud.set_step("Take the elevator to the lobby")
	await c14.button.used
	c14.button.enabled = false
	Audio.play_at("switch_01", c14.node.global_position + Vector3(-0.2, 1.2, 0.7), -10.0)
	# Make sure she's inside before the doors close.
	await _until_in_car(c14)
	var block := B.blocker(c14.node, Vector3(0.1, 2.4, 1.1), Vector3(0.05, 1.2, 0))
	await car_doors(c14, false)
	Audio.loop("muzak", "muzak", -14.0, 1.0, "Music")
	Audio.loop("lift", "elevator_motor", -12.0, 1.0, "SFX")
	# Seamless swap to the identical car on 12.
	var off: Vector3 = CAR12 - CAR14
	_move_player(off)
	var c12: Dictionary = cars["12"]
	var blk12 := B.blocker(c12.node, Vector3(0.1, 2.4, 1.1), Vector3(0.05, 1.2, 0))
	c12.display.text = "14"
	await wait(2.4)
	c12.display.text = "13"
	await wait(2.4)
	c12.display.text = "12"
	Audio.stop_loop("lift", 0.5)
	await wait(0.6)
	Audio.play("elevator_ding", -4.0)
	whisper("Twelve? I pressed L.", 2.0)
	# He's at the end of the corridor, under the only light.
	var far := CAR12 + Vector3(21.0, 0, 0)
	stalker.show_at(far, CAR12, "Idle")
	stalker.player = player
	stalker.phone_out(true, true) # the only light on his face is his phone
	stalker.look_at_player = true
	await car_doors(c12, true, 1.8)
	Audio.stop_loop("muzak", 0.05)
	Audio.duck_all(-30.0, 0.3)
	Audio.set_intensity(0.7)
	await _corridor_choice(c12, blk12)
	Hud.set_step("Get out of the building")
	Audio.unduck_all(2.0)
	# Down to the lobby.
	Audio.loop("lift", "elevator_motor", -12.0, 0.5, "SFX")
	var cl: Dictionary = cars["L"]
	_move_player(CARL - CAR12)
	var blkL := B.blocker(cl.node, Vector3(0.1, 2.4, 1.1), Vector3(0.05, 1.2, 0))
	stalker.hide_now()
	for f in ["11", "10", "9", "8", "7", "6", "5", "4", "3", "2", "L"]:
		cl.display.text = f
		await wait(0.6)
	Audio.stop_loop("lift", 0.4)
	Audio.play("elevator_ding", -4.0)
	Audio.set_intensity(0.3)
	await car_doors(cl, true)
	blkL.queue_free()
	Game.set_clock(22, 29)


func _lobby() -> void:
	Audio.stop_loop("aircon", 1.0)
	Audio.loop("lobby_rain", "rain_loop", -8.0, 2.0)
	await wait(6.0)
	await phone.receive("unknown", "Jess is right. Don't take the shortcut.")
	Audio.play("low_hit", -12.0, 0.0, "Stinger")
	interact.revolving.enabled = true
	Hud.set_step("Leave through the revolving door")
	await interact.revolving.used
	Game.set_clock(22, 31)
	_set_objectives(4)


func _until_in_car(car: Dictionary) -> void:
	var o: Vector3 = car.node.global_position
	while not (player.global_position.x < o.x - 0.45 and abs(player.global_position.z - o.z) < 0.95):
		await get_tree().physics_frame


func _move_player(offset: Vector3) -> void:
	player.global_position += offset
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()


func _corridor_choice(car: Dictionary, blocker: Node3D) -> void:
	var door: Vector3 = car.node.global_position + Vector3(0.7, 0, 0)
	car.button.prompt = "Hold to close the doors"
	car.button.hold_time = 1.0
	car.button.enabled = true
	var state := {"closing": false}
	var cb := func(_p): state.closing = true
	car.button.used.connect(cb)
	Hud.hint("Hold {interact} on the panel to close the doors", 4.0)
	Hud.set_step("Close the doors!")
	var t := 0.0
	var walking := false
	var close_started := false
	var close_time := 3.2
	var close_t := 0.0
	# The silent chase assist (DESIGN §11.4), as in the later chases: after 3 catches at this
	# checkpoint he comes down the corridor 8% slower.
	stalker.chase_speed_scale = 0.92 if Game.catches_here >= 3 and Game.settings.chase_assist else 1.0
	var walk_speed := 1.1 * stalker.chase_speed_scale
	while true:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		var dist: float = stalker.global_position.x - door.x
		if not walking and (t > 3.0 or state.closing):
			walking = true
			stalker.walk_to(door, walk_speed, false)
		if state.closing and not close_started:
			close_started = true
			car.button.enabled = false
			# He speeds up so he reaches the gap just as it shuts.
			stalker.walk_to(door, clamp((dist - 0.3) / close_time, walk_speed, 5.0), false)
			car_doors(car, false, close_time)
			Audio.set_intensity(1.0)
		if close_started:
			close_t += dt
			if close_t >= close_time:
				break
		elif dist < 3.0:
			car.button.enabled = false
			if dist < 0.9:
				await _elevator_catch(car)
				car.button.used.disconnect(cb)
				return
	# Thud on the doors.
	car.button.used.disconnect(cb)
	stalker.stop()
	Audio.play_at("metal_slam_01", door, 2.0)
	Audio.play("hit_02", -4.0)
	player.shake(0.9)
	Hud.flash(Color(0, 0, 0), 0.4, 0.5)
	await wait(0.2)
	stalker.hide_now()
	await wait(0.6)
	Audio.play_at("metal_hit_02", door, -4.0)
	await wait(1.2)


func _elevator_catch(car: Dictionary) -> void:
	stalker.stop()
	stalker.play("Push", 0.1)
	Hud.flash(Color(0.3, 0, 0), 0.5, 0.6)
	Audio.play("hit_02", 0.0)
	player.look_toward(stalker.global_position + Vector3(0, 1.6, 0), 0.2)
	await player.struggle()
	stalker.stun(2.5)
	stalker.global_position = car.node.global_position + Vector3(1.0, 0, 0)
	car_doors(car, false, 1.0)
	await wait(1.0)
	Audio.play_at("metal_slam_01", car.node.global_position, 0.0)
	stalker.hide_now()
	await wait(1.5)


# ---------------------------------------------------------------- images and the end card

## Show a photo full screen until E is pressed.
func _show_image(tex: Texture2D, caption: String, paper := false) -> void:
	player.frozen = true
	_image_layer = CanvasLayer.new()
	_image_layer.layer = 9   # under the HUD: its "put it down" hint reads on top
	add_child(_image_layer)
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_image_layer.add_child(bg)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_image_layer.add_child(c)
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.94, 0.94, 0.92) if paper else Color(0, 0, 0)
	sb.set_content_margin_all(28 if paper else 0)
	sb.content_margin_bottom = 90 if paper else 0
	pc.add_theme_stylebox_override("panel", sb)
	c.add_child(pc)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.custom_minimum_size = Vector2(600, 800)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/printout.gdshader")
	tr.material = mat
	pc.add_child(tr)
	pc.modulate.a = 0.0
	pc.rotation = deg_to_rad(-1.5)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(bg, "color:a", 0.7, 0.5)
	tw.tween_property(pc, "modulate:a", 1.0, 0.5)
	Audio.duck_all(-24.0, 0.4)
	await wait(1.5)
	Hud.hint("Press {interact} to put it down", 30.0)
	while Input.is_action_pressed("interact"):
		await get_tree().process_frame
	# (A press that picked Resume in the pause menu doesn't count.)
	while not Input.is_action_pressed("interact") or get_tree().paused:
		await get_tree().process_frame
	Hud.hint("", 0.1)
	var tw2 := create_tween()
	tw2.tween_property(_image_layer, "offset:y", 1200.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tw2.finished
	_image_layer.queue_free()
	Audio.unduck_all(1.5)
	player.frozen = false


func _end_card() -> void:
	Hud.set_step("")
	gameplay = false
	player.frozen = true
	Game.clock_running = false
	Audio.stop_all_loops(2.5)
	await Hud.fade_out(2.0)
	Hud.set_gameplay_hud(false)
	Audio.loop("end_rain", "rain_loop", -10.0, 2.0)
	await Hud.title_card("End of Chapter 1", "Evidence collected: %d of %d" % [Game.evidence.size(), Game.EVIDENCE_TOTAL], 2.6)
	# On to Chapter 2: save at its start so Continue picks up on the street.
	Game.chapter = "street"
	Game.reach_checkpoint("c2_start")
	Game.go_to(Game.chapter_scene("street"), 1.0)


func perf_fades() -> Vector2:
	return Vector2(32.0, 14.0)
