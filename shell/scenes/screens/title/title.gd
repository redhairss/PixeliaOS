extends Control
## Screen 2: Press Start, then SELECT MODE. Play -> Library, Dev -> Projects,
## Stream -> Stream. Ⓐ confirms, ↑↓ chooses, Ⓑ closes the menu.

## [id, name, description, screen to open]
const MODES: Array[Array] = [
	["play", "PLAY", "Open your game library", &"library"],
	["dev", "DEV", "Last project in Godot + Claude Code", &"projects"],
	["stream", "STREAM", "Start OBS and load your scenes", &"stream"],
]

@onready var _press_start: Label = %PressStart
@onready var _menu: Control = %Menu
@onready var _options: VBoxContainer = %Options

var _buttons: Array[Button] = []


func _ready() -> void:
	_menu.visible = false
	for m: Array in MODES:
		_buttons.append(_make_option(m))
	%BlinkTimer.timeout.connect(func() -> void: _press_start.visible = not _press_start.visible)
	App.accent_changed.connect(func(_c: Color) -> void: _refresh_options())


func _unhandled_input(event: InputEvent) -> void:
	if not _menu.visible:
		if event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"quick_menu"):
			_open_menu()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel"):
		_menu.visible = false
		get_viewport().set_input_as_handled()


func _open_menu() -> void:
	_menu.visible = true
	_buttons[0].grab_focus()


func _choose(screen: StringName) -> void:
	App.go_to(screen)


func _make_option(m: Array) -> Button:
	var b := Button.new()
	b.name = String(m[0]).capitalize()
	b.theme_type_variation = &"ModeOption"
	b.custom_minimum_size = Vector2(0, 80)
	b.pressed.connect(_choose.bind(m[3]))
	b.focus_entered.connect(_refresh_options)
	b.focus_exited.connect(_refresh_options)
	b.mouse_entered.connect(b.grab_focus)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 21)
	var arrow := PixelGlyph.new()
	arrow.name = "Arrow"
	arrow.glyph = &"play"
	arrow.use_accent = true
	arrow.custom_minimum_size = Vector2(27, 0)
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.add_theme_constant_override("separation", 0)
	var title := Label.new()
	title.name = "Name"
	title.theme_type_variation = &"ModeName"
	title.text = m[1]
	var desc := Label.new()
	desc.theme_type_variation = &"MutedLabel"
	desc.add_theme_font_size_override("font_size", 24)
	desc.text = m[2]
	text.add_child(title)
	text.add_child(desc)
	row.add_child(arrow)
	row.add_child(text)
	margin.add_child(row)
	b.add_child(margin)
	_options.add_child(b)
	# The button sizes to its content: let it know how tall that is.
	b.custom_minimum_size.y = maxf(80, margin.get_combined_minimum_size().y)
	return b


## The focused option shows the ▶ arrow and an accent name.
func _refresh_options() -> void:
	for b: Button in _buttons:
		var on: bool = b.has_focus()
		# Hide with alpha, not visible, so the arrow keeps its space.
		(b.find_child("Arrow", true, false) as Control).modulate.a = 1.0 if on else 0.0
		var title: Label = b.find_child("Name", true, false)
		if on:
			title.add_theme_color_override("font_color", App.accent)
		else:
			title.remove_theme_color_override("font_color")
