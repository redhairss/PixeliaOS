extends Control
## Main: the root scene. Holds the current screen and swaps it when
## App.go_to() is called. Also hosts the Quick menu overlay.

## Screens where ☰/Start means something else (or nothing).
const NO_QUICK_MENU: Array[StringName] = [&"boot", &"title"]

@onready var _screen_host: Control = %ScreenHost
@onready var _quick_menu: QuickMenu = %QuickMenu
@onready var _wipe: PixelWipe = %Wipe

var _current: Node = null


## Seconds after startup to look for a newer PixeliaOS version.
const UPDATE_CHECK_DELAY: float = 20.0


func _ready() -> void:
	# The taskbar shows this. (Godot adds " (DEBUG)" to the project name, and
	# the image runs the shell with the standard Godot program, a debug build.)
	get_window().title = "PixeliaOS"
	_quick_menu.screen_host = _screen_host
	App.screen_changed.connect(_on_screen_changed)
	App.go_to(App.FIRST_SCREEN)
	# After the boot intro, with the network up by then.
	get_tree().create_timer(UPDATE_CHECK_DELAY).timeout.connect(App.check_for_update)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"quick_menu") and not App.current_screen in NO_QUICK_MENU:
		get_viewport().set_input_as_handled()
		_quick_menu.open()


func _on_screen_changed(_screen: StringName) -> void:
	if _quick_menu.visible:
		_quick_menu.close()
	if _current == null:
		_swap() # first screen: no wipe
		return
	if _wipe.is_busy():
		return # mid-wipe: _swap() will pick up the newest App.current_screen
	_wipe.cover()
	await _wipe.covered
	_swap()
	_wipe.uncover()


## Replace the current screen with App.current_screen.
func _swap() -> void:
	var packed: PackedScene = load(App.SCREENS[App.current_screen])
	if _current != null:
		_current.queue_free()
	_current = packed.instantiate()
	_screen_host.add_child(_current)


## F12 opens the component check page (only in debug builds).
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if OS.is_debug_build() and key.pressed and not key.echo and key.keycode == KEY_F12:
		App.go_to(&"style_check")
