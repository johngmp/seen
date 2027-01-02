extends HomeBuild
## Chapter 4 "Home" (DESIGN §7.4) and the epilogue "Read" (§7.5).
## Wave 1: false safety (the building, the mailbox note, the stairs, 4B, routines).
## Wave 2: wrong details that change while she isn't looking, the laptop, the meow.
## Wave 3: the blackout and the hunt: he is already inside. Three ways out.
## Geometry and handles come from HomeBuild (docs/CH4-SPEC.md); this file is story and AI only.

const ORDER := ["c4_start", "c4_home", "c4_wrong", "c4_hunt", "c4_end"]
const HALL_IN := Vector3(4.4, F + 0.05, -7.4)
const BED_MID := Vector3(8.0, F + 0.05, -3.0)
const CLOSET_IN := Vector3(5.8, F + 0.05, -7.0)
const ELEVATOR := Vector3(-1.0, 1.2, -9.9)
const LAYER_FLARE := 16 # seen only by the phone camera (the player camera renders 1|2|4)
const LAYER_COAT := 32 # her hall coat, only while one lightning flash must leave it black (_coat_fake)
const PEEP_FROM := Vector3(4.4, F + 1.56, -8.62) # just outside 4B's front door, at the peephole
const COAT_HEAD := Vector3(3.84, F + 1.65, -7.45) # the hood of her long coat on the hall hook
const TV_CENTER := Vector3(6.25, F + 1.12, -2.3)
const HALL_CREAK := Vector3(4.4, F + 0.05, -6.3)
const FRIDGE_FRONT := Vector3(0.4, F + 1.5, -3.88)
const ROOM_WORDS := {"bed": "bedroom", "living": "living room", "kitchen": "kitchen", "bath": "bathroom", "hall": "hall"}

## Which rooms each hidden camera sees: [smoke detector, alarm clock, USB charger].
const CAM_ROOMS := [["living", "hall"], ["bed"], ["living"]]
const CAM_NAMES := ["CAM 1 · LIVING ROOM", "CAM 2 · BEDROOM", "CAM 3 · KITCHEN"]
## Where he stands in a room's doorway, looking in (the "linger").
const DOORWAYS := {
	"bed": Vector3(6.9, F + 0.05, -3.8),
	"bath": Vector3(3.2, F + 0.05, -5.4),
	"living": Vector3(4.4, F + 0.05, -4.9),
	"closet": Vector3(4.6, F + 0.05, -6.4),
	"hall": Vector3(4.4, F + 0.05, -4.4),
}
const EVAN_LINES := ["Nora?", "I'm not angry.", "I took my shoes off. I didn't want to wake your neighbors.", "I made us tea. It's gone cold.", "Come out. I just want to talk."]
const REVEAL_LINE := "I fixed your laptop, Nora. You never even said thank you."

# ---------------------------------------------------------------- state the auto tool can read
var phone: Phone
var wave := 1               # 1 false safety, 2 wrong details, 3 hunt, 4 epilogue
var hunting := false
var ended := false
var ending := ""
var revealed := false
var covered: Array[bool] = [false, false, false]
var ringing := false
var hunt_state := "off"     # the AI state: intro, patrol, go, pursue, check, listen, linger, script, off
var hunt_time := 0.0
var call_made := false
var call_left := 0.0        # seconds until the police arrive (after the 911 call)
var hidden_in := ""         # the hide spot she is in ("" when not hiding)

# ---------------------------------------------------------------- private
var _routine := {"keys": false, "coat": false, "jess": false}
var _jess_replied := false
var _note_tex: Texture2D
var _overlay: CanvasLayer
var _overlay_open := false
var _overlay_tip: Label


func _on_input_device_changed(_pad: bool) -> void:
	if is_instance_valid(_overlay_tip):
		_overlay_tip.text = Game.key_name("interact") + "   continue"
var _elevator_use: Interactable
var _climb_use: Interactable
var _flares: Array[Sprite3D] = []
var _hidden_cam_spot: EvidenceSpot
var _folder_spot: EvidenceSpot
var _in_lobby := false
var _stairs_done := false
var _corridor_done := false
var _inside := false

# Wave 2: the wrong details, in order. Some change in pairs to keep the wave about five minutes:
# "bath" is the shower, the mirror and a second toothbrush; "bed" is the slept-in bed and her
# dressing gown folded on the chair.
const DETAIL_ORDER := ["kettle", "mugs", "bath", "fridge", "toilet", "bed", "smoke", "laptop"]
var _detail_i := 0
var _detail_changed := {}
var _gaze_t := 0.0
var _detail_t := 0.0
var _hinted := false
var _laptop_done := false
var _wardrobe_opened := false
var _led_t := 0.0

# Wave 3: the hunt.
var _ai_goal := Vector3.ZERO
var _ai_wait := 0.0
var _ai_timeout := 0.0
var _ai_repath := 0.0
var _last_known := Vector3.ZERO
var _unseen_t := 0.0
var _check_spot := ""
var _check_saw := false
var _listen_t := 0.0
var _listen_breath := 0.0
var _breath_out_t := 0.0
var _lingered := false
var _mirror_done := false
var _patrol_last := -1
var _cam_cd: Array[float] = [6.0, 6.0, 6.0]
var _line_t := 40.0
var _lines_said := {}
var _rings_left := 3
var _ring_t := 55.0
var _ring_hold := 0.0
var _ring_on := 0.0
var _ring_noise_t := 0.0
var _thunder_t := 20.0
var _catches := 0
var _locks_open: Array[bool] = [false, false]
var _flash_back := false
var _flicker_t := 0.0
var _hb_t := 0.0
var _base_window_energy: Array[float] = []
var _pre_hide_pos := Vector3.ZERO
var _music_db := 0.0
var _silence_tw: Tween
var _breath_used := false

# The scare pass (docs/SCARE-PASS.md).
var _peep_use: Interactable
var _peep_layer: CanvasLayer
var _peep_mat: ShaderMaterial
var _peeping := false
var _peeked := false
var _knock_state := ""      # "", "knocked" (the next look is covered), "seen", "missed"
var _knock_t := -1.0
var _phantom_t := -1.0
var _phantom_done := false
var _look_pt := 0           # which of a detail's points she was looking at when she noticed it
var _unlock_dropped := false
var _neighbour_coming := false
var _bolt_prog: Array[float] = [0.0, 0.0]
var _bolt_held: Array[bool] = [false, false]
var _stalk_d := INF         # his distance at the last lightning flash that showed him
var _stalk_t := -100.0
var _last_flash_t := -100.0
var _coat_state := ""       # "", "fake" (a flash showed a man), "real" (the next showed the coat), "gone"
var _coat_t := 0.0
var _coat_gone_seen := false
var _tv_done := false
var _quiet_t := 0.0         # seconds since anything happened (for the unscripted moments)
var _quiet_need := 60.0
var _moments := {}
var _walk_t := 0.0
var _fridge_use: Interactable
var _fridge_open_t := -1.0
var _fridge_beep_t := 0.0
var _step_acc := 0.0
var _step_caption_cd := 0.0
var _step_i := 0
var _breath_cd := 0.0
var _finding := false
var _opening_spot := false   # he saw her hide and is opening that spot: she can't slip out now

# The task tracker's "what to do now" line (Hud.set_step).
var _routine_on := false     # wave 1 inside: the keys, coat and Jess are there to do
var _jess_offered := false
var _read_phone := true      # false from his "I can see you fine" until she raises her phone
var _run_until := -1.0       # hunt_time until which she should run (after breaking free)


# ================================================================ start

func _start() -> void:
	phone = player.phone
	Game.chapter = "home"
	if Game.checkpoint == "" or not ORDER.has(Game.checkpoint):
		Game.checkpoint = "c4_start"
	director.set_mode(Director.Mode.SCRIPTED)
	stalker.player = player
	stalker.caught_player.connect(_on_caught)
	player.noise.connect(_on_noise)
	Game.input_device_changed.connect(_on_input_device_changed)
	_threads()
	_extras()
	_wire()
	for l in window_lights:
		_base_window_energy.append(l.light_energy)
	get_tree().physics_frame.connect(_tick)
	get_tree().process_frame.connect(_frame)
	var cp := Game.checkpoint
	if Game.flags.get("dev_no_story", false): # screenshot tool: build everything, run no beats
		_restore("c4_start")
		return
	_restore(cp)
	if cp == "c4_end":
		await _epilogue()
		return
	if cp == "c4_start":
		await _wave1_outside()
		if not is_inside_tree():
			return
		checkpoint("c4_home")
		_log("checkpoint c4_home: inside 4B, chained")
	if Game.checkpoint == "c4_home":
		await _wave1_inside()
		if not is_inside_tree():
			return
		await _wave2()
		if not is_inside_tree():
			return
		checkpoint("c4_wrong")
		_log("checkpoint c4_wrong: the meow")
	if ORDER.find(Game.checkpoint) <= ORDER.find("c4_wrong"):
		await _closet_and_blackout()
		if not is_inside_tree():
			return
		checkpoint("c4_hunt")
		_log("checkpoint c4_hunt: lights out")
	await _hunt()


func _log(text: String) -> void:
	print("AUTO HOME [clock %s] %s" % [Game.clock_text(), text])


func _clock(h: int, mi: int) -> void:
	Game.set_clock(h, mi)


func _threads() -> void:
	phone_history(Game.checkpoint)
	phone.add_thread("emergency", "Emergency", "911")
	phone.open_thread("jess")


## Things this chapter adds on top of HomeBuild: the elevator button, the climb-down point,
## lens flares only the phone camera sees, and the evidence spots.
func _extras() -> void:
	_elevator_use = Interactable.create(self, Vector3(1.2, 2.0, 0.3), ELEVATOR, "Call the elevator")
	_elevator_use.one_shot = true
	_climb_use = Interactable.create(self, Vector3(1.4, 1.2, 0.5), Vector3(9.8, F + 1.0, 1.15), "Climb down the fire escape")
	_climb_use.enabled = false
	var flare_tex := _flare_texture()
	for i in CAM_LENS.size():
		var s := Sprite3D.new()
		s.texture = flare_tex
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.pixel_size = 0.0016
		s.modulate = Color(1.0, 0.15, 0.1)
		s.shaded = false
		s.no_depth_test = false
		s.layers = LAYER_FLARE
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s)
		var lens: Vector3 = CAM_LENS[i]
		s.global_position = lens
		s.visible = false
		_flares.append(s)
	phone.phone_cam.cull_mask |= LAYER_FLARE
	_hidden_cam_spot = EvidenceSpot.create(self, "hidden_camera", CAM_LENS[0], 4.2)
	_hidden_cam_spot.active = false
	_folder_spot = EvidenceSpot.create(self, "nora_folder", laptop_screen.global_position, 1.8)
	_folder_spot.active = false
	# The peephole, on the inside of 4B's door, and the fridge when it has been left ajar.
	_peep_use = Interactable.create(door_4b.body, Vector3(0.12, 0.12, 0.06), Vector3(0.45, 1.56, 0.075), "Look through the peephole")
	_peep_use.enabled = false
	_fridge_use = Interactable.create(self, Vector3(0.75, 0.7, 0.4), Vector3(0.4, F + 1.5, -3.72), "Close the fridge")
	_fridge_use.enabled = false
	player.cam.cull_mask |= LAYER_COAT
	phone.phone_cam.cull_mask |= LAYER_COAT


func _flare_texture() -> Texture2D:
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
			var a: float = clamp(1.0 - d, 0.0, 1.0)
			var streak: float = clamp(1.0 - abs(y - 31.5) / 2.5, 0.0, 1.0) * clamp(1.0 - abs(x - 31.5) / 32.0, 0.0, 1.0)
			var v: float = clamp(pow(a, 3.0) + streak * 0.7, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, v))
	return ImageTexture.create_from_image(img)


func _wire() -> void:
	mailbox_use.used.connect(func(_p): _read_note())
	_elevator_use.used.connect(func(_p):
		Audio.play_at("switch_02", ELEVATOR, -10.0)
		await wait(0.6)
		whisper("Out of order. Of course it is.", 2.6))
	door_4b.interact.used.connect(func(_p):
		if wave == 1 and not _inside and not door_4b.is_open:
			Audio.play_at("keys_01", door_4b.global_position + Vector3(0, 1.0, 0), -6.0)
			Audio.play_at("door_unlock", door_4b.global_position + Vector3(0, 1.0, 0), -8.0))
	door_4b.opened.connect(_on_front_door_opened)
	door_4b.interact.hold_progress.connect(_on_unlock_hold)
	_peep_use.used.connect(func(_p): _peephole())
	_fridge_use.used.connect(func(_p): _close_fridge())
	keys_use.used.connect(func(_p):
		keys_use.enabled = false
		if keys_in_bowl:
			keys_in_bowl.visible = true
		Audio.play("keys_03", -6.0)
		_routine.keys = true
		_set_objectives()
		_routine_step())
	coat_use.used.connect(func(_p):
		coat_use.enabled = false
		if coat_hung:
			coat_hung.visible = true
		Audio.play("paper_02", -14.0)
		_routine.coat = true
		_set_objectives()
		_routine_step())
	for i in lamp_uses.size():
		lamp_uses[i].used.connect(func(_p): _toggle_lamp(i))
	laptop_use.used.connect(func(_p): _open_laptop())
	wardrobe_use.used.connect(func(_p): _wardrobe_opened = true)
	for i in camera_uses.size():
		camera_uses[i].used.connect(func(_p): _cover_camera(i))
	for i in lock_uses.size():
		lock_uses[i].used.connect(func(_p): _unlock(i))
	balcony_use.used.connect(func(_p): _force_balcony())
	_climb_use.used.connect(func(_p): _climb_use.enabled = false)
	for k in hide_spots.keys():
		var spot: Dictionary = hide_spots[k]
		var u: Interactable = spot["use"]
		var key: String = k
		u.used.connect(func(_p): _enter_hide(key))
	phone.reply_sent.connect(_on_reply)


func _toggle_lamp(i: int) -> void:
	set_lamp(i, not lamp_on[i])
	Audio.play_at("switch_01", lamp_uses[i].global_position, -8.0)


func _place_facing(pos: Vector3, target: Vector3, pitch := 0.0) -> void:
	var d := target - pos
	player.place(pos, rad_to_deg(atan2(-d.x, -d.z)), pitch)


# ================================================================ objectives and restore

func _set_objectives() -> void:
	var items := []
	match Game.checkpoint:
		"c4_start":
			items = [["Check your mailbox", not mailbox_use.enabled, false], ["Go up to 4B", false, false]]
		"c4_home":
			if wave == 1:
				items = [["Put your keys in the bowl", _routine.keys, false], ["Hang up your coat", _routine.coat, false],
					["Text Jess that you're home", _routine.jess, false]]
			else:
				items = [["Find Biscuit", false, false]]
		"c4_wrong":
			items = [["Open the bedroom closet", false, false]]
		"c4_hunt":
			var n := covered.count(true)
			if call_made:
				items = [["Stay hidden until the police arrive", false, false],
					["Cover his cameras (%d/3)" % n, n == 3, false]]
			else:
				items = [["Escape by the front door or the balcony, or call 911", false, false],
					["Cover his cameras (%d/3)  · optional" % n, n == 3, false],
					["Hide if he comes. Hold your breath", false, false]]
	Hud.set_objectives(items)


func _restore(cp: String) -> void:
	stalker.hide_now()
	stalker.set_hood(true)
	Audio.stop_all_loops(0.3)
	Game.flags.erase("ending")
	_peep_use.enabled = cp in ["c4_home", "c4_wrong", "c4_hunt"]
	door_4b.interact.hold_time = 0.0
	if cp in ["c4_wrong", "c4_hunt"]:
		_knock_state = "missed"
	match cp:
		"c4_start":
			_clock(23, 31)
			wave = 1
			set_power(true)
			_outside_ambience()
			_place_facing(START, Vector3(-2.5, 1.6, 0.0))
			mailbox_use.enabled = true
			_elevator_use.enabled = true
			_chain(false)
			door_4b.interact.enabled = false
			if lamps.size() > 1:
				set_lamp(1, true) # the bedroom light she saw from the station
		"c4_home":
			_clock(23, 34)
			wave = 1
			_inside = true
			set_power(true)
			if lamps.size() > 1 and not lamp_on.has(true):
				set_lamp(1, true)
			_chain(true)
			door_4b.set_open_instant(false)
			door_4b.locked = true
			door_4b.locked_message = "I'm not going back out there."
			_inside_ambience()
			_place_facing(HALL_IN, Vector3(4.4, F + 1.4, -3.0))
		"c4_wrong":
			_clock(23, 40)
			wave = 2
			_inside = true
			set_power(true)
			if lamps.size() > 1 and not lamp_on.has(true):
				set_lamp(1, true)
			_chain(true)
			door_4b.set_open_instant(false)
			door_4b.locked = true
			door_4b.locked_message = "I'm not going back out there."
			_inside_ambience()
			_all_details_shown()
			_laptop_done = true
			_set_laptop_screen(_render_folder(null))
			_folder_spot.active = true
			_hidden_cam_spot.active = true
			_place_facing(Vector3(8.4, F + 0.05, -5.4), Vector3(8.4, F + 1.2, -8.2))
			_jess_history()
			Audio.start_drones()
			Audio.set_intensity(0.35)
		"c4_hunt":
			_clock(23, 42)
			wave = 3
			_inside = true
			_chain(false)
			door_4b.set_open_instant(false)
			_all_details_shown()
			_laptop_done = true
			_set_laptop_screen(_render_folder(null))
			_folder_spot.active = true
			_hidden_cam_spot.active = true
			open_wardrobe(0.0)
			_blackout_state()
			_jess_history()
			phone.add_history("unknown", false, "No need for that. I can see you fine.")
			_place_facing(BED_MID, Vector3(6.4, F + 1.5, -3.8))
		"c4_end":
			wave = 4
			ended = true
			ending = str(Game.flags.get("ending_saved", "door"))
			Game.flags["ending"] = ending
	if cp != "c4_end":
		Game.clock_running = true
		Hud.black(false)
		gameplay = true
	_set_objectives()


const NORA_HOME_TEXT := "Home. Door's locked. I'm okay."


## Jess's answer depends on whether Nora told her about the man on the train.
func _jess_home_reply() -> String:
	if Game.flags.get("jess_call_missed", false):
		return "THANK GOD. why didn't you pick up?? lock everything and call me"
	return "THANK GOD. lock everything. did you call the police?? call me if you see him again 💛"


func _jess_history() -> void:
	phone.add_history("jess", true, NORA_HOME_TEXT, null, "Read " + str(Game.flags.get("reply_c4", "11:35 PM")))
	phone.add_history("jess", false, _jess_home_reply())
	_routine.jess = true


func _outside_ambience() -> void:
	Audio.set_exterior_cutoff(20000.0, 0.0)
	Audio.loop("rain", "rain_loop", -9.0, 2.0, "Exterior")
	Audio.loop("rain2", "rain_loop_2", -15.0, 2.0, "Exterior")
	Audio.loop("city", "city_amb", -14.0, 3.0, "Exterior")
	if rain:
		rain.emitting = true


func _inside_ambience() -> void:
	Audio.set_exterior_cutoff(900.0, 0.0)
	Audio.loop("rain", "rain_loop", -14.0, 2.0, "Exterior")
	Audio.loop("rain_roof", "rain_roof", -19.0, 2.0, "Exterior")
	Audio.loop("city", "city_amb", -24.0, 3.0, "Exterior")
	if rain:
		rain.emitting = false


func _chain(on: bool) -> void:
	chain_on.visible = on
	chain_off.visible = not on


## Every wrong detail in its changed state (checkpoint restores after wave 2).
func _all_details_shown() -> void:
	for k in DETAIL_ORDER:
		_show_detail(k)
		_detail_changed[k] = true
	_detail_i = DETAIL_ORDER.size()


## A wrong detail in its changed state (no sound).
func _show_detail(id: String) -> void:
	match id:
		"mugs":
			mugs.visible = true
		"bath":
			mirror_fog.visible = true
			shower_wet.visible = true
			toothbrush2.visible = true
		"fridge":
			set_fridge_photo(true)
		"toilet":
			set_toilet_seat(true)
		"bed":
			bed_made.visible = false
			bed_slept.visible = true
			gown_hook.visible = false
			gown_chair.visible = true


func _blackout_state() -> void:
	set_power(false)
	tv_standby.visible = true
	fuse_door.rotation.y = deg_to_rad(-105.0)
	phone.flashlight_disabled = true
	phone.set_flashlight(false)
	Audio.set_exterior_cutoff(900.0, 0.0)
	Audio.loop("rain", "rain_loop", -12.0, 1.0, "Exterior")
	Audio.loop("rain_roof", "rain_roof", -15.0, 1.0, "Exterior")
	Audio.start_drones()
	Audio.set_intensity(0.45)
	for c in camera_leds:
		c.visible = true
	for u in lamp_uses:
		u.enabled = false
	_shut_fridge_now()
	keys_use.enabled = false
	coat_use.enabled = false
	laptop_use.enabled = false


# ================================================================ wave 1: false safety

func _wave1_outside() -> void:
	Hud.black(true)
	gameplay = false
	player.frozen = true
	_note_tex = null
	_prepare_note()
	await wait(0.8)
	await Hud.title_card("Chapter 4", "Home", 2.6)
	Hud.fade_in(2.0)
	player.frozen = false
	gameplay = true
	Hud.set_step("Check your mailbox in the lobby")
	await wait(1.2)
	whisper("The light's still on. In my bedroom.", 2.6)
	await wait(2.8)
	whisper("It's the wiring. This building's wiring is ancient.", 3.0)
	_set_objectives()
	# The lobby: the buzzing light, the mailboxes, the dead elevator.
	while is_inside_tree() and not _inside:
		await get_tree().physics_frame
		var p := player.global_position
		if not _in_lobby and p.z < -0.6 and p.y < 2.0:
			_in_lobby = true
			_log("lobby")
			Audio.set_exterior_cutoff(1100.0, 1.0)
			Audio.loop_at("lobby_buzz", "buzz_fluorescent", Vector3(-1.5, 2.6, -5.0), -14.0, 9.0)
			if rain:
				rain.emitting = false
		if _in_lobby and not _stairs_done and p.y > 4.2:
			_stairs_done = true
			_neighbour_below()
		if not _corridor_done and p.y > F - 0.6:
			_corridor_done = true
			_log("4th floor corridor")
			Audio.stop_loop("lobby_buzz", 1.0)
			Audio.loop_at("tv4c", "tv_murmur", door_4c.global_position + Vector3(0.45, 1.2, -0.6), -12.0, 9.0)
			Hud.caption("a TV murmurs behind 4C", 2.5)
			door_4b.locked = false
			door_4b.interact.enabled = true
			door_4b.interact.prompt = "Unlock your door"
			door_4b.interact.hold_time = 2.6 # her hands aren't steady
			Hud.set_step("Unlock the door to 4B")
		if door_4b.is_open:
			Hud.set_step("Go inside")
		if _corridor_done and not _neighbour_coming and p.distance_to(APT_ENTRY) < 3.5:
			_neighbour_up()
		# In, and clear of the door's swing (it opens into the hall), before it shuts behind her.
		if door_4b.is_open and room_of(p) == "hall" and p.z > -7.45:
			_inside = true
	if not is_inside_tree():
		return
	await _lock_up()


## A neighbour coming in late, somewhere below her. Harmless.
func _neighbour_below() -> void:
	Audio.play_at("door_close_02", Vector3(-7.0, 1.5, -9.0), -10.0, 0.05, 30.0)
	await wait(1.4)
	Hud.caption("footsteps, a few floors below", 2.5)
	for i in 7:
		Audio.step("hard", Vector3(-8.0 + (i % 2) * 2.0, 0.5 + i * 0.3, -11.5), -2.0)   # two floors down, through the walls: loud enough to hear
		await wait(0.55)
	await wait(0.6)
	whisper("Just a neighbor.", 2.0)


## The same footsteps again, closer: coming up the stairs below her while she fights the lock.
func _neighbour_up() -> void:
	_neighbour_coming = true
	await wait(0.8)
	Hud.caption("footsteps on the stairs below, coming up", 3.0)
	for i in 12:
		if not is_inside_tree() or _inside:
			return
		var flight := int(i / 6.0)
		var x := -8.0 + flight * 2.0 + (i % 2) * 0.5
		var z := -11.0 - (i % 6) * 0.35 if flight == 0 else -12.75 + (i % 6) * 0.35
		Audio.step("hard", Vector3(x, 4.6 + i * 0.25, z), lerpf(-8.0, 0.0, i / 11.0))
		await wait(0.62)


## Her keys slip out of her hand: they hit the floor, she ducks for them, and starts again.
func _on_unlock_hold(f: float) -> void:
	if wave == 1 and not _inside and not _unlock_dropped and f >= 0.55:
		_drop_keys()


func _drop_keys() -> void:
	_unlock_dropped = true
	door_4b.interact.enabled = false
	var fwd := -player.global_basis.z
	fwd.y = 0.0
	var at := player.global_position + fwd.normalized() * 0.35 + Vector3(0, 0.05, 0)
	Audio.play_at("keys_drop", at, -2.0, 0.03, 14.0)
	Hud.caption("keys hit the floor", 2.0)
	_log("she drops her keys")
	_dip_camera()
	await wait(0.7)
	whisper("Come on. Come on...", 1.8)
	await wait(0.8)
	Audio.play_at("keys_01", at + Vector3(0, 0.9, 0), -8.0)
	if is_inside_tree() and not _inside and not door_4b.is_open:
		door_4b.interact.enabled = true


## A short duck of the head (picking something up). Smaller with camera shake off.
func _dip_camera() -> void:
	var down := 0.3 if Game.settings.camera_shake else 0.12
	var p0 := player.pitch
	player.eye_override = 1.05 if Game.settings.camera_shake else 1.35
	var tw := create_tween()
	tw.tween_property(player, "pitch", p0 - down, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.35)
	tw.tween_callback(func(): player.eye_override = -1.0)
	tw.tween_property(player, "pitch", p0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Inside, chained: the footsteps reach her floor and go into 4C. Mr. Lindqvist, home late too.
func _neighbour_arrives() -> void:
	await wait(3.0)
	for i in 9:
		if not is_inside_tree() or wave != 1:
			return
		Audio.step("carpet", Vector3(-4.2 + i * 0.95, F + 0.05, -9.35), -9.0)
		await wait(0.58)
	var d4c := door_4c.global_position + Vector3(0.45, 1.1, 0.25)
	Audio.play_at("keys_03", d4c, -10.0)
	await wait(1.1)
	Audio.play_at("door_close_02", d4c, -8.0, 0.05, 30.0)
	Hud.caption("a door closes across the corridor", 2.5)
	await wait(1.4)
	whisper("Mr. Lindqvist. Just Mr. Lindqvist.", 2.6)


## Inside 4B: door shut, both locks, the chain. Warm light and, for the first time, warm music.
func _lock_up() -> void:
	gameplay = false
	player.frozen = true
	Hud.set_step("")
	_log("inside 4B: lock up")
	door_4b.interact.enabled = false
	door_4b.locked = true
	door_4b.close(0.6)
	await wait(0.4)
	await player.look_toward(door_4b.global_position + Vector3(0.45, 1.2, 0), 0.6)
	var dp := door_4b.global_position + Vector3(0.45, 1.3, 0.1)
	Audio.play_at("deadbolt", dp, -6.0)
	await wait(0.6)
	Audio.play_at("deadbolt", dp, -6.0)
	await wait(0.7)
	Audio.play_at("door_chain", dp, -6.0)
	_chain(true)
	door_4b.locked = true
	door_4b.locked_message = "I'm not going back out there."
	if door_4b.is_open:
		door_4b.set_open_instant(false)
	door_4b.interact.prompt = "Open"
	door_4b.interact.hold_time = 0.0
	door_4b.interact.enabled = true
	Audio.stop_loop("tv4c", 0.6)
	_inside_ambience()
	await wait(0.8)
	player.frozen = false
	gameplay = true
	_peep_use.enabled = true
	if _neighbour_coming:
		_neighbour_arrives()


func _wave1_inside() -> void:
	wave = 1
	_inside = true
	Audio.loop("warm", "home_warm", -16.0, 4.0, "Music")
	Audio.set_intensity(0.0)
	await wait(1.0)
	whisper("Home.", 1.6)
	await wait(1.8)
	keys_use.enabled = true
	coat_use.enabled = true
	for u in lamp_uses:
		u.enabled = true
	_set_objectives()
	_routine_on = true
	_routine_step()
	await wait(3.0)
	if not _routine.jess:
		phone.open_thread("jess")
		phone.offer_reply("jess", NORA_HOME_TEXT)
	_jess_offered = true
	_routine_step()
	var t := 0.0
	while is_inside_tree() and t < 120.0 and not (_routine.keys and _routine.coat and _routine.jess):
		await wait(0.5)
		t += 0.5
	if not is_inside_tree():
		return
	_routine_on = false
	Hud.set_step("Look for Biscuit")
	await wait(2.0)
	# Biscuit doesn't come.
	whisper("Biscuit?", 1.8)
	Audio.play("misc_04", -30.0)
	await wait(2.6)
	whisper("Bis? Dinner.", 2.0)
	await wait(2.4)
	Hud.caption("silence", 2.0)
	await wait(2.0)


## The tracker's step for the routine at home: the first thing on her list not done yet.
func _routine_step() -> void:
	if not _routine_on:
		return
	if not _routine.keys:
		Hud.set_step("Put your keys in the bowl")
	elif not _routine.coat:
		Hud.set_step("Hang up your coat")
	elif not _routine.jess:
		Hud.set_step("Text Jess that you're home" if _jess_offered else "")


func _on_reply(thread_id: String, _text: String) -> void:
	match thread_id:
		"jess":
			_routine.jess = true
			_set_objectives()
			_routine_step()
			await wait(2.0)
			Game.flags["reply_c4"] = Game.clock_text()
			phone.set_last_status("jess", "Read " + Game.clock_text())
			await wait(1.5)
			phone.receive("jess", _jess_home_reply(), null, 1.5)
		"emergency":
			_start_call()


# ---------------------------------------------------------------- the mailbox note

func _prepare_note() -> void:
	# A photo of Biscuit, asleep on her own bed. Taken inside her flat.
	var cat_pos := Vector3(10.0, F + 0.6, -4.3)
	var was := biscuit.visible
	biscuit.global_position = cat_pos
	biscuit.rotation.y = 0.9
	biscuit.visible = true
	var photo := await _snapshot(Vector3(8.1, F + 1.35, -2.7), cat_pos, Vector2i(360, 270), 34.0, 1.6)
	biscuit.visible = was
	_note_tex = _render_note(photo)


func _render_note(photo: Texture2D) -> Texture2D:
	return B.render_once(self, Vector2i(520, 720), func(vp: SubViewport):
		var root := Control.new()
		root.size = Vector2(520, 720)
		vp.add_child(root)
		var bg := ColorRect.new()
		bg.color = Color(0.95, 0.94, 0.9)
		bg.size = root.size
		root.add_child(bg)
		var head := Label.new()
		head.text = "FOUND"
		head.add_theme_font_override("font", Hud.font_bold)
		head.add_theme_font_size_override("font_size", 78)
		head.add_theme_color_override("font_color", Color(0.08, 0.08, 0.08))
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.size = Vector2(520, 100)
		head.position = Vector2(0, 26)
		root.add_child(head)
		var frame := ColorRect.new()
		frame.color = Color(0.15, 0.15, 0.16)
		frame.position = Vector2(70, 140)
		frame.size = Vector2(380, 290)
		root.add_child(frame)
		if photo:
			var tr := TextureRect.new()
			tr.texture = photo
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			tr.position = Vector2(80, 150)
			tr.size = Vector2(360, 270)
			root.add_child(tr)
		else:
			var cat := ColorRect.new()
			cat.color = Color(0.3, 0.27, 0.24)
			cat.position = Vector2(190, 300)
			cat.size = Vector2(140, 70)
			root.add_child(cat)
		var body := Label.new()
		body.text = "Is this your cat?\n\nDon't worry, I'm keeping him safe for you."
		body.add_theme_font_override("font", Hud.font_regular)
		body.add_theme_font_size_override("font_size", 30)
		body.add_theme_color_override("font_color", Color(0.1, 0.1, 0.1))
		body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.size = Vector2(440, 220)
		body.position = Vector2(40, 470)
		root.add_child(body))


func _read_note() -> void:
	mailbox_use.enabled = false
	if mail_note:
		mail_note.visible = false
	Audio.play_at("key_open_01", mailbox_use.global_position, -8.0)
	await wait(0.4)
	Audio.play("paper_01", -6.0)
	_log("mailbox note")
	var waited := 0.0
	while _note_tex == null and waited < 3.0:
		await wait(0.1)
		waited += 0.1
	if _note_tex == null:
		_note_tex = _render_note(null)
	await _show_sheets([_note_tex], 5.0)
	if not _inside:
		Hud.set_step("Unlock the door to 4B" if _corridor_done else "Take the stairs up to 4B")
	whisper("That's Biscuit. That's my bed.", 2.8)
	await wait(3.0)
	whisper("It's a joke. Someone in the building. It has to be.", 3.2)
	_set_objectives()


# ---------------------------------------------------------------- full-screen sheets (note, laptop)

## Show textures one after another, full screen. E skips to the next. Freezes the player.
func _show_sheets(texs: Array, each := 4.0) -> void:
	_overlay_open = true
	player.frozen = true
	var was_play := gameplay
	_overlay = CanvasLayer.new()
	_overlay.layer = 40
	add_child(_overlay)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.82)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(dim)
	var tr := TextureRect.new()
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.offset_left = 120
	tr.offset_right = -120
	tr.offset_top = 60
	tr.offset_bottom = -90
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_overlay.add_child(tr)
	var tip := Label.new()
	tip.text = Game.key_name("interact") + "   continue"
	tip.add_theme_font_override("font", Hud.font_regular)
	tip.add_theme_font_size_override("font_size", 20)
	tip.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
	tip.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.offset_top = -80
	tip.offset_bottom = -44
	_overlay.add_child(tip)
	_overlay_tip = tip
	for tex in texs:
		tr.texture = tex
		var t := 0.0
		await get_tree().process_frame
		while t < each and is_inside_tree():
			await get_tree().process_frame
			t += step_dt(false)
			if t > 0.5 and Input.is_action_just_pressed("interact") and not get_tree().paused:
				break
	if is_instance_valid(_overlay):
		_overlay.queue_free()
	_overlay_open = false
	player.frozen = false
	gameplay = was_play


## Render one still from a point (no Nora in it). Null when there is no renderer (headless).
func _snapshot(from: Vector3, at: Vector3, size: Vector2i, fov: float, exposure: float) -> ImageTexture:
	if DisplayServer.get_name() == "headless":
		await get_tree().process_frame
		return null
	var vp := SubViewport.new()
	vp.size = size
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	var cam := Camera3D.new()
	cam.fov = fov
	cam.cull_mask = 1
	var ca := CameraAttributesPractical.new()
	ca.exposure_multiplier = exposure
	cam.attributes = ca
	vp.add_child(cam)
	cam.look_at_from_position(from, at, Vector3.UP)
	for i in 3:
		await get_tree().process_frame
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


# ================================================================ wave 2: wrong details

func _detail_pos(id: String) -> Array:
	match id:
		"kettle":
			return [kettle.global_position]
		"mugs":
			return [mugs.global_position]
		"bath":
			return [mirror_fog.global_position, shower_wet.global_position + Vector3(0, 0.6, 0), Vector3(3.12, F + 1.0, -8.24)]
		"fridge":
			return [fridge_photo.global_position]
		"toilet":
			return [Vector3(0.36, F + 0.56, -6.0)]
		"bed":
			return [Vector3(9.8, F + 0.73, -3.98), gown_chair.global_position + Vector3(0, 0.08, 0)]
		"smoke":
			var lens: Vector3 = CAM_LENS[0]
			return [lens]
		"laptop":
			return [laptop_screen.global_position]
	return []


func _wave2() -> void:
	wave = 2
	_log("wave 2: wrong details")
	_set_objectives()
	Audio.start_drones()
	Audio.set_intensity(0.08)
	Audio.set_loop_volume("warm", -22.0, 6.0)
	Audio.loop_at("kettle", "kettle_tick", kettle.global_position, -20.0, 4.0)
	_detail_changed = {"kettle": true}
	_detail_i = 0
	_detail_t = 0.0
	while is_inside_tree() and not _wardrobe_opened:
		await get_tree().physics_frame
		if _overlay_open or get_tree().paused:
			continue
		_wave2_step()
		_wave2_tick(get_physics_process_delta_time())
		_tick_moments(get_physics_process_delta_time())
		if _laptop_done and not wardrobe_use.enabled:
			await _the_meow()
			if not is_inside_tree():
				return
			return


func _wave2_tick(delta: float) -> void:
	# The knock at the door, and his alert with no message: each once, between the details.
	if _knock_t > 0.0 and not _peeping:
		_knock_t -= delta
		if _knock_t <= 0.0:
			_knock()
	if _phantom_t > 0.0 and not _peeping and not _phantom_done:
		_phantom_t -= delta
		if _phantom_t <= 0.0:
			_phantom_alert()
	if _detail_i >= DETAIL_ORDER.size():
		return
	var id: String = DETAIL_ORDER[_detail_i]
	_detail_t += delta
	# Blink the smoke detector's LED once it has been "noticed" as wrong.
	if _detail_i >= DETAIL_ORDER.find("smoke"):
		_led_t += delta
		camera_leds[0].visible = fmod(_led_t, 1.6) < 0.2
	if not _detail_changed.get(id, false):
		# Change it behind her back: she isn't looking and is a few metres away.
		var pts := _detail_pos(id)
		var far := true
		for p in pts:
			if player.global_position.distance_to(p) < 3.0 or _cam_sees(p, 60.0, 40.0):
				far = false
		if far and _detail_t > 3.0:
			_change_detail(id)
		return
	# Noticing: she looks at it from close enough for a moment.
	var dmax := 4.6 if id == "smoke" else 2.8
	var amax := 22.0 if id == "smoke" else 30.0
	var looking := false
	var pts := _detail_pos(id)
	for k in pts.size():
		var p: Vector3 = pts[k]
		if player.global_position.distance_to(p) <= dmax + 1.0 and _cam_sees(p, amax, dmax + 1.6):
			if not looking:
				_look_pt = k
			looking = true
	_gaze_t = _gaze_t + delta if looking else 0.0
	if id == "laptop":
		if not laptop_use.enabled and not _laptop_done:
			laptop_use.enabled = true
			Audio.play_at("msg_in", laptop_screen.global_position, -14.0)
		if _detail_t > 70.0 and not _hinted:
			_hinted = true
			Hud.hint("Your laptop is on, in the bedroom.", 5.0)
		return
	if _gaze_t > 0.5:
		_notice(id)
		return
	if _detail_t > 60.0 and not _hinted:
		_hinted = true
		Hud.hint(_detail_hint(id), 5.0)
	if _detail_t > 150.0:
		_notice(id) # never soft-lock


## The tracker's step in wave 2. She is looking for Biscuit; only once a changed detail has gone
## unnoticed for a while does it name the room it is in (the hints name the thing itself at 60 s).
func _wave2_step() -> void:
	var s := "Look for Biscuit"
	if _laptop_done:
		if not Game.has_evidence("nora_folder"):
			s = "Photograph the laptop screen"
	elif _detail_i < DETAIL_ORDER.size():
		var id: String = DETAIL_ORDER[_detail_i]
		if id == "laptop":
			if laptop_use.enabled:
				s = "Check your laptop in the bedroom"
		elif _detail_changed.get(id, false) and _detail_t > 30.0:
			var room := "kitchen"
			match id:
				"bath", "toilet":
					room = "bathroom"
				"bed":
					room = "bedroom"
				"smoke":
					room = "living room"
			s = "Look for Biscuit in the " + room
	Hud.set_step(s)


func _detail_hint(id: String) -> String:
	match id:
		"kettle":
			return "Something in the kitchen. The kettle."
		"mugs":
			return "The drying rack by the kitchen sink."
		"bath":
			return "The bathroom. Water dripping."
		"fridge":
			return "The photo on the fridge."
		"toilet":
			return "The bathroom again. The toilet."
		"bed":
			return "Your bed. And the chair by the desk."
		"smoke":
			return "A red light on the living room ceiling."
	return ""


func _change_detail(id: String) -> void:
	_detail_changed[id] = true
	_log("detail changed: " + id)
	_show_detail(id)
	match id:
		"mugs":
			Audio.play_at("glass_01", mugs.global_position, -22.0, 0.05, 8.0)
		"bath":
			Audio.loop_at("drip", "shower_drip", shower_wet.global_position + Vector3(0, 1.0, 0), -6.0, 7.0)
		"smoke":
			_hidden_cam_spot.active = true
			_flares[0].visible = true
	_detail_t = 0.0
	_hinted = false


func _notice(id: String) -> void:
	_log("noticed: " + id)
	_event()
	_gaze_t = 0.0
	_detail_t = 0.0
	_hinted = false
	_detail_i += 1
	Audio.set_intensity(0.08 + 0.07 * _detail_i)
	match id:
		"kettle":
			whisper("The kettle's warm.", 2.4)
			await wait(2.6)
			whisper("I didn't make tea this morning.", 2.6)
		"mugs":
			whisper("Two mugs.", 2.0)
			await wait(2.2)
			whisper("I live alone.", 2.4)
		"bath":
			Audio.stinger(-14.0)
			whisper("Someone's had a shower. Here.", 2.8)
			await wait(3.0)
			whisper("There's a heart drawn on the mirror.", 2.8)
			await wait(3.0)
			whisper("Two toothbrushes. One of them isn't mine.", 3.0)
			if not _phantom_done:
				_phantom_t = randf_range(14.0, 22.0)
		"fridge":
			whisper("Jess...", 1.8)
			await wait(2.0)
			whisper("Someone scratched her face out.", 2.8)
			if _knock_state == "":
				_knock_t = 9.0
		"toilet":
			whisper("The seat's up.", 2.0)
			await wait(2.2)
			whisper("I never leave it up. Never.", 2.6)
		"bed":
			var bed := [["Someone's been lying in my bed.", 2.8], ["On my side. There's a dent in my pillow.", 3.0]]
			var gown := [["My robe. Folded, on the chair.", 3.0], ["It was on the hook.", 2.2]]
			var lines: Array = gown + bed if _look_pt == 1 else bed + gown
			for l in lines:
				whisper(str(l[0]), float(l[1]))
				await wait(float(l[1]) + 0.2)
		"smoke":
			whisper("That light's never been there.", 2.6)
			await wait(2.8)
			Hud.hint("Look at it through your phone camera ({phone_camera}). Take a photo as evidence.", 6.0)
			await wait(3.0)
			whisper("That's not a smoke detector. That's a lens.", 3.0)
			Audio.play_at("msg_in", laptop_screen.global_position, -14.0)
	_change_next_soon()


func _change_next_soon() -> void:
	if _detail_i < DETAIL_ORDER.size():
		var nid: String = DETAIL_ORDER[_detail_i]
		if nid == "laptop":
			_detail_changed[nid] = true


# ---------------------------------------------------------------- the laptop

func _open_laptop() -> void:
	laptop_use.enabled = false
	_log("laptop")
	var me_pos := player.global_position
	var still := await NoraDouble.photo(self, Vector3(8.6, F + 1.45, -7.75), me_pos + Vector3(0, 0.9, 0), me_pos, player.yaw + PI, Vector2i(540, 400), 52.0, 2.2)
	var desk := _render_desktop()
	var folder := _render_folder(still)
	var last := _render_last_photo(still)
	_set_laptop_screen(desk)
	Audio.cut(Audio.play("typing", -16.0), 3.0, 0.4)
	await _show_sheets([desk, folder, last], 4.5)
	_set_laptop_screen(folder)
	_folder_spot.active = true
	_laptop_done = true
	_detail_i = DETAIL_ORDER.size()
	Audio.stinger(-8.0)
	whisper("That's my bedroom.", 2.2)
	await wait(2.4)
	whisper("That's tonight. That's me. From inside the closet.", 3.2)
	await wait(3.4)
	if Game.has_evidence("ticket_note"):
		whisper("Ticket 4471. The note on my work laptop. He's been in this one too.", 4.0)
	else:
		whisper("Ticket 4471? That's my IT ticket from work. Why is it on this laptop?", 3.6)
	Hud.hint("Photograph the screen as evidence ({phone_camera}, then {phone_primary}).", 5.0)


func _set_laptop_screen(tex: Texture2D) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0, 0, 0)
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 1.1
	mat.roughness = 0.2
	laptop_screen.material_override = mat


func _label(parent: Control, s: String, size: int, font: Font, col: Color, pos: Vector2, w: float) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.position = pos
	l.size = Vector2(w, size * 1.6)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _rect(parent: Control, col: Color, pos: Vector2, size: Vector2) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.position = pos
	r.size = size
	parent.add_child(r)
	return r


func _render_desktop() -> Texture2D:
	return B.render_once(self, Vector2i(960, 600), func(vp: SubViewport):
		var root := Control.new()
		root.size = Vector2(960, 600)
		vp.add_child(root)
		_rect(root, Color(0.08, 0.16, 0.26), Vector2.ZERO, root.size)
		_rect(root, Color(0.05, 0.05, 0.07), Vector2(0, 568), Vector2(960, 32))
		_label(root, Game.clock_text(), 16, Hud.font_regular, Color(1, 1, 1, 0.8), Vector2(870, 572), 90)
		# The folder icon on the desktop.
		_rect(root, Color(0.95, 0.78, 0.3), Vector2(40, 40), Vector2(70, 52))
		_label(root, "NORA", 18, Hud.font_bold, Color(1, 1, 1), Vector2(40, 98), 120)
		# The remote support banner.
		_rect(root, Color(0.93, 0.93, 0.95), Vector2(230, 170), Vector2(500, 200))
		_rect(root, Color(0.75, 0.12, 0.1), Vector2(230, 170), Vector2(500, 40))
		_label(root, "REMOTE SUPPORT", 20, Hud.font_bold, Color(1, 1, 1), Vector2(250, 178), 400)
		_label(root, "Remote support session active.", 26, Hud.font_bold, Color(0.1, 0.1, 0.12), Vector2(250, 228), 460)
		_label(root, "Ticket #4471", 24, Hud.font_regular, Color(0.15, 0.15, 0.18), Vector2(250, 272), 460)
		_label(root, "Technician connected since Fri, Nov 1, 2:14 PM. Do not turn off your computer.", 17, Hud.font_regular, Color(0.3, 0.3, 0.33), Vector2(250, 310), 460))


func _render_folder(still: Texture2D) -> Texture2D:
	var names := ["bedroom_0731.jpg", "commute_0858.jpg", "commute_0914.jpg", "desk_0921.jpg", "desk_1002.jpg", "stairs_1015.jpg",
		"elevator_1029.jpg", "mart_1044.jpg", "platform_1102.jpg", "train_lastcar.jpg", "lobby_1131.jpg", "tonight.jpg"]
	return B.render_once(self, Vector2i(960, 600), func(vp: SubViewport):
		var root := Control.new()
		root.size = Vector2(960, 600)
		vp.add_child(root)
		_rect(root, Color(0.08, 0.16, 0.26), Vector2.ZERO, root.size)
		_rect(root, Color(0.97, 0.97, 0.98), Vector2(40, 30), Vector2(880, 530))
		_rect(root, Color(0.86, 0.87, 0.9), Vector2(40, 30), Vector2(880, 40))
		_label(root, "NORA        1,316 items", 20, Hud.font_bold, Color(0.15, 0.15, 0.18), Vector2(60, 37), 600)
		for i in names.size():
			var cx := 70 + (i % 6) * 140
			var cy := 100 + int(i / 6.0) * 220
			var shade := 0.25 + 0.05 * float(i % 5)
			_rect(root, Color(shade, shade * 0.95, shade * 0.9), Vector2(cx, cy), Vector2(120, 150))
			if i == names.size() - 1 and still:
				var tr := TextureRect.new()
				tr.texture = still
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
				tr.position = Vector2(cx, cy)
				tr.size = Vector2(120, 150)
				root.add_child(tr)
			else:
				# A blurred figure in every frame: her, from behind.
				_rect(root, Color(0.12, 0.12, 0.13), Vector2(cx + 46, cy + 55), Vector2(28, 80))
				_rect(root, Color(0.12, 0.12, 0.13), Vector2(cx + 50, cy + 36), Vector2(20, 22))
			_label(root, names[i], 13, Hud.font_regular, Color(0.2, 0.2, 0.22), Vector2(cx, cy + 156), 130))


func _render_last_photo(still: Texture2D) -> Texture2D:
	return B.render_once(self, Vector2i(960, 600), func(vp: SubViewport):
		var root := Control.new()
		root.size = Vector2(960, 600)
		vp.add_child(root)
		_rect(root, Color(0.03, 0.03, 0.035), Vector2.ZERO, root.size)
		if still:
			var tr := TextureRect.new()
			tr.texture = still
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.position = Vector2(80, 40)
			tr.size = Vector2(800, 480)
			root.add_child(tr)
		else:
			_rect(root, Color(0.2, 0.19, 0.18), Vector2(180, 60), Vector2(600, 440))
			_rect(root, Color(0.06, 0.06, 0.07), Vector2(440, 200), Vector2(70, 260))
		_label(root, "tonight.jpg   ·   Today, %s" % Game.clock_text(), 22, Hud.font_regular, Color(1, 1, 1, 0.85), Vector2(80, 540), 800))


# ---------------------------------------------------------------- the meow

func _the_meow() -> void:
	await wait(5.0)
	var wpos := wardrobe_use.global_position
	Audio.play_at("cat_mew_soft", wpos, -6.0, 0.05, 12.0)
	Hud.caption("a faint meow, from the bedroom closet", 3.0)
	await wait(1.6)
	whisper("Biscuit?", 1.6)
	await wait(1.8)
	whisper("How did you get in there?", 2.4)
	checkpoint("c4_wrong")
	_set_objectives()
	wardrobe_use.enabled = true
	Hud.set_step("Open the bedroom closet")
	var t := 0.0
	while is_inside_tree() and not _wardrobe_opened:
		await wait(0.5)
		t += 0.5
		if fmod(t, 7.0) < 0.01:
			Audio.play_at("cat_mew" if randf() < 0.6 else "cat_mew_soft", wpos, -8.0, 0.08, 12.0)


# ================================================================ the closet, the blackout

func _closet_and_blackout() -> void:
	if _knock_state == "knocked":
		_knock_state = "missed"
	if not _wardrobe_opened:
		wardrobe_use.enabled = true
		Hud.set_step("Open the bedroom closet")
		var wpos := wardrobe_use.global_position
		var t := 0.0
		while is_inside_tree() and not _wardrobe_opened:
			await wait(0.5)
			t += 0.5
			if fmod(t, 7.0) < 0.01:
				Audio.play_at("cat_mew", wpos, -8.0, 0.08, 12.0)
	if not is_inside_tree():
		return
	wardrobe_use.enabled = false
	gameplay = false
	player.frozen = true
	Hud.set_step("")
	_log("closet opened")
	open_wardrobe(0.45)
	# Biscuit shoots out between her feet.
	var from := WARDROBE_INSIDE + Vector3(0, 0.05, 0)
	biscuit.global_position = from
	biscuit.visible = true
	var to := Vector3(6.2, F + 0.05, -3.8)
	biscuit.look_at(Vector3(to.x, biscuit.global_position.y, to.z), Vector3.UP)
	Audio.play_at("cat_meow_loud", from + Vector3(0, 0.4, 0), 2.0, 0.05, 15.0)
	Hud.caption("a loud yowl: something bolts out of the closet", 2.0)
	Audio.stinger(-2.0)
	player.shake(0.8)
	Hud.flash(Color(0.1, 0.1, 0.1), 0.25, 0.4)
	var tw := create_tween()
	tw.tween_property(biscuit, "global_position", to, 0.7)
	tw.tween_callback(func(): biscuit.visible = false)
	await wait(1.4)
	whisper("Biscuit! God...", 2.0)
	await wait(2.2)
	await player.look_toward(from + Vector3(0, 1.2, -0.4), 0.8)
	whisper("Empty. It's just my clothes.", 2.4)
	await wait(3.2)
	# 11:42 PM. The time on the prologue's "Seen".
	_clock(23, 42)
	Audio.play("tick_relay", -12.0)
	await wait(0.6)
	Audio.stop_loop("warm", 0.05)
	Audio.stop_loop("kettle", 0.05)
	Audio.stop_loop("drip", 0.05)
	Audio.play_at("fuse_thunk", fuse_door.global_position, 0.0, 0.0, 30.0)
	Hud.caption("a heavy clunk; the power cuts out", 2.4)
	set_power(false)
	tv_standby.visible = true
	Audio.duck_all(-30.0, 0.05)
	await wait(0.8)
	var ftw := create_tween()
	ftw.tween_property(fuse_door, "rotation:y", deg_to_rad(-105.0), 1.6).set_trans(Tween.TRANS_SINE)
	Audio.play_at("wood_squeak_01", fuse_door.global_position, -10.0, 0.0, 20.0)
	await wait(1.6)
	Audio.play_at("chain_rattle", door_4b.global_position + Vector3(0.45, 1.6, 0.2), -7.0, 0.0, 20.0)
	_chain(false)
	Hud.caption("a chain swings in the hall", 2.5)
	Audio.unduck_all(3.0)
	_blackout_state()
	player.frozen = false
	gameplay = true
	await wait(2.0)
	whisper("The chain. I put the chain on.", 2.6)
	await wait(2.6)
	Hud.hint("{Flashlight}   flashlight", 4.0)
	phone.flashlight_disabled = false
	Hud.set_step("Turn on your flashlight")
	var t2 := 0.0
	while is_inside_tree() and not phone.flashlight_on and t2 < 7.0:
		await wait(0.2)
		t2 += 0.2
	Hud.set_step("")
	await wait(2.4)
	# He takes it from her.
	phone.set_flashlight(false)
	phone.flashlight_disabled = true
	Audio.play("switch_01", -6.0)
	await wait(1.2)
	var me := player.global_position
	var lens: Vector3 = CAM_LENS[1]
	var still := await NoraDouble.photo(self, lens + Vector3(-0.05, 0.02, 0), me + Vector3(0, 0.9, 0), me, player.yaw + PI, Vector2i(360, 480), 62.0, 5.0)
	phone.receive("unknown", "No need for that. I can see you fine.", null, 0.0)
	await wait(1.2)
	phone.receive("unknown", "", _ir(still, 1), 0.0)
	phone.open_thread("unknown")
	Hud.hint("{Phone}   look at your phone", 4.0)
	_read_phone = phone.raised
	Hud.set_step("Check your phone")


# ================================================================ wave 3: the hunt

func _hunt() -> void:
	wave = 3
	hunting = true
	hunt_time = 0.0
	_log("hunt starts")
	_rings_left = 3
	_ring_t = randf_range(50.0, 70.0)
	_line_t = randf_range(25.0, 35.0)
	_thunder_t = randf_range(8.0, 14.0)
	for u in camera_uses:
		u.enabled = true
	# The exits open up once he is in the flat (after the presence beat), not before.
	for u in lock_uses:
		u.enabled = false
		u.prompt = "Unlock the deadbolt"
	balcony_use.enabled = false
	if door_4b.is_open:
		door_4b.set_open_instant(false)
	for k in hide_spots.keys():
		var spot: Dictionary = hide_spots[k]
		(spot["use"] as Interactable).enabled = true
	door_4b.locked = true
	door_4b.locked_message = "Locked. Both deadbolts are still on."
	door_4b.interact.enabled = true
	phone.offer_reply("emergency", "Call 911")
	_set_objectives()
	Audio.loop("hb_slow", "heartbeat_slow", -60.0, 0.0, "Body")
	Audio.loop("hb_fast", "heartbeat_fast", -60.0, 0.0, "Body")
	Audio.loop("near_breath", "breathing_heavy", -60.0, 0.0, "SFX")
	_music_db = AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))
	stalker.footsteps = false # bare feet: _tick_bare_steps plays his steps from here on
	await _presence()
	if not is_inside_tree() or ended:
		return
	for li in lock_uses.size():
		lock_uses[li].enabled = not _locks_open[li]
	balcony_use.enabled = true
	await wait(4.0)
	if hunt_state == "intro":
		_go_patrol()
	if not call_made:
		Hud.hint("He can't see you everywhere. Find his cameras, hide, and get out.", 6.0)
		_later_hint("To call 911: {phone}, then {phone_next_thread} to the Emergency thread, then {interact}.", 7.0, 7.0)
		get_tree().create_timer(7.5, false).timeout.connect(func():
			if is_inside_tree() and not ended:
				Hud.hint_once("sneak", "{Slow_walk} to walk quietly.   {Crouch} to crouch.", "Tilt the left stick gently (or click it) to walk quietly.   B to crouch.", 5.0))


## Presence before contact: she hears him before she sees him.
func _presence() -> void:
	hunt_state = "intro"
	var quick := Game.catches_here > 0
	await wait(1.5 if quick else 4.0)
	Audio.play_at("wood_squeak_01", Vector3(5.6, F + 0.1, -7.0), -4.0, 0.05, 20.0)
	Hud.caption("a floorboard creaks in the hall", 2.5)
	await wait(1.8)
	# The hall closet door, from the inside.
	hall_closet_door.open(70.0, 1.6)
	await wait(1.6)
	var steps := [Vector3(5.6, F, -6.6), Vector3(5.0, F, -6.2), Vector3(4.6, F, -5.6), Vector3(4.6, F, -5.0)]
	Hud.caption("bare footsteps, coming out of the hall closet", 3.0)
	for j in steps.size():
		Audio.play_at("bare_step_%d" % (j % 6), steps[j], 0.0, 0.05, 20.0)
		await wait(0.85)
		if not is_inside_tree() or hunt_state != "intro":
			return
	await wait(1.4 if quick else 3.0)
	_silence(3.0)
	await wait(2.0)
	# A silhouette crosses the bedroom doorway in a lightning flash, then is gone.
	stalker.show_at(Vector3(5.3, F, -5.3), Vector3(5.3, F, -2.0), "Walk_Formal")
	# (Not on to the TV: the coffee table is in the way, and he would walk on the spot against it.)
	stalker.walk_to(Vector3(5.2, F, -3.35), 1.0, false)
	var t := 0.0
	var flashed := false
	while is_inside_tree() and hunt_state == "intro" and t < 6.0:
		await get_tree().physics_frame
		t += step_dt()
		if not flashed and stalker.global_position.z > -4.2:
			flashed = true
			_lightning(1.0)
			if stalker.is_seen_by(player.cam, 12.0):
				Audio.stinger(-6.0)
	_log("presence done")


func _go_patrol() -> void:
	hunt_state = "patrol"
	var i := randi() % patrol_points.size()
	if i == _patrol_last:
		i = (i + 1) % patrol_points.size()
	_patrol_last = i
	_walk(patrol_points[i], _walk_speed())


func _walk_speed() -> float:
	# Slow, deliberate, a little faster as the night goes on.
	var s := lerpf(1.0, 1.3, clamp(hunt_time / 240.0, 0.0, 1.0))
	return s * (0.9 if Game.settings.chase_assist else 1.0)


func _rush_speed() -> float:
	return 2.1 if Game.settings.chase_assist else 2.5


func _walk(p: Vector3, speed: float) -> void:
	_ai_goal = p
	_ai_timeout = 0.0
	stalker.look_point = null
	stalker.look_at_player = false
	stalker.walk_to(p, speed, true)


func _arrived() -> bool:
	var d := stalker.global_position - _ai_goal
	d.y = 0.0
	return stalker.mode == Stalker.Mode.IDLE or d.length() < 0.45 or _ai_timeout > 14.0


## Can he see her right now? 70° cone, darker means shorter range; her flashlight gives her away.
func _he_sees() -> bool:
	if not stalker.visible or player.hidden:
		return false
	var head := stalker.global_position + Vector3(0, 1.65, 0)
	var eye := player.cam.global_position
	var to := eye - head
	var d := to.length()
	var rng := 6.0
	if phone.flashlight_on:
		rng = 12.0
	elif player.crouching:
		rng = 3.5
	if phone.raised:
		rng += 1.5
	if d > rng:
		return false
	if d > 1.6:
		var fwd := stalker.global_basis.z
		fwd.y = 0.0
		var flat := Vector3(to.x, 0, to.z)
		if fwd.length() > 0.01 and flat.length() > 0.01 and rad_to_deg(fwd.angle_to(flat)) > 35.0:
			return false
	var q := PhysicsRayQueryParameters3D.create(head, eye, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## Does the player camera see a point (within an angle, unobstructed)?
func _cam_sees(p: Vector3, max_angle := 40.0, max_d := 30.0) -> bool:
	var c := player.cam
	var to := p - c.global_position
	var d := to.length()
	if d > max_d or d < 0.01:
		return false
	var fwd := -c.global_basis.z
	if rad_to_deg(fwd.angle_to(to / d)) > max_angle:
		return false
	var q := PhysicsRayQueryParameters3D.create(c.global_position, p, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return true
	var hp: Vector3 = hit["position"]
	return hp.distance_to(p) < 0.4


func _frame() -> void:
	if not is_inside_tree() or get_tree().paused:
		return # process_frame still fires under the pause menu, and once after the level is left
	if is_inside_tree() and rain and rain.emitting:
		rain_follow()
	if is_inside_tree() and is_instance_valid(stalker):
		_tick_bare_steps(get_process_delta_time())


func _tick() -> void:
	if not hunting or ended or not is_instance_valid(player) or not is_inside_tree():
		return
	# SceneTree.physics_frame keeps firing while the game is paused: don't run the hunt's clocks
	# (the police countdown, the ringtone, his cameras) behind the pause menu.
	if get_tree().paused:
		return
	_hunt_step()
	var delta := get_physics_process_delta_time()
	if hidden_in != "" and Input.is_action_just_pressed("interact") and _can_leave_hide() \
			and not (phone.raised and phone._pending_reply.has(phone.current_thread)):
		_leave_hide()
	hunt_time += delta
	_ai_timeout += delta
	_tick_cameras(delta)
	_tick_ring(delta)
	_tick_atmos(delta)
	_tick_flashlight(delta)
	_tick_call(delta)
	_tick_bolts(delta)
	_tick_coat(delta)
	_tick_tv()
	_tick_moments(delta)
	_tick_his_breath(delta)
	if not _phantom_done and hunt_time > 35.0 and _quiet_t > 10.0 and not ringing and hunt_state in ["patrol", "pause", "go", "linger"]:
		_phantom_alert()
	if stalker.stunned > 0.0 or hunt_state in ["intro", "script", "off"]:
		return
	var sees := _he_sees()
	if sees:
		_last_known = player.global_position
		_unseen_t = 0.0
	else:
		_unseen_t += delta
	_tick_lines(delta)
	_tick_mirror()
	match hunt_state:
		"patrol":
			if sees:
				_pursue()
			elif _arrived():
				hunt_state = "pause"
				_ai_wait = randf_range(1.5, 3.5)
				stalker.stop()
		"pause":
			if sees:
				_pursue()
			else:
				_ai_wait -= delta
				if _ai_wait <= 0.0:
					_maybe_linger_or_patrol()
		"go":
			if sees:
				_pursue()
			elif _arrived():
				_arrive_and_listen()
		"pursue":
			_tick_pursue(delta, sees)
		"check":
			if sees and not _check_saw:
				_reset_collision()
				_pursue()
			elif _arrived():
				_at_spot()
		"listen":
			if sees:
				stalker.look_point = null
				_reset_collision()
				_pursue()
			else:
				_tick_listen(delta)
		"linger":
			_ai_wait -= delta
			if sees:
				_pursue()
			elif _ai_wait <= 0.0:
				stalker.look_point = null
				_go_patrol()


## The tracker's step in the hunt, from its state (Hud.set_step ignores a repeat, so every frame is fine).
func _hunt_step() -> void:
	if phone.raised:
		_read_phone = true
	var s := ""
	var bolts := _locks_open.count(true)
	if ringing:
		s = "Silence your phone!"
	elif call_made and call_left <= 0.0:
		s = "Stay on the line"
	elif hidden_in != "":
		if hunt_state == "listen" and _check_spot == hidden_in:
			s = "Hold your breath"
		elif call_made:
			s = "Stay hidden until the police arrive"
		else:
			s = "Stay hidden until he leaves"
	elif _climb_use.enabled:
		s = "Climb down the fire escape"
	elif bolts == 2:
		s = "Get out the front door"
	elif hunt_state == "pursue" or hunt_time < _run_until:
		s = "Run!"
	elif hunt_state == "script":
		return # one of his moments (a lightning hold, the mirror, a catch): keep the step as it is
	elif bolts == 1:
		s = "Unlock the second deadbolt"
	elif call_made:
		s = "Hide until the police arrive"
	elif hunt_state == "intro":
		s = "Find somewhere to hide" if _read_phone else "Check your phone"
	else:
		s = "Find a way out, or call 911"
	Hud.set_step(s)


func _investigate(p: Vector3, speed: float) -> void:
	if hunt_state in ["pursue", "check", "listen", "script", "intro", "linger"] and not (hunt_state == "intro" and speed > 1.5):
		return
	hunt_state = "go"
	_walk(p, speed)


func _on_noise(pos: Vector3, radius: float) -> void:
	if not hunting or ended:
		return
	if hidden_in != "" and hunt_state == "listen" and _check_spot == hidden_in and pos.distance_to(stalker.global_position) < 3.0:
		_found_hidden() # a gasp right beside him
		return
	if stalker.visible and stalker.global_position.distance_to(pos) <= radius:
		_investigate(pos, 1.8 if radius >= 12.0 else _walk_speed())


func _pursue() -> void:
	if hunt_state != "pursue":
		_log("he sees her")
		_event()
		Audio.stinger(-10.0)
		player.adrenaline = true
	hunt_state = "pursue"
	_ai_repath = 0.0
	stalker.look_at_player = true


func _tick_pursue(delta: float, sees: bool) -> void:
	_ai_repath -= delta
	var d := stalker.global_position.distance_to(player.global_position)
	if player.hidden:
		# Did he see her go in? Then he goes straight to it.
		if _unseen_t < 0.6:
			_start_check(hidden_in, true)
		else:
			hunt_state = "go"
			_walk(_last_known, _walk_speed() + 0.3)
		return
	if sees and d <= stalker.catch_distance + 0.1:
		stalker.stop()
		_on_caught()
		return
	if _unseen_t > 4.0:
		player.adrenaline = false
		hunt_state = "go"
		_walk(_last_known, _walk_speed() + 0.3)
		return
	if _ai_repath <= 0.0:
		_ai_repath = 0.25
		var spd := _rush_speed() if sees and d < 6.0 else 1.6
		stalker.walk_to(_last_known if not sees else player.global_position, spd, true)
		_ai_goal = player.global_position


func _arrive_and_listen() -> void:
	stalker.stop()
	# She is hidden nearby: he stops right beside her spot.
	if hidden_in != "":
		var spot: Dictionary = hide_spots[hidden_in]
		var look: Vector3 = spot["look"]
		if look.distance_to(stalker.global_position) < 3.2:
			_start_check(hidden_in, false)
			return
	hunt_state = "pause"
	_ai_wait = randf_range(2.0, 3.5)
	_silence(2.5)


func _start_check(spot_id: String, saw: bool) -> void:
	if spot_id == "" or not hide_spots.has(spot_id):
		_go_patrol()
		return
	_check_spot = spot_id
	_check_saw = saw
	hunt_state = "check"
	_event()
	var spot: Dictionary = hide_spots[spot_id]
	_log("he checks the %s (%s)" % [spot_id, "saw her" if saw else "passing"])
	_walk(spot["look"], 1.9 if saw else _walk_speed())


func _at_spot() -> void:
	stalker.stop()
	var spot: Dictionary = hide_spots[_check_spot]
	var spos: Vector3 = spot["pos"]
	stalker.face(spos)
	stalker.look_point = spos + Vector3(0, 0.4, 0)
	if _check_saw:
		hunt_state = "script"
		_opening_spot = true
		await wait(randf_range(1.0, 2.0))
		_opening_spot = false
		if not is_inside_tree() or ended:
			return
		if hidden_in == _check_spot:
			_found_hidden()
		else:
			_go_patrol()
		return
	# He stops right beside her and listens. She has to hold her breath.
	hunt_state = "listen"
	_listen_t = 4.0 if Game.settings.chase_assist else 6.0
	_listen_breath = 0.0
	_breath_out_t = 0.0
	_silence(_listen_t)
	if hidden_in == _check_spot:
		Hud.hint("He's right there. Hold {hold_breath}.", 2.5)
		if not _lingered and _check_spot == "bed" and randf() < 0.6:
			_sit_on_bed()


func _tick_listen(delta: float) -> void:
	_listen_t -= delta
	if hidden_in == _check_spot and hidden_in != "":
		var d := stalker.global_position.distance_to(player.global_position)
		if not player.holding_breath and d < 2.3:
			_breath_out_t += delta
			var grace := 1.4 if Game.settings.chase_assist else 0.9
			if _breath_out_t > grace:
				Hud.caption("he hears you breathing", 2.0)
				_found_hidden()
				return
		else:
			_breath_out_t = max(0.0, _breath_out_t - delta)
	if _listen_t <= 0.0:
		stalker.look_point = null
		hunt_state = "script"
		await _stand_if_sitting()
		if not is_inside_tree() or ended or hunt_state != "script":
			return
		stalker.play("Idle")
		_reset_collision()
		_go_patrol()


## Once per hunt: he sits on the bed above her (if she's under it).
## He steps to the bed's edge, turns his back to it and sits: the sit-down move, then the seated
## loop (the two meet exactly, and both start from where he stands, so nothing jumps).
func _sit_on_bed() -> void:
	_lingered = true
	_listen_t += 6.5 # the walk over and sitting down come out of his listening time
	var seat := Vector3(9.25, F, -4.4)
	_set_collision(false)
	stalker.stop()
	# Two slow steps to the bed's edge (moved here, not by walk_to: the hunt's own handler for
	# "he got there" would send him on to the next thing).
	var from := stalker.global_position
	var to := Vector3(seat.x, from.y, seat.z)
	var d := Vector2(to.x - from.x, to.z - from.z).length()
	if d > 0.05:
		var dur := d / 0.7
		stalker.auto_gait = false
		stalker.play("Walk_Formal", 0.3, 0.7 / Stalker.GAIT_SPEED["Walk_Formal"])
		var tw := create_tween().set_parallel()
		tw.tween_property(stalker, "global_position", to, dur)
		tw.tween_property(stalker, "rotation:y", stalker.rotation.y + angle_difference(stalker.rotation.y, atan2(to.x - from.x, to.z - from.z)), 0.3)
		await wait(dur)
		stalker.auto_gait = true
		if not is_inside_tree() or ended or hunt_state != "listen":
			return
	# Turn his back to the bed while the sit-down move begins.
	var turn := create_tween()
	turn.tween_property(stalker, "rotation:y", stalker.rotation.y + angle_difference(stalker.rotation.y, atan2(-1.0, 0.0)), 0.45)
	stalker.play("Sitting_Enter", 0.25)
	await wait(0.85)
	if not is_inside_tree() or ended or hunt_state != "listen" or stalker.current_animation() != "Sitting_Enter":
		return
	Audio.play_at("wood_squeak_01", Vector3(9.4, F + 0.5, -4.4), -4.0, 0.05, 10.0)
	Hud.caption("the bed creaks above you", 2.5)
	await wait(0.45)
	if is_inside_tree() and not ended and hunt_state == "listen" and stalker.current_animation() == "Sitting_Enter":
		stalker.play("Sitting_Idle", 0.1)


## If he's sitting, he stands up properly before he moves on.
func _stand_if_sitting() -> void:
	if not stalker.current_animation().begins_with("Sitting"):
		return
	stalker.play("Sitting_Exit", 0.15)
	await wait(0.95)


func _set_collision(on: bool) -> void:
	for c in stalker.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = not on
	# With nothing to stand on he must not fall: sitting on the bed, he used to drop through the
	# floor and out of the building.
	stalker.pinned = not on


func _reset_collision() -> void:
	_set_collision(true)


## Once per hunt: he stands silent in the doorway of the room she's hiding in, then leaves.
func _maybe_linger_or_patrol() -> void:
	if not _lingered and hidden_in != "" and hunt_time > 50.0:
		var room := room_of(player.global_position)
		if DOORWAYS.has(room):
			_lingered = true
			hunt_state = "script"
			_log("linger in the doorway: " + room)
			_walk(DOORWAYS[room], _walk_speed())
			var t := 0.0
			while is_inside_tree() and not _arrived() and t < 12.0:
				await get_tree().physics_frame
				t += step_dt()
			if not is_inside_tree() or ended:
				return
			stalker.stop()
			stalker.face(player.global_position)
			stalker.look_point = player.global_position + Vector3(0, 0.5, 0)
			_silence(6.0)
			hunt_state = "linger"
			_ai_wait = 6.0
			return
	_go_patrol()


func _found_hidden() -> void:
	if ended or _finding:
		return
	hunt_state = "script"
	_finding = true
	_log("found her: " + hidden_in)
	stalker.stop()
	# One second of nothing at all, then he has her.
	_dead_silence(1.0)
	await wait(1.0)
	_finding = false
	if not is_inside_tree() or ended:
		return
	_reset_collision()
	stalker.play("Idle")
	Audio.stinger(0.0)
	_on_caught()


# ---------------------------------------------------------------- hiding

func _enter_hide(id: String) -> void:
	if hidden_in != "" or ended:
		return
	var spot: Dictionary = hide_spots[id]
	_pre_hide_pos = player.global_position
	hidden_in = id
	(spot["use"] as Interactable).enabled = false
	player.frozen = true
	var pos: Vector3 = spot["pos"]
	var tw := create_tween()
	# Step to the front of it first (where she comes back out), then in: a straight line from
	# beside it went through the closet's side and her view went inside the wall.
	var front: Vector3 = spot["look"] + Vector3(0, 0.05, 0)
	if Vector2(player.global_position.x - front.x, player.global_position.z - front.z).length() > 0.3:
		tw.tween_property(player, "global_position", front, 0.2)
	tw.tween_property(player, "global_position", pos, 0.4)
	await tw.finished
	player.place(pos, float(spot["yaw"]), -6.0)
	player._set_crouch(bool(spot["crouch"]))
	player.eye_override = float(spot.get("eye", -1.0))
	player.hidden = true
	player.frozen = false
	player.move_locked = true
	Audio.play("paper_03" if id == "tub" else "misc_04", -14.0)
	_log("hide: " + id)
	Hud.hint("Hold {hold_breath} to hold your breath.   {Interact} to come out.", 4.0)
	# A camera that can see this room saw her go in.
	for i in CAM_ROOMS.size():
		var rooms: Array = CAM_ROOMS[i]
		if not covered[i] and rooms.has(room_of(pos)) and hunting and hunt_state != "intro":
			_cam_cd[i] = 0.0
			_send_still(i, true)
			if hunt_state in ["patrol", "pause", "go"]:
				hunt_state = "script"
				await wait(randf_range(3.0, 6.0) * (1.3 if Game.settings.chase_assist else 1.0))
				if is_inside_tree() and hidden_in == id and hunt_state == "script":
					_start_check(id, true)
				elif is_inside_tree() and hunt_state == "script":
					_go_patrol()
			break


## E leaves a hiding place whenever she is hidden, except in the scripted moments that take her out
## of it: he is opening the spot he saw her go into, or has found her. (hunt_state "script" alone is
## not one: it also covers his 4.5 s recovery after a struggle, a lightning hold and other pauses.)
func _can_leave_hide() -> bool:
	return player.hidden and not player._struggling and not _overlay_open and not _opening_spot and not _finding and not ended


func _leave_hide() -> void:
	if hidden_in == "":
		return
	var spot: Dictionary = hide_spots[hidden_in]
	var out: Vector3 = spot["look"]
	if stalker.visible and stalker.global_position.distance_to(out) < 1.2:
		out = _pre_hide_pos
	hidden_in = ""
	player.hidden = false
	player.eye_override = -1.0
	player.move_locked = false
	player._set_crouch(false)
	player.place(out + Vector3(0, 0.05, 0), rad_to_deg(player.yaw), 0.0)
	(spot["use"] as Interactable).enabled = true
	player.noise.emit(player.global_position, 3.0)


# ---------------------------------------------------------------- cameras

func _tick_cameras(delta: float) -> void:
	var blink := fmod(hunt_time, 1.4) < 0.18
	for i in CAM_ROOMS.size():
		camera_leds[i].visible = not covered[i] and blink
		_flares[i].visible = not covered[i]
		_cam_cd[i] -= delta * (2.5 if phone.raised else 1.0)
	if hunt_state in ["intro"] or player.hidden:
		return
	var room := room_of(player.global_position)
	for i in CAM_ROOMS.size():
		var rooms: Array = CAM_ROOMS[i]
		if not covered[i] and rooms.has(room) and _cam_cd[i] <= 0.0:
			_cam_cd[i] = 14.0
			_send_still(i, false)
			# He turns and walks toward the room the camera saw her in.
			_investigate(player.global_position, _walk_speed() + 0.35)
			break


## A live still of her, from that camera's viewpoint, in infrared.
func _send_still(i: int, quiet: bool) -> void:
	var me := player.global_position
	var lens: Vector3 = CAM_LENS[i]
	var still := await NoraDouble.photo(self, lens, me + Vector3(0, 0.7, 0), me, player.yaw + PI, Vector2i(270, 360), 70.0, 6.0)
	if not is_inside_tree() or ended:
		return
	phone.receive("unknown", "", _ir(still, i), 0.0)
	if not quiet:
		_log("camera %d saw her (%s)" % [i, room_of(me)])


## Grayscale, grainy, greenish: an infrared camera. Falls back to a card when there is no render.
func _ir(still: Texture2D, i: int) -> Texture2D:
	var stamp := "%s   %s" % [CAM_NAMES[i], Game.clock_text()]
	if still == null:
		return B.render_once(self, Vector2i(270, 360), func(vp: SubViewport):
			var root := Control.new()
			root.size = Vector2(270, 360)
			vp.add_child(root)
			_rect(root, Color(0.06, 0.08, 0.06), Vector2.ZERO, root.size)
			_rect(root, Color(0.14, 0.18, 0.14), Vector2(100, 150), Vector2(60, 160))
			_label(root, stamp, 14, Hud.font_regular, Color(0.75, 0.95, 0.75), Vector2(10, 10), 250)
			_label(root, "● REC", 14, Hud.font_bold, Color(1, 0.2, 0.15), Vector2(210, 330), 60))
	var img := (still as ImageTexture).get_image()
	img.convert(Image.FORMAT_RGB8)
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			var c := img.get_pixel(x, y)
			var l := clampf(c.get_luminance() * 1.6 + randf_range(-0.07, 0.07), 0.0, 1.0)
			var vig := 1.0 - 0.6 * pow(Vector2(float(x) / w - 0.5, float(y) / h - 0.5).length() * 1.4, 2.0)
			l *= vig
			img.set_pixel(x, y, Color(l * 0.78, l, l * 0.8))
	var base := ImageTexture.create_from_image(img)
	return B.render_once(self, Vector2i(w, h), func(vp: SubViewport):
		var root := Control.new()
		root.size = Vector2(w, h)
		vp.add_child(root)
		var tr := TextureRect.new()
		tr.texture = base
		tr.size = root.size
		root.add_child(tr)
		_label(root, stamp, 14, Hud.font_regular, Color(0.9, 1.0, 0.9), Vector2(10, 8), w - 20)
		_label(root, "● REC", 14, Hud.font_bold, Color(1, 0.2, 0.15), Vector2(w - 62, h - 26), 60))


func _cover_camera(i: int) -> void:
	if covered[i]:
		return
	covered[i] = true
	camera_uses[i].enabled = false
	camera_leds[i].visible = false
	_flares[i].visible = false
	Audio.play_at("paper_03", CAM_LENS[i], -8.0)
	player.noise.emit(player.global_position, 4.0)
	_log("covered camera %d" % i)
	_set_objectives()
	if i == 0:
		# His remote session drops: she gets the flashlight back, nearly flat.
		phone.flashlight_disabled = false
		phone.battery = min(phone.battery, 0.15)
		_flash_back = true
		Hud.toast("Remote session interrupted", 3.0)
		Hud.hint("{Flashlight}   flashlight (15%). It makes you easier to see.", 5.0)
	# He stops where he is.
	if stalker.visible and hunt_state in ["patrol", "pause", "go"]:
		stalker.stop()
		hunt_state = "pause"
		_ai_wait = 2.5
	await wait(2.5)
	if not is_inside_tree() or ended:
		return
	var n := covered.count(true)
	var near := stalker.visible and stalker.global_position.distance_to(player.global_position) < 8.0
	if n == 3:
		phone.receive("unknown", "Nora. Come out.", null, 1.2)
		if near:
			Hud.subtitle("Nora. Come out.", 3.0, _evan())
	elif n == 1:
		phone.receive("unknown", "That wasn't very nice.", null, 1.2)
		if near:
			Hud.subtitle("That wasn't very nice.", 3.0, _evan())


func _evan() -> String:
	return "Evan" if revealed else "???"


# ---------------------------------------------------------------- the phone rings

func _tick_ring(delta: float) -> void:
	if ringing:
		_ring_on += delta
		# With "press once instead of holding", one press silences it.
		if Game.settings.get("toggle_holds", false) and Input.is_action_just_pressed("phone_primary"):
			_stop_ring(true)
			return
		if Input.is_action_pressed("phone_primary"):
			_ring_hold += delta
			if _ring_hold >= 1.0:
				_stop_ring(true)
				return
		else:
			_ring_hold = 0.0
		_ring_noise_t -= delta
		if _ring_on > 1.2 and _ring_noise_t <= 0.0:
			_ring_noise_t = 1.0
			_on_noise(player.global_position, 40.0)
		if _ring_on > 12.0:
			_stop_ring(false)
		return
	if _rings_left <= 0 or hunt_state == "intro" or call_made and call_left < 20.0:
		return
	_ring_t -= delta
	# The cruellest time: while she is hiding (the first ring waits for it, up to a point).
	if _ring_t <= 0.0 and (player.hidden or _ring_t < -40.0):
		_start_ring()


func _start_ring() -> void:
	ringing = true
	_rings_left -= 1
	_ring_on = 0.0
	_ring_hold = 0.0
	_ring_noise_t = 0.0
	_ring_t = randf_range(60.0, 85.0)
	_log("the phone rings (%d left)" % _rings_left)
	_event()
	Audio.loop("ring", "ringtone", -1.0, 0.02, "Phone")
	Audio.play("phone_vibrate", -2.0, 0.0, "Phone")
	Hud.notify("Unknown", "Incoming call")
	Hud.hint(("Press" if Game.settings.get("toggle_holds", false) else "Hold") + " {phone_primary} to silence it!", 3.0)
	phone.set_meta("ringing", true) # the hold silences it; it doesn't also take a photo


func _stop_ring(silenced: bool) -> void:
	ringing = false
	phone.remove_meta("ringing")
	Audio.stop_loop("ring", 0.05)
	Hud.hide_notification()
	if silenced:
		Audio.play("switch_02", -14.0)


# ---------------------------------------------------------------- atmosphere

func _tick_atmos(delta: float) -> void:
	_thunder_t -= delta
	if _thunder_t <= 0.0:
		_thunder_t = randf_range(24.0, 42.0)
		_storm_flash(randf_range(0.5, 0.9))
	_hb_t -= delta
	if _hb_t > 0.0:
		return
	_hb_t = 0.25
	var d := stalker.global_position.distance_to(player.global_position) if stalker.visible else 30.0
	var close := clampf((10.0 - d) / 7.0, 0.0, 1.0)
	var chased := hunt_state == "pursue" or hunt_state == "check" and _check_saw
	Audio.set_loop_volume("hb_slow", lerpf(-40.0, -9.0, close) if not chased else -30.0, 0.4)
	Audio.set_loop_volume("hb_fast", -3.0 if chased or d < 3.0 else -60.0, 0.4)
	var breathe := d < 4.0 and not player.holding_breath
	Audio.set_loop_volume("near_breath", -1.0 if breathe else -60.0, 0.6) # close and clear, under the rain
	Audio.set_intensity(0.4 + 0.55 * close)
	Hud.fear = maxf(Hud.fear, close * 0.6)


## A lightning flash through the windows (gentler with the photosensitive setting), then thunder.
func _lightning(strength: float) -> void:
	var calm: bool = Game.settings.photosensitive
	var k := strength * (0.35 if calm else 1.0)
	for i in window_lights.size():
		var l := window_lights[i]
		var base := _base_window_energy[i] if i < _base_window_energy.size() else l.light_energy
		var tw := create_tween()
		tw.tween_property(l, "light_energy", base * (1.0 + 14.0 * k), 0.04)
		tw.tween_property(l, "light_energy", base * 1.5, 0.08)
		if not calm:
			tw.tween_property(l, "light_energy", base * (1.0 + 10.0 * k), 0.04)
		tw.tween_property(l, "light_energy", base, 0.35)
	for ll in lightning_lights:
		var ltw := create_tween()
		var e := lightning_energy * k * float(ll.get_meta("flash_scale", 1.0))
		ltw.tween_property(ll, "light_energy", e, 0.04)
		ltw.tween_property(ll, "light_energy", e * 0.15, 0.08)
		if not calm:
			ltw.tween_property(ll, "light_energy", e * 0.8, 0.04)
		ltw.tween_property(ll, "light_energy", 0.0, 0.4)
	Hud.flash(Color(0.75, 0.82, 1.0), 0.35, 0.25 * k)
	await wait(randf_range(0.5, 1.6))
	Audio.play("thunder_roll" if strength > 0.7 else "thunder_far", -2.0, 0.05, "SFX")


## Silence drop: everything but the rain falls away while he listens.
func _silence(t: float) -> void:
	var bus := AudioServer.get_bus_index("Music")
	if _silence_tw:
		_silence_tw.kill()
	_silence_tw = Audio.create_tween() # outlives a restart, so the music always comes back
	_silence_tw.tween_method(func(v): AudioServer.set_bus_volume_db(bus, v), AudioServer.get_bus_volume_db(bus), _music_db - 28.0, 0.5)
	_silence_tw.tween_interval(maxf(0.5, t - 1.0))
	_silence_tw.tween_method(func(v): AudioServer.set_bus_volume_db(bus, v), _music_db - 28.0, _music_db, 1.5)


func _tick_flashlight(delta: float) -> void:
	if not _flash_back or not phone.flashlight_on:
		return
	_flicker_t -= delta
	if _flicker_t <= 0.0:
		var calm: bool = Game.settings.photosensitive # a slow, shallow dip instead of a stutter
		_flicker_t = randf_range(0.6, 1.4) if calm else randf_range(0.05, 0.5)
		var dip := randf() < 0.15
		phone.flashlight.light_energy = ((2.2 if calm else 0.6) if dip else 3.2) * (1.0 if phone.battery > 0.05 else 0.5)
	phone.battery = maxf(0.0, phone.battery - delta / 400.0)


## He speaks rarely, calmly, and only when he's close.
func _tick_lines(delta: float) -> void:
	_line_t -= delta
	if _line_t > 0.0 or not stalker.visible:
		return
	var d := stalker.global_position.distance_to(player.global_position)
	if d > 8.0:
		return
	var line := ""
	if player.hidden and not player.holding_breath and d < 4.5 and not _lines_said.has("breath"):
		line = "I can hear you breathing."
		_lines_said["breath"] = true
	else:
		for l in EVAN_LINES:
			if not _lines_said.has(l):
				line = l
				break
	if line == "":
		return
	_lines_said[line] = true
	_line_t = randf_range(30.0, 60.0)
	Hud.subtitle(line, 3.0, _evan())
	_event()


## The reflection: once, in the bathroom mirror, lightning shows him right behind her.
func _tick_mirror() -> void:
	if _mirror_done or player.hidden or hunt_state == "pursue" or hunt_state == "check":
		return
	if room_of(player.global_position) != "bath":
		return
	var mp := mirror_fog.global_position
	if player.global_position.distance_to(mp) > 2.6 or not _cam_sees(mp, 22.0, 3.5):
		return
	if stalker.visible and stalker.global_position.distance_to(player.global_position) < 4.0:
		return
	_mirror_done = true
	_event()
	_mirror_scare()


func _mirror_scare() -> void:
	var prev_state := hunt_state
	var prev_pos := stalker.global_position
	var was_visible := stalker.visible
	hunt_state = "script"
	_log("mirror scare")
	var fwd := -player.cam.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var behind := player.global_position - fwd * 0.95
	behind.x = clampf(behind.x, 0.4, 3.3)
	behind.z = clampf(behind.z, -8.1, -4.9)
	behind.y = F
	_set_collision(false)
	stalker.show_at(behind, player.global_position, "Idle")
	stalker.look_at_player = true
	_lightning(1.0)
	Audio.stinger(0.0)
	await wait(0.9)
	if not is_inside_tree() or ended:
		return
	# Gone the moment she turns round.
	_set_collision(true)
	if was_visible:
		stalker.global_position = prev_pos
	else:
		stalker.hide_now()
	await wait(0.2)
	whisper("No. No, no, no.", 2.0)
	if hunt_state == "script":
		hunt_state = prev_state if prev_state != "script" else "patrol"
		if hunt_state == "patrol":
			_go_patrol()


# ================================================================ catches and the reveal

func _on_caught() -> void:
	if ended:
		return
	_catches += 1
	hunt_state = "script"
	stalker.stop()
	_stop_ringing_if_any()
	_event()
	_stalk_d = INF
	if _catches >= 2:
		_log("caught twice: restart from checkpoint")
		hunting = false
		await caught()
		return
	_log("caught once: struggle")
	Hud.set_step("") # held through the reveal and the struggle; "Run!" once she breaks free
	if hidden_in != "":
		# He drags her out of the hiding place.
		var spot: Dictionary = hide_spots[hidden_in]
		(spot["use"] as Interactable).enabled = true
		hidden_in = ""
		player.hidden = false
		player.eye_override = -1.0
		player.move_locked = false
		player._set_crouch(false)
		var out: Vector3 = spot["look"]
		var away_from_him := out - stalker.global_position
		away_from_him.y = 0.0
		if away_from_him.length() < 0.8:
			out += (away_from_him.normalized() if away_from_him.length() > 0.01 else Vector3(1, 0, 0)) * 0.8
		player.place(Vector3(out.x, F + 0.05, out.z), rad_to_deg(player.yaw), 0.0)
	_reset_collision()
	stalker.face(player.global_position)
	stalker.look_at_player = true
	stalker.play("Push", 0.1)
	Hud.flash(Color(0.3, 0, 0), 0.5, 0.6)
	Audio.play("hit_02", 0.0)
	player.look_toward(stalker.global_position + Vector3(0, 1.65, 0), 0.25)
	if not revealed:
		# Hold her still through the reveal: she used to be able to walk off, or slip into a
		# hiding place, in the three seconds before the struggle started.
		player.frozen = true
		await _reveal_moment()
		player.frozen = false
	await player.struggle()
	_run_until = hunt_time + 6.0
	player.set_hurt(15.0)
	stalker.stun(2.5)
	stalker.shove(player.global_position, 1.0)
	# Give her a real head start: he recovers, then searches where he lost her
	# at a walk rather than sprinting straight back after her.
	_last_known = player.global_position
	await wait(4.5)
	if is_inside_tree() and not ended and hunt_state == "script":
		hunt_state = "go"
		_walk(_last_known, _walk_speed())


func _stop_ringing_if_any() -> bool:
	if ringing:
		_stop_ring(false)
		return true
	return false


## The hood falls back in a lightning flash. It's Evan. One calm line.
func _reveal_moment() -> void:
	revealed = true
	_log("REVEAL")
	_lightning(1.0)
	await wait(0.08)
	stalker.set_hood(false)
	stalker.look_at_player = true
	Audio.duck_all(-24.0, 0.2)
	Hud.subtitle(REVEAL_LINE, 4.2, "Evan")
	await wait(3.2)
	Audio.unduck_all(1.0)


## For an exit reached without a catch: his last approach, close, then the line.
func _scripted_reveal(stand: Vector3) -> void:
	if revealed:
		return
	hunt_state = "script"
	stalker.stop()
	_set_collision(true)
	stalker.show_at(stand, player.global_position, "Idle")
	stalker.look_at_player = true
	stalker.set_hood(true)
	await player.look_toward(stand + Vector3(0, 1.65, 0), 0.35)
	await _reveal_moment()
	await wait(0.6)


# ================================================================ the three exits

func _unlock(i: int) -> void:
	if _locks_open[i]:
		return
	_locks_open[i] = true
	# Deferred: player.gd reads its target's prompt again right after a hold completes.
	lock_uses[i].set_deferred("enabled", false)
	Audio.play_at("deadbolt", door_4b.global_position + Vector3(0.45, 1.2 + 0.25 * i, 0.1), -2.0)
	# He hears it.
	_on_noise(door_4b.global_position, 40.0)
	if hunt_state in ["patrol", "pause", "go", "linger"]:
		hunt_state = "go"
		_walk(door_4b.global_position + Vector3(0.45, 0, 1.2), 1.8)
	_log("deadbolt %d open" % i)
	if _locks_open.count(true) == 2:
		door_4b.locked = false
		door_4b.interact.prompt = "Get out"
		whisper("Both locks. Go!", 1.6)


func _on_front_door_opened() -> void:
	if wave == 3 and hunting and not ended:
		_finish("door")


func _force_balcony() -> void:
	balcony_use.enabled = false
	_log("balcony forced")
	Audio.play_at("sliding_door", balcony_door.global_position, -4.0)
	player.noise.emit(player.global_position, 7.0)
	slide_balcony(true, 1.2)
	await wait(1.3)
	_climb_use.enabled = true
	Hud.hint("Out onto the balcony. Climb down.", 3.0)
	if str(Game.flags.get("auto_exit", "")) == "window":
		_place_facing(Vector3(9.8, F + 0.05, 0.4), Vector3(9.8, F + 0.8, 1.3))
	while is_inside_tree() and not ended:
		await get_tree().physics_frame
		if not _climb_use.enabled or room_of(player.global_position) == "balcony":
			break
	if is_inside_tree() and not ended:
		_finish("window")


func _start_call() -> void:
	if call_made:
		return
	call_made = true
	_log("911 call")
	phone.locked_raised = true
	phone.raise()
	_on_noise(player.global_position, 3.0)
	Audio.play("phone_vibrate", -12.0, 0.0, "Phone")
	await wait(1.4)
	Hud.subtitle("911, what's your emergency?", 2.6, "Dispatcher")
	await wait(2.8)
	Hud.subtitle("(whispering) There's a man in my apartment. 31 Marlowe Court, 4B. Please.", 3.6, "Nora")
	await wait(3.8)
	Hud.subtitle("Officers are on the way. Can you get somewhere safe and stay quiet?", 3.4, "Dispatcher")
	await wait(3.6)
	Hud.subtitle("(whispering) He'll hear me.", 2.0, "Nora")
	await wait(2.2)
	Hud.subtitle("Then don't talk. Stay on the line. Help is coming.", 3.0, "Dispatcher")
	await wait(2.0)
	phone.locked_raised = false
	call_left = 150.0
	Audio.loop("sirens", "siren_loop", -48.0, 0.5, "Exterior")
	_set_objectives()
	Hud.hint("Hide. Stay quiet. About two and a half minutes.", 5.0)


func _tick_call(delta: float) -> void:
	if not call_made or call_left <= 0.0:
		return
	call_left -= delta
	var k := 1.0 - clampf(call_left / 150.0, 0.0, 1.0)
	Audio.set_loop_volume("sirens", lerpf(-40.0, -6.0, k), 0.5)
	if call_left <= 0.0:
		_finish("call")


## Over the railing and down the fire escape, along HomeBuild's escape path.
func _climb_down() -> void:
	var pts := escape_path.duplicate()
	if pts.is_empty():
		pts = [Vector3(9.8, F + 0.05, 1.0), ESCAPE_DOWN]
	Hud.fade_out(2.2)
	for q in pts:
		var tw := create_tween()
		tw.tween_property(player, "global_position", q, 0.45)
		Audio.play("fire_escape_step", 0.0)
		await tw.finished
	player.global_position = ESCAPE_DOWN


## An exit is complete: the reveal if it hasn't happened, the escape, then the epilogue.
func _finish(e: String) -> void:
	if ended:
		return
	ended = true
	hunting = false
	ending = e
	Game.flags["ending"] = e
	Game.flags["ending_saved"] = e
	Playtest.event("ending " + str(e))
	_log("ENDING " + e)
	Hud.set_step("")
	_stop_ringing_if_any()
	if _silence_tw:
		_silence_tw.kill()
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), _music_db)
	Audio.set_loop_volume("hb_fast", -60.0, 1.0)
	Audio.set_loop_volume("near_breath", -60.0, 1.0)
	gameplay = false
	_peep_use.enabled = false
	if hidden_in != "":
		_leave_hide()
	player.frozen = true
	match e:
		"door":
			await _scripted_reveal(Vector3(4.4, F, -5.6))
			Audio.play("slam_01", -2.0)
			Hud.caption("a door slams", 1.6)
		"window":
			await _scripted_reveal(Vector3(9.6, F, -1.4))
			await _climb_down()
		"call":
			if not revealed:
				# His last approach: he finds her hiding place, crouches, and says it. Then the police knock.
				var stand := player.global_position + (-player.cam.global_basis.z * Vector3(1, 0, 1)).normalized() * 1.3
				stand.y = F
				await _scripted_reveal(stand)
			Audio.play_at("slam_03", door_4b.global_position + Vector3(0.45, 1.2, -0.5), 2.0, 0.0, 40.0)
			Hud.caption("pounding on the front door", 2.0)
			_clock(23, 51)
			Hud.subtitle("Police! Open the door!", 2.6, "Officer")
			stalker.walk_to(CLOSET_IN, 1.4, true)
			await wait(2.6)
			Audio.play_at("slam_03", door_4b.global_position + Vector3(0.45, 1.2, -0.5), 4.0, 0.0, 40.0)
	checkpoint("c4_end")
	await _epilogue()


# ================================================================ epilogue (§7.5)

func _epilogue() -> void:
	wave = 4
	ended = true
	hunting = false
	gameplay = false
	Game.clock_running = false
	if ending == "":
		ending = str(Game.flags.get("ending", Game.flags.get("ending_saved", "door")))
	Game.flags["ending"] = ending
	_log("epilogue " + ending)
	Hud.set_step("")
	player.frozen = true
	await Hud.fade_out(1.6)
	Hud.set_gameplay_hud(false)
	Audio.stop_all_loops(1.0)
	stalker.hide_now()
	phone.set_flashlight(false)
	phone.locked_raised = false
	if phone.raised:
		phone.lower()
	await wait(1.0)
	match ending:
		"door":
			await _ending_door()
		"window":
			await _ending_window()
		_:
			await _ending_call()
	await _evidence_card()
	await _credits()
	Game.flags["completed"] = true
	Game.save_game()
	Game.go_to("res://scenes/main.tscn", 2.0)


func _strobe(pos: Vector3, rng: float) -> Array:
	var red := B.omni(self, pos, Color(1.0, 0.1, 0.08), 0.0, rng)
	var blue := B.omni(self, pos + Vector3(0.6, 0, 0), Color(0.1, 0.25, 1.0), 0.0, rng)
	var calm: bool = Game.settings.photosensitive
	var tw := create_tween().set_loops(40)
	tw.tween_property(red, "light_energy", 1.6 if calm else 3.0, 0.25 if calm else 0.12)
	tw.tween_property(red, "light_energy", 0.0, 0.25 if calm else 0.12)
	tw.tween_property(blue, "light_energy", 1.6 if calm else 3.0, 0.25 if calm else 0.12)
	tw.tween_property(blue, "light_energy", 0.0, 0.25 if calm else 0.12)
	return [red, blue]


## A: Mr. Lindqvist pulls her in. Later, police lights. "See you soon." → Seen.
func _ending_door() -> void:
	set_power(true)
	door_4b.set_open_instant(true)
	_place_facing(Vector3(4.4, F + 0.05, -9.3), door_4c.global_position + Vector3(0.45, 1.5, 0))
	door_4c.locked = false
	light_4c.light_energy = 2.5
	Hud.fade_in(0.6)
	await wait(0.4)
	door_4c.open(100.0, 0.5)
	Hud.subtitle("In here! Quickly, quickly!", 2.4, "Mr. Lindqvist")
	await wait(2.2)
	await Hud.fade_out(0.6)
	Audio.play("slam_01", -4.0)
	await wait(0.4)
	Audio.play("deadbolt", -6.0)
	await wait(1.6)
	# Later: inside 4C's doorway, looking out at the corridor. Officers, radios, lights.
	_place_facing(door_4c.global_position + Vector3(0.45, 0.05, -0.9), Vector3(4.4, F + 1.5, -8.6))
	_strobe(Vector3(2.0, F + 2.2, -9.2), 9.0)
	_police_radio(-14.0)
	await Hud.title_card("", "Twenty minutes later", 2.0)
	Hud.fade_in(1.5)
	await wait(1.6)
	Hud.subtitle("Apartment's clear, ma'am. Balcony door was open. He went down the fire escape.", 4.0, "Officer")
	await wait(4.4)
	Hud.subtitle("We'll have a car outside all night.", 2.6, "Officer")
	await wait(3.0)
	phone.open_thread("unknown")
	phone.raise()
	await wait(1.0)
	phone.receive("unknown", "See you soon.", null, 1.4)
	await wait(3.2)
	phone.set_received_status("unknown", "Seen")
	Audio.play("msg_in", -18.0, 0.0, "Phone")
	await wait(3.0)
	await Hud.fade_out(2.0)


## B: down the fire escape, onto the street. The rain stops. He's in her bedroom window.
func _ending_window() -> void:
	set_power(true)
	if rain:
		rain.emitting = false
	Audio.set_exterior_cutoff(20000.0, 0.0)
	Audio.loop("city", "city_amb", -16.0, 2.0, "Exterior")
	Audio.loop("sirens", "siren_loop", -26.0, 2.0, "Exterior")
	var win := Vector3(7.6, F + 1.5, 0.0)
	_place_facing(ESCAPE_DOWN + Vector3(-1.2, 0.0, 3.2), win, 32.0)
	stalker.show_at(Vector3(7.6, F, -0.7), Vector3(7.6, F, 3.0), "Idle")
	stalker.set_hood(false)
	stalker.phone_out(true, true)
	stalker.look_at_player = true
	Hud.fade_in(2.0)
	Audio.cut(Audio.play("rain_roof", -21.0), 8.0, 3.0)
	await wait(2.0)
	whisper("The rain's stopped.", 2.2)
	await wait(3.0)
	stalker.play("Yes", 0.3)
	Audio.stinger(-10.0)
	await wait(3.5)
	stalker.play("Idle", 0.3)
	await wait(2.0)
	await Hud.fade_out(2.0)


## Police radios: bursts of chatter with gaps, never the same 2.6 s loop over and over.
var _radio_vol := -60.0
var _radio_on := false

func _police_radio(volume_db: float) -> void:
	_radio_vol = volume_db
	if _radio_on:
		return
	_radio_on = true
	while is_inside_tree():
		Audio.play("police_radio", _radio_vol + randf_range(-3.0, 1.0), 0.07)
		await wait(randf_range(2.8, 6.5))


## C: sirens and torches. He's in the hall closet. Biscuit in her lap. "Session ended."
func _ending_call() -> void:
	set_power(false)
	if rain:
		rain.emitting = true
	Audio.set_exterior_cutoff(20000.0, 0.0)
	Audio.loop("rain", "rain_loop", -14.0, 1.0, "Exterior")
	Audio.loop("sirens", "siren_loop", -12.0, 1.0, "Exterior")
	_police_radio(-12.0)
	_strobe(Vector3(-2.0, 1.6, 6.0), 16.0)
	_strobe(Vector3(3.0, 1.6, 8.0), 16.0)
	# Sitting on the ambulance step across from the entrance, Biscuit on her knees.
	var seat := Vector3(-0.5, 0.17, 8.4)
	_place_facing(seat, Vector3(-2.5, 1.2, 0.0), -10.0)
	player._set_crouch(true)
	biscuit.visible = true
	biscuit.global_position = seat + Vector3(0.0, 0.5, -0.5)
	biscuit.rotation.y = PI * 0.5
	Audio.loop("purr", "cat_purr", -14.0, 1.0, "SFX")
	await Hud.title_card("", "12:09 AM", 1.6)
	Hud.fade_in(1.5)
	await wait(1.5)
	Hud.subtitle("Found him in the hall closet. He didn't even fight.", 3.4, "Officer")
	await wait(3.8)
	Hud.subtitle("You did everything right, Nora.", 2.6, "Officer")
	await wait(3.2)
	Audio.play("phone_vibrate", -8.0, 0.0, "Phone")
	Hud.notify("Remote support", "Remote support session active.")
	await wait(3.4)
	Audio.play("phone_vibrate", -12.0, 0.0, "Phone")
	Hud.notify("Remote support", "Session ended.")
	await wait(3.6)
	await Hud.fade_out(2.0)
	Audio.stop_loop("purr", 1.5)


func _evidence_card() -> void:
	Hud.black(true)
	Audio.stop_all_loops(1.5)
	await wait(1.0)
	var n := Game.evidence.size()
	if n >= 5:
		var how := "Police found Evan Marsh in her hall closet. Nora's photos showed them everything else." if ending == "call" \
			else "Nora's photos led police to Evan Marsh. He was arrested two days later at his apartment."
		await Hud.title_card("%d of %d pieces of evidence" % [n, Game.EVIDENCE_TOTAL],
			how + " He was convicted of stalking and unlawful surveillance. Nora moved to be closer to Jess.", 7.0)
	else:
		var why := "Evan Marsh was charged with trespassing and released on bail. Without enough evidence, the stalking charges were dropped." if ending == "call" \
			else "Evan Marsh was questioned and released. Without enough evidence, no charges were filed."
		await Hud.title_card("%d of %d pieces of evidence" % [n, Game.EVIDENCE_TOTAL], why, 5.0)
		await wait(1.6)
		Audio.play("phone_vibrate", -4.0, 0.0, "Phone")
		Hud.notify("Unknown", "Miss me?")
		await wait(4.0)
		Hud.hide_notification()
		await wait(1.0)


func _credits() -> void:
	Audio.loop("credits", "home_warm", -18.0, 3.0, "Music")
	await Hud.title_card("SEEN", "", 3.0)
	await Hud.title_card("Made with Godot Engine", "", 2.4)
	await Hud.title_card("Models, textures and skies", "Poly Haven and ambientCG (CC0)", 2.6)
	await Hud.title_card("People and animation", "MakeHuman (CC0) · Quaternius Universal Animation Library (CC0)", 2.6)
	await Hud.title_card("Sound", "OpenGameArt contributors (CC0), and sounds made for this game", 2.6)
	await Hud.title_card("Full credits are in the main menu", "", 2.0)
	await Hud.title_card("If someone is watching you, you're not overreacting.", "The Support page in the main menu lists stalking helplines.", 6.0)
	Audio.stop_loop("credits", 2.0)


# ================================================================ the scare pass (docs/SCARE-PASS.md)

## Something happened: the unscripted moments wait for 40-90 s of nothing.
func _event() -> void:
	_quiet_t = 0.0
	_quiet_need = randf_range(40.0, 90.0)


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _later_hint(text: String, duration: float, delay: float) -> void:
	await wait(delay)
	if is_inside_tree() and not ended:
		Hud.hint(text, duration)


func _later_whisper(text: String, duration: float, delay: float) -> void:
	await wait(delay)
	if is_inside_tree() and not ended:
		whisper(text, duration)


func _has_sound(sound: String) -> bool:
	for pat: String in [Audio.SYNTH, Audio.SFX_OGG, Audio.SFX_WAV]:
		if ResourceLoader.exists(pat % sound):
			return true
	return false


# ---------------------------------------------------------------- the peephole (item 3)

## The peephole: a fisheye look at the corridor from just outside 4B, for about three seconds or
## until she looks away or presses E. Empty; black once, after the knock; dark in the hunt.
func _peephole() -> void:
	if _peeping or _overlay_open or not gameplay or ended:
		return
	_peeping = true
	_peep_use.enabled = false
	var kind := "empty"
	if wave >= 3:
		kind = "dark"
	elif _knock_state == "knocked":
		kind = "covered"
	_log("peephole: " + kind)
	Audio.play_at("peephole_slide", _peep_use.global_position, -12.0, 0.05, 6.0)
	player.move_locked = true
	# The door's own prompt sits behind the peephole: E closes the view, it doesn't try the door.
	var door_was := door_4b.interact.enabled
	door_4b.interact.enabled = false
	await _peep_show(kind)
	if not is_inside_tree():
		return
	var yaw0 := player.yaw
	var pitch0 := player.pitch
	var t := 0.0
	var dur := 4.7 if kind == "covered" else 3.0
	var pulled := false
	while is_inside_tree() and t < dur:
		await get_tree().process_frame
		if get_tree().paused:
			continue   # the view waits under the pause menu
		t += get_process_delta_time()
		if kind == "covered" and _peep_mat:
			if t < 1.5:
				# Something soft pressed to the glass outside, shifting very slightly.
				_peep_mat.set_shader_parameter("offset", Vector2(sin(t * 2.3), cos(t * 1.7)) * 0.03)
			elif not pulled:
				pulled = true
				_peep_pull_away()
		var turned := absf(wrapf(player.yaw - yaw0, -PI, PI)) + absf(player.pitch - pitch0)
		var moving := Input.get_vector("move_left", "move_right", "move_forward", "move_back").length() > 0.3
		var max_turn := deg_to_rad(22.0 if kind == "covered" and not pulled else 9.0)
		if t > 0.35 and (Input.is_action_just_pressed("interact") or turned > max_turn or moving):
			break
		if ended or player._struggling or not gameplay:
			break
	_peep_close()
	if not player.hidden:
		player.move_locked = false
	_peeping = false
	if kind == "covered":
		_knock_state = "seen"
		if pulled:
			_later_whisper("Someone was right there. Right up against the door.", 3.2, 1.0)
		else:
			_later_whisper("Something's over it. Something's covering it.", 2.8, 0.6)
	elif not _peeked:
		_later_whisper("The corridor lights are out too." if kind == "dark" else "Nobody. Of course there's nobody.", 2.6, 0.5)
	_peeked = true
	await wait(0.35)
	if not is_inside_tree():
		return
	if not ended:
		door_4b.interact.enabled = door_was
	if not ended and gameplay:
		_peep_use.enabled = true


## The only jump scare the pass adds: whatever was over the lens pulls away, and the corridor is empty.
func _peep_pull_away() -> void:
	_log("peephole: it pulls away")
	_event()
	var mat := _peep_mat
	var tw := create_tween()
	tw.tween_method(func(v: Vector2): mat.set_shader_parameter("offset", v), Vector2(0.03, 0.0), Vector2(2.8, -0.5), 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	Audio.stinger(-3.0)
	player.shake(0.6)
	Hud.fear = maxf(Hud.fear, 0.9)


## Render the corridor from outside the door and put it up full screen through the lens shader.
func _peep_show(kind: String) -> void:
	_peep_close()
	var tex: Texture2D = await _snapshot(PEEP_FROM, PEEP_FROM + Vector3(0.0, -0.15, -1.5), Vector2i(640, 640), 118.0, 1.2 if kind == "dark" else 2.1)
	if not is_inside_tree():
		return
	if tex == null: # no renderer (headless)
		var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
		img.fill(Color(0.01, 0.01, 0.012) if kind == "dark" else Color(0.1, 0.09, 0.08))
		tex = ImageTexture.create_from_image(img)
	_peep_layer = CanvasLayer.new()
	_peep_layer.layer = 40
	add_child(_peep_layer)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peep_layer.add_child(dim)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_peep_mat = B.shader_mat("res://shaders/peephole.gdshader", {"cover": 1.0 if kind == "covered" else 0.0, "brightness": float(Game.settings.get("brightness", 1.0))})
	tr.material = _peep_mat
	_peep_layer.add_child(tr)


func _peep_close() -> void:
	if is_instance_valid(_peep_layer):
		_peep_layer.queue_free()
	_peep_layer = null
	_peep_mat = null


## Wave 2: three knocks at her door, and nobody answers. The next look through the peephole is black.
func _knock() -> void:
	_knock_state = "knocked"
	_log("a knock at the door")
	_event()
	Audio.play_at("door_knock", door_4b.global_position + Vector3(0.45, 1.3, -0.25), -2.0, 0.0, 30.0)
	Hud.caption("three knocks at the front door", 2.5)
	for line in [["...Hello?", 1.6, 2.6], ["Who's there?", 1.8, 3.4]]:
		await wait(float(line[2]))
		if not is_inside_tree() or _knock_state != "knocked":
			return
		whisper(str(line[0]), float(line[1]))
	await wait(3.0)
	if not is_inside_tree() or _knock_state != "knocked":
		return
	Hud.caption("no answer", 2.0)
	if not _peeked:
		Hud.hint("The front door has a peephole.", 4.0)
	await wait(90.0)
	if is_inside_tree() and _knock_state == "knocked":
		_knock_state = "missed" # he doesn't wait forever


# ---------------------------------------------------------------- his alert, no message (item 2)

func _phantom_alert() -> void:
	_phantom_done = true
	_event()
	var snd := "unknown_alert" if _has_sound("unknown_alert") else "msg_in"
	_log("his message alert, and no message (%s)" % snd)
	Audio.play(snd, -6.0, 0.0, "Phone")
	await wait(2.4)
	if is_inside_tree() and not ended:
		whisper("...Nothing. There's no new message.", 2.8)


# ---------------------------------------------------------------- lightning: closer every time (item 1)

## A lightning flash in the hunt. A flash that shows him always shows him closer than the last one
## did, and he holds still for it; between flashes he moves. If he would be seen farther away
## (or no closer spot on his way to her is in her view), the storm waits a few seconds.
func _storm_flash(strength: float) -> void:
	_last_flash_t = hunt_time
	if _coat_state == "fake" and _coat_in_view():
		_coat_real()
	if hunt_time - _stalk_t > 45.0:
		_stalk_d = INF # a new run of flashes
	var seen := stalker.visible and hunt_state != "intro" and stalker.is_seen_by(player.cam, 16.0)
	if seen:
		var d := _flat_dist(stalker.global_position, player.global_position)
		if d > _stalk_d - 0.4:
			var spot := Vector3.INF
			if not player.hidden and hunt_state not in ["check", "listen", "script"]:
				spot = _stalk_spot(_stalk_d - randf_range(0.9, 1.6))
			if spot == Vector3.INF:
				_thunder_t = randf_range(2.0, 4.0)
				return
			stalker.global_position = spot
			stalker.velocity = Vector3.ZERO
			d = _flat_dist(spot, player.global_position)
		_stalk_d = d
		_stalk_t = hunt_time
		_hold_for_flash(d)
	_lightning(strength)


## He stands still through the flash, facing her; afterwards he comes on towards where she was.
func _hold_for_flash(d: float) -> void:
	var prev := hunt_state
	_log("lightning shows him, %.1f m away" % d)
	if prev in ["check", "listen", "script", "intro"]:
		return
	hunt_state = "script"
	stalker.stop()
	stalker.face(player.global_position)
	stalker.look_at_player = true
	await wait(1.1)
	if not is_inside_tree() or ended or hunt_state != "script":
		return
	if d < 4.5:
		_stalk_d = INF # this close, the run of flashes is over
	if prev == "pursue":
		hunt_state = "pursue"
		_ai_repath = 0.0
		return
	stalker.look_at_player = false
	hunt_state = "go"
	_walk(player.global_position, _walk_speed())
	if _stalk_d < INF:
		_thunder_t = minf(_thunder_t, randf_range(8.0, 13.0))


## A floor point on his way to her, about `target_d` from her (never nearer than 3 m), where she
## would see him. Vector3.INF if there isn't one.
func _stalk_spot(target_d: float) -> Vector3:
	var near := 3.5 if Game.settings.chase_assist else 3.0
	if target_d < near:
		return Vector3.INF
	var me := player.global_position
	var path := NavigationServer3D.map_get_path(stalker.agent.get_navigation_map(), stalker.global_position, me, true)
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		var n := maxi(1, int(a.distance_to(b) / 0.25))
		for k in n + 1:
			var q := a.lerp(b, float(k) / n)
			var qd := _flat_dist(q, me)
			if qd > target_d:
				continue
			if qd < near:
				return Vector3.INF
			if _seen_at(q):
				return Vector3(q.x, F, q.z)
	return Vector3.INF


## Would the player camera see a man standing at `q`? (Stalker.is_seen_by, for a point.)
func _seen_at(q: Vector3) -> bool:
	var c := player.cam
	var chest := Vector3(q.x, F + 1.2, q.z)
	if c.is_position_behind(chest):
		return false
	var sp := c.unproject_position(chest)
	var vs := c.get_viewport().get_visible_rect().size
	if sp.x < 0.0 or sp.y < 0.0 or sp.x > vs.x or sp.y > vs.y:
		return false
	var space := get_world_3d().direct_space_state
	for hh: float in [1.2, 1.6]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(c.global_position, Vector3(q.x, F + hh, q.z), 1)).is_empty():
			return true
	return false


# ---------------------------------------------------------------- the coat in the hall (item 5)

func _coat_in_view(max_d := 7.5) -> bool:
	return hall_coat.visible and _cam_sees(COAT_HEAD, 34.0, max_d) and player.cam.global_position.distance_to(COAT_HEAD) > 1.4


func _tick_coat(delta: float) -> void:
	match _coat_state:
		"":
			var calm := hunt_state in ["patrol", "pause", "go"] and not player.hidden and not phone.flashlight_on
			var him := stalker.visible and (stalker.global_position.distance_to(COAT_HEAD) < 4.0 or stalker.is_seen_by(player.cam, 20.0))
			if hunt_time < 25.0 or hunt_time - _last_flash_t < 6.0 or not calm or him or not _coat_in_view():
				_coat_t = 0.0
				return
			_coat_t += delta
			if _coat_t > 0.5:
				_coat_fake()
		"fake":
			if player.cam.global_position.distance_to(COAT_HEAD) < 1.5 and _cam_sees(COAT_HEAD, 40.0, 1.6):
				_coat_real() # close enough to touch it
		"real":
			if not _cam_sees(COAT_HEAD, 75.0, 30.0) and player.global_position.distance_to(COAT_HEAD) > 3.0:
				hall_coat.visible = false
				_coat_state = "gone"
				_log("the coat is gone from its hook")
		"gone":
			if not _coat_gone_seen and player.global_position.distance_to(COAT_HEAD) < 3.2 and _cam_sees(COAT_HEAD, 30.0, 3.4):
				_coat_gone_seen = true
				_event()
				whisper("My coat. Where's my coat?", 2.6)


## The first flash once she looks up the hall: her coat stays black while everything round it
## lights up, so for an instant a hooded man is standing by the door. No sting: just him, there.
func _coat_fake() -> void:
	_coat_state = "fake"
	_log("lightning: a man in the hall (her coat)")
	_event()
	_last_flash_t = hunt_time
	_coat_silhouette(true)
	_lightning(0.9)
	Hud.fear = maxf(Hud.fear, 0.75)
	await wait(0.9)
	_coat_silhouette(false)
	if is_inside_tree() and not ended:
		_thunder_t = minf(_thunder_t, randf_range(5.0, 8.0))


## The next flash she sees it in (or walking right up to it): it's her coat.
func _coat_real() -> void:
	_coat_state = "real"
	_log("it's only her coat")
	_event()
	_later_whisper("It's my coat. It's only my coat.", 2.6, 0.8)


## Her coat out of the lightning's reach (on its own render layer, which the storm's lights skip),
## or back to normal.
func _coat_silhouette(on: bool) -> void:
	for c in hall_coat.find_children("*", "VisualInstance3D", true, false):
		(c as VisualInstance3D).layers = LAYER_COAT if on else 1
	var lights: Array[Light3D] = []
	lights.append_array(window_lights)
	lights.append_array(lightning_lights)
	for l in lights:
		if on:
			l.light_cull_mask &= ~LAYER_COAT
		else:
			l.light_cull_mask |= LAYER_COAT


# ---------------------------------------------------------------- the TV comes on (item 9)

func _tick_tv() -> void:
	if _tv_done or hunt_time < 45.0 or _quiet_t < 10.0 or player.hidden or hunt_state not in ["patrol", "pause", "go"]:
		return
	if stalker.visible and _flat_dist(stalker.global_position, player.global_position) < 5.0:
		return
	var i := _tv_camera(room_of(player.global_position))
	if i < 0:
		return
	_tv_done = true
	_tv_event(i)


## Which of his cameras shows the room she's in. In the living room it's the one behind her as she
## faces the TV, so the picture has her back in it and the TV beyond her. -1 if none can.
func _tv_camera(room: String) -> int:
	if room == "hall":
		return -1 if covered[0] else 0
	if room != "living":
		return -1
	var me := player.global_position
	var best := -1
	var best_score := -2.0
	for i: int in [0, 2]:
		if covered[i]:
			continue
		var lens: Vector3 = CAM_LENS[i]
		var a := Vector3(me.x - lens.x, 0.0, me.z - lens.z).normalized()
		var b := Vector3(TV_CENTER.x - me.x, 0.0, TV_CENTER.z - me.z).normalized()
		if a.dot(b) > best_score:
			best_score = a.dot(b)
			best = i
	return best


## The TV switches itself on to a still from his camera of the room she's in, now. Then off.
func _tv_event(i: int) -> void:
	var in_living := room_of(player.global_position) == "living"
	_log("the TV turns itself on (camera %d)" % i)
	_event()
	await _tv_show(i)
	if not is_inside_tree():
		return
	await wait(1.4)
	if is_inside_tree() and not ended:
		whisper("That's me. That's me, right now." if in_living else "That's the hall. That's me.", 2.6)
	await wait(2.6)
	if not is_inside_tree():
		return
	_tv_off()
	if hunting and not ended:
		_investigate(player.global_position, _walk_speed())


func _tv_show(i: int) -> void:
	var me := player.global_position
	var lens: Vector3 = CAM_LENS[i]
	var at := me + Vector3(0, 0.9, 0)
	if room_of(me) == "living":
		at = me.lerp(TV_CENTER, 0.45) + Vector3(0, 0.35, 0)
	var still := await NoraDouble.photo(self, lens, at, me, player.yaw + PI, Vector2i(400, 225), 76.0, 16.0)
	if not is_inside_tree():
		return
	var mat := B.shader_mat("res://shaders/cctv.gdshader", {"feed": _ir(still, i), "static_amount": 1.0, "brightness": 1.25, "seed": 4.0})
	tv_screen.material_override = mat
	tv_screen.visible = true
	tv_glow.visible = true
	tv_glow.light_energy = 0.0
	Audio.play_at("tv_on", TV_CENTER, -3.0, 0.0, 22.0)
	Hud.caption("the TV switches on by itself", 2.2)
	var tw := create_tween()
	tw.tween_method(func(v: float): mat.set_shader_parameter("static_amount", v), 1.0, 0.04, 0.6)
	tw.parallel().tween_property(tv_glow, "light_energy", 0.9, 0.3)


func _tv_off() -> void:
	if not tv_screen.visible:
		return
	Audio.play_at("tv_off", TV_CENTER, -6.0, 0.0, 22.0)
	tv_screen.visible = false
	tv_glow.visible = false


# ---------------------------------------------------------------- small unscripted moments (item 7)

## Waves 2-3: after 40-90 s with nothing happening, one small thing, each at most once.
func _tick_moments(delta: float) -> void:
	_tick_fridge(delta)
	var spd := Vector2(player.velocity.x, player.velocity.z).length()
	var stopped := false
	if spd > 0.7:
		_walk_t += delta
	elif spd < 0.15:
		stopped = _walk_t > 1.2
		_walk_t = 0.0
	if wave < 2 or wave > 3 or ended or _overlay_open or _peeping or player.frozen or not gameplay:
		return
	_quiet_t += delta
	if _quiet_t < _quiet_need:
		return
	var opts := ["lamp", "fridge", "creak"]
	opts.shuffle()
	for k: String in opts:
		if not _moments.has(k) and _try_moment(k, stopped):
			_moments[k] = true
			_log("moment: " + k)
			_event()
			return


func _try_moment(k: String, stopped: bool) -> bool:
	var me := player.global_position
	var room := room_of(me)
	match k:
		"lamp":
			# A lamp clicks on in another room (the bedroom's first). If they're all on, the bedroom
			# lamp clicks off, and on again.
			if wave != 2 or not power_on:
				return false
			for i: int in [1, 0, 2]:
				var lp := lamp_uses[i].global_position
				var lroom := room_of(lp)
				if lroom == room or _cam_sees(lp, 70.0, 30.0):
					continue
				if not lamp_on[i]:
					set_lamp(i, true)
					Audio.play_at("switch_01", lp, -3.0, 0.02, 20.0)
					Hud.caption("a click, in the %s" % ROOM_WORDS.get(lroom, "next room"), 2.4)
					_later_whisper("I didn't turn that on.", 2.4, 2.6)
					return true
				if i == 1:
					_lamp_off_on(i)
					return true
			return false
		"fridge":
			# The fridge door ajar, its light falling across the kitchen floor.
			if wave != 2 or not power_on or _fridge_open_t >= 0.0 or me.distance_to(FRIDGE_FRONT) < 3.5 or _cam_sees(FRIDGE_FRONT, 65.0, 30.0):
				return false
			set_fridge_ajar(true, 1.6)
			_fridge_use.enabled = true
			_fridge_open_t = 0.0
			_fridge_beep_t = 25.0
			return true
		"creak":
			# A floorboard in the hall, just after she stops walking.
			if not stopped:
				return false
			var cp := HALL_CREAK
			if room == "hall":
				var back := player.global_basis.z
				back.y = 0.0
				cp = me + back.normalized() * 1.4
				cp.x = clampf(cp.x, 3.8, 5.0)
				cp.z = clampf(cp.z, -8.1, -4.8)
			var dd := _flat_dist(me, cp)
			if dd < 0.9 or dd > 7.0 or (stalker.visible and stalker.global_position.distance_to(cp) < 5.0):
				return false
			Audio.play_at("wood_squeak_01", cp + Vector3(0, 0.1, 0), -8.0, 0.1, 14.0)
			Hud.caption("a floorboard creaks in the hall", 2.2)
			return true
	return false


## The lamp in another room goes off, and a moment later on again.
func _lamp_off_on(i: int) -> void:
	var lp := lamp_uses[i].global_position
	set_lamp(i, false)
	Audio.play_at("switch_01", lp, -3.0, 0.02, 20.0)
	Hud.caption("a click, in the %s" % ROOM_WORDS.get(room_of(lp), "next room"), 2.2)
	await wait(1.7)
	if not is_inside_tree() or not power_on or wave != 2:
		return
	set_lamp(i, true)
	Audio.play_at("switch_01", lp, -4.0, 0.02, 20.0)
	Hud.caption("click", 1.4)
	_later_whisper("Someone's in there.", 2.4, 1.6)


func _tick_fridge(delta: float) -> void:
	if _fridge_open_t < 0.0:
		return
	var first := _fridge_beep_t > 20.0
	_fridge_open_t += delta
	_fridge_beep_t -= delta
	if _fridge_beep_t <= 0.0:
		_fridge_beep_t = 4.0
		Audio.play_at("fridge_beep", FRIDGE_FRONT, -14.0, 0.0, 14.0)
		if first:
			Hud.caption("the fridge beeps: its door is open", 2.2)


func _close_fridge() -> void:
	_fridge_use.enabled = false
	_fridge_open_t = -1.0
	set_fridge_ajar(false, 0.5)
	Audio.play_at("door_close_01", FRIDGE_FRONT, -14.0, 0.05, 10.0)
	whisper("I closed that. I know I closed that.", 2.6)


func _shut_fridge_now() -> void:
	_fridge_use.enabled = false
	_fridge_open_t = -1.0
	fridge_door.rotation.y = 0.0
	fridge_inner.visible = false
	fridge_light.visible = false


# ---------------------------------------------------------------- his sounds, close (item 8)

## Within 2 m and out of her sight (behind her, or outside her hiding place): slow breathing.
func _tick_his_breath(delta: float) -> void:
	_breath_cd -= delta
	if _breath_cd > 0.0 or not stalker.visible or hunt_state == "intro":
		return
	if _flat_dist(stalker.global_position, player.global_position) > 2.0 or absf(stalker.global_position.y - player.global_position.y) > 2.0:
		return
	if not player.hidden and stalker.is_seen_by(player.cam, 3.0):
		return
	_breath_cd = randf_range(5.5, 7.5)
	var br := Audio.play_at("breath_slow", stalker.global_position + Vector3(0, 1.62, 0), -4.0, 0.0, 9.0)
	Hud.caption("slow breathing, right next to you", 2.2)
	if br:
		br.pitch_scale = randf_range(0.8, 0.86) # deeper and slower: a man, close


## His bare feet on her floor: soft and sticky, nothing like her shoes.
func _tick_bare_steps(delta: float) -> void:
	if wave < 3 or not stalker.visible or stalker.footsteps:
		_step_acc = 0.0
		return
	var hs := Vector2(stalker.velocity.x, stalker.velocity.z).length()
	if hs < 0.3 or room_of(stalker.global_position) == "out":
		_step_acc = 0.0
		return
	_step_acc += delta * hs
	if _step_acc >= 0.72:
		_step_acc = 0.0
		_step_i = (_step_i + 1 + randi() % 5) % 6
		Audio.play_at("bare_step_%d" % _step_i, stalker.global_position + Vector3(0, 0.05, 0), -4.0 if hs < 2.0 else 1.0, 0.06, 16.0)
		# For players who can't hear them: where his steps are, now and then, not every step.
		_step_caption_cd -= 0.72 / maxf(hs, 0.3)
		if _step_caption_cd <= 0.0:
			_step_caption_cd = 7.0
			var near := stalker.global_position.distance_to(player.global_position) < 4.0
			var where: String = ROOM_WORDS.get(room_of(stalker.global_position), "next room")
			Hud.caption(("%s footsteps, close, in the %s" if near else "%s footsteps in the %s") % ["running" if hs >= 2.0 else "bare", where], 2.0)


## Total silence for `t` seconds: music, ambience, effects and the phone. Restored by a tween on
## the Audio autoload, so a scene change can't leave the game mute.
func _dead_silence(t: float) -> void:
	if _silence_tw:
		_silence_tw.kill()
	var buses := ["Music", "Ambience", "SFX", "Phone"]
	var was := {}
	for b: String in buses:
		var bi := AudioServer.get_bus_index(b)
		was[b] = AudioServer.get_bus_volume_db(bi)
		AudioServer.set_bus_volume_db(bi, -80.0)
	was["Music"] = _music_db
	var tw := Audio.create_tween()
	tw.tween_interval(t)
	tw.tween_callback(func():
		for b: String in buses:
			AudioServer.set_bus_volume_db(AudioServer.get_bus_index(b), float(was[b])))


# ---------------------------------------------------------------- the deadbolts in the hunt (item 6)

## Each deadbolt is a hold that slips back when she lets go, and takes longer while he's within 6 m.
func _tick_bolts(delta: float) -> void:
	var near := stalker.visible and _flat_dist(stalker.global_position, player.global_position) < 6.0
	for i in lock_uses.size():
		var u := lock_uses[i]
		if _locks_open[i] or not u.enabled:
			_bolt_prog[i] = 0.0
			_bolt_held[i] = false
			continue
		u.hold_time = 3.4 if near else 2.0
		var held := player._target == u and (Input.is_action_pressed("interact") or player._hold_auto)
		if held:
			# Pick up from wherever the bolt has slid back to.
			if player._hold < _bolt_prog[i]:
				player._hold = _bolt_prog[i]
			_bolt_prog[i] = maxf(_bolt_prog[i], player._hold)
		else:
			if _bolt_held[i] and _bolt_prog[i] > 0.12:
				Audio.play_at("bolt_slip", u.global_position, -8.0, 0.05, 12.0)
			_bolt_prog[i] = maxf(0.0, _bolt_prog[i] - delta * 0.45)
		_bolt_held[i] = held


# ---------------------------------------------------------------- dev gallery helpers

## The peephole view of `kind` ("empty", "covered", "dark") held on screen; `pull` from 0 (pressed to
## the glass) to 1 (gone) for the covered one. _peep_close() takes it down.
func debug_peephole(kind: String, pull := 0.0) -> void:
	await _peep_show(kind)
	if _peep_mat and kind == "covered":
		_peep_mat.set_shader_parameter("offset", Vector2(2.8, -0.5) * pull)


## The TV on, showing camera `i`'s still of wherever the player is.
func debug_tv(i: int) -> void:
	await _tv_show(i)


# ================================================================ test hooks

## Jump straight to the hunt (dev tools).
func debug_skip_to_hunt() -> void:
	Game.checkpoint = "c4_hunt"
	Game.save_game()
	Game.go_to(Game.chapter_scene("home"), 0.2)


## Complete an exit at once (dev tools): "door", "window" or "call".
func debug_take_exit(e: String) -> void:
	if not hunting:
		return
	_finish(e)


func perf_fades() -> Vector2:
	return Vector2(22.0, 9.0)
