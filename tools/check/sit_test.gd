extends Node
## Dev tool: starts Chapter 4's hunt, puts Evan beside the bed and runs his sit on the bed and
## his standing up, printing his animation and position as it goes.
var level: Node

func _ready():
	Game.new_game()
	Game.chapter = "home"
	Game.checkpoint = "c4_hunt"
	Game.settings.content_note_seen = true
	level = load("res://scenes/home.tscn").instantiate()
	get_tree().root.add_child.call_deferred(level)
	(func(): get_tree().current_scene = level).call_deferred()
	var st: Stalker = null
	for i in 240:
		await get_tree().create_timer(0.5).timeout
		if level.get("hunt_state") in ["patrol", "pause"]:
			break
	print("SIT hunt is ", level.hunt_state)
	st = level.stalker
	var F: float = level.F
	level._enter_hide("tub")
	await get_tree().create_timer(2.0).timeout
	print("SIT hidden in ", level.hidden_in)
	level._check_spot = "bed"
	level.hunt_state = "listen"
	level._listen_t = 20.0
	st.show_at(Vector3(9.4, F, -2.9), Vector3(9.95, F, -4.4), "Idle")
	level._sit_on_bed()
	for i in 20:
		await get_tree().create_timer(0.25).timeout
		print("SIT t=%.2f state %s anim %s mode %d pos %s yaw %.0f" % [i * 0.25 + 0.25, level.hunt_state, st.current_animation(), st.mode, st.global_position.snapped(Vector3.ONE * 0.01), rad_to_deg(st.rotation.y)])
	level._listen_t = 0.0
	for i in 10:
		await get_tree().create_timer(0.25).timeout
		print("STAND t=%.2f state %s anim %s mode %d pos %s" % [i * 0.25 + 0.25, level.hunt_state, st.current_animation(), st.mode, st.global_position.snapped(Vector3.ONE * 0.01)])
	get_tree().quit()
