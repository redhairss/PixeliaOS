class_name Scanlines
extends Control
## CRT scanlines: a dark 2px line every 4px, drawn on top of a screen.

@export var line_color: Color = Color(0, 0, 0, 0.22)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var y: int = 0
	while y < int(size.y):
		draw_rect(Rect2(0, y, size.x, 2), line_color)
		y += 4
