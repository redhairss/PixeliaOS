@tool
class_name BlockMeter
extends Control
## A row of square blocks: accent when filled, EMPTY when not.
## Used for loading, volume, brightness and the stream audio mixer.

const EMPTY_COLOR := Color("#2A2550")
const WARN_COLOR := Color("#FFA33D")

@export_range(1, 64) var block_count: int = 14:
	set(value):
		block_count = value
		_changed()
## How many blocks are filled.
@export_range(0, 64) var value: int = 9:
	set(new_value):
		value = clampi(new_value, 0, block_count)
		queue_redraw()
@export var block_size: Vector2i = Vector2i(21, 29):
	set(new_value):
		block_size = new_value
		_changed()
@export var gap: int = 5:
	set(new_value):
		gap = new_value
		_changed()
## Filled blocks from this index on are lantern orange (audio "too loud").
## -1 turns it off.
@export var warn_from: int = -1:
	set(new_value):
		warn_from = new_value
		queue_redraw()
## Draw every block EMPTY (a muted audio channel).
@export var muted: bool = false:
	set(new_value):
		muted = new_value
		queue_redraw()


func _ready() -> void:
	if not Engine.is_editor_hint():
		App.accent_changed.connect(func(_c: Color) -> void: queue_redraw())


func _get_minimum_size() -> Vector2:
	return Vector2(block_count * block_size.x + (block_count - 1) * gap, block_size.y)


func _draw() -> void:
	var accent: Color = App.accent if not Engine.is_editor_hint() else Color("#3DF2D0")
	var y: float = floorf((size.y - block_size.y) / 2.0)
	for i: int in block_count:
		var c: Color = EMPTY_COLOR
		if not muted and i < value:
			c = WARN_COLOR if warn_from >= 0 and i >= warn_from else accent
		draw_rect(Rect2(i * (block_size.x + gap), y, block_size.x, block_size.y), c)


func _changed() -> void:
	update_minimum_size()
	queue_redraw()
