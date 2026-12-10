@tool
class_name PixelBox
extends StyleBox
## Square box with a hard border and a hard drop shadow (no blur, no rounded
## corners). StyleBoxFlat's shadow always fades out, so the menu box, buttons
## and tiles use this instead.
##
## The shadow is drawn only where it sticks out past the box (an L shape down
## and to the right), so it never darkens the fill or covers the content. That
## also makes it safe to use as a focus box drawn on top of another box.

## Fill color. Alpha 0 means no fill.
@export var bg_color: Color = Color("#12102A"):
	set(value):
		bg_color = value
		emit_changed()
## Border color. Alpha 0 means no border.
@export var border_color: Color = Color("#EDE9FF"):
	set(value):
		border_color = value
		emit_changed()
@export var border_width: int = 4:
	set(value):
		border_width = value
		emit_changed()
@export var shadow_color: Color = Color("#05040D"):
	set(value):
		shadow_color = value
		emit_changed()
## Shadow offset down-right in pixels. (0, 0) means no shadow.
@export var shadow_offset: Vector2i = Vector2i(6, 6):
	set(value):
		shadow_offset = value
		emit_changed()
## Dash length in pixels for a dashed border (the "+ Add" tiles). 0 = solid.
@export var dash: int = 0:
	set(value):
		dash = value
		emit_changed()
## When true, App swaps bg_color to the current accent color.
@export var accent_fill: bool = false
## When true, App swaps border_color to the current accent color.
@export var accent_border: bool = false


func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	var r: Rect2 = Rect2(rect.position.round(), rect.size.round())
	var rs := RenderingServer

	if shadow_color.a > 0.0 and shadow_offset != Vector2i.ZERO:
		var o: Vector2 = Vector2(shadow_offset)
		# Right strip, then bottom strip.
		rs.canvas_item_add_rect(to_canvas_item, Rect2(r.end.x, r.position.y + o.y, o.x, r.size.y), shadow_color)
		rs.canvas_item_add_rect(to_canvas_item, Rect2(r.position.x + o.x, r.end.y, r.size.x - o.x, o.y), shadow_color)

	if bg_color.a > 0.0:
		rs.canvas_item_add_rect(to_canvas_item, r.grow(-border_width), bg_color)

	if border_color.a > 0.0 and border_width > 0 and dash > 0:
		_draw_dashed(to_canvas_item, r)
	elif border_color.a > 0.0 and border_width > 0:
		var b: float = float(border_width)
		rs.canvas_item_add_rect(to_canvas_item, Rect2(r.position.x, r.position.y, r.size.x, b), border_color)
		rs.canvas_item_add_rect(to_canvas_item, Rect2(r.position.x, r.end.y - b, r.size.x, b), border_color)
		rs.canvas_item_add_rect(to_canvas_item, Rect2(r.position.x, r.position.y + b, b, r.size.y - 2.0 * b), border_color)
		rs.canvas_item_add_rect(to_canvas_item, Rect2(r.end.x - b, r.position.y + b, b, r.size.y - 2.0 * b), border_color)


## Dashed border: equal dashes and gaps, starting with a dash at each corner.
func _draw_dashed(ci: RID, r: Rect2) -> void:
	var b: float = float(border_width)
	var step: float = float(dash * 2)
	var x: float = r.position.x
	while x < r.end.x:
		var w: float = minf(float(dash), r.end.x - x)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x, r.position.y, w, b), border_color)
		RenderingServer.canvas_item_add_rect(ci, Rect2(x, r.end.y - b, w, b), border_color)
		x += step
	var y: float = r.position.y
	while y < r.end.y:
		var h: float = minf(float(dash), r.end.y - y)
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.position.x, y, b, h), border_color)
		RenderingServer.canvas_item_add_rect(ci, Rect2(r.end.x - b, y, b, h), border_color)
		y += step
