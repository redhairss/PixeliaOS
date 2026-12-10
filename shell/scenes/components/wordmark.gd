@tool
class_name Wordmark
extends HBoxContainer
## Crystal logo + PIXELIA**OS** (OS in the accent color).

## Logo art is 40x44 drawn at 8x. Scale 1 = 40x44 on screen, 2 = 80x88, ...
@export_range(1, 8) var logo_scale: int = 1:
	set(value):
		logo_scale = value
		_refresh()
## Hide the logo (Boot shows a big one above the text instead).
@export var show_logo: bool = true:
	set(value):
		show_logo = value
		_refresh()
## Label type variation for the text (WordmarkLabel, TitleLabel, ...).
@export var label_variation: StringName = &"WordmarkLabel":
	set(value):
		label_variation = value
		_refresh()


func _ready() -> void:
	_refresh()
	if not Engine.is_editor_hint():
		App.accent_changed.connect(_on_accent_changed)
		_on_accent_changed(App.accent)


func _refresh() -> void:
	if not is_node_ready():
		return
	%Logo.custom_minimum_size = Vector2(40, 44) * logo_scale
	%Logo.visible = show_logo
	%Pixelia.theme_type_variation = label_variation
	%OS.theme_type_variation = label_variation


func _on_accent_changed(color: Color) -> void:
	%OS.add_theme_color_override("font_color", color)
