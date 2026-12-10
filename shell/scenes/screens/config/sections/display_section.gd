extends ConfigSection
## Config > DISPLAY: monitor brightness (DDC/CI), the screens in use, and
## KDE's display settings for resolution, refresh rate and layout.

var _screens: VBoxContainer


func _ready() -> void:
	var meter := SysMeter.new()
	meter.key = "brightness"
	meter.title = "BRIGHTNESS"
	meter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(meter)
	_screens = add_group("SCREENS")
	var where: VBoxContainer = add_group("PIXELIAOS SCREEN")
	var pair: HBoxContainer = on_off_pair(func(left: bool) -> void:
		App.shell_screen = "left" if left else "right"
		App.move_to_screen())
	(pair.get_child(0) as Button).text = "LEFT"
	(pair.get_child(1) as Button).text = "RIGHT"
	set_pair(pair, App.shell_screen == "left")
	where.add_child(pair)
	add_child(row([kde_button("KDE DISPLAY SETTINGS", "display")]))
	add_child(note_label("BRIGHTNESS CHANGES EVERY MONITOR THAT ALLOWS IT. PIXELIAOS OPENS ON THE SCREEN PICKED HERE; GAMES OPEN ON KDE'S MAIN SCREEN. RESOLUTION, REFRESH RATE AND WHICH SCREEN IS MAIN ARE IN KDE DISPLAY SETTINGS."))


func refresh() -> void:
	HostSys.refresh_status()
	query(["displays"], _show_screens)


func _show_screens(data: Variant) -> void:
	for child: Node in _screens.get_children().slice(1):
		child.queue_free()
	if not data is Array or (data as Array).is_empty():
		_screens.add_child(info_label("[COULD NOT READ THE SCREENS]"))
		return
	for d: Dictionary in data:
		_screens.add_child(info_label("%s  ·  %s  ·  %d HZ" % [d["name"], String(d["size"]).replace("x", "×"), int(d["hz"])]))
