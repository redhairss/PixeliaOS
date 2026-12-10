@tool
class_name HintBar
extends PanelContainer
## Button hints along the bottom, plus CPU/GPU/RAM on the right.

## Each hint is "glyph:LABEL". Glyphs: a, b, x, y, menu (see PixelGlyph).
@export var hints: PackedStringArray = ["a:SELECT", "b:BACK", "y:SEARCH", "menu:QUICK MENU"]:
	set(value):
		hints = value
		_build()
## Right-side text. Mock values in Phase 1.
@export var stats: String = "CPU -- · GPU -- · RAM --":
	set(value):
		stats = value
		if is_node_ready():
			%Stats.text = value


func _ready() -> void:
	%Stats.text = stats
	_build()


func _build() -> void:
	if not is_node_ready():
		return
	var row: HBoxContainer = %Hints
	for child: Node in row.get_children():
		child.queue_free()
	for hint: String in hints:
		var parts: PackedStringArray = hint.split(":", true, 1)
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 10)
		var glyph := PixelGlyph.new()
		glyph.glyph = StringName(parts[0])
		glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var label := Label.new()
		label.theme_type_variation = &"HintLabel"
		label.text = parts[1] if parts.size() > 1 else ""
		pair.add_child(glyph)
		pair.add_child(label)
		row.add_child(pair)
