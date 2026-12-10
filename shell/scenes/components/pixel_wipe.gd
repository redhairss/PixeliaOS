class_name PixelWipe
extends Control
## Screen transition: square NIGHT blocks sweep in diagonally in a few hard
## steps, the screen swaps underneath, then they sweep out. No smooth fade.

signal covered

const BLOCK: int = 60 ## Block size in pixels (1080 / 60 = 18 rows).
const STEPS: int = 8 ## Steps each way.
const STEP_TIME: float = 0.018 ## Seconds per step (about one frame).
const COLOR := Color("#0B0A1A")

## 0 = clear, STEPS = fully covered.
var _step: int = 0
var _dir: int = 0 ## +1 covering, -1 uncovering, 0 idle.
var _clock: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func is_busy() -> bool:
	return _dir != 0


## Cover the screen; emits `covered` when fully covered.
func cover() -> void:
	_dir = 1
	_clock = 0.0
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)


## Clear the screen again.
func uncover() -> void:
	_dir = -1
	_clock = 0.0
	set_process(true)


func _process(delta: float) -> void:
	_clock += delta
	while _clock >= STEP_TIME and _dir != 0:
		_clock -= STEP_TIME
		_step += _dir
		if _step >= STEPS:
			_step = STEPS
			_dir = 0
			covered.emit()
		elif _step <= 0:
			_step = 0
			_dir = 0
			mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _dir == 0:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	if _step == 0:
		return
	var cols: int = ceili(size.x / BLOCK)
	var rows: int = ceili(size.y / BLOCK)
	# A block (x, y) is covered once the diagonal front passes x + y.
	var front: float = float(_step) / STEPS * (cols + rows)
	for y: int in rows:
		for x: int in cols:
			if x + y < front:
				draw_rect(Rect2(x * BLOCK, y * BLOCK, BLOCK, BLOCK), COLOR)
