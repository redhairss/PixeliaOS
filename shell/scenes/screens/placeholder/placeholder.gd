extends Control
## Stand-in for screens that aren't built yet, so routing and the nav tabs
## can be tried. Each real screen replaces its entry in App.SCREENS.

## Which build step adds each screen.
const COMING: Dictionary[StringName, String] = {
	&"home": "STEP 4", &"library": "STEP 5", &"projects": "STEP 5",
	&"stream": "STEP 6", &"config": "STEP 6",
}

@onready var _top_bar: TopBar = %TopBar


func _ready() -> void:
	var screen: StringName = App.current_screen
	_top_bar.active_tab = screen
	_top_bar.tab_chosen.connect(App.go_to)
	%Heading.text = String(screen).to_upper()
	%Note.text = "COMING IN %s" % COMING.get(screen, "A LATER STEP")
	%BackButton.pressed.connect(App.go_to.bind(&"title"))
	%BackButton.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		App.go_to(&"title")
