@tool
class_name HintBar
extends PanelContainer
## Button hints along the bottom, plus CPU/GPU/RAM on the right.

## Each hint is "key:LABEL". A key that names a PixelGlyph (a, b, x, y, menu)
## is drawn as that glyph; anything else (like "LB/RB") is shown as text.
@export var hints: PackedStringArray = ["a:SELECT", "b:BACK", "y:SEARCH", "menu:QUICK MENU"]:
	set(value):
		hints = value
		_build()
const LIVE_STATS: String = "CPU -- · GPU -- · RAM --"

## Right-side text. Left at LIVE_STATS, it shows live numbers from
## SystemStats; a screen can set its own note instead.
@export var stats: String = LIVE_STATS:
	set(value):
		stats = value
		if is_node_ready():
			%Stats.text = value


func _ready() -> void:
	%Stats.text = stats
	_build()
	if not Engine.is_editor_hint() and stats == LIVE_STATS:
		%Stats.text = SystemStats.text
		SystemStats.changed.connect(func(text: String) -> void: %Stats.text = text)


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
		var key: Control
		if PixelGlyph.GLYPHS.has(StringName(parts[0])):
			var glyph := PixelGlyph.new()
			glyph.glyph = StringName(parts[0])
			glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			key = glyph
		else:
			var key_label := Label.new()
			key_label.theme_type_variation = &"HintLabel"
			key_label.add_theme_color_override("font_color", Color("#EDE9FF"))
			key_label.text = parts[0]
			key = key_label
		var label := Label.new()
		label.theme_type_variation = &"HintLabel"
		label.text = parts[1] if parts.size() > 1 else ""
		pair.add_child(key)
		pair.add_child(label)
		row.add_child(pair)
