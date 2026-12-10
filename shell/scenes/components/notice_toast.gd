class_name NoticeToast
extends Control
## Shows App.notice messages in a menu box centered above the hint bar for a
## few seconds. Warnings use lantern orange (style rule 2).

const SHOW_TIME: float = 3.5

var _box := PanelContainer.new()
var _label := Label.new()
var _timer := Timer.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	row.offset_top = -170
	row.offset_bottom = -104
	add_child(row)
	_box.theme_type_variation = &"MenuBox"
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_box)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_box.add_child(_label)
	_timer.one_shot = true
	_timer.timeout.connect(_box.hide)
	add_child(_timer)
	_box.hide()
	App.notice.connect(_show)


func _show(text: String, warning: bool) -> void:
	_label.text = text
	_label.theme_type_variation = &"TipLabel" if warning else &"BodyLabel"
	_box.show()
	_timer.start(SHOW_TIME)
