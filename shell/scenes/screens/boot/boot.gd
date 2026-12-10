extends Control
## Screen 1: boot intro. The loading bar fills, the joke BIOS checks appear
## one by one, then Press Start. Any button skips.

const STEP_TIME: float = 0.12 ## Seconds per loading block.
const HOLD_TIME: float = 0.5 ## Pause on a full bar before moving on.

## [label with dots, status, is warning]. One appears every few blocks.
const CHECKS: Array[Array] = [
	["CONTROLLER ............ ", "OK", false],
	["LANTERNBEARERS SAVE ... ", "FOUND", false],
	["STREAM SCENES ......... ", "OK", false],
	["SNACKS ................ ", "LOW", true],
]

@onready var _bar: BlockMeter = %LoadBar
@onready var _cursor: Label = %Cursor
@onready var _checks: VBoxContainer = %Checks
@onready var _step_timer: Timer = %StepTimer

var _done: bool = false


func _ready() -> void:
	Sound.play(&"boot")
	Cursors.set_loading(true)
	_bar.value = 0
	for c: Array in CHECKS:
		_checks.add_child(_make_check(c))
	_step_timer.wait_time = STEP_TIME
	_step_timer.timeout.connect(_step)
	_step_timer.start()
	%BlinkTimer.timeout.connect(func() -> void: _cursor.visible = not _cursor.visible)


func _input(event: InputEvent) -> void:
	var skip: bool = (event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton) \
		and event.is_pressed() and not event.is_echo()
	if skip:
		get_viewport().set_input_as_handled()
		_finish()


func _step() -> void:
	_bar.value += 1
	# Reveal a check every 5 blocks.
	var shown: int = mini(_bar.value / 5, CHECKS.size())
	for i: int in shown:
		_checks.get_child(i).visible = true
	if _bar.value >= _bar.block_count:
		_step_timer.stop()
		get_tree().create_timer(HOLD_TIME).timeout.connect(_finish)


func _finish() -> void:
	if _done:
		return
	_done = true
	Cursors.set_loading(false)
	App.go_to(&"title")


func _make_check(c: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.visible = false
	var label := Label.new()
	label.theme_type_variation = &"SystemLabel"
	label.add_theme_font_size_override("font_size", 32)
	label.text = c[0]
	var status := Label.new()
	status.theme_type_variation = &"SystemLabel"
	status.add_theme_font_size_override("font_size", 32)
	status.text = c[1]
	status.add_theme_color_override("font_color", App.LANTERN if c[2] else App.accent)
	row.add_child(label)
	row.add_child(status)
	return row
