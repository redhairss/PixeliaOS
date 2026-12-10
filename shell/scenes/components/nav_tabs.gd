class_name NavTabs
extends HBoxContainer
## HOME · LIBRARY · PROJECTS · STREAM · CONFIG. LB/RB (Q/E) or a click
## switches tabs. Tabs don't take focus: the D-pad stays on the screen.

signal tab_chosen(screen: StringName)

const TABS: Array[StringName] = [&"home", &"library", &"projects", &"stream", &"config"]

## Which tab is lit. One of TABS.
@export var active: StringName = &"home":
	set(value):
		active = value
		_refresh()

## LB/RB switch tabs. A screen that uses LB/RB itself (Library's filters)
## turns this off.
@export var shoulders_switch_tabs: bool = true

var _group := ButtonGroup.new()


func _ready() -> void:
	add_theme_constant_override("separation", 8)
	for screen: StringName in TABS:
		var b := Button.new()
		b.theme_type_variation = &"NavTab"
		b.text = String(screen).to_upper()
		b.toggle_mode = true
		b.button_group = _group
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_choose.bind(screen))
		add_child(b)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not shoulders_switch_tabs:
		return
	var step: int = 0
	if event.is_action_pressed(&"tab_prev", false, true):
		step = -1
	elif event.is_action_pressed(&"tab_next", false, true):
		step = 1
	if step != 0:
		var i: int = TABS.find(active)
		_choose(TABS[wrapi(i + step, 0, TABS.size())])
		get_viewport().set_input_as_handled()


func _choose(screen: StringName) -> void:
	active = screen
	tab_chosen.emit(screen)


func _refresh() -> void:
	if not is_node_ready():
		return
	for i: int in TABS.size():
		(get_child(i) as Button).set_pressed_no_signal(TABS[i] == active)
