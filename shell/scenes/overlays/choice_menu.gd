class_name ChoiceMenu
extends Control
## A small pop-up list of choices in a menu box, over the current screen
## (Library's Options and + add game). Ⓐ picks, Ⓑ closes. While it's open
## the screen behind can't take focus, clicks or buttons.
##
##   ChoiceMenu.open_over(self, "OPTIONS", [
##       {"text": "VERIFY GAME FILES", "action": _verify},
##       {"text": "REMOVE FROM LIBRARY", "action": _remove, "warning": true},
##   ])
##
## With `entry`, a text box sits above the choices (New project's name):
## each action then gets the typed text, and `entry.validate` (text -> error,
## "" = fine) can keep the menu open with a notice.

## Longest the list gets before it scrolls.
const MAX_LIST_HEIGHT: int = 560
const ROW_HEIGHT: int = 69

signal closed

var _host: Control
var _return_focus: Control
var _buttons: Array[Button] = []
var _entry: LineEdit
var _validate: Callable


## Show a menu over `host` (a screen). Each choice: {"text", "action":
## Callable, "warning": bool (lantern orange)}. The menu closes before the
## action runs.
## `entry`: {"placeholder", "validate": Callable, "text" (start text),
## "max" (length, default 40)} adds the text box.
static func open_over(host: Control, title: String, choices: Array[Dictionary], note: String = "", entry: Dictionary = {}) -> ChoiceMenu:
	var menu := ChoiceMenu.new()
	menu._host = host
	menu._build(title, choices, note, entry)
	host.add_child(menu)
	menu._open()
	return menu


func _build(title: String, choices: Array[Dictionary], note: String, entry: Dictionary) -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(App.INK, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click != null and click.pressed:
			close())
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var box := PanelContainer.new()
	box.theme_type_variation = &"MenuBox"
	box.custom_minimum_size = Vector2(640, 0)
	center.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 19)
	box.add_child(col)
	var heading := Label.new()
	heading.theme_type_variation = &"SectionHeading"
	heading.add_theme_font_size_override("font_size", 40)
	heading.text = title
	col.add_child(heading)
	if note != "":
		var sub := Label.new()
		sub.theme_type_variation = &"SystemLabel"
		sub.add_theme_font_size_override("font_size", 27)
		sub.text = note
		sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(sub)
	if not entry.is_empty():
		_entry = LineEdit.new()
		_entry.theme_type_variation = &"SearchBox"
		_entry.placeholder_text = entry.get("placeholder", "")
		_entry.custom_minimum_size = Vector2(0, 69)
		_entry.add_theme_font_size_override("font_size", 27)
		_entry.max_length = entry.get("max", 40)
		_entry.text = entry.get("text", "")
		_entry.caret_column = _entry.text.length()
		_entry.text_submitted.connect(func(_t: String) -> void:
			if not _buttons.is_empty():
				_buttons[0].grab_focus())
		_validate = entry.get("validate", Callable())
		col.add_child(_entry)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 13)
	scroll.add_child(list)
	col.add_child(scroll)
	for c: Dictionary in choices:
		var b := Button.new()
		b.text = c["text"]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size = Vector2(0, ROW_HEIGHT)
		b.add_theme_font_size_override("font_size", 24)
		if c.get("warning", false):
			b.add_theme_color_override("font_color", App.LANTERN)
		var action: Callable = c["action"]
		b.pressed.connect(_choose.bind(action))
		list.add_child(b)
		_buttons.append(b)
	var rows: int = maxi(choices.size(), 1)
	scroll.custom_minimum_size.y = mini(rows * ROW_HEIGHT + (rows - 1) * 13, MAX_LIST_HEIGHT)
	var hints := HBoxContainer.new()
	hints.add_theme_constant_override("separation", 27)
	for pair: Array in [[&"a", "SELECT"], [&"b", "BACK"]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var glyph := PixelGlyph.new()
		glyph.glyph = pair[0]
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var label := Label.new()
		label.theme_type_variation = &"HintLabel"
		label.text = pair[1]
		row.add_child(glyph)
		row.add_child(label)
		hints.add_child(row)
	col.add_child(hints)


func _open() -> void:
	_return_focus = get_viewport().gui_get_focus_owner()
	_host.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_host.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_ENABLED
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_ENABLED
	# Keep D-pad focus inside the list: the ends wrap around. (Paths need the
	# menu in the tree, so this runs after open_over() adds it.)
	var n: int = _buttons.size()
	for i: int in n:
		var b: Button = _buttons[i]
		b.focus_neighbor_left = b.get_path()
		b.focus_neighbor_right = b.get_path()
		b.focus_neighbor_top = _buttons[wrapi(i - 1, 0, n)].get_path()
		b.focus_neighbor_bottom = _buttons[wrapi(i + 1, 0, n)].get_path()
	if _entry != null:
		# The text box sits above the list: up from the first choice reaches it.
		_entry.focus_neighbor_bottom = _buttons[0].get_path() if n > 0 else NodePath()
		_entry.focus_neighbor_top = _entry.get_path()
		if n > 0:
			_buttons[0].focus_neighbor_top = _entry.get_path()
		_entry.grab_focus.call_deferred()
	elif n > 0:
		_buttons[0].grab_focus.call_deferred()


## Run a choice. With a text box: check the text first, and pass it on.
func _choose(action: Callable) -> void:
	if _entry == null:
		close()
		action.call()
		return
	var text: String = _entry.text.strip_edges()
	var problem: String = _validate.call(text) if _validate.is_valid() else ""
	if problem != "":
		App.notify(problem)
		_entry.grab_focus()
		return
	close()
	action.call(text)


func close() -> void:
	if is_queued_for_deletion():
		return
	_host.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_host.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	if is_instance_valid(_return_focus) and _return_focus.is_inside_tree():
		_return_focus.grab_focus()
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"quick_menu"):
		close()
	# Swallow every key and button so the screen behind doesn't react.
	if event is InputEventKey or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()
