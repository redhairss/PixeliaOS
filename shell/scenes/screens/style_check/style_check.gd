extends Control
## Steps 1–2 check screen: every shared component on one page, laid out like
## docs/mockups/Style.dc.html. Temporary: Boot replaces it in step 3.

const ACTIONS: Array[StringName] = [
	&"ui_accept", &"ui_cancel", &"search", &"alt_action",
	&"tab_prev", &"tab_next", &"quick_menu",
]

@onready var _swatches: VBoxContainer = %Swatches
@onready var _last_input: Label = %LastInput
@onready var _accent_name: Label = %AccentName
@onready var _volume: BlockMeter = %Volume


func _ready() -> void:
	_build_swatches()
	App.accent_changed.connect(_on_accent_changed)
	_on_accent_changed(App.accent)
	%TopBar.tab_chosen.connect(func(s: StringName) -> void: _last_input.text = "TAB: %s" % s)
	for b: Button in [%PrimaryButton, %SecondaryButton, %GoLive, %ProjectTile, %GameTile, %AddTile]:
		b.pressed.connect(func() -> void: print("would run: [%s pressed]" % b.name))
	%ProjectTile.tile_icon = load(App.projects[0]["icon"])
	%PrimaryButton.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	for action: StringName in ACTIONS:
		# exact_match so Ctrl+F (search) does not also count as F (alt_action).
		if event.is_action_pressed(action, false, true):
			_last_input.text = "LAST INPUT: %s" % action
			if action == &"alt_action":
				_next_accent()
			return


func _next_accent() -> void:
	var colors: Array[Color] = App.ACCENTS.values()
	App.accent = colors[(colors.find(App.accent) + 1) % colors.size()]


func _on_accent_changed(color: Color) -> void:
	_accent_name.text = "ACCENT: %s" % App.ACCENTS.find_key(color)


func _on_volume_down() -> void:
	_volume.value -= 1


func _on_volume_up() -> void:
	_volume.value += 1


func _build_swatches() -> void:
	var palette: Array[Array] = [
		["NIGHT", App.NIGHT, "Screen ground"], ["PANEL", App.PANEL, "Menu box fill"],
		["EMPTY", App.EMPTY, "Empty blocks"], ["EDGE", App.EDGE, "Tile borders"],
		["TEXT", App.TEXT, "Text, box borders"], ["MUTED", App.MUTED, "Secondary text"],
		["CRYSTAL", App.CRYSTAL, "Accent, selection"], ["LANTERN", App.LANTERN, "Go Live, tips, warnings"],
	]
	for entry: Array in palette:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var chip := PanelContainer.new()
		var box := PixelBox.new()
		box.bg_color = entry[1]
		box.border_color = App.INK
		box.shadow_offset = Vector2i.ZERO
		chip.add_theme_stylebox_override("panel", box)
		chip.custom_minimum_size = Vector2(59, 59)
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", 0)
		var name_row := HBoxContainer.new()
		var label := Label.new()
		label.theme_type_variation = &"SmallLabel"
		label.text = entry[0]
		var hex := Label.new()
		hex.theme_type_variation = &"SystemLabel"
		hex.add_theme_color_override("font_color", App.SOFT)
		hex.text = "#" + (entry[1] as Color).to_html(false).to_upper()
		var use := Label.new()
		use.theme_type_variation = &"MutedLabel"
		use.add_theme_font_size_override("font_size", 19)
		use.text = entry[2]
		name_row.add_child(label)
		name_row.add_child(hex)
		text.add_child(name_row)
		text.add_child(use)
		row.add_child(chip)
		row.add_child(text)
		_swatches.add_child(row)
