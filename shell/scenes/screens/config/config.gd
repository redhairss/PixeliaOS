extends Control
## Screen 7: Config. Section list (LB/RB) and the Appearance settings:
## accent color, wallpaper, cursor set and size. Plus version, update,
## rollback and return to desktop. BOOT: open PixeliaOS when Kyle logs in.
## DISPLAY, AUDIO, NETWORK, CONTROLLER and SYSTEM are ConfigSections
## (sections/), built here and refreshed each time they're shown.

const SECTIONS: Array[String] = ["APPEARANCE", "BOOT", "DISPLAY", "AUDIO", "NETWORK", "CONTROLLER", "SYSTEM"]
const SECTION_SCRIPTS: Dictionary[String, Script] = {
	"DISPLAY": preload("res://scenes/screens/config/sections/display_section.gd"),
	"AUDIO": preload("res://scenes/screens/config/sections/audio_section.gd"),
	"NETWORK": preload("res://scenes/screens/config/sections/network_section.gd"),
	"CONTROLLER": preload("res://scenes/screens/config/sections/controller_section.gd"),
	"SYSTEM": preload("res://scenes/screens/config/sections/system_section.gd"),
}
const WALLPAPER_NAMES: Dictionary[String, String] = {
	"night_castle": "NIGHT CASTLE", "lantern_cliff": "LANTERN CLIFF", "plain": "PLAIN NIGHT",
}
## Cursor previews: [label, file]. Art is 1x; previews at 3x.
const CURSORS: Array[Array] = [
	["ARROW", "res://assets/cursors/arrow.png"],
	["LINK", "res://assets/cursors/hand.png"],
	["TEXT", "res://assets/cursors/text.png"],
	["LOADING", "res://assets/cursors/loading0.png"],
]

var _section: String = "APPEARANCE"
var _section_buttons: Array[Button] = []
var _swatches: Dictionary[String, Button] = {} ## accent name -> swatch
var _walls: Dictionary[String, Button] = {} ## wallpaper id -> thumb
var _arrow_on: Texture2D
## Section name -> its ConfigSection (the ones built in code).
var _panels: Dictionary[String, ConfigSection] = {}
var _arrow_off: Texture2D


func _ready() -> void:
	%TopBar.tab_chosen.connect(App.go_to)
	_arrow_on = PixelGlyph.make_texture(&"play", 3, App.NIGHT)
	_arrow_off = PixelGlyph.make_texture(&"play", 3, Color(0, 0, 0, 0))
	_build_sections()
	_build_swatches()
	_build_wallpapers()
	_build_cursors()
	_build_panels()
	%Normal.pressed.connect(_set_cursor_large.bind(false))
	%Large.pressed.connect(_set_cursor_large.bind(true))
	%BootOn.pressed.connect(_set_login_autostart.bind(true))
	%BootOff.pressed.connect(_set_login_autostart.bind(false))
	%CheckUpdate.pressed.connect(_check_update)
	if App.update_available:
		_show_update_ready()
	# Rollback and update open a terminal window that explains and asks.
	%Rollback.pressed.connect(HostSys.run.bind(["rollback"]))
	# The shell is a fullscreen window on KDE, so closing it is returning to the desktop.
	%Desktop.pressed.connect(get_tree().quit)
	HostSys.version_changed.connect(_show_version)
	HostSys.refresh_version()
	_show_version()
	App.accent_changed.connect(func(_c: Color) -> void: _refresh())
	_refresh()
	_set_section(_section) # also focuses the current accent swatch


func _unhandled_input(event: InputEvent) -> void:
	var i: int = SECTIONS.find(_section)
	if event.is_action_pressed(&"tab_prev", false, true):
		_set_section(SECTIONS[wrapi(i - 1, 0, SECTIONS.size())])
	elif event.is_action_pressed(&"tab_next", false, true):
		_set_section(SECTIONS[wrapi(i + 1, 0, SECTIONS.size())])
	elif event.is_action_pressed(&"ui_cancel"):
		App.go_to(&"home")
	else:
		return
	get_viewport().set_input_as_handled()


func _set_section(s: String) -> void:
	_section = s
	%SectionTitle.text = s
	%Appearance.visible = s == "APPEARANCE"
	%Boot.visible = s == "BOOT"
	for section_name: String in _panels:
		_panels[section_name].visible = section_name == s
	if _panels.has(s):
		_panels[s].refresh()
	for b: Button in _section_buttons:
		var on: bool = b.text == s
		b.set_pressed_no_signal(on)
		b.icon = _arrow_on if on else _arrow_off
	if s == "APPEARANCE":
		_swatches[App.ACCENTS.find_key(App.accent)].grab_focus()
	elif s == "BOOT":
		(%BootOn if App.login_autostart() else %BootOff).grab_focus()
	elif _panels.has(s) and _panels[s].first_focus() != null:
		_panels[s].first_focus().grab_focus()
	else:
		%CheckUpdate.grab_focus()


## The code-built sections go right after BOOT in the right-hand column.
func _build_panels() -> void:
	var index: int = %Boot.get_index() + 1
	for section_name: String in SECTION_SCRIPTS:
		var panel: ConfigSection = SECTION_SCRIPTS[section_name].new()
		panel.name = section_name.capitalize()
		if "screen" in panel:
			panel.set("screen", self)
		%Boot.get_parent().add_child(panel)
		%Boot.get_parent().move_child(panel, index)
		index += 1
		_panels[section_name] = panel


func _set_login_autostart(on: bool) -> void:
	if not App.set_login_autostart(on):
		App.notify("COULD NOT CHANGE THE LOGIN SETTING")
	_refresh()


func _set_cursor_large(large: bool) -> void:
	App.cursor_large = large
	_refresh()


## Update every selected/unselected look on the page.
func _refresh() -> void:
	var current: String = App.ACCENTS.find_key(App.accent)
	for n: String in _swatches:
		var sw: Button = _swatches[n]
		var on: bool = n == current
		var box := PixelBox.new()
		box.bg_color = App.ACCENTS[n]
		box.border_color = App.TEXT if on else App.INK
		box.shadow_offset = Vector2i(6, 6) if on else Vector2i.ZERO
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
			sw.add_theme_stylebox_override(state, box)
		_refresh_label(sw, n, on)
	for id: String in _walls:
		var on: bool = id == App.wallpaper
		Tile.set_selected_look(_walls[id], on)
		_refresh_label(_walls[id], WALLPAPER_NAMES[id], on)
	%Normal.set_pressed_no_signal(not App.cursor_large)
	%Large.set_pressed_no_signal(App.cursor_large)
	var autostart: bool = App.login_autostart()
	%BootOn.set_pressed_no_signal(autostart)
	%BootOff.set_pressed_no_signal(not autostart)


## Label under a swatch/thumb: TEXT and "> NAME" when selected or focused.
func _refresh_label(button: Button, text: String, on: bool) -> void:
	var label: Label = button.get_meta(&"label")
	var lit: bool = on or button.has_focus()
	label.text = ("> " if lit else "") + text
	label.add_theme_color_override("font_color", App.TEXT if lit else App.SYSTEM)


func _build_sections() -> void:
	var group := ButtonGroup.new()
	for s: String in SECTIONS:
		var b := Button.new()
		b.theme_type_variation = &"ConfigSection"
		b.text = s
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 75)
		b.icon = _arrow_off
		b.pressed.connect(_set_section.bind(s))
		%Sections.add_child(b)
		_section_buttons.append(b)


func _build_swatches() -> void:
	for n: String in App.ACCENTS:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		var sw := Button.new()
		sw.custom_minimum_size = Vector2(85, 85)
		sw.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var ring := PixelBox.new()
		ring.bg_color = Color(0, 0, 0, 0)
		ring.border_color = App.TEXT
		sw.add_theme_stylebox_override(&"focus", ring)
		sw.pressed.connect(func() -> void: App.accent = App.ACCENTS[n])
		sw.focus_entered.connect(_refresh)
		sw.focus_exited.connect(_refresh)
		var label := _small_label(n)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sw.set_meta(&"label", label)
		col.add_child(sw)
		col.add_child(label)
		%Swatches.add_child(col)
		_swatches[n] = sw


func _build_wallpapers() -> void:
	for id: String in App.WALLPAPERS:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		var thumb := Button.new()
		thumb.theme_type_variation = &"Tile"
		thumb.custom_minimum_size = Vector2(248, 142)
		var path: String = App.WALLPAPERS[id]
		var fill: Control
		if path != "":
			var img := TextureRect.new()
			img.texture = load(path)
			img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			img.stretch_mode = TextureRect.STRETCH_SCALE # 1920x1072 -> 240x134 = exactly 1/8
			fill = img
		else:
			var plain := ColorRect.new()
			plain.color = App.PANEL
			fill = plain
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.position = Vector2(4, 4)
		fill.size = Vector2(240, 134)
		thumb.add_child(fill)
		thumb.pressed.connect(func() -> void:
			App.wallpaper = id
			_refresh())
		thumb.focus_entered.connect(_refresh)
		thumb.focus_exited.connect(_refresh)
		var label := _small_label(WALLPAPER_NAMES[id])
		thumb.set_meta(&"label", label)
		col.add_child(thumb)
		col.add_child(label)
		%Wallpapers.add_child(col)
		_walls[id] = thumb


func _build_cursors() -> void:
	for c: Array in CURSORS:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 11)
		var well := PanelContainer.new()
		well.theme_type_variation = &"Well"
		well.custom_minimum_size = Vector2(104, 104)
		var tex: Texture2D = load(c[1])
		var img := TextureRect.new()
		img.texture = tex
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.custom_minimum_size = tex.get_size() * 3
		img.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		img.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		well.add_child(img)
		var label := _small_label(c[0])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", App.SOFT)
		col.add_child(well)
		col.add_child(label)
		%Cursors.add_child(col)
		%Cursors.move_child(col, %Cursors.get_child_count() - 2) # before SIZE


func _small_label(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"SystemLabel"
	label.text = text
	return label


## "PIXELIAOS · LATEST" (the image tag) and the build date (or "RESTART TO UPDATE").
func _show_version() -> void:
	var v: Dictionary = HostSys.version
	if v.is_empty():
		%Version.text = "PIXELIAOS\nREADING VERSION..."
		return
	var built: String = "BUILT " + App.local_date(int(v["built"]))
	var tag: String = String(v["image"]).get_slice(":", 1) if ":" in String(v["image"]) else String(v["image"])
	%Version.text = "PIXELIAOS · %s\n%s" % [tag.to_upper(), "UPDATE READY: RESTART TO USE IT" if v["reboot_pending"] else built]


## CHECK FOR UPDATE asks rpm-ostree (can take a few seconds); when an update
## is waiting the button becomes INSTALL UPDATE, which runs it in a terminal.
func _show_update_ready() -> void:
	%CheckUpdate.text = "INSTALL UPDATE"
	%CheckUpdate.set_meta(&"update_available", true)


func _check_update() -> void:
	var button: Button = %CheckUpdate
	if button.has_meta(&"update_available"):
		HostSys.run(["update"])
		return
	button.text = "CHECKING..."
	button.disabled = true
	HostSys.run(["update-check"], func(result: Dictionary) -> void:
		if not is_instance_valid(button):
			return # left the screen meanwhile
		button.disabled = false
		var data: Variant = JSON.parse_string(result["output"])
		if result["code"] != 0 or not data is Dictionary:
			button.text = "CHECK FOR UPDATE"
			App.notify("COULD NOT CHECK FOR UPDATES")
		elif data["available"]:
			App.update_available = true
			_show_update_ready()
			App.notify("AN UPDATE IS AVAILABLE", false)
		else:
			button.text = "CHECK FOR UPDATE"
			App.notify("PIXELIAOS IS UP TO DATE", false)
		button.grab_focus())
