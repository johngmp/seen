extends SubwayBuild
## Chapter 3, "Last Train" (DESIGN §7.3). Halden St to Marlowe Park on the last train.
## Wave 1: the empty ticket hall, the dropped lanyard, the man facing the wall on Platform 2,
## the train that hides him. Wave 2: the ride. The lights fail in the tunnels; each time she isn't
## watching the connecting door, he is one row closer. Wave 3: Marlowe Park. He gets off too:
## over the jammed gate, up the dead escalator, hide behind the newsstand, out to her street.

const ORDER := ["c3_start", "c3_train", "c3_marlowe", "c3_end"]
const START := Vector3(0.0, 0.05, -0.8)
## Where he stands in Car 2, row by row (ride-local X along the aisle); the last is at the door glass.
const ROWS := [6.5, 3.0, -0.5, -3.4, -7.35] # never on a doorway pole (x = ±4): he would stand inside it
## The point she has to keep her eyes on: between the two connecting-door windows.
const WATCH := Vector3(-8.4, 1.45, 0.0)
const CRUISE := 14.0

var phone: Phone
var _riding := false
var _braking := false
var _gaze_on := false
var _flickering := false
var _flicker_t := 12.0
var _flicker_gap := Vector2(16.0, 24.0)
var _row := 0
var _seated_him := false
var _ride_catches := 0
var _grabbing := false
var _in_call := false
var _nav_ready := false
var _door_links: Array[NavigationLink3D] = []
var _baking := false
var _chasing := false
var _chase_catches := 0
var _vaulted := false
var _she_vaulted := false
var _tripped := false
var _searching := false
var _hidden_here := false
var _search_done := false
var _found := false
var _breath_held := 0.0
var _train_gone := false
var _ended := false
var _gate_tapped := false
var _lanyard_seen := false
var _sleeper: Npc
var _p1_train := false


func _start() -> void:
	phone = player.phone
	Game.chapter = "subway"
	if Game.checkpoint == "" or not ORDER.has(Game.checkpoint):
		Game.checkpoint = "c3_start"
	director.set_mode(Director.Mode.SCRIPTED)
	_threads()
	_lanyard()
	_wire()
	stalker.caught_player.connect(_on_caught)
	stalker.player = player
	_sleeper = _make_sleeper()
	director.add_moment("tunnel_lamps", _lamps_fit, _lamps_out)
	var cp := Game.checkpoint
	if Game.flags.get("dev_no_story", false): # screenshot tool: build everything, run no beats
		_restore("c3_start")
		return
	_restore(cp)
	if cp == "c3_end":
		await _end_card()
		return
	if cp == "c3_start":
		await _wave1()
		if not is_inside_tree():
			return
		checkpoint("c3_train")
		_enter_ride()
	if ORDER.find(Game.checkpoint) <= ORDER.find("c3_train"):
		await _wave2()
		if not is_inside_tree():
			return
		checkpoint("c3_marlowe")
	await _wave3()
	if not is_inside_tree():
		return
	checkpoint("c3_end")
	await _end_card()


# ---------------------------------------------------------------- setup

func _threads() -> void:
	phone_history(Game.checkpoint)
	phone.reply_sent.connect(func(id: String, _t: String):
		if id == "jess" and not Game.flags.has("reply_c3"):
			Game.flags["reply_c3"] = Game.clock_text())
	phone.open_thread("unknown")


## Her own company's lanyard on the floor by the gates. The photo window is torn out.
func _lanyard() -> void:
	var n := Node3D.new()
	n.name = "Lanyard"
	geo.add_child(n)
	n.position = LANYARD
	n.rotation.y = 0.55
	var white := B.color(Color(0.9, 0.9, 0.88), 0.45)
	var navy := B.color(Color(0.05, 0.12, 0.3), 0.7)
	var torn := B.color(Color(0.55, 0.53, 0.5), 0.95)
	B.box(n, Vector3(0.056, 0.004, 0.088), Vector3(0, 0.003, 0), white, false)
	B.box(n, Vector3(0.056, 0.0045, 0.016), Vector3(0, 0.0035, -0.036), navy, false)
	B.box(n, Vector3(0.022, 0.005, 0.028), Vector3(-0.012, 0.004, 0.008), torn, false)
	for k in 3:
		B.box(n, Vector3(0.018 - k * 0.004, 0.0048, 0.002), Vector3(0.014, 0.004, 0.0 + k * 0.008), B.color(Color(0.2, 0.2, 0.22), 0.8), false)
	# The strap: a flat loop curling away from the card.
	var segs := 14
	for k in segs:
		var a0 := TAU * k / segs
		var a1 := TAU * (k + 1) / segs
		var p0 := Vector3(sin(a0) * 0.16, 0.002, -0.05 - 0.2 - cos(a0) * 0.2)
		var p1 := Vector3(sin(a1) * 0.16, 0.002, -0.05 - 0.2 - cos(a1) * 0.2)
		var seg := B.box(n, Vector3(0.016, 0.002, p0.distance_to(p1) + 0.004), (p0 + p1) * 0.5, navy, false)
		seg.rotation.y = atan2(p1.x - p0.x, p1.z - p0.z)
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var clip := B.box(n, Vector3(0.012, 0.006, 0.02), Vector3(0, 0.004, -0.052), B.color(Color(0.7, 0.7, 0.72), 0.3, 0.9), false)
	clip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lanyard_spot = EvidenceSpot.create(geo, "lanyard", LANYARD + Vector3(0, 0.02, 0), 2.4)


func _wire() -> void:
	for i in gates.size():
		var use: Interactable = gates[i][3]
		use.used.connect(func(_p):
			open_gate(i)
			if not _gate_tapped:
				_gate_tapped = true
				_notice_lanyard())
	for u in m_gate_uses:
		u.used.connect(func(_p):
			Audio.play_at("turnstile_deny", u.global_position + Vector3(0, 0.3, 0), -2.0)
			Hud.caption("the turnstile buzzes: denied", 1.6)
			whisper("Come on— come on!", 1.2))
	m_jam.used.connect(func(_p): _vault_player())
	m_hide.used.connect(func(_p): _hide())
	m_squeeze.used.connect(func(_p): _squeeze())


## The false alarm on the train (SCARE-PASS item 5): at the far end of her car, a man in a dark
## grey hoodie, slumped, head back against the glass. From her seat he could be anyone. Up close
## he is a stranger, asleep, breathing slowly. He rides on to Ashby Lane with the train.
func _make_sleeper() -> Npc:
	var car3 := Train.car_x(2)
	var n := Npc.make(ride_train, Vector3.ZERO, "man_b")
	n.name = "Sleeper"
	n.position = Vector3(car3 - 7.0, 0.0, -0.85)
	n.rotation.y = 0.0 # facing across the aisle (+Z), his back to the north windows
	n.play("Sitting_Idle")
	n.anim.speed_scale = 0.6 # slow, sleeping breaths
	var grey := Color(0.2, 0.2, 0.21)
	for mi in n.model.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).to_lower().contains("hooded"):
			for i in (mi as MeshInstance3D).mesh.get_surface_count():
				var mat := (mi as MeshInstance3D).get_surface_override_material(i) as StandardMaterial3D
				if mat:
					mat.albedo_texture = null
					mat.albedo_color = grey
					mat.roughness = 1.0
	n.skeleton.add_child(SleepPose.new())
	return n


## Sleep, laid over whatever the sitting animation does: the upper back sunk against the window,
## the head rolled to one side and the chin dropped.
class SleepPose extends SkeletonModifier3D:
	## [bone, chin-down pitch, roll to his left], radians, about the model's own axes.
	const POSE := [["Chest", -0.1, 0.0], ["Neck", 0.08, 0.2], ["Head", 0.1, 0.32]]

	func _process_modification_with_delta(_delta: float) -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		for spec in POSE:
			var b := sk.find_bone(spec[0])
			if b < 0:
				continue
			var g := sk.get_bone_global_pose(b)
			var r := Basis(Vector3.FORWARD, spec[2]) * Basis(Vector3.RIGHT, spec[1])
			sk.set_bone_global_pose(b, Transform3D(r * g.basis, g.origin))


## Between beats (item 7): the tunnel's maintenance lamps go out one by one, coming toward her,
## then a few seconds of dark, and they are back as if nothing happened.
func _lamps_fit() -> bool:
	var p := player.global_position
	return p.y < LOW_Y + 1.0 and p.z < P1_Z0 + 0.4 and p.z > P1_Z1 - 0.4


func _lamps_out() -> void:
	var p := player.global_position
	var fwd := -player.cam.global_basis.z
	var side := 1 if fwd.x > 0.0 else 0
	if absf(fwd.x) < 0.35:
		side = 1 if p.x > 0.0 else 0
	var lamps: Array = tunnel_lamps[side]
	for k in range(lamps.size() - 1, -1, -1):
		var mesh: MeshInstance3D = lamps[k][0]
		var light: OmniLight3D = lamps[k][1]
		mesh.material_override = m.tube_dead
		light.visible = false
		Audio.play_at("lamp_off", mesh.global_position, 0.0, 0.05, 90.0)
		await wait(1.15)
	await wait(3.5)
	for l in lamps:
		(l[0] as MeshInstance3D).material_override = m.sodium
		(l[1] as OmniLight3D).visible = true
	Audio.play_at("tick_relay", (lamps[0][0] as MeshInstance3D).global_position, -8.0, 0.05, 90.0)


func _clock(h: int, mi: int) -> void:
	Game.set_clock(h, mi)


func _set_objectives(stage: int) -> void:
	var items := []
	match stage:
		0:
			items = [["Catch the last train home", false, false]]
		1:
			items = [["Catch the last train home", false, false], ["Board the train to Marlowe Park", false, false]]
		2:
			items = [["Get off at Marlowe Park", false, false]]
		3:
			items = [["RUN. Get out of the station", false, false]]
		4:
			items = [["Hide behind the newsstand", false, false]]
		5:
			items = [["Get out by the Marlowe Court exit", false, false]]
		6:
			items = [["Go home. 31 Marlowe Court", false, false]]
	Hud.set_objectives(items)


func _restore(cp: String) -> void:
	stalker.hide_now()
	Audio.stop_all_loops(0.3)
	Audio.set_exterior_cutoff(20000.0, 0.0)
	Audio.start_drones()
	match cp:
		"c3_start":
			_clock(23, 2)
			player.place(START, 0.0)
			_halden_ambience()
			set_board("1  Marlowe Park", "6 min", "Last train")
			_set_objectives(0)
		"c3_train":
			_clock(23, 9)
			_enter_ride()
			_set_objectives(2)
		"c3_marlowe":
			_clock(23, 21)
			_park_at_marlowe()
			player.place(RIDE + Vector3(-12.8, 0.05, -2.6), 180.0)
			_set_objectives(3)
		"c3_end":
			_clock(23, 26)
			_park_at_marlowe()
			player.place(RIDE + Vector3(M_GATE_EXIT_X, M_STREET_Y + 0.1, M_EXIT_Z - 9.0), 180.0)
	Game.clock_running = true
	Hud.black(false)
	gameplay = true


func _halden_ambience() -> void:
	Audio.loop("station", "station_amb", -10.0, 2.0)
	Audio.loop_at("esc", "escalator_hum", Vector3(ESC_A_X, -3.5, ESC_TOP_Z - 6.0), -6.0, 14.0)
	Audio.loop_at("buzz", "buzz_fluorescent", Vector3(0, 3.0, -6.0), -14.0, 10.0)
	Audio.set_intensity(0.15)


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	tick_world(delta)
	if _riding and not _braking:
		scroll(tun_speed * delta)
	# A station that has slid out behind the train is put away.
	for st in [stop_station, marlowe]:
		if st.visible and st.position.x < -110.0:
			st.visible = false
			place_tunnel()
	if _gaze_on and not _flickering and not _grabbing and tun_speed > 8.0:
		_flicker_t -= delta
		if _flicker_t <= 0.0:
			_flicker()
	if _chasing:
		_chase_step(delta)
	if _searching and player.holding_breath:
		_breath_held += delta


func _local(p: Vector3) -> Vector3:
	return p - RIDE


# ---------------------------------------------------------------- wave 1: Halden St

func _wave1() -> void:
	Hud.black(true)
	gameplay = false
	player.frozen = true
	Audio.cut(Audio.play("rain_roof", -11.0), 8.0, 3.0)
	await wait(0.6)
	await Hud.title_card("Chapter 3", "Last Train", 2.6)
	Hud.fade_in(2.0)
	player.frozen = false
	gameplay = true
	Hud.set_step("Tap through the ticket gates")
	director.between_beats = true
	await wait(1.5)
	whisper("Nobody here. Not even a guard.", 2.6)
	# The ticket hall: she has to tap through. The lanyard is waiting by the gates.
	while not _gate_tapped:
		await get_tree().physics_frame
	Hud.set_step("Take the escalator down")
	# Down the escalator. The board says six minutes.
	while player.global_position.y > LOW_Y + 0.5:
		await get_tree().physics_frame
	_set_objectives(0)
	Hud.set_step("Go to Platform 1")
	Audio.set_loop_volume("station", -8.0, 2.0)
	# Platform 1. Across the tracks, on Platform 2, a man faces the wall.
	while player.global_position.z > P1_Z0 - 0.6:
		await get_tree().physics_frame
	Hud.set_step("Wait for the train")
	# If the platform has been quiet long enough, the tunnel lamps may go first; then the man.
	director.try_moment()
	await director.finish_moment()
	director.between_beats = false
	await _man_on_platform_two()
	set_board("1  Marlowe Park", "2 min", "Last train")
	await wait(4.0)
	phone.receive("jess", "call me when you're home ok? love u", null, 1.0)
	phone.offer_reply("jess", "I will. Train's nearly here.")
	if not _p1_train:
		Hud.set_step("Reply to Jess")
		phone.reply_sent.connect(func(_id, _t):
			if not _p1_train:
				Hud.set_step("Wait for the train"), CONNECT_ONE_SHOT)
	await wait(7.0)
	set_board("1  Marlowe Park", "Due", "Last train")
	await _her_train()


func _notice_lanyard() -> void:
	await wait(0.9)
	if Game.has_evidence("lanyard"):
		return
	whisper("Is that... one of ours?", 2.2)
	await wait(2.4)
	Hud.hint("A Halvorsen & Pike lanyard. The photo's been torn out. Photograph it ({phone_camera}, then {phone_primary}).", 6.0)
	phone.photo_taken.connect(func(id):
		if id == "lanyard":
			whisper("Someone from the office. Or someone who took this from them.", 3.2), CONNECT_ONE_SHOT)


func _man_on_platform_two() -> void:
	stalker.show_at(MAN_SPOT, MAN_SPOT + Vector3(0, 0, -3.0), "Idle_FoldArms") # waiting, in no hurry
	stalker.set_hood(true)
	stalker.look_at_player = false
	stalker.footsteps = false
	var t := 0.0
	while t < 14.0 and not stalker.is_seen_by(player.cam, 45.0):
		t += step_dt()
		await get_tree().physics_frame
	await wait(1.2)
	whisper("Why is he facing the wall?", 2.4)
	Audio.set_intensity(0.35)
	await wait(5.0)
	# He turns his head. Only his head.
	stalker.look_at_player = true
	Audio.play("low_hit", -16.0, 0.0, "Stinger")
	await wait(3.0)
	# Wind from the tunnel: a train on Platform 2, between them.
	wind_dust.emitting = true
	Audio.cut(Audio.play_at("tunnel_wind", Vector3(30.0, LOW_Y + 2.0, T2_Z), 0.0, 0.0, 80.0), 9.0, 4.0)
	Audio.play_at("train_arrive", Vector3(20.0, LOW_Y + 1.0, T2_Z), 0.0, 0.0, 90.0)
	Hud.caption("wind from the tunnel; a train pulls in on Platform 2", 3.0)
	await wait(2.0)
	train_p2.visible = true
	train_p2.position = Vector3(140.0, LOW_Y, T2_Z)
	train_p2.run(140.0, 0.0, 8.0, true)
	await wait(5.5)
	stalker.hide_now() # the cars are between them now
	await wait(2.6)
	wind_dust.emitting = false
	await wait(4.0)
	Audio.play_at("door_chime", train_p2.global_position + Vector3(0, 2, 0), -8.0, 0.0, 60.0)
	Hud.caption("door chimes on Platform 2", 1.8)
	await wait(1.5)
	Audio.play_at("train_depart", Vector3(0, LOW_Y + 1.0, T2_Z), 0.0, 0.0, 90.0)
	await train_p2.run(0.0, -150.0, 9.0, false)
	train_p2.visible = false
	train_p2.position.x = AWAY
	await wait(0.8)
	Audio.stinger(-8.0)
	whisper("Where did he go?", 2.2)
	Audio.set_intensity(0.25)


func _her_train() -> void:
	wind_dust.emitting = true
	Audio.cut(Audio.play_at("tunnel_wind", Vector3(-30.0, LOW_Y + 2.0, T1_Z), 0.0, 0.0, 80.0), 9.0, 4.0)
	Audio.play_at("train_arrive", Vector3(-25.0, LOW_Y + 1.0, T1_Z), 2.0, 0.0, 90.0)
	Hud.caption("a train approaches on Platform 1", 2.6)
	await wait(2.0)
	train_p1.visible = true
	await train_p1.run(-140.0, 0.0, 8.0, true)
	wind_dust.emitting = false
	train_p1.open_doors(1.0)
	p1_edge.position.y = -10.0
	_set_objectives(1)
	_p1_train = true
	Hud.set_step("Board the train")
	Audio.play("pa_crackle", -10.0)
	Hud.subtitle("This is the last train to Marlowe Park and Ashby Lane.", 3.5, "PA")
	# Wait until she steps inside.
	while player.global_position.z > T1_Z + 0.9:
		await get_tree().physics_frame
	gameplay = false
	player.frozen = true
	await train_p1.close_doors(1.0)
	await Hud.fade_out(1.2)


# ---------------------------------------------------------------- wave 2: the ride

## Sit her in Car 3 of the ride set, already moving through the tunnel.
func _enter_ride() -> void:
	_clock(23, 9)
	Audio.stop_all_loops(0.5)
	Audio.start_drones()
	Audio.loop("ride", "train_ride", -5.0, 1.0)
	Audio.loop("tunwind", "tunnel_wind", -20.0, 2.0)
	Audio.set_intensity(0.2)
	stalker.hide_now()
	train_p1.visible = false
	_riding = true
	tun_speed = CRUISE
	stop_station.visible = false
	marlowe.visible = false
	place_tunnel()
	ride_train.set_lights(true)
	ride_train.set_display("Next stop: Cardew Rd")
	player.place(RIDE + SEAT, -40.0, -4.0)
	player.move_locked = true
	player.eye_override = 1.2
	Hud.black(false)
	Hud.fade_in(1.5)
	player.frozen = false
	gameplay = true


func _wave2() -> void:
	_set_objectives(2)
	Hud.set_step("Ride to Marlowe Park")
	_gaze_on = false
	_row = 0
	_flicker_gap = Vector2(16.0, 24.0)
	await wait(5.0)
	phone.receive("unknown", "You always sit in the last car.", null, 0.0)
	await wait(1.0)
	_place_him(0)
	_gaze_on = true
	_flicker_t = 14.0
	var t := 0.0
	while t < 16.0 and not stalker.is_seen_by(player.cam, 30.0):
		t += step_dt()
		await get_tree().physics_frame
	if stalker.is_seen_by(player.cam, 30.0):
		Audio.play("low_hit", -12.0, 0.0, "Stinger")
		await wait(0.8)
		whisper("He's on the train.", 2.2)
		await wait(2.4)
		whisper("Don't look away from him. Don't.", 2.6)
	Hud.set_step("Watch the connecting door")
	await wait(12.0)
	await _call_at("Cardew Rd", 0.7)
	_flicker_gap = Vector2(13.0, 20.0)
	ride_train.set_display("Next stop: Wick Lane")
	await wait(7.0)
	await _jess_call()
	await wait(16.0)
	await _call_at("Wick Lane", 0.85)
	_flicker_gap = Vector2(10.0, 16.0)
	ride_train.set_display("Next stop: Marlowe Park")
	await wait(8.0)
	phone.receive("unknown", "Almost home.", null, 0.0)
	await wait(14.0)
	Audio.play("pa_crackle", -10.0)
	Hud.subtitle("The next station is Marlowe Park.", 3.0, "PA")
	await wait(8.0)
	await _arrive_marlowe()


## He stands in the aisle of Car 2 at a row, facing her through the glass.
func _place_him(row: int) -> void:
	_row = row
	_seated_him = false
	var p := RIDE + Vector3(ROWS[row], 0.0, 0.0)
	stalker.show_at(p, RIDE + SEAT, "Idle")
	stalker.set_hood(true)
	stalker.phone_out(true, true)
	stalker.footsteps = false
	stalker.look_at_player = true


func _watching() -> bool:
	if phone.raised:
		return false
	var cam: Camera3D = player.cam
	var to := (RIDE + WATCH) - cam.global_position
	var fwd := -cam.global_transform.basis.z
	return rad_to_deg(fwd.angle_to(to)) < 14.0


## The lights die for a second. If she wasn't watching him, he is closer when they come back.
func _flicker() -> void:
	_flickering = true
	var watched := _watching()
	Audio.play("flicker_pop", -4.0)
	Hud.caption("the lights pop and go out", 1.6)
	ride_train.set_lights(false)
	if not Game.settings.photosensitive: # in photosensitivity mode the lights just go out once
		await wait(0.07)
		ride_train.set_lights(true)
		await wait(0.09)
		ride_train.set_lights(false)
	Audio.set_loop_volume("ride", -2.0, 0.2)
	await wait(1.1)
	if not is_inside_tree():
		return
	if not watched:
		if _row >= ROWS.size() - 1:
			_flickering = false
			_door_grab()
			return
		_place_him(_row + 1)
		Audio.play("low_hit", -14.0, 0.0, "Stinger")
		if _row == 1:
			Hud.hint("He only moves when you aren't watching him.", 5.0)
		if _row == ROWS.size() - 1:
			Audio.set_intensity(0.8)
		else:
			Audio.set_intensity(0.25 + _row * 0.15)
	ride_train.set_lights(true)
	Audio.play("lights_on", -16.0)
	Audio.set_loop_volume("ride", -5.0, 0.6)
	_flicker_t = randf_range(_flicker_gap.x, _flicker_gap.y)
	_flickering = false


## At the glass, unwatched: the doors open in the dark, and he comes for her.
func _door_grab() -> void:
	_grabbing = true
	ride_train.slide_end_door("1:rear", true, 0.3)
	ride_train.slide_end_door("2:front", true, 0.3)
	Audio.play_at("door_slide", RIDE + Vector3(-8.4, 1.2, 0), 2.0)
	Hud.caption("the connecting door slides open behind you", 2.2)
	# A little off the aisle's centre line: walking straight at her from there he clears the pole in
	# the middle of Car 3's doorway (he used to catch on it on the way).
	stalker.show_at(RIDE + Vector3(-10.2, 0.0, 0.4), player.global_position, "Walk_Formal")
	stalker.look_at_player = true
	stalker.footsteps = true
	await wait(0.4)
	ride_train.set_lights(true)
	Audio.set_loop_volume("ride", -5.0, 0.4)
	Audio.stinger(0.0)
	player.shake(0.5)
	stalker.approach(player, 2.6)


func _call_at(station_name: String, flicker_scale: float) -> void:
	_gaze_on = false
	set_stop_name(station_name)
	await _arrive(stop_station, 100.0)
	ride_train.set_display("This is " + station_name)
	Audio.play("pa_crackle", -10.0)
	Hud.subtitle("This is %s." % station_name.replace(" Rd", " Road"), 2.5, "PA")
	ride_train.open_doors(-1.0)
	await wait(6.5)
	if not is_inside_tree():
		return
	await ride_train.close_doors(-1.0)
	await _depart()
	_gaze_on = not _grabbing
	_flicker_t = randf_range(_flicker_gap.x, _flicker_gap.y) * flicker_scale


## Brake into a station `dist` metres ahead (it slides in from +X and stops centred on the train).
func _arrive(st: Node3D, dist: float) -> void:
	var v0: float = maxf(tun_speed, 4.0)
	st.position.x = dist
	st.visible = true
	place_tunnel()
	_braking = true
	Audio.play("train_arrive", -6.0, 0.0)
	var total := 2.0 * dist / v0
	var t := 0.0
	var last := 0.0
	while t < total:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		t = minf(t + step_dt(false), total)
		var u := t / total
		var d := dist * (1.0 - (1.0 - u) * (1.0 - u))
		scroll(d - last)
		last = d
		tun_speed = v0 * (1.0 - u)
	tun_speed = 0.0
	_braking = false
	Audio.set_loop_volume("ride", -14.0, 1.0)


func _depart() -> void:
	Audio.play("train_depart", -6.0, 0.0)
	Audio.set_loop_volume("ride", -5.0, 3.0)
	var dist := 50.0
	var total := 2.0 * dist / CRUISE
	var t := 0.0
	var last := 0.0
	_braking = true
	while t < total:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		t = minf(t + step_dt(false), total)
		var u := t / total
		var d := dist * u * u
		scroll(d - last)
		last = d
		tun_speed = CRUISE * u
	tun_speed = CRUISE
	_braking = false


## Jess rings in the tunnel. Answering means raising the phone: eyes off him.
func _jess_call() -> void:
	_in_call = true
	Audio.loop("ring", "ringtone", -6.0, 0.05, "Phone")
	Hud.notify("Jess", "Incoming call")
	Hud.hint("{Phone}: answer the call", 5.0)
	Hud.set_step("Answer Jess")
	var t := 0.0
	while not phone.raised and t < 15.0:
		t += step_dt()
		await get_tree().physics_frame
	Audio.stop_loop("ring", 0.05)
	if not phone.raised:
		_in_call = false
		Game.flags["jess_call_missed"] = true
		phone.receive("jess", "pick up!! where are you", null, 0.0)
		Hud.set_step("Watch the connecting door")
		return
	Audio.play("switch_01", -14.0, 0.0, "Phone")
	Hud.set_step("Talk to Jess")
	var lines := [
		["Jess", "Hey! You on the train yet? Nora? Hello?", 3.0],
		["Nora", "Jess, there's a man. He's been following me since the office. He's on the train.", 4.2],
		["Jess", "What? Okay— okay. Get off somewhere busy. Call the police—", 3.4],
		["Jess", "Nora? You're breaking up. Nora?", 2.6],
	]
	for l in lines:
		if not is_inside_tree() or _grabbing:
			break
		Hud.subtitle(l[1], l[2], l[0])
		await wait(l[2] + 0.3)
	Audio.play("switch_02", -14.0, 0.0, "Phone")
	Hud.subtitle("[call dropped]", 1.6)
	_in_call = false
	Hud.set_step("Watch the connecting door")


func _arrive_marlowe() -> void:
	_clock(23, 21)
	_gaze_on = false
	await _arrive(marlowe, 110.0)
	if not is_inside_tree():
		return
	marlowe_mood()
	_bake_marlowe()
	ride_train.set_display("This is Marlowe Park")
	Audio.play("pa_crackle", -10.0)
	Hud.subtitle("This is Marlowe Park.", 2.5, "PA")
	ride_train.open_doors(-1.0)
	Audio.loop("mstation", "station_amb", -16.0, 2.0)
	await wait(1.0)
	Hud.hint("Press {interact} to stand up", 6.0)
	Hud.set_step("Stand up")
	while not Input.is_action_pressed("interact") or get_tree().paused:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	player.move_locked = false
	player.eye_override = -1.0
	_riding = false
	# He stands too.
	if _seated_him:
		_place_him(_row)
	stalker.look_at_player = true
	Audio.play("low_hit", -10.0, 0.0, "Stinger")


func _park_at_marlowe() -> void:
	_riding = false
	tun_speed = 0.0
	stop_station.visible = false
	marlowe.position.x = 0.0
	marlowe.visible = true
	place_tunnel()
	marlowe_mood()
	ride_train.open_doors(-1.0, false)
	for b in m_edge:
		b.position.y = -10.0 # the train stands at the edge: her way out is through its doors
	ride_train.set_display("This is Marlowe Park")
	Audio.loop("ride", "train_ride", -16.0, 1.0)
	Audio.loop("mstation", "station_amb", -16.0, 1.0)
	_bake_marlowe()


func _bake_marlowe() -> void:
	if _baking or _nav_ready:
		return
	_baking = true
	await bake_ride_nav(AABB(Vector3(-40.0, -2.0, -60.0), Vector3(66.0, 22.0, 62.0)))
	# Let the navigation map take the new mesh before asking it where the floor is.
	var map := get_world_3d().navigation_map
	var it := NavigationServer3D.map_get_iteration_id(map)
	for i in 30:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
		if NavigationServer3D.map_get_iteration_id(map) != it:
			break
	_link_train_doors()
	_nav_ready = true
	_baking = false


## The 10 cm gap between the train's floor and the platform edge splits the navigation mesh in two:
## the cars are an island. Link them to the platform through every open door, so in the chase he
## can follow her back on board instead of pressing against the side of the car by the door.
## (The links go when the train leaves.)
func _link_train_doors() -> void:
	var map := get_world_3d().navigation_map
	for c in ride_train.cars:
		for d in Train.DOOR_X:
			var x: float = (c as Node3D).global_position.x + float(d)
			# The nearest mesh points either side of the gap (the car's floor ends at z -1.35, the
			# platform starts just past -1.4; the mesh stops an agent radius short of both edges).
			var inside := NavigationServer3D.map_get_closest_point(map, Vector3(x, RIDE.y, RIDE.z - 1.2))
			var out := NavigationServer3D.map_get_closest_point(map, Vector3(x, RIDE.y, RIDE.z - 1.6))
			if absf(inside.x - x) > 0.3 or absf(out.x - x) > 0.3 or inside.z < RIDE.z - 1.4 or out.z > RIDE.z - 1.4 \
					or absf(inside.y - out.y) > 0.3 or inside.distance_to(out) > 1.4:
				continue # no platform (or no car floor) at this door
			var link := NavigationLink3D.new()
			link.bidirectional = true
			link.start_position = inside
			link.end_position = out
			add_child(link)
			_door_links.append(link)


# ---------------------------------------------------------------- wave 3: Marlowe Park

func _wave3() -> void:
	_set_objectives(3)
	# He is in Car 2. As soon as she is off, he follows her out.
	if not stalker.visible:
		_place_him(2)
	if _local(player.global_position).z > -1.7:
		Hud.set_step("Get off the train")
	while _local(player.global_position).z > -1.7:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	Hud.set_step("Head for the exit gates")
	while not _nav_ready:
		await get_tree().physics_frame
	var door_x := -4.0 if stalker.global_position.x - RIDE.x < 0.0 else 4.0
	stalker.footsteps = true
	# Beside the pole in the middle of the doorway (0.5 m off it, so he doesn't catch on it), then out.
	stalker.walk_to(RIDE + Vector3(door_x, 0.0, -0.5), 2.4, false)
	await _until_reached(4.0)
	stalker.walk_to(RIDE + Vector3(door_x, 0.0, -2.4), 2.4, false)
	await _until_reached(2.0)
	if not is_inside_tree():
		return
	Audio.stinger(-2.0)
	player.shake(0.3)
	_start_chase()
	m_jam.enabled = true
	for u in m_gate_uses:
		u.enabled = true
	Hud.set_step(_chase_step_text())
	while not _search_done:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	await _get_out()


func _until_reached(timeout: float) -> void:
	var t := 0.0
	while stalker.mode == Stalker.Mode.WALK and t < timeout:
		t += step_dt()
		await get_tree().physics_frame


## The step during the chase at Marlowe Park, by how far she has got.
func _chase_step_text() -> String:
	if not _she_vaulted:
		return "Run! Climb over the jammed gate"
	if not _tripped:
		return "Run up the escalator"
	return "Hide behind the newsstand"


func _start_chase() -> void:
	_chasing = true
	player.adrenaline = true
	Audio.loop("chase", "chase_pulse", -6.0, 0.2, "Music")
	Audio.set_intensity(1.0)
	stalker.chase_speed_scale = 0.92 if Game.catches_here >= 3 and Game.settings.chase_assist else 1.0
	stalker.chase(player, 6.5)
	stalker.begin_chase_moments()


func _chase_step(_delta: float) -> void:
	var p := _local(player.global_position)
	var s := _local(stalker.global_position)
	# The train leaves once she is through the gates.
	if not _train_gone and p.z < M_GATE_Z - 1.0:
		_train_gone = true
		_send_train_away()
	# The dead escalator is steep: both of them slow down on it.
	var on_esc := func(q: Vector3) -> bool:
		return absf(q.x - M_ESC_X) < 0.7 and q.z < M_ESC_LO_Z + 0.3 and q.z > M_ESC_LO_Z - M_ESC_RUN - 0.3
	player.speed_scale = 0.75 if on_esc.call(p) else 1.0
	if stalker.mode == Stalker.Mode.CHASE:
		stalker.chase_speed_scale = (0.75 if on_esc.call(s) else 1.0) * (0.92 if Game.catches_here >= 3 and Game.settings.chase_assist else 1.0)
	# He goes over the jammed gate after her.
	if not _vaulted and _she_vaulted and s.z > M_GATE_Z and stalker.mode == Stalker.Mode.CHASE:
		var jam := Vector3(M_JAM_X, 0.0, M_GATE_Z + 0.9)
		if Vector2(s.x - jam.x, s.z - jam.z).length() < 1.6 or (s.z < M_GATE_Z + 3.5 and p.z < M_GATE_Z):
			_vaulted = true
			_vault_stalker()
	# Near the top he misses a dead step and goes down hard.
	if not _tripped and stalker.mode == Stalker.Mode.CHASE and on_esc.call(s) and s.z < M_ESC_LO_Z - M_ESC_RUN + 3.0:
		_tripped = true
		stalker.stun(2.6)
		stalker.play("Hit_Knockback", 0.1)
		Audio.play_at("metal_hit_02", stalker.global_position + Vector3(0, 0.5, 0), 2.0)
		Hud.caption("he trips and falls on the escalator", 2.0)
		Audio.play_at("hit_02", stalker.global_position + Vector3(0, 0.5, 0), -4.0)
		await wait(0.6)
		if _chasing:
			_set_objectives(4)
			m_hide.enabled = true
			Hud.set_step(_chase_step_text())
			Hud.hint("Hide! Behind the newsstand.", 3.0)


func _send_train_away() -> void:
	for link in _door_links:
		link.enabled = false
	await ride_train.close_doors(-1.0)
	for b in m_edge:
		b.position.y = 1.25 # the train is going: no stepping off the edge after it
	Audio.play("train_depart", -12.0)
	Audio.stop_loop("ride", 6.0)
	ride_train.run(0.0, -260.0, 16.0, false)


func _vault_player() -> void:
	if _she_vaulted:
		return
	_she_vaulted = true
	m_jam.enabled = false
	player.frozen = true
	var a := player.global_position
	var land := RIDE + Vector3(M_JAM_X, 0.05, M_GATE_Z - 0.9)
	var top := (a + land) * 0.5 + Vector3(0, 1.1, 0)
	Audio.play_at("metal_09", RIDE + Vector3(M_JAM_X, 1.0, M_GATE_Z), -2.0)
	var tw := create_tween()
	tw.tween_property(player, "global_position", top, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(player, "global_position", land, 0.3).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished
	player.shake(0.25)
	player.frozen = false
	Hud.hint("Up the escalator!", 2.5)
	if _chasing:
		Hud.set_step(_chase_step_text())


func _vault_stalker() -> void:
	stalker.set_physics_process(false)
	stalker.play("Jump", 0.1)
	var a := stalker.global_position
	var land := RIDE + Vector3(M_JAM_X, 0.0, M_GATE_Z - 1.0)
	stalker.face(land)
	Audio.play_at("metal_slam_01", RIDE + Vector3(M_JAM_X, 1.0, M_GATE_Z), 0.0)
	Hud.caption("he vaults the gates", 1.8)
	var tw := create_tween()
	tw.tween_property(stalker, "global_position", Vector3(land.x, a.y + 1.2, M_GATE_Z + RIDE.z), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(stalker, "global_position", land, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished
	stalker.play("Jump_Land", 0.05)
	stalker.set_physics_process(true)
	await wait(0.25)
	if _chasing and not _hidden_here:
		stalker.chase(player, 6.5)


## Behind the newsstand: crouched in the dark among the bundles.
func _hide() -> void:
	if _hidden_here:
		return
	_hidden_here = true
	m_hide.enabled = false
	player.frozen = true
	var spot := RIDE + M_HIDE + Vector3(0, 0.05, 0)
	var tw := create_tween()
	# Round the newsstand's corner rather than through it (a straight line from its side cut the
	# corner, and her view went inside the stand).
	var lp := _local(player.global_position)
	if lp.z > M_KIOSK.z - 1.7:
		var side := 1.0 if lp.x > M_KIOSK.x else -1.0
		var corner := RIDE + Vector3(M_KIOSK.x + side * 1.95, M_TOP_Y, M_KIOSK.z - 1.95) + Vector3(0, 0.05, 0)
		tw.tween_property(player, "global_position", corner, 0.25)
		tw.tween_property(player, "global_position", spot, 0.3)
	else:
		tw.tween_property(player, "global_position", spot, 0.4)
	await tw.finished
	player.place(spot, -150.0, -4.0)
	player._set_crouch(true)
	player.hidden = true
	player.frozen = false
	player.move_locked = true
	_set_objectives(4)
	Hud.set_step("Stay hidden")
	Hud.hint("Stay still. Hold {hold_breath} to hold your breath.", 5.0)
	var d := stalker.global_position.distance_to(player.global_position)
	if d < 3.5 and stalker.stunned <= 0.0:
		# He saw her go in.
		_chasing = false
		_grab_hidden()
		return
	_chasing = false
	stalker.end_chase_moments()
	Audio.stop_loop("chase", 3.0)
	Audio.set_intensity(0.6)
	player.adrenaline = false
	_search()


## He looks for her: round the newsstand, then he stops. Listens. If she breathes, he finds her.
func _search() -> void:
	while stalker.stunned > 0.0:
		await get_tree().physics_frame
	var pts := [Vector3(-20.6, M_TOP_Y, -41.8), Vector3(-18.0, M_TOP_Y, -39.0), Vector3(-14.4, M_TOP_Y, -41.6)]
	for q in pts:
		stalker.walk_to(RIDE + q, 1.3, true)
		stalker.look_at_player = false
		await _until_reached(9.0)
		if not is_inside_tree() or _found:
			return
		stalker.stop()
		await wait(1.0)
	# The listen. Her breath is the only sound left.
	stalker.face(RIDE + M_HIDE)
	stalker.look_point = RIDE + M_HIDE + Vector3(0, 0.8, 0)
	Audio.duck_all(-10.0, 1.5)
	_breath_held = 0.0
	_searching = true
	Hud.set_step("Hold your breath")
	Hud.hint("Hold {hold_breath}.", 2.0)
	await wait(5.0)
	_searching = false
	Audio.unduck_all(1.5)
	stalker.look_point = null
	if not is_inside_tree():
		return
	if _breath_held < 3.2:
		_found = true
		Audio.stinger(0.0)
		_grab_hidden()
		return
	# He gives up, and goes east, into the dark.
	Hud.set_step("Stay hidden until he leaves")
	stalker.walk_to(RIDE + Vector3(-11.0, M_TOP_Y, -44.0), 1.2, true)
	await _until_reached(8.0)
	stalker.walk_to(RIDE + Vector3(-3.0, M_TOP_Y, -44.0), 1.2, true)
	await _until_reached(10.0)
	stalker.hide_now()
	Audio.play_at("metal_slam_01", RIDE + Vector3(0.0, M_TOP_Y + 1.0, -44.0), -6.0, 0.05, 40.0)
	Hud.caption("a door slams somewhere ahead", 2.2)
	await wait(2.5)
	player.hidden = false
	player.move_locked = false
	_search_done = true


## He comes round the bundles for her (on the navmesh: a straight line would snag on them).
func _grab_hidden() -> void:
	stalker.look_at_player = true
	stalker.footsteps = true
	stalker.walk_to(RIDE + M_HIDE + Vector3(0.3, 0.0, -0.9), 2.4, true)
	await _until_reached(8.0)
	if not is_inside_tree() or not _hidden_here:
		return
	stalker.stop()
	stalker.face(player.global_position)
	_on_caught()


func _get_out() -> void:
	Audio.set_intensity(0.3)
	whisper("He's gone. Go. Go now.", 2.0)
	_set_objectives(5)
	m_squeeze.enabled = true
	Hud.set_step("Squeeze through the gate to the Marlowe Court exit")
	while m_squeeze.enabled:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	Hud.set_step("Go up the stairs to the street")
	# Up the stairs into the rain.
	while _local(player.global_position).y < M_STREET_Y - 0.6:
		await get_tree().physics_frame
		if not is_inside_tree():
			return
	m_rain.emitting = true
	Audio.loop("rain", "rain_loop", -9.0, 2.0)
	Audio.stop_loop("mstation", 3.0)
	_set_objectives(6)
	Hud.set_step("Go home to Marlowe Court")
	await wait(3.0)
	if not Game.flags.has("reply_c3"):
		Game.flags["reply_c3"] = false # she never answered "call me when you're home"
	phone.receive("unknown", "Welcome home.", null, 0.0)
	await wait(3.5)
	# Her window, the one she left dark this morning, lights up.
	var w: MeshInstance3D = m_flats[2 * 8 + 3]
	w.material_override = B.emissive(Color(1.0, 0.72, 0.42), 1.8)
	Audio.play("switch_01", -18.0)
	await wait(1.6)
	Audio.stinger(-4.0)
	whisper("That's my apartment.", 2.0)
	await wait(2.2)
	whisper("I left the light off.", 2.6)
	await wait(3.0)
	_ended = true


func _squeeze() -> void:
	m_squeeze.enabled = false
	var b := marlowe.find_child("SqueezeBlock", true, false)
	if b:
		(b as Node3D).position.y = -20.0
	Audio.play_at("chain_rattle", RIDE + Vector3(M_GATE_EXIT_X + 1.1, M_TOP_Y + 1.0, M_EXIT_Z), -1.0)
	Hud.caption("the gate's chain rattles", 1.8)
	Hud.hint("Through the gap.", 2.0)


func _on_caught() -> void:
	if _ended:
		return
	if _grabbing:
		# On the train.
		_ride_catches += 1
		if _ride_catches >= 2:
			_grabbing = false
			await caught()
			return
		await _struggle_free()
		# The lights go. When they come back he is sitting in Car 2, watching her.
		ride_train.set_lights(false)
		Audio.play("flicker_pop", -4.0)
		Hud.caption("the lights pop and go out", 1.6)
		await wait(1.6)
		ride_train.slide_end_door("1:rear", false, 0.1)
		ride_train.slide_end_door("2:front", false, 0.1)
		stalker.show_at(RIDE + Vector3(3.0, 0.0, -0.85), RIDE + Vector3(3.0, 0.0, 1.0), "Sitting_Idle")
		stalker.look_at_player = true
		stalker.footsteps = false
		_row = 1
		_seated_him = true
		ride_train.set_lights(true)
		Audio.stinger(-6.0)
		_grabbing = false
		_flicker_t = randf_range(_flicker_gap.x, _flicker_gap.y)
		return
	# At Marlowe Park.
	_chase_catches += 1
	if _chase_catches >= 2:
		_chasing = false
		await caught()
		return
	if _hidden_here:
		player.hidden = false
		player.move_locked = false
		player._set_crouch(false)
		_hidden_here = false
	await _struggle_free()
	stalker.stun(2.0)
	stalker.shove(player.global_position, 1.2)
	await wait(2.0)
	if is_inside_tree() and not _search_done:
		_found = false
		m_hide.enabled = true
		_chasing = true
		player.adrenaline = true
		Audio.loop("chase", "chase_pulse", -6.0, 0.2, "Music")
		stalker.chase(player, 7.5)
		stalker.chase_moments = true
		Hud.set_step(_chase_step_text())


func _struggle_free() -> void:
	stalker.stop()
	stalker.play("Push", 0.1)
	Hud.flash(Color(0.3, 0, 0), 0.5, 0.6)
	Audio.play("hit_02", 0.0)
	player.look_toward(stalker.global_position + Vector3(0, 1.6, 0), 0.2)
	await player.struggle()
	player.set_hurt(15.0)


func _end_card() -> void:
	Hud.set_step("")
	gameplay = false
	player.frozen = true
	Game.clock_running = false
	Audio.stop_all_loops(2.5)
	await Hud.fade_out(2.0)
	Hud.set_gameplay_hud(false)
	stalker.hide_now()
	await Hud.title_card("End of Chapter 3", "Evidence collected: %d of %d" % [Game.evidence.size(), Game.EVIDENCE_TOTAL], 3.0)
	Audio.stop_all_loops(1.5)
	# On to Chapter 4: her building, across the road.
	Game.chapter = "home"
	Game.reach_checkpoint("c4_start")
	Game.go_to(Game.chapter_scene("home"), 1.0)


func perf_fades() -> Vector2:
	return Vector2(36.0, 18.0)
