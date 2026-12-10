extends Control
## Main: the root scene. Holds the current screen and swaps it when
## App.go_to() is called. Later it will also host the Quick menu overlay.

@onready var _screen_host: Control = %ScreenHost

var _current: Node = null


func _ready() -> void:
	App.screen_changed.connect(_on_screen_changed)
	App.go_to(App.FIRST_SCREEN)


func _on_screen_changed(screen: StringName) -> void:
	var packed: PackedScene = load(App.SCREENS[screen])
	if _current != null:
		_current.queue_free()
	_current = packed.instantiate()
	_screen_host.add_child(_current)


## F12 opens the component check page (only in debug builds).
func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if OS.is_debug_build() and key.pressed and not key.echo and key.keycode == KEY_F12:
		App.go_to(&"style_check")
