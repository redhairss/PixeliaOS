class_name QuickMenu
extends Control
## Screen 8: Quick menu overlay, opened over any screen with ☰/Start or F1.
## ☰ or Ⓑ closes it. While open, the screen behind can't take focus or
## input. Meters, toggles, screenshot, battery and power run through
## HostSys (pixelia-sys). Power buttons ask for a second press.

## Toggle name -> key in HostSys.status and pixelia-sys command.
const TOGGLE_KEYS: Dictionary[String, String] = {"WI-FI": "wifi", "BLUETOOTH": "bluetooth", "DND": "dnd"}
## Seconds a power button stays armed ("PRESS AGAIN").
const CONFIRM_TIME: float = 3.0

## Set by Main: the node holding the current screen (disabled while open).
var screen_host: Control

var _return_focus: Control
var _toggle_buttons: Dictionary[String, Button] = {}
var _toggle_paint: Dictionary[String, Callable] = {}


func _ready() -> void:
	visible = false
	for pair: Array in [["volume", "VOLUME"], ["brightness", "BRIGHTNESS"]]:
		var meter := SysMeter.new()
		meter.key = pair[0]
		meter.title = pair[1]
		%Meters.add_child(meter)
	for t: String in App.toggles:
		_build_toggle(t)
	_build_toggle("MUSIC") # the shell's own music (Sound), not a system switch
	%Screenshot.pressed.connect(_screenshot)
	%Perf.toggle_mode = true
	%Perf.toggled.connect(_set_perf)
	# The shell is a fullscreen window on KDE, so closing it is returning to
	# the desktop.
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
	(%Meters.get_child(0) as SysMeter).down_button.grab_focus()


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
	if t == "MUSIC":
		b.button_pressed = App.music_on
		paint.call(App.music_on)
		b.toggled.connect(func(on: bool) -> void:
			paint.call(on)
			App.music_on = on)
		%Toggles.add_child(b)
		App.sound_changed.connect(func() -> void:
			b.set_pressed_no_signal(App.music_on)
			paint.call(App.music_on))
		return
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


## Show the real toggles and battery from pixelia-sys status (the meters
## update themselves).
func _apply_status() -> void:
	var st: Dictionary = HostSys.status
	for t: String in TOGGLE_KEYS:
		var on: Variant = st.get(TOGGLE_KEYS[t])
		var b: Button = _toggle_buttons[t]
		b.disabled = on == null # this PC doesn't have it
		if on != null:
			App.toggles[t] = on
			b.set_pressed_no_signal(on)
			_toggle_paint[t].call(on)
	var perf: Variant = st.get("perf")
	if perf != null:
		%Perf.set_pressed_no_signal(perf)
		_paint_perf(perf)
	var battery: Variant = st.get("battery")
	if battery is Dictionary:
		%Label.text = String(battery["name"]).to_upper()
		%Battery.value = ceili(float(battery["percent"]) / 25.0)
		%Level.text = "%d%%" % int(battery["percent"])
	else:
		%Label.text = "P1 CONTROLLER"
		%Battery.value = 0
		%Level.text = "--"


## PERF OVERLAY: MangoHud in games (pixelia-sys perf). Takes effect from the
## next login, because Steam has to start with it.
func _set_perf(on: bool) -> void:
	_paint_perf(on)
	HostSys.run(["perf", "on" if on else "off"], func(result: Dictionary) -> void:
		if result["code"] != 0:
			App.notify("COULD NOT SWITCH THE PERF OVERLAY")
		elif on:
			App.notify("PERF OVERLAY ON IN GAMES AFTER YOUR NEXT LOGIN · RIGHT SHIFT+F12 HIDES IT", false)
		else:
			App.notify("PERF OVERLAY OFF AFTER YOUR NEXT LOGIN", false)
		HostSys.refresh_status())


func _paint_perf(on: bool) -> void:
	%Perf.text = "PERF OVERLAY: %s" % ("ON" if on else "OFF")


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
