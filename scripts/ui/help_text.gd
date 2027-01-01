class_name HelpText
## Text shared by the main menu and the pause menu: the controls and the content note.

const CONTENT_NOTE := "SEEN depicts stalking, covert surveillance (spyware and hidden cameras), home intrusion, threat of violence, and sudden loud scares. It contains no sexual violence and no gore.\n\nA Support page in the main menu lists stalking and domestic-violence helplines.\n\nYou can turn down jump-scare volume, reduce flashing lights and change other comfort options in Settings."

const CONTROLS := """[table=3]\
[cell][b]Action[/b]          [/cell][cell][b]Keyboard and mouse[/b]          [/cell][cell][b]Controller[/b][/cell]\
[cell]Move[/cell][cell]{move_forward} {move_left} {move_back} {move_right} or arrow keys[/cell][cell]Left stick[/cell]\
[cell]Look[/cell][cell]Mouse[/cell][cell]Right stick[/cell]\
[cell]Use, open, pick up[/cell][cell]{interact} (hold for some things)[/cell][cell]A (hold for some things)[/cell]\
[cell]Run[/cell][cell]{sprint} (hold)[/cell][cell]Left trigger (hold)[/cell]\
[cell]Walk quietly[/cell][cell]{slow_walk} (hold)[/cell][cell]Tilt the left stick gently, or press it in (hold)[/cell]\
[cell]Crouch[/cell][cell]{crouch}[/cell][cell]B[/cell]\
[cell]Look behind you[/cell][cell]{look_back} (hold)[/cell][cell]Right stick, pressed in (hold)[/cell]\
[cell]Hold your breath (hiding)[/cell][cell]{hold_breath} (hold)[/cell][cell]X (hold)[/cell]\
[cell]Flashlight[/cell][cell]{flashlight}[/cell][cell]D-pad up[/cell]\
[cell]Phone: raise / lower[/cell][cell]{phone}[/cell][cell]Y[/cell]\
[cell]Phone camera: open / close[/cell][cell]Right mouse[/cell][cell]Right trigger[/cell]\
[cell]Take a photo (in the camera)[/cell][cell]Left mouse[/cell][cell]Right bumper[/cell]\
[cell]Screenshot a message[/cell][cell]Left mouse[/cell][cell]Right bumper[/cell]\
[cell]Send a reply[/cell][cell]{interact} or left mouse[/cell][cell]A or right bumper[/cell]\
[cell]Silence a ringing phone[/cell][cell]Left mouse (hold)[/cell][cell]Right bumper (hold)[/cell]\
[cell]Flip to the front camera[/cell][cell]{phone_flip}[/cell][cell]X (not while hiding)[/cell]\
[cell]Next message thread[/cell][cell]{phone_next_thread}[/cell][cell]Left bumper[/cell]\
[cell]Scroll messages[/cell][cell]Mouse wheel[/cell][cell]D-pad left / right[/cell]\
[cell]Struggle free[/cell][cell]{move_left} and {move_right} (or arrow keys), alternating[/cell][cell]Bumpers, alternating[/cell]\
[cell]Pause[/cell][cell]Esc[/cell][cell]Start[/cell]\
[/table]

Struggling can be set to one held button in Settings (the Use key, or A on a controller). Settings can also move keyboard controls to other keys, turn running, walking quietly, holding your breath and hold-to-use actions into single presses, and change look sensitivity, invert look, field of view, head bob, camera shake, screen effects, mono sound and text sizes."""


## The Controls page with the player's own keyboard keys filled in.
static func controls() -> String:
	var out := CONTROLS
	if Game.settings.get("toggle_holds", false): # these are single presses now
		for pair in [["{sprint} (hold)", "{sprint} (press to start / stop)"], ["Left trigger (hold)", "Left trigger (press to start / stop)"],
				["{slow_walk} (hold)", "{slow_walk} (press to start / stop)"], ["or press it in (hold)", "or press it in (press to start / stop)"],
				["{hold_breath} (hold)", "{hold_breath} (press to start / stop)"], ["X (hold)", "X (press to start / stop)"],
				["(hold for some things)", "(press once, even for hold actions)"], ["Left mouse (hold)", "Left mouse"], ["Right bumper (hold)", "Right bumper"]]:
			out = out.replace(pair[0], pair[1])
	for r in Game.REBINDABLE:
		out = out.replace("{%s}" % r[0], Game.key_name(r[0], true, 0))
	return out
