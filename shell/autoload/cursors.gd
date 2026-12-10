extends Node
## Cursors: the crystal cursor set, scaled with nearest-neighbor (2x NORMAL,
## 3x LARGE from Config). Hides the mouse cursor while a controller is used
## and brings it back when the mouse moves. Autoloaded as `Cursors`.

const ARROW: Texture2D = preload("res://assets/cursors/arrow.png")
const HAND: Texture2D = preload("res://assets/cursors/hand.png")
const TEXT: Texture2D = preload("res://assets/cursors/text.png")
const LOADING: Array[Texture2D] = [
	preload("res://assets/cursors/loading0.png"),
	preload("res://assets/cursors/loading1.png"),
	preload("res://assets/cursors/loading2.png"),
	preload("res://assets/cursors/loading3.png"),
]
const LOADING_FRAME_TIME: float = 0.15
## Stick movement smaller than this doesn't count as "using the controller".
const STICK_DEADZONE: float = 0.5

var _scale: int = 2
var _loading_frames: Array[ImageTexture] = []
var _frame: int = 0
var _timer: Timer


func _ready() -> void:
	_timer = Timer.new()
	_timer.wait_time = LOADING_FRAME_TIME
	_timer.timeout.connect(_next_loading_frame)
	add_child(_timer)
	_timer.start()
	App.cursor_size_changed.connect(func(_large: bool) -> void: _apply())
	# Every button shows the hand cursor, wherever it is created.
	get_tree().node_added.connect(_on_node_added)
	_apply()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > STICK_DEADZONE):
		if Input.mouse_mode != Input.MOUSE_MODE_HIDDEN:
			Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	elif event is InputEventMouseMotion or event is InputEventMouseButton:
		if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Show the animated loading crystal everywhere (Boot), or go back to the arrow.
func set_loading(on: bool) -> void:
	Input.set_default_cursor_shape(Input.CURSOR_BUSY if on else Input.CURSOR_ARROW)


func _apply() -> void:
	_scale = 3 if App.cursor_large else 2
	_set_cursor(ARROW, Input.CURSOR_ARROW, Vector2(0, 0))
	_set_cursor(HAND, Input.CURSOR_POINTING_HAND, Vector2(5, 0))
	_set_cursor(TEXT, Input.CURSOR_IBEAM, Vector2(3, 8))
	_loading_frames.clear()
	for tex: Texture2D in LOADING:
		_loading_frames.append(_scaled(tex))
	_frame = 0
	_next_loading_frame()


func _set_cursor(tex: Texture2D, shape: Input.CursorShape, hotspot_1x: Vector2) -> void:
	Input.set_custom_mouse_cursor(_scaled(tex), shape, hotspot_1x * _scale)


func _next_loading_frame() -> void:
	if _loading_frames.is_empty():
		return
	_frame = (_frame + 1) % _loading_frames.size()
	Input.set_custom_mouse_cursor(_loading_frames[_frame], Input.CURSOR_BUSY, Vector2(6, 6) * _scale)


## Whole-number nearest-neighbor upscale of 1x cursor art.
func _scaled(tex: Texture2D) -> ImageTexture:
	var img: Image = tex.get_image()
	img.resize(img.get_width() * _scale, img.get_height() * _scale, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		(node as Control).mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## Release the cursor images before the renderer shuts down (avoids
## "texture leaked" errors on exit).
func _exit_tree() -> void:
	_timer.stop()
	for shape: Input.CursorShape in [Input.CURSOR_ARROW, Input.CURSOR_POINTING_HAND, Input.CURSOR_IBEAM, Input.CURSOR_BUSY]:
		Input.set_custom_mouse_cursor(null, shape)
	_loading_frames.clear()
