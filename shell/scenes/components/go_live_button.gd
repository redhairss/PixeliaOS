@tool
class_name GoLiveButton
extends Button
## The lantern-orange GO LIVE button. Draws "● LABEL" centered as one group
## (a Button icon would stick to the left edge on a wide button).

const GAP: int = 12

## Button text. Leave `text` empty; this is drawn instead.
@export var label: String = "GO LIVE":
	set(value):
		label = value
		update_minimum_size()
		queue_redraw()
## Pixel glyph before the label: dot for GO LIVE, square for END STREAM.
@export var glyph: StringName = &"dot":
	set(value):
		glyph = value
		_glyph_tex = null
		queue_redraw()

## Kept between frames: a texture made inside _draw() is freed before the
## frame renders and shows up as a white box.
var _glyph_tex: ImageTexture
var _glyph_color: Color


func _ready() -> void:
	if theme_type_variation == &"":
		theme_type_variation = &"GoLiveButton"
	text = ""


func _get_minimum_size() -> Vector2:
	var font: Font = get_theme_font(&"font")
	var fs: int = get_theme_font_size(&"font_size")
	var w: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	return Vector2(w + _glyph_width() + GAP + 54, font.get_height(fs) + 24)


func _draw() -> void:
	var font: Font = get_theme_font(&"font")
	var fs: int = get_theme_font_size(&"font_size")
	var color: Color = get_theme_color(&"font_color")
	var tw: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var gw: int = _glyph_width()
	var x: float = floorf((size.x - (gw + GAP + tw)) / 2.0)
	var gs: Vector2i = PixelGlyph.glyph_size(glyph) * 3
	if _glyph_tex == null or _glyph_color != color:
		_glyph_tex = PixelGlyph.make_texture(glyph, 3, color)
		_glyph_color = color
	draw_texture(_glyph_tex, Vector2(x, floorf((size.y - gs.y) / 2.0)))
	var baseline: float = floorf((size.y - font.get_height(fs)) / 2.0 + font.get_ascent(fs))
	draw_string(font, Vector2(x + gw + GAP, baseline), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _glyph_width() -> int:
	return PixelGlyph.glyph_size(glyph).x * 3
