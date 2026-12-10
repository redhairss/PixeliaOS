class_name QuickMenu
extends Control
## Screen 8: Quick menu overlay, opened over any screen with ☰/Start or F1.
## ☰ or Ⓑ closes it. While open, the screen behind can't take focus or
## input. Phase 1: toggles and meters are mock; power buttons just print.

## Set by Main: the node holding the current screen (disabled while open).
var screen_host: Control

var _return_focus: Control
var _toggle_buttons: Dictionary[String, Button] = {}


func _ready() -> void:
	visible = false
	_build_meter("VOLUME", "volume")
	_build_meter("BRIGHTNESS", "brightness")
	for t: String in App.toggles:
		_build_toggle(t)
	%Screenshot.pressed.connect(_would_run.bind("pixelia-sys screenshot"))
	%Perf.pressed.connect(_would_run.bind("pixelia-sys perf-overlay toggle"))
	%Desktop.pressed.connect(_would_run.bind("pixelia-sys return-to-desktop"))
	%Sleep.pressed.connect(_would_run.bind("systemctl suspend"))
	%Restart.pressed.connect(_would_run.bind("systemctl reboot"))
	%PowerOff.pressed.connect(_would_run.bind("systemctl poweroff"))
	%Tick.timeout.connect(_update_clock)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed(&"quick_menu") or event.is_action_pressed(&"ui_cancel"):
		close()
	# Swallow everything else too, so the screen behind doesn't react.
	if event is InputEventKey or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


func open() -> void:
	if visible:
		return
	_return_focus = get_viewport().gui_get_focus_owner()
	screen_host.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	screen_host.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	screen_host.modulate.a = 0.35 # fade the screen behind, like the mockup
	_update_clock()
	visible = true
	(%Meters.get_child(0).find_child("Down", true, false) as Button).grab_focus()


func close() -> void:
	visible = false
	screen_host.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	screen_host.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	screen_host.modulate.a = 1.0
	if is_instance_valid(_return_focus) and _return_focus.is_inside_tree():
		_return_focus.grab_focus()


func _update_clock() -> void:
	var t: Dictionary = Time.get_datetime_dict_from_system()
	var hour: int = t["hour"] % 12
	%Clock.text = "%d:%02d %s" % [12 if hour == 0 else hour, t["minute"], "PM" if t["hour"] >= 12 else "AM"]


## VOLUME / BRIGHTNESS: name and percent, then [-] blocks [+].
## `key` is the App property it changes (out of 14 blocks).
func _build_meter(title: String, key: String) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 11)
	var head := HBoxContainer.new()
	var name_label := Label.new()
	name_label.theme_type_variation = &"SystemLabel"
	name_label.add_theme_font_size_override("font_size", 29)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text = title
	var pct := Label.new()
	pct.theme_type_variation = &"SystemLabel"
	pct.add_theme_color_override("font_color", App.TEXT)
	pct.add_theme_font_size_override("font_size", 29)
	head.add_child(name_label)
	head.add_child(pct)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 13)
	var meter := BlockMeter.new()
	meter.block_count = 14
	meter.block_size = Vector2i(19, 37)
	meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var update := func() -> void:
		meter.value = App.get(key)
		pct.text = "%d%%" % roundi(App.get(key) / 14.0 * 100.0)
	var down := _square_button("-")
	down.name = "Down"
	down.pressed.connect(func() -> void:
		App.set(key, maxi(0, App.get(key) - 1))
		update.call())
	var up := _square_button("+")
	up.pressed.connect(func() -> void:
		App.set(key, mini(14, App.get(key) + 1))
		update.call())
	update.call()
	row.add_child(down)
	row.add_child(meter)
	row.add_child(up)
	col.add_child(head)
	col.add_child(row)
	%Meters.add_child(col)


func _square_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(59, 59)
	b.add_theme_font_override("font", load("res://theme/fonts/pixelify_700.tres"))
	return b


## WI-FI / BLUETOOTH / DND: name over ON/OFF; filled with the accent when on.
func _build_toggle(t: String) -> void:
	var b := Button.new()
	b.theme_type_variation = &"QuickToggle"
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(0, 96)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 0)
	var name_label := Label.new()
	name_label.theme_type_variation = &"SmallLabel"
	name_label.add_theme_font_override("font", load("res://theme/fonts/pixelify_700.tres"))
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.text = t
	var state := Label.new()
	state.theme_type_variation = &"SystemLabel"
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(name_label)
	col.add_child(state)
	b.add_child(col)
	var paint := func(on: bool) -> void:
		state.text = "ON" if on else "OFF"
		var c: Color = App.NIGHT if on else App.TEXT
		name_label.add_theme_color_override("font_color", c)
		state.add_theme_color_override("font_color", c)
	b.button_pressed = App.toggles[t]
	paint.call(App.toggles[t])
	b.toggled.connect(func(on: bool) -> void:
		App.toggles[t] = on
		paint.call(on)
		_would_run("pixelia-sys %s %s" % [t.to_lower(), "on" if on else "off"]))
	%Toggles.add_child(b)
	_toggle_buttons[t] = b


func _would_run(command: String) -> void:
	print("would run: ", command)
