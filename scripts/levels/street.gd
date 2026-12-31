extends StreetBuild
## Chapter 2, "The Walk" (DESIGN §7.2). Four blocks to Halden St station in the rain.
## Wave 1: footsteps that stop when she stops, the front camera, a reflection, the bus-shelter screen.
## Wave 2: the alley or the main road; Halden Mart 24, Mrs. Okafor, the man across the street, the
## spoofed text. Wave 3: the loading bay ambush and the first chase, down into the station.

const ORDER := ["c2_start", "c2_choice", "c2_bay", "c2_end"]
const CLERK := "Clerk"
const STEP_WALK := "Walk to Halden St station"
const STEP_BACK := "Go out the back, through the stockroom"

var phone: Phone
var route := "" # "alley" or "main"
var _echo_on := false
var _echo_stop_sent := true
var _last_step_t := 0.0
var _used_front_cam := false
var _in_store := false
var _chasing := false
var _chase_catches := 0
var _climbing := false
var _planks_down := false
var _stunned_by_planks := false
var _shutter_down := false
var _ended := false
var _station_done := false
var _muffled := false
var _front_approach := false
var _car_timer := 6.0
var _cars_on := true
var _blink_t := 0.0
var _fire: OmniLight3D
var _blinkers: Array = []
var _umbrella: Npc
var _peds: Array = []
var _car_pool: Array = []
var _bus: Vehicle
# The false alarm at the bus stop (SCARE-PASS item 5): a stranger, back turned, who looks round.
var _stop_man: Npc
var _stop_look: LookAtModifier3D
var _stop_target: Node3D
var _stop_body: StaticBody3D
var _stop_yaw0 := 0.0
var _stop_turned := false
# For the on-screen step (Hud.set_step).
var _replied_jess := false
var _gate_tried := false
var _gap_tried := false


func _start() -> void:
	phone = player.phone
	Game.chapter = "street"
	if Game.checkpoint == "" or not ORDER.has(Game.checkpoint):
		Game.checkpoint = "c2_start"
	director.set_mode(Director.Mode.SCRIPTED)
	_ambience()
	_threads()
	_people_and_traffic()
	_wire()
	for n in geo.find_children("*", "MeshInstance3D", true, false):
		if n.has_meta("blink"):
			_blinkers.append(n)
	for n in geo.find_children("*", "OmniLight3D", true, false):
		if n.has_meta("flicker"):
			_fire = n
	player.stepped.connect(_on_player_step)
	stalker.caught_player.connect(_on_caught)
	_moments()
	var cp := Game.checkpoint
	if Game.flags.get("dev_no_story", false): # screenshot tool: build the street, run no beats
		_restore("c2_choice")
		return
	_restore(cp)
	if cp == "c2_end":
		await _end_card()
		return
	# After each beat: if the level was left meanwhile (restart from checkpoint, quit), stop here.
	# A beat still running in a level that has just been taken out of the tree can end early, and
	# without these checks the chapter carried on to its next checkpoint and the end card.
	if cp == "c2_start":
		await _wave1()
		if not is_inside_tree():
			return
		checkpoint("c2_choice")
	if ORDER.find(Game.checkpoint) <= ORDER.find("c2_choice"):
		await _wave2()
		if not is_inside_tree():
			return
		checkpoint("c2_bay")
	await _wave3()
	if not is_inside_tree():
		return
	checkpoint("c2_end")
	await _end_card()


# ---------------------------------------------------------------- setup

func _ambience() -> void:
	Audio.stop_all_loops(0.3)
	Audio.set_exterior_cutoff(20000.0, 0.0)
	_muffled = false
	Audio.loop("rain", "rain_loop", -9.0, 2.0, "Exterior")
	Audio.loop("rain2", "rain_loop_2", -15.0, 2.0, "Exterior")
	Audio.loop("city", "city_amb", -12.0, 3.0, "Exterior")
	Audio.loop("traffic", "traffic_far", -24.0, 3.0, "Exterior")
	if not has_node("AmbientEvents"):
		AmbientEvents.attach(self, true)
	Audio.start_drones()
	Audio.set_intensity(0.1)


func _threads() -> void:
	phone_history(Game.checkpoint)
	phone.reply_sent.connect(func(id: String, _t: String):
		if id == "jess" and not Game.flags.has("reply_c2"):
			Game.flags["reply_c2"] = Game.clock_text())
	phone.open_thread("jess")
	var f := FileAccess.open("user://photo_nora.png", FileAccess.READ)
	if f:
		f.close()
		var img := Image.load_from_file("user://photo_nora.png")
		if img:
			photo_tex = ImageTexture.create_from_image(img)
	if photo_tex == null:
		photo_tex = _fallback_photo()


## If the office photo was never saved (a dev start), a grainy dark frame stands in for it.
func _fallback_photo() -> Texture2D:
	var img := Image.create(360, 480, false, Image.FORMAT_RGB8)
	var r := RandomNumberGenerator.new()
	for y in 480:
		for x in 360:
			var v := 0.08 + r.randf() * 0.06
			if Vector2(x - 180, y - 250).length() < 90:
				v = 0.02
			img.set_pixel(x, y, Color(v, v * 1.05, v * 1.1))
	return ImageTexture.create_from_image(img)


func _people_and_traffic() -> void:
	# The It Follows rule: other people out tonight, some in dark coats like his.
	var woman := Npc.make(self, Vector3(70, 0, 16.2), "woman_a", true)
	woman.walk([Vector3(70, 0, 16.2), Vector3(-28, 0, 16.2)], 1.15, false)
	_peds.append(woman)
	var coat_man := Npc.make(self, Vector3(40.5, 0, 15.2), "man_a")
	coat_man.face(Vector3(40.5, 0, 10))
	coat_man.play("Idle_TalkingPhone") # a dark coat on a call: someone else entirely
	coat_man.set_meta("waiting", true)
	_peds.append(coat_man)
	_umbrella = Npc.make(self, Vector3(-40, 0, 2.2), "man_c", true)
	_umbrella.visible = false
	_bus_stop_man()
	for i in 3:
		_car_pool.append(Vehicle.make(self, "car", [Color(0.18, 0.2, 0.24), Color(0.35, 0.05, 0.05), Color(0.6, 0.6, 0.62)][i]))
	_bus = Vehicle.make(self, "bus")


## A man in a dark coat at the bus stop, with his back to her, looking up the road for the bus.
## When she comes within about 6 m he looks round at her, and watches her go. It isn't him:
## no hood, grey in his hair, a different face. He never takes a step.
func _bus_stop_man() -> void:
	_stop_man = Npc.make(self, Vector3(SHELTER.x + 4.6, 0, SHELTER.z + 0.1), "man_d")
	_stop_man.name = "BusStopMan"
	_stop_yaw0 = deg_to_rad(80.0) # facing east, up the road, away from her
	_stop_man.rotation.y = _stop_yaw0
	_stop_man.play("Idle")
	for mi in _stop_man.model.find_children("*", "MeshInstance3D", true, false):
		var n := String(mi.name).to_lower()
		if n == "human_x" or n.contains("high-poly") or n.contains("teeth") or n.contains("eye") or n.contains("short"):
			continue
		for i in (mi as MeshInstance3D).mesh.get_surface_count():
			var mat := (mi as MeshInstance3D).get_surface_override_material(i) as StandardMaterial3D
			if mat:
				mat.albedo_color = Color(0.3, 0.3, 0.32)
				mat.roughness = 0.95
	_stop_target = Node3D.new()
	_stop_man.add_child(_stop_target)
	_stop_target.top_level = true
	_stop_look = LookAtModifier3D.new()
	_stop_look.bone_name = "Head"
	_stop_look.forward_axis = SkeletonModifier3D.BONE_AXIS_PLUS_Z
	_stop_look.primary_rotation_axis = Vector3.AXIS_Y
	_stop_look.use_angle_limitation = true
	_stop_look.primary_limit_angle = deg_to_rad(150)
	_stop_look.secondary_limit_angle = deg_to_rad(60)
	_stop_look.duration = 0.5
	_stop_look.influence = 0.0
	_stop_man.skeleton.add_child(_stop_look)
	_stop_look.target_node = _stop_look.get_path_to(_stop_target)
	# He's solid: she walks round him, not through him.
	_stop_body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CylinderShape3D.new()
	cap.radius = 0.28
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	_stop_body.add_child(cs)
	_stop_man.add_child(_stop_body)
	_peds.append(_stop_man)


func _bus_stop_watch(delta: float) -> void:
	if not is_instance_valid(_stop_man):
		return
	if not _stop_man.visible:
		_stop_body.collision_layer = 0 # gone (a later checkpoint): nothing to bump into
		return
	var p := player.global_position
	var d := Vector2(p.x - _stop_man.global_position.x, p.z - _stop_man.global_position.z).length()
	if not _stop_turned and d < 6.0:
		_stop_turned = true
	var watching := _stop_turned and d < 28.0
	if watching:
		_stop_target.global_position = player.cam.global_position
		# The head goes first; the shoulders follow, slowly, as she passes.
		var to := p - _stop_man.global_position
		var want := atan2(to.x, to.z)
		if _stop_look.influence > 0.8:
			_stop_man.rotation.y = rotate_toward(_stop_man.rotation.y, want, delta * deg_to_rad(28.0))
	else:
		_stop_man.rotation.y = rotate_toward(_stop_man.rotation.y, _stop_yaw0, delta * deg_to_rad(15.0))
	_stop_look.influence = move_toward(_stop_look.influence, 1.0 if watching else 0.0, delta * (1.4 if watching else 0.4))


# ---------------------------------------------------------------- between beats (item 7)

func _moments() -> void:
	director.add_moment("car_light", _car_light_fits, _car_light)


func _car_light_fits() -> bool:
	return not _near_parked_car().is_empty()


## A parked car's dome light comes on as she passes it, goes off, and blinks once more.
## Nobody gets out. Nobody is in it.
func _car_light() -> void:
	var car := _near_parked_car()
	if car.is_empty():
		return
	var pos: Vector3 = (car.node as Node3D).global_position + Vector3(0, 1.2, 0)
	await wait(0.3)
	Audio.play_at("switch_02", pos, -4.0, 0.1, 25.0)   # from inside the car: its body muffles it
	set_car_light(car, true)
	await wait(randf_range(1.8, 2.6))
	Audio.play_at("switch_02", pos, -8.0, 0.1, 25.0)
	set_car_light(car, false)
	await wait(1.1)
	set_car_light(car, true)
	await wait(0.35)
	set_car_light(car, false)


func _near_parked_car() -> Dictionary:
	if Vector2(player.velocity.x, player.velocity.z).length() < 0.8:
		return {}
	var px := player.global_position.x
	if px > SHELTER.x - 12.0 and px < SHELTER.x + 9.0:
		return {} # the shelter's advert and the man at the stop: one thing at a time
	if _in_store or _chasing:
		return {}
	for car in parked_cars:
		var c: Vector3 = (car.node as Node3D).global_position
		var p := player.global_position
		if not car.on and absf(p.x - c.x) < 6.0 and absf(p.z - c.z) < 14.0:
			return car
	return {}


func _wire() -> void:
	gate_chain.used.connect(func(_p):
		Audio.play_at("chain_rattle", Vector3(FENCE_X, 1.0, GATE_Z), 5.0)
		player.shake(0.2)
		Hud.subtitle("Chained!", 1.4, "Nora")
		Hud.hint("Find another way through the fence. Crouch ({crouch}) to fit through a gap.", 5.0)
		_gate_tried = true
		fence_gap.enabled = true)
	fence_gap.prompt = "Squeeze through"
	fence_gap.used.connect(func(_p):
		_gap_tried = true
		Hud.hint("Crouch ({crouch}), then go through.", 3.0))
	plank_use.used.connect(func(_p):
		_planks_down = true
		knock_planks()
		player.shake(0.3))
	stock_door.locked = true
	stock_door.locked_message = "\"Staff only, hon.\""


func _clock(h: int, mi: int) -> void:
	Game.set_clock(h, mi)


func _set_objectives(stage: int) -> void:
	# 0 walk, 1 at the choice, 2 in the store, 3 leave through the back, 4 run
	var items := []
	match stage:
		0:
			items = [["Walk to Halden St station", false, false]]
		1:
			items = [["Walk to Halden St station", false, false], ["Main road, or the alley shortcut?", false, false]]
		2:
			items = [["Walk to Halden St station", false, false], ["Wait in Halden Mart 24", false, false]]
		3:
			var leave := "Cross the loading bay" if route == "alley" else "Leave through the stockroom"
			items = [["Walk to Halden St station", false, false], [leave, false, false]]
		4:
			items = [["RUN. Get to the station", false, false]]
	Hud.set_objectives(items)


func _restore(cp: String) -> void:
	stalker.hide_now()
	set_passage_shutter(false)
	match cp:
		"c2_start":
			_clock(22, 38)
			player.place(START, -90.0)
			_set_objectives(0)
			Hud.set_step(STEP_WALK)
		"c2_choice":
			_clock(22, 44)
			player.place(Vector3(70.0, 0, 2.2), -90.0)
			_set_objectives(1)
			Hud.set_step("Take the main road or the alley")
			Game.flags["ad_seen"] = true
			for p in _peds:
				p.visible = false
		"c2_bay", "c2_end":
			_clock(22, 53)
			route = Game.flags.get("route", "main")
			for p in _peds:
				p.visible = false
			_cars_on = false
			if route == "alley":
				player.place(Vector3(101.5, 0, ALLEY_TURN_Z - 1.5), -90.0)
			else:
				player.place(BACK_DOOR + Vector3(0, 0, 4.2), 0.0)
				stock_door.locked = false
				stock_door.set_open_instant(true)
			_set_objectives(4 if cp == "c2_end" else 3)
			Hud.set_step("Cross the loading bay" if route == "alley" else "Go out the back door")
			if cp == "c2_end":
				player.place(Vector3(STEPS_BOTTOM_X - 1.5, -STEPS_DEPTH, (STEPS_Z0 + STEPS_Z1) * 0.5 - 1.0), 0.0)
				Hud.set_step("")
	Game.clock_running = true
	Hud.black(false)
	gameplay = true


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	var p := player.global_position
	# Rain stays around her; indoors it keeps falling on the street outside the window.
	var indoor := p.x > STORE_X0 and p.x < STORE_X1 and p.z < -0.3 and p.z > -18.0
	var station_under := p.y < -1.0
	var center = null
	# The rain box is 36 m square: park it where it can be seen but can't fall through the roof.
	if indoor:
		center = Vector3(128.0, 0, 19.5)
	elif station_under:
		center = Vector3(180.0, 0, 22.0)
	rain_follow(center)
	Hud.rain_lens(not indoor and not station_under and Audio.space_name == "outdoors")
	var muffle := indoor or station_under
	if muffle != _muffled:
		_muffled = muffle
		Audio.set_loop_volume("rain", -14.0 if muffle else -9.0, 0.6)
		Audio.set_loop_volume("rain2", -22.0 if muffle else -15.0, 0.6)
		Audio.set_exterior_cutoff(1200.0 if muffle else 20000.0, 0.6)
	# Road works blinkers and the fire barrel.
	_blink_t += delta
	var on := fmod(_blink_t, 1.0) < 0.5
	for b in _blinkers:
		(b as MeshInstance3D).visible = on
	if _fire:
		_fire.light_energy = 2.0 + sin(_blink_t * 13.0) * 0.3 + sin(_blink_t * 31.0) * 0.25
	_bus_stop_watch(delta)
	# The man waiting at the south kerb walks off when she gets close: just a man.
	for ped in _peds:
		if ped.has_meta("waiting") and p.x > 27.0:
			ped.remove_meta("waiting")
			ped.walk([ped.global_position, Vector3(30, 0, 15.6), Vector3(-30, 0, 15.6)], 1.3, false)
	# Echo footsteps: if she stops, they stop, half a beat late.
	if _echo_on and not _echo_stop_sent and Time.get_ticks_msec() / 1000.0 - _last_step_t > 0.45:
		_echo_stop_sent = true
		_echo_step(0.18)
	# Traffic: a car now and then (none once the chase is on).
	if _cars_on and not _chasing:
		_car_timer -= delta
		if _car_timer <= 0.0:
			_car_timer = randf_range(7.0, 16.0) if not _in_store else randf_range(5.0, 8.0)
			_send_car()
	if phone.raised and phone.app == "camera" and phone.facing == "front":
		_used_front_cam = true
	# Chase supervision: fence climbing and the planks.
	if _chasing:
		_chase_step()


func _send_car() -> void:
	for c in _car_pool:
		var v: Vehicle = c
		if not v.driving:
			if randf() < 0.55:
				v.drive_path([Vector3(-150, 0, 11.5), Vector3(330, 0, 11.5)], randf_range(10.0, 14.0), -ROAD_DROP)
			else:
				v.drive_path([Vector3(114, 0, -15.0), Vector3(114, 0, 6.5), Vector3(-150, 0, 6.5)], randf_range(8.0, 11.0), -ROAD_DROP)
			return


func _on_player_step(_surface: String, _speed: float) -> void:
	_last_step_t = Time.get_ticks_msec() / 1000.0
	if _echo_on:
		_echo_stop_sent = false
		_echo_step(0.27)


func _echo_step(delay: float) -> void:
	await wait(delay)
	if not _echo_on or not is_instance_valid(player):
		return
	var back := -player.cam.global_basis.z
	back.y = 0.0
	back = -back.normalized() * 13.0
	var pos := player.global_position + back
	pos.z = clamp(pos.z, 0.8, ROAD_N - 0.5)
	Audio.step("heavy", pos + Vector3(0, 0.1, 0), -11.0)


# ---------------------------------------------------------------- wave 1: footsteps

## The step reads "Answer Jess" while her reply waits; once it is sent (or she has walked on
## past the first stretch without sending it), back to the walk.
func _answer_jess_step() -> void:
	phone.reply_sent.connect(func(id: String, _text: String):
		if id == "jess":
			_replied_jess = true)
	Hud.set_step("Answer Jess")
	while is_inside_tree() and is_instance_valid(player) and not _replied_jess and player.global_position.x < 14.0:
		await get_tree().process_frame
	if is_inside_tree() and Game.checkpoint == "c2_start":
		Hud.set_step(STEP_WALK)


func _until(cond: Callable) -> void:
	while is_instance_valid(player) and not cond.call():
		await get_tree().physics_frame


## Wait until she has walked east past `x` (anywhere across the street's width).
func until_x(x: float) -> void:
	while is_instance_valid(player) and player.global_position.x < x:
		await get_tree().physics_frame


func _wave1() -> void:
	Hud.black(true)
	gameplay = false
	player.frozen = true
	Audio.play("door_01", -10.0)
	await wait(0.6)
	await Hud.title_card("Chapter 2", "The Walk", 2.6)
	Hud.fade_in(2.0)
	player.frozen = false
	gameplay = true
	director.between_beats = true
	await wait(3.0)
	phone.receive("jess", "home yet?? 🙃", null, 1.2)
	await wait(1.8)
	Hud.hint("{Phone} to raise your phone, {interact} to send the reply.", 5.0)
	phone.offer_reply("jess", "walking to the train now")
	_answer_jess_step() # runs on its own: "Answer Jess" until she replies or walks on
	_echo_on = false
	# 0:45: footsteps behind her, in step with hers.
	await until_x(1.0)
	_echo_on = true
	await wait(2.5)
	Hud.caption("footsteps behind you, in step with yours", 3.0)
	await until_x(9.0)
	whisper("...", 1.0)
	Hud.hint("Stop and listen.", 4.0)
	# 1:30: the front camera.
	await until_x(14.0)
	_umbrella.walk([Vector3(player.global_position.x - 26.0, 0, 2.4), Vector3(50.5, 0, 2.4), Vector3(53.0, 0, -4.5)], 1.5, false)
	Hud.hint("Look behind you without turning around: {phone_camera} for the phone camera, then {phone_flip} to flip to the front camera.", 9.0)
	var watch_t := 0.0
	while watch_t < 12.0 and not _used_front_cam and player.global_position.x < 22.0:
		watch_t += step_dt(false)
		await get_tree().process_frame
	if _used_front_cam:
		await wait(1.2)
		whisper("Just someone with an umbrella.", 2.5)
	# 2:30: the reflection in the bridal shop window.
	await until_x(BRIDAL_X0 - 1.0)
	whisper("Ivory and Lace. Jess would lose her mind over that dress.", 3.2)
	await _reflection()
	# 3:15: the bus shelter screen.
	await _ad_glitch()
	await until_x(SHELTER.x + 2.0)
	_echo_on = false
	_photo_from_behind() # runs on its own; the walk carries on


## He photographs her from across the road, right now, and sends it. The image is rendered
## from where he stands, so the player can turn and find the spot (the research's
## "photo from his real position" beat).
func _photo_from_behind() -> void:
	await until_x(SHELTER.x + 7.0)
	if not gameplay or _chasing or _in_store or route == "alley":
		return
	var p := player.global_position
	var from := Vector3(p.x - 13.0, 1.55, ROAD_S + 1.6)
	var tex: Texture2D = await NoraDouble.photo(self, from, p + Vector3(0, 1.1, 0), Vector3(p.x, p.y, p.z), PI * 0.5)
	if tex == null:
		tex = _fallback_photo()
	phone.receive("unknown", "", tex, 0.0)
	save_phone_image("behind", tex)
	await wait(2.2)
	phone.receive("unknown", "You walk faster when you're scared.", null, 1.6)
	await wait(2.5)
	whisper("That's... now. That's from behind me. Across the road.", 3.5)
	Game.flags["photo_from_behind"] = true


func _reflection() -> void:
	var shown := false
	var t := 0.0
	while player.global_position.x < BRIDAL_X1 + 3.0:
		var p := player.global_position
		var fwd := -player.cam.global_basis.z
		if p.x > BRIDAL_X0 - 1.0 and p.x < BRIDAL_X1 + 1.0 and p.z < 3.2 and fwd.z < -0.55:
			t += step_dt(false)
			if t > 0.5:
				shown = true
				break
		else:
			t = 0.0
		await get_tree().process_frame
	if not shown:
		return
	# He is across the street, behind her. She can only see him in the glass.
	var spot := Vector3(clamp(player.global_position.x + 0.6, BRIDAL_X0, BRIDAL_X1), 0, 16.6)
	stalker.show_at(spot, player.global_position, "Idle")
	stalker.look_at_player = true
	stalker.player = player
	stalker.footsteps = false
	_echo_on = false
	Audio.play("low_hit", -16.0, 0.0, "Stinger")
	Audio.set_intensity(0.45)
	# The bus is already coming; when it passes between them, he is gone.
	_bus.drive_path([Vector3(spot.x - 48.0, 0, 11.6), Vector3(330, 0, 11.6)], 13.0, -ROAD_DROP)
	var hidden := false
	var turned := false
	while not hidden:
		var fwd := -player.cam.global_basis.z
		if fwd.z > 0.3 and not turned:
			turned = true
			Audio.set_intensity(0.6)
		if _bus.position.x > spot.x + 0.8:
			stalker.hide_now()
			hidden = true
		await get_tree().process_frame
	stalker.footsteps = true
	await wait(1.6)
	whisper("There was someone—" if turned else "In the glass. There was someone right behind me.", 2.6)
	Audio.set_intensity(0.2)
	_echo_on = true


func _ad_glitch() -> void:
	# When the advert is in view and close: six frames of her own photo, then perfume again.
	while true:
		var p := player.global_position
		var to := shelter_screen.global_position - player.cam.global_position
		var fwd := -player.cam.global_basis.z
		if p.x > SHELTER.x - 11.0 and p.x < SHELTER.x - 3.0 and to.length() < 10.0 and fwd.dot(to.normalized()) > 0.85:
			break
		if p.x > SHELTER.x:
			return
		await get_tree().process_frame
	await wait(0.4)
	Audio.play_at("tick_relay", shelter_screen.global_position, 0.0)
	set_ad_image(photo_tex)
	for i in 6:
		await get_tree().process_frame
	set_ad_image(ad_tex)
	await wait(0.25)
	Audio.play_at("tick_relay", shelter_screen.global_position, -6.0)
	set_ad_image(photo_tex)
	for i in 3:
		await get_tree().process_frame
	set_ad_image(ad_tex)
	Audio.play("low_hit", -12.0, 0.0, "Stinger")
	Game.flags["ad_seen"] = true
	await wait(0.8)
	whisper("That was... me. At my desk.", 2.8)


# ---------------------------------------------------------------- wave 2: the choice and the store

func _wave2() -> void:
	_set_objectives(1)
	Hud.set_step("Take the main road or the alley")
	_echo_on = false
	director.between_beats = true
	# Which way? The alley mouth, or on past it.
	while route == "":
		var p := player.global_position
		if p.x > ALLEY_X0 and p.x < ALLEY_X1 and p.z < -2.0:
			route = "alley"
		elif p.x > ALLEY_X1 + 6.0:
			route = "main"
		await get_tree().physics_frame
	Game.flags["route"] = route
	Hud.set_step("Follow the alley" if route == "alley" else "Keep walking along the main road")
	if route == "alley":
		await _alley_route()
	else:
		await _store_route()


func _alley_route() -> void:
	_clock(22, 44)
	director.between_beats = false
	director.menace += 2.0
	_cars_on = false
	Audio.set_loop_volume("city", -22.0, 2.0)
	if not phone.flashlight_on:
		Hud.hint("{Flashlight}: flashlight", 4.0)
	Audio.set_intensity(0.35)
	# A bin lid falls.
	await _until(func(): return player.global_position.z < -9.0)
	var tw := create_tween().set_parallel()
	tw.tween_property(bin_lid, "position", bin_lid.position + Vector3(-0.6, -0.9, 0.3), 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(bin_lid, "rotation", Vector3(0.3, 0.6, 1.4), 0.35)
	await wait(0.33)
	Audio.play_at("metal_slam_01", bin_lid.global_position, 2.0)
	Hud.caption("a bin lid crashes down", 2.0)
	player.shake(0.2)
	# A rat runs across.
	await _until(func(): return player.global_position.z < -16.0)
	rat.visible = true
	Audio.play_at("rat_squeak", rat.global_position, -4.0)
	rat.rotation.y = PI * 0.5
	var rt := create_tween()
	rt.tween_property(rat, "position:x", ALLEY_X1 - 0.3, 0.6)
	await rt.finished
	rat.visible = false
	# At the far end, his silhouette crosses the mouth of the alley, left to right, not looking.
	await _until(func(): return player.global_position.z < ALLEY_TURN_Z + 1.0)
	while true:
		var fwd := -player.cam.global_basis.z
		if fwd.x > 0.7 or player.global_position.x > 92.0:
			break
		await get_tree().process_frame
	stalker.show_at(Vector3(101.8, 0, ALLEY_TURN_Z - 6.0), Vector3(101.8, 0, ALLEY_TURN_Z + 6.0), "Walk_Formal")
	stalker.look_at_player = false
	stalker.walk_to(Vector3(101.8, 0, ALLEY_TURN_Z + 5.0), 1.3, false)
	Audio.set_intensity(0.7)
	await stalker.reached
	stalker.hide_now()
	await wait(1.5)
	whisper("He's going the same way I am.", 2.6)
	Audio.set_intensity(0.4)
	await wait(1.5)
	if not is_inside_tree():
		return
	phone.receive("unknown", "I said don't take the shortcut.", null, 1.2)
	# Into the bay. The spoofed text arrives here on this route.
	await _until(func(): return player.global_position.x > 103.0)
	Hud.set_step("Check your phone")
	await _add_fake_jess(true)
	await wait(5.0)
	whisper("Jess is two hours away. That isn't her.", 3.0)
	_set_objectives(3)
	Hud.set_step("Cross the loading bay")


var _works_said := false


func _store_route() -> void:
	_set_objectives(1)
	# Into Halden Mart 24.
	while not _in_store:
		var p := player.global_position
		if p.x > STORE_X0 + 0.3 and p.x < STORE_X1 - 0.3 and p.z < -0.6:
			_in_store = true
			_clock(22, 44)
		elif p.x > WORKS_X - 4.0 and p.z < ROAD_N:
			if not _works_said:
				_works_said = true
				Hud.subtitle("The sidewalk's closed. The store's still open...", 2.5, "Nora")
			Hud.set_step("Go into Halden Mart 24")
			await wait(3.0)
		await get_tree().physics_frame
	_set_objectives(2)
	Hud.set_step("Go to the counter")
	director.between_beats = false
	director.safe_room = true
	Audio.play_at("shop_bell", Vector3(STORE_DOOR_X, 2.3, -0.2), -6.0)
	Audio.set_intensity(0.0)
	Audio.set_loop_volume("city", -20.0, 1.0)
	await wait(1.0)
	Hud.subtitle("Raining cats and dogs, huh.", 2.8, CLERK)
	# He is across the street, under the lamp, facing the shop. From now on.
	stalker.show_at(ACROSS, Vector3(ACROSS.x, 0, 0), "Idle")
	stalker.player = player
	stalker.phone_out(true, true) # texting her, under the lamp
	stalker.look_point = Vector3(ACROSS.x - 2.0, 1.5, -2.0)
	await wait(3.5)
	while player.global_position.distance_to(COUNTER) > 3.6 and not _sees_him():
		await get_tree().process_frame
	await wait(0.6)
	Hud.subtitle("Your friend's been waiting out there for you, hon.", 3.0, CLERK)
	await wait(3.1)
	Hud.subtitle("Gray coat? He's been around here a lot lately.", 3.2, CLERK)
	stalker.look_at_player = true
	stalker.look_point = null
	Hud.set_step("Look out the front window")
	# Let her look. Count the time she spends watching him.
	var seen_t := 0.0
	var total := 0.0
	while seen_t < 3.0 and total < 20.0:
		total += step_dt(false)
		if _sees_him():
			seen_t += step_dt(false)
		await get_tree().process_frame
	await wait(1.5)
	Hud.set_step("Check your phone")
	await _add_fake_jess(true)
	await wait(6.0)
	whisper("Jess is two hours away...", 2.5)
	await wait(2.8)
	Hud.subtitle("There's a back door, through the stockroom. Go on.", 3.2, CLERK)
	okafor.face(STOCK_DOOR)
	stock_door.locked = false
	_set_objectives(3)
	Hud.set_step(STEP_BACK)
	# Leave by the back. If she goes out the front instead, he starts across the road.
	var warned := false
	var returning := false
	while player.global_position.z > -12.4:
		var p := player.global_position
		if p.z > 0.6 and p.x > STORE_X0 - 2.0 and p.x < STORE_X1 + 2.0:
			returning = false
			if not warned:
				warned = true
				Hud.set_step("Go back inside the store")
				Hud.subtitle("Not that way, hon! Back door!", 2.5, CLERK)
				stalker.walk_to(Vector3(clamp(p.x, ACROSS.x - 4.0, ACROSS.x + 4.0), 0, 10.0), 1.2, false)
				Audio.set_intensity(0.7)
			if p.z > 2.6 and not _front_approach:
				_front_approach = true
				stalker.approach(player, 2.4)
		elif warned and p.z < -0.6:
			# She went back inside. He won't come into a lit shop with a witness: he goes back to
			# his lamp across the road and watches from there.
			warned = false
			_front_approach = false
			returning = true
			Hud.set_step(STEP_BACK)
			stalker.look_at_player = true
			stalker.walk_to(ACROSS, 1.2, false) # straight back the way he came (the far side isn't on the nav mesh)
			Audio.set_intensity(0.0)
		elif returning and stalker.mode == Stalker.Mode.IDLE:
			returning = false
			stalker.face(Vector3(ACROSS.x, 0, 0))
		await get_tree().physics_frame
	_front_approach = false
	stalker.hide_now()
	director.safe_room = false
	_cars_on = false


func _sees_him() -> bool:
	return stalker.visible and stalker.is_seen_by(player.cam, 40.0)


func _add_fake_jess(live: bool) -> void:
	phone.add_thread("jess2", "Jess", "+1 (608) 555-0143", "spoofed_text")
	if live:
		phone.receive("jess2", "Babe I'm outside your building, where are you??", null, 1.5)
		await wait(3.0)
		Hud.hint("Two threads called \"Jess\". {Phone_next_thread} switches between them; compare the numbers. {Phone_primary} takes a screenshot.", 9.0)
	else:
		phone.add_history("jess2", false, "Babe I'm outside your building, where are you??")


# ---------------------------------------------------------------- wave 3: the chase

func _wave3() -> void:
	_set_objectives(3)
	director.between_beats = false
	_cars_on = false
	# Out the back door into the loading bay. Quiet: only the rain on the roof.
	if route != "alley":
		Hud.set_step("Go out the back door")
		while player.global_position.z > BACK_DOOR.z - 0.6:
			await get_tree().physics_frame
			if not is_inside_tree():
				return # restarted from the checkpoint while she was still inside
	Hud.set_step("Cross the loading bay")
	Audio.set_loop_volume("city", -24.0, 1.5)
	Audio.set_intensity(0.0)
	var t := 0.0
	var from: Vector3
	if route == "alley":
		# The footsteps behind her were real: he comes out of the alley she just left.
		while player.global_position.x < TRUCK.x - 11.0:
			await get_tree().physics_frame
		from = Vector3(100.8, 0, ALLEY_TURN_Z - 1.5)
		Audio.play_at("metal_slam_01", from + Vector3(0, 1, 0), 0.0)
	else:
		while player.global_position.z > BACK_DOOR.z - 3.2 and t < 7.0:
			t += step_dt()
			await get_tree().physics_frame
		# He steps out from behind the truck, ten metres ahead of her.
		from = TRUCK + Vector3(-3.6, 0, -2.1)
	stalker.show_at(from, player.global_position, "Walk_Formal")
	stalker.player = player
	stalker.look_at_player = true
	stalker.chase_speed_scale = 0.92 if Game.catches_here >= 3 and Game.settings.chase_assist else 1.0
	Audio.stinger(-2.0)
	player.shake(0.4)
	await wait(0.6)
	_start_chase()
	gate_chain.enabled = true
	fence_gap.enabled = true
	while not _station_done:
		if not is_inside_tree():
			return # caught and restarted: this copy of the level is being freed
		await get_tree().physics_frame


func _start_chase() -> void:
	_clock(22, 53)
	_chasing = true
	_set_objectives(4)
	Hud.set_step("Run! Get through the fence")
	director.set_mode(Director.Mode.SCRIPTED)
	player.adrenaline = true
	Audio.loop("chase", "chase_pulse", -6.0, 0.2, "Music")
	Audio.set_intensity(1.0)
	stalker.chase(player, 6.5)
	stalker.begin_chase_moments()


func _chase_step() -> void:
	var p := player.global_position
	var s := stalker.global_position
	# The gate: she gets through the gap; he goes over the gate.
	if p.x > FENCE_X + 0.4 and s.x < FENCE_X - 0.2 and not _climbing:
		_climbing = true
		_climb_gate()
	# Passage shutter: the quick way to Arbor St closes in front of her.
	# (The passage is shuttered at its Arbor St end too, so it must close before she is inside.)
	var mouth := Vector3((PASSAGE_X0 + PASSAGE_X1) * 0.5, 0, -20.5)
	if not _shutter_down and p.z < -20.0 and Vector2(p.x - mouth.x, p.z - mouth.z).length() < 8.0:
		_shutter_down = true
		_close_passage()
	# The planks: offered when she is close, and they stop him once.
	plank_use.enabled = not _planks_down and p.distance_to(PLANKS) < 2.6
	if _planks_down and not _stunned_by_planks and s.z > PLANKS.z - 1.5 and absf(s.x - PLANKS.x) < 2.5 and p.z > PLANKS.z:
		_stunned_by_planks = true
		stalker.stun(2.0)
		stalker.play("Hit_Chest", 0.1)
		Audio.play_at("plank_fall", PLANKS, -4.0)
		_clear_planks_later()
	_chase_goal(p)
	# The station steps.
	if not _ended and p.x < STEPS_TOP_X - 0.5 and p.z > STEPS_Z0 - 0.2 and p.z < STEPS_Z1 + 0.2 and p.x > STEPS_BOTTOM_X - 4.5:
		_ended = true
		_reach_station()


## The step during the chase: through the fence, across the yard, round by Halden St, to the steps.
func _chase_goal(p: Vector3) -> void:
	var text := ""
	if p.x <= FENCE_X + 0.4:
		if _gap_tried:
			text = "Crouch through the gap"
		elif _gate_tried:
			text = "Find a gap in the fence"
		else:
			text = "Run! Get through the fence"
	elif p.x > HALDEN_X - 0.5 or p.z > -19.5:
		text = "Run to the station steps" # on Halden St (or out on the main road)
	elif _shutter_down:
		text = "Run around the corner to Halden St"
	else:
		text = "Run! Head for the station"
	Hud.set_step(text)


## The fallen planks stop him once; after that they are only clutter, so the chase can't jam on them.
func _clear_planks_later() -> void:
	await wait(2.2)
	plank_blocker.position.y = -10.0


func _climb_gate() -> void:
	# Over the gate: it rattles; he is on the other side before she knows it.
	Hud.caption("the gate rattles: he's climbing it", 2.2)
	stalker.walk_to(Vector3(FENCE_X - 0.9, 0, GATE_Z), Player.SPRINT * 1.05, true)
	var waited := 0.0
	while stalker.global_position.distance_to(Vector3(FENCE_X - 0.9, 0, GATE_Z)) > 1.0 and waited < 6.0:
		waited += step_dt()
		await get_tree().physics_frame
	if _ended:
		return
	stalker.set_physics_process(false)
	stalker.play("Jump", 0.1)
	Audio.play_at("fence_rattle", Vector3(FENCE_X, 1.4, GATE_Z), 4.0)
	Audio.play_at("chain_rattle", Vector3(FENCE_X, 1.0, GATE_Z), 3.0)
	var tw := create_tween()
	tw.tween_property(stalker, "global_position", Vector3(FENCE_X, 2.75, GATE_Z), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(stalker, "global_position", Vector3(FENCE_X + 1.0, 0.0, GATE_Z + 0.4), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw.finished
	stalker.play("Jump_Land", 0.05)
	stalker.set_physics_process(true)
	await wait(0.3)
	if not _ended:
		stalker.chase(player, 6.5)


func _close_passage() -> void:
	Audio.play_at("shutter_roll", Vector3((PASSAGE_X0 + PASSAGE_X1) * 0.5, 2.6, -19.6), 6.0)
	Hud.caption("a shutter rolls down", 2.0)
	passage_blocker.position.y = 1.5
	var tw := create_tween()
	tw.tween_property(passage_shutter, "position:y", 0.0, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await wait(1.2)
	whisper("No— no!", 1.2)
	Hud.hint("Around the corner to Halden St.", 3.0)


func _on_caught() -> void:
	if _ended:
		return
	if not _chasing:
		# Walked out of the shop to meet him.
		await caught()
		return
	_chase_catches += 1
	if _chase_catches >= 2:
		_chasing = false
		await caught()
		return
	# First catch: he grabs her; she tears free and runs on, hurt.
	stalker.stop()
	stalker.play("Push", 0.1)
	Hud.flash(Color(0.3, 0, 0), 0.5, 0.6)
	Audio.play("hit_02", 0.0)
	player.look_toward(stalker.global_position + Vector3(0, 1.6, 0), 0.2)
	await player.struggle()
	player.set_hurt(15.0)
	stalker.stun(2.0)
	stalker.shove(player.global_position, 1.2)
	await wait(2.0)
	if _chasing and not _ended:
		stalker.chase(player, 7.5)


func _reach_station() -> void:
	# He stops at the top of the steps and does not follow. He just watches her go.
	_chasing = false
	Hud.set_step("Go down into the station")
	stalker.end_chase_moments()
	stalker.walk_to(Vector3(STEPS_TOP_X + 1.6, 0, (STEPS_Z0 + STEPS_Z1) * 0.5), 1.5, false)
	stalker.look_at_player = true
	Audio.stop_loop("chase", 3.0)
	Audio.set_intensity(0.3)
	while player.global_position.y > -STEPS_DEPTH + 0.4:
		await get_tree().physics_frame
	stalker.stop()
	stalker.face(player.global_position)
	await wait(1.5)
	player.adrenaline = false
	Audio.play("breathing_heavy", -6.0, 0.04, "Body")
	await wait(2.5)
	if not Game.flags.has("reply_c2"):
		Game.flags["reply_c2"] = false # she never answered "home yet??"
	phone.receive("unknown", "Run faster next time.", null, 1.0)
	await wait(4.0)
	_station_done = true


func _end_card() -> void:
	Hud.set_step("")
	gameplay = false
	player.frozen = true
	Game.clock_running = false
	Audio.stop_all_loops(2.5)
	await Hud.fade_out(2.0)
	Hud.set_gameplay_hud(false)
	stalker.hide_now()
	await Hud.title_card("End of Chapter 2", "Evidence collected: %d of %d" % [Game.evidence.size(), Game.EVIDENCE_TOTAL], 3.0)
	# On to Chapter 3: save at its start so Continue picks up in the station.
	Game.chapter = "subway"
	Game.reach_checkpoint("c3_start")
	Game.go_to(Game.chapter_scene("subway"), 1.0)
