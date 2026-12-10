class_name SelectFirst
## Click-to-select for tiles that launch things: a mouse click on a tile that
## isn't selected (focused) yet only selects it; clicking the selected tile
## runs the action. Controller and keyboard are unchanged (moving onto a tile
## selects it, A/Enter runs it).
##
## How it tells: clicking a button focuses it in the same frame as the press
## starts, so "focus arrived this frame" means this click is what selected it.


static func on_press(button: BaseButton, action: Callable) -> void:
	var state := {"focus_frame": -1, "selecting": false}
	button.focus_entered.connect(func() -> void:
		state["focus_frame"] = Engine.get_process_frames())
	button.button_down.connect(func() -> void:
		state["selecting"] = state["focus_frame"] == Engine.get_process_frames())
	button.pressed.connect(func() -> void:
		if state["selecting"]:
			state["selecting"] = false
			return
		action.call())
