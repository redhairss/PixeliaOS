class_name ConfigSection
extends VBoxContainer
## Base for Config's sections (DISPLAY, AUDIO, NETWORK, CONTROLLER, SYSTEM).
## Builders for the pieces they share, styled like APPEARANCE: system-text
## captions, ON/OFF pairs, outlined buttons and info lines.

## Called by Config when this section is shown: refresh what it reads from
## the PC. Sections override it.
func refresh() -> void:
	pass


## The control to focus when the section opens.
func first_focus() -> Control:
	return _first_focusable(self)


func _init() -> void:
	add_theme_constant_override("separation", 27)
	visible = false


## A block: caption over its content.
func add_group(caption: String) -> VBoxContainer:
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation", 13)
	var label := Label.new()
	label.theme_type_variation = &"SystemLabel"
	label.add_theme_font_size_override("font_size", 29)
	label.text = caption
	group.add_child(label)
	add_child(group)
	return group


## Readable text line (values, lists). TEXT color, VT323.
func info_label(text: String = "") -> Label:
	var label := Label.new()
	label.theme_type_variation = &"SystemLabel"
	label.add_theme_color_override("font_color", App.TEXT)
	label.add_theme_font_size_override("font_size", 29)
	label.text = text
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return label


## Smaller muted note under a group.
func note_label(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"SystemLabel"
	label.add_theme_color_override("font_color", App.MUTED)
	label.add_theme_font_size_override("font_size", 25)
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(900, 0)
	return label


## An outlined button (secondary style) of the shared height.
func button(text: String, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 59)
	b.add_theme_font_size_override("font_size", 23)
	b.pressed.connect(on_press)
	return b


## A row of controls, left aligned.
func row(controls: Array[Control]) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 13)
	for c: Control in controls:
		r.add_child(c)
	return r


## ON / OFF pair like Config > BOOT. `on_change(on)` runs on a press;
## returns the pair so the caller can set it with set_pair().
func on_off_pair(on_change: Callable) -> HBoxContainer:
	var pair := HBoxContainer.new()
	pair.add_theme_constant_override("separation", 11)
	for on: bool in [true, false]:
		var b := Button.new()
		b.theme_type_variation = &"QuickToggle"
		b.toggle_mode = true
		b.text = "ON" if on else "OFF"
		b.custom_minimum_size = Vector2(128, 59)
		b.add_theme_font_size_override("font_size", 23)
		b.pressed.connect(func() -> void:
			set_pair(pair, on)
			on_change.call(on))
		pair.add_child(b)
	return pair


## Light ON or OFF in a pair (null = this PC doesn't have it: both off and
## disabled).
func set_pair(pair: HBoxContainer, on: Variant) -> void:
	var on_button: Button = pair.get_child(0)
	var off_button: Button = pair.get_child(1)
	on_button.disabled = on == null
	off_button.disabled = on == null
	on_button.set_pressed_no_signal(on == true)
	off_button.set_pressed_no_signal(on == false)


## Opens a KDE settings page (pixelia-sys settings <page>).
func kde_button(text: String, page: String) -> Button:
	return button(text, func() -> void:
		App.notify("OPENING KDE SETTINGS", false)
		HostSys.run(["settings", page]))


## Run a pixelia-sys query that prints JSON; `on_data` gets the parsed
## value, or null when it failed.
## (A bound method, so HostSys skips it if Config was closed meanwhile.)
func query(args: Array, on_data: Callable) -> void:
	HostSys.run(args, _on_query.bind(args, on_data))


func _on_query(result: Dictionary, args: Array, on_data: Callable) -> void:
	var data: Variant = JSON.parse_string(result["output"]) if result["code"] == 0 else null
	if data == null:
		push_warning("pixelia-sys %s failed: %s" % [" ".join(args), result["output"]])
	on_data.call(data)


func _first_focusable(node: Node) -> Control:
	for child: Node in node.get_children():
		var c := child as Control
		if c != null and c.visible and c.focus_mode != Control.FOCUS_NONE and not (c is BaseButton and (c as BaseButton).disabled):
			return c
		var inner: Control = _first_focusable(child)
		if inner != null:
			return inner
	return null
