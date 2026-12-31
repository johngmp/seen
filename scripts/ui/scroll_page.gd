class_name ScrollPage
extends ScrollContainer
## A page of text taller than the screen allows: it scrolls with the mouse wheel, the right stick
## or Page Up / Page Down, while focus (and the D-pad) stays on the page's buttons.

func _init(content: Control, height: float) -> void:
	custom_minimum_size = Vector2(content.custom_minimum_size.x + 28.0, height)
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(content)
	process_mode = Node.PROCESS_MODE_ALWAYS # the pause menu's copy runs while the game is paused


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var v := Input.get_axis("look_up", "look_down")
	if Input.is_key_pressed(KEY_PAGEDOWN):
		v = 1.0
	elif Input.is_key_pressed(KEY_PAGEUP):
		v = -1.0
	if absf(v) > 0.2:
		scroll_vertical += int(v * 900.0 * delta)
