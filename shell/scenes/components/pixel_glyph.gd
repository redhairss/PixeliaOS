@tool
class_name PixelGlyph
extends Control
## A small symbol drawn from a pixel bitmap, so it stays sharp at any whole
## scale. The fonts have no Ⓐ Ⓑ Ⓧ Ⓨ ☰ ● ▶ ◀ ■ glyphs, so we draw our own.
## Use as a node, or call PixelGlyph.make_texture() for a Button icon.

## "#" = filled pixel. Every row of a glyph has the same width.
## Left untyped on purpose: a typed Dictionary[StringName, PackedStringArray]
## const crashed Godot 4.7.2 when read from a static func at runtime.
const GLYPHS: Dictionary = {
	&"a": [
		"...#####...", "..#.....#..", ".#...#...#.", "#...#.#...#", "#..#...#..#", "#..#####..#",
		"#..#...#..#", "#..#...#..#", ".#.......#.", "..#.....#..", "...#####...",
	],
	&"b": [
		"...#####...", "..#.....#..", ".#.####..#.", "#..#...#..#", "#..####...#", "#..#...#..#",
		"#..#...#..#", "#..####...#", ".#.......#.", "..#.....#..", "...#####...",
	],
	&"x": [
		"...#####...", "..#.....#..", ".#.......#.", "#..#...#..#", "#...#.#...#", "#....#....#",
		"#...#.#...#", "#..#...#..#", ".#.......#.", "..#.....#..", "...#####...",
	],
	&"y": [
		"...#####...", "..#.....#..", ".#.......#.", "#..#...#..#", "#...#.#...#", "#....#....#",
		"#....#....#", "#....#....#", ".#.......#.", "..#.....#..", "...#####...",
	],
	&"menu": [
		"...........", "...........", ".#########.", "...........", "...........", ".#########.",
		"...........", "...........", ".#########.", "...........", "...........",
	],
	&"dot": [".###.", "#####", "#####", "#####", ".###."],
	&"square": ["#####", "#####", "#####", "#####", "#####"],
	&"play": ["#....", "##...", "###..", "####.", "#####", "####.", "###..", "##...", "#...."],
	&"back": ["....#", "...##", "..###", ".####", "#####", ".####", "..###", "...##", "....#"],
	&"updown": [
		"...#...", "..###..", ".#####.", "...#...", "...#...", ".......",
		"...#...", "...#...", ".#####.", "..###..", "...#...",
	],
	&"star": [
		"....#....", "....#....", "...###...", "#########", ".#######.",
		"..#####..", "..##.##..", ".##...##.", ".#.....#.",
	],
	&"down": ["#########", ".#######.", "..#####..", "...###...", "....#...."],
}

## Which glyph to draw (a key of GLYPHS).
@export var glyph: StringName = &"a":
	set(value):
		glyph = value
		update_minimum_size()
		queue_redraw()
## Screen pixels per glyph pixel. Whole numbers only.
@export_range(1, 8) var pixel_scale: int = 3:
	set(value):
		pixel_scale = value
		update_minimum_size()
		queue_redraw()
@export var color: Color = Color("#EDE9FF"):
	set(value):
		color = value
		queue_redraw()
## Follow App's accent color instead of `color`.
@export var use_accent: bool = false:
	set(value):
		use_accent = value
		queue_redraw()


func _ready() -> void:
	if not Engine.is_editor_hint():
		App.accent_changed.connect(func(_c: Color) -> void: queue_redraw())


func _get_minimum_size() -> Vector2:
	return Vector2(glyph_size(glyph) * pixel_scale)


func _draw() -> void:
	var c: Color = color
	if use_accent and not Engine.is_editor_hint():
		c = App.accent
	var rows: Array = GLYPHS.get(glyph, [])
	# Center the bitmap in our rect on whole pixels.
	var origin: Vector2 = ((size - _get_minimum_size()) / 2.0).floor()
	for y: int in rows.size():
		for x: int in rows[y].length():
			if rows[y][x] == "#":
				draw_rect(Rect2(origin + Vector2(x, y) * pixel_scale, Vector2.ONE * pixel_scale), c)


static func glyph_size(glyph_name: StringName) -> Vector2i:
	var rows: Array = GLYPHS.get(glyph_name, [])
	if rows.is_empty():
		return Vector2i.ZERO
	return Vector2i(rows[0].length(), rows.size())


## A texture of the glyph, for Button.icon and similar.
static func make_texture(glyph_name: StringName, px: int, tint: Color) -> ImageTexture:
	var rows: Array = GLYPHS[glyph_name]
	var gs: Vector2i = glyph_size(glyph_name)
	var img := Image.create_empty(gs.x * px, gs.y * px, false, Image.FORMAT_RGBA8)
	for y: int in rows.size():
		var row: String = rows[y]
		for x: int in row.length():
			if row[x] == "#":
				img.fill_rect(Rect2i(x * px, y * px, px, px), tint)
	return ImageTexture.create_from_image(img)
