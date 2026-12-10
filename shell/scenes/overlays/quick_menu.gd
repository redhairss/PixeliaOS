class_name QuickMenu
extends Control
## Screen 8: Quick menu overlay, opened over any screen with ☰/Start or F1.
## ☰ or Ⓑ closes it. While open, the screen behind can't take focus or
## input. Meters, toggles, screenshot, battery and power run through
## HostSys (pixelia-sys). Power buttons ask for a second press.

## Toggle name -> key in HostSys.status and pixelia-sys command.
const TOGGLE_KEYS: Dictionary[String, String] = {"WI-FI": "wifi", "BLUETOOTH": "bluetooth", "DND": "dnd"}
## Seconds to wait after the last +/- press before sending it (monitor
## brightness over DDC/CI is slow, so taps are sent as one change).
const SEND_DELAY: float = 0.3
## Seconds a power button stays armed ("PRESS AGAIN").
const CONFIRM_TIME: float = 3.0

## Set by Main: the node holding the current screen (disabled while open).
var screen_host: Control

var _return_focus: Control
var _toggle_buttons: Dictionary[String, Button] = {}
var _toggle_paint: Dictionary[String, Callable] = {}
var _meter_update: Dictionary[String, Callable] = {}
var _send_timers: Dictionary[String, Timer] = {}


func _ready() -> void:
	visible = false
	_build_meter("VOLUME", "volume")
	_build_meter("BRIGHTNESS", "brightness")
	for t: String in App.toggles:
		_build_toggle(t)
	%Screenshot.pressed.connect(_screenshot)
	%Perf.pressed.connect(func() -> void:
		App.notify("PERF OVERLAY COMES WITH GAMING MODE (PHASE 3)", false))
	# Phase 2: the shell is a window on the KDE desktop, so closing it is
	# returning to the desktop. Phase 3 switches sessions instead.
	%Desktop.pressed.connect(get_tree().quit)
	_confirm_press(%Sleep, "suspend")
	_confirm_press(%Restart, "reboot")
	_confirm_press(%PowerOff, "poweroff")
	%Tick.timeout.connect(_update_clock)
	HostSys.status_changed.connect(_apply_status)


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
	HostSys.refresh_status()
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
	_meter_update[key] = update
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = SEND_DELAY
	timer.timeout.connect(func() -> void:
		HostSys.run([key, str(roundi(App.get(key) / 14.0 * 100.0))]))
	col.add_child(timer)
	_send_timers[key] = timer
	var change := func(step: int) -> void:
		App.set(key, clampi(App.get(key) + step, 0, 14))
		update.call()
		timer.start()
	var down := _square_button("-")
	down.name = "Down"
	down.pressed.connect(change.bind(-1))
	var up := _square_button("+")
	up.pressed.connect(change.bind(1))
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
		HostSys.run([TOGGLE_KEYS[t], "on" if on else "off"], func(result: Dictionary) -> void:
			if result["code"] != 0:
				App.notify("%s: COULD NOT SWITCH %s" % [t, "ON" if on else "OFF"])
			HostSys.refresh_status()))
	%Toggles.add_child(b)
	_toggle_buttons[t] = b
	_toggle_paint[t] = paint


## Show the real values from pixelia-sys status. A meter the player is
## changing right now keeps their value.
func _apply_status() -> void:
	var st: Dictionary = HostSys.status
	for key: String in ["volume", "brightness"]:
		var pct: Variant = st.get(key)
		if pct != null and _send_timers[key].is_stopped():
			App.set(key, roundi(float(pct) / 100.0 * 14.0))
			_meter_update[key].call()
	for t: String in TOGGLE_KEYS:
		var on: Variant = st.get(TOGGLE_KEYS[t])
		var b: Button = _toggle_buttons[t]
		b.disabled = on == null # this PC doesn't have it
		if on != null:
			App.toggles[t] = on
			b.set_pressed_no_signal(on)
			_toggle_paint[t].call(on)
	var battery: Variant = st.get("battery")
	if battery is Dictionary:
		%Label.text = String(battery["name"]).to_upper()
		%Battery.value = ceili(float(battery["percent"]) / 25.0)
		%Level.text = "%d%%" % int(battery["percent"])
	else:
		%Label.text = "P1 CONTROLLER"
		%Battery.value = 0
		%Level.text = "--"


## Close the menu first so it isn't in the picture.
func _screenshot() -> void:
	close()
	await get_tree().create_timer(0.35).timeout
	HostSys.run(["screenshot"], func(result: Dictionary) -> void:
		if result["code"] == 0:
			App.notify("SCREENSHOT SAVED: %s" % String(result["output"]).get_file().to_upper(), false)
		else:
			App.notify("SCREENSHOT FAILED"))


## Power buttons: the first press arms ("PRESS AGAIN"), the second runs.
func _confirm_press(b: Button, command: String) -> void:
	var label: String = b.text
	var timer := Timer.new()
	timer.one_shot = true
	timer.wait_time = CONFIRM_TIME
	timer.timeout.connect(func() -> void: b.text = label)
	b.add_child(timer)
	b.pressed.connect(func() -> void:
		if timer.is_stopped():
			b.text = "PRESS AGAIN"
			timer.start()
		else:
			timer.stop()
			b.text = label
			HostSys.run([command]))
