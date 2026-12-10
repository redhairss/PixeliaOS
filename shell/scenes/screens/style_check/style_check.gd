extends Control
## Step 1 check screen: palette, fonts, buttons and the input map.
## Temporary. The Boot screen replaces it as the first screen in step 3.

const ACTIONS: Array[StringName] = [
	&"ui_accept", &"ui_cancel", &"search", &"alt_action",
	&"tab_prev", &"tab_next", &"quick_menu",
	&"ui_up", &"ui_down", &"ui_left", &"ui_right",
]

@onready var _os_label: Label = %OSLabel
@onready var _swatches: HBoxContainer = %Swatches
@onready var _last_input: Label = %LastInput
@onready var _accent_name: Label = %AccentName
@onready var _primary: Button = %PrimaryButton


func _ready() -> void:
	_build_swatches()
	App.accent_changed.connect(_on_accent_changed)
	_on_accent_changed(App.accent)
	_primary.grab_focus()
	for b: Button in [%PrimaryButton, %SecondaryButton, %GoLiveButton]:
		b.pressed.connect(func() -> void: print("would run: [%s pressed]" % b.text))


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
	var i: int = colors.find(App.accent)
	App.accent = colors[(i + 1) % colors.size()]


func _on_accent_changed(color: Color) -> void:
	_os_label.add_theme_color_override("font_color", color)
	_accent_name.text = "ACCENT: %s" % App.ACCENTS.find_key(color)


func _build_swatches() -> void:
	var palette: Dictionary[String, Color] = {
		"NIGHT": App.NIGHT, "PANEL": App.PANEL, "EMPTY": App.EMPTY, "EDGE": App.EDGE,
		"TEXT": App.TEXT, "MUTED": App.MUTED, "CRYSTAL": App.CRYSTAL, "LANTERN": App.LANTERN,
	}
	for color_name: String in palette:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 8)
		var chip := ColorRect.new()
		chip.custom_minimum_size = Vector2(120, 59)
		chip.color = palette[color_name]
		var label := Label.new()
		label.theme_type_variation = &"SmallLabel"
		label.text = color_name
		var hex := Label.new()
		hex.theme_type_variation = &"SystemLabel"
		hex.text = "#" + palette[color_name].to_html(false).to_upper()
		col.add_child(chip)
		col.add_child(label)
		col.add_child(hex)
		_swatches.add_child(col)
