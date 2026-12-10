class_name SysMeter
extends VBoxContainer
## VOLUME / BRIGHTNESS: name and percent over [-] blocks [+], sent to
## pixelia-sys. Used by the Quick menu and Config. `key` is both the App
## property (0-14 blocks) and the pixelia-sys command / status key.

## Seconds to wait after the last +/- press before sending it (monitor
## brightness over DDC/CI is slow, so taps are sent as one change).
const SEND_DELAY: float = 0.3
const BLOCKS: int = 14

@export var key: String = "volume"
@export var title: String = "VOLUME"

## The [-] button (screens focus it first).
var down_button: Button

var _meter: BlockMeter
var _pct: Label
var _timer: Timer


func _ready() -> void:
	add_theme_constant_override("separation", 11)
	var head := HBoxContainer.new()
	var name_label := Label.new()
	name_label.theme_type_variation = &"SystemLabel"
	name_label.add_theme_font_size_override("font_size", 29)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text = title
	_pct = Label.new()
	_pct.theme_type_variation = &"SystemLabel"
	_pct.add_theme_color_override("font_color", App.TEXT)
	_pct.add_theme_font_size_override("font_size", 29)
	head.add_child(name_label)
	head.add_child(_pct)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 13)
	_meter = BlockMeter.new()
	_meter.block_count = BLOCKS
	_meter.block_size = Vector2i(19, 37)
	_meter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_timer = Timer.new()
	_timer.one_shot = true
	_timer.wait_time = SEND_DELAY
	_timer.timeout.connect(func() -> void: HostSys.run([key, str(_percent())]))
	add_child(_timer)
	down_button = _square_button("-")
	down_button.name = "Down"
	down_button.pressed.connect(_change.bind(-1))
	var up := _square_button("+")
	up.name = "Up"
	up.pressed.connect(_change.bind(1))
	row.add_child(down_button)
	row.add_child(_meter)
	row.add_child(up)
	add_child(head)
	add_child(row)
	_show()
	HostSys.status_changed.connect(_apply_status)
	visibility_changed.connect(_show)


func _percent() -> int:
	return roundi(App.get(key) / float(BLOCKS) * 100.0)


func _show() -> void:
	_meter.value = App.get(key)
	_pct.text = "%d%%" % _percent()


func _change(step: int) -> void:
	App.set(key, clampi(App.get(key) + step, 0, BLOCKS))
	_show()
	_timer.start()


## Real value from pixelia-sys status, unless the player is changing it now.
## A PC without it (no DDC/CI monitor) disables the buttons.
func _apply_status() -> void:
	var pct: Variant = HostSys.status.get(key)
	var missing: bool = HostSys.status.has(key) and pct == null
	down_button.disabled = missing
	(down_button.get_parent().get_node("Up") as Button).disabled = missing
	if pct != null and _timer.is_stopped():
		App.set(key, roundi(float(pct) / 100.0 * BLOCKS))
		_show()


func _square_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(59, 59)
	b.add_theme_font_override("font", load("res://theme/fonts/pixelify_700.tres"))
	return b
