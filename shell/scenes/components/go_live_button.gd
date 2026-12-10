@tool
class_name GoLiveButton
extends Button
## The lantern-orange GO LIVE button with its ● dot.

func _ready() -> void:
	theme_type_variation = &"GoLiveButton"
	if text == "":
		text = "GO LIVE"
	icon = PixelGlyph.make_texture(&"dot", 3, Color("#0B0A1A"))
	add_theme_constant_override("h_separation", 12)
