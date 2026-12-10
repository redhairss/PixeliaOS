class_name TopBar
extends PanelContainer
## Wordmark, nav tabs, P1 controller dot (accent with a controller
## connected, dim without), date and clock.

signal tab_chosen(screen: StringName)

const DAYS: Array[String] = ["SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"]
const MONTHS: Array[String] = ["JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"]

## Which nav tab is lit.
@export var active_tab: StringName = &"home":
	set(value):
		active_tab = value
		if is_node_ready():
			%NavTabs.active = value

## LB/RB switch tabs (off on screens that use LB/RB themselves).
@export var shoulders_switch_tabs: bool = true:
	set(value):
		shoulders_switch_tabs = value
		if is_node_ready():
			%NavTabs.shoulders_switch_tabs = value

@onready var _date: Label = %Date
@onready var _clock: Label = %Clock


func _ready() -> void:
	%NavTabs.active = active_tab
	%NavTabs.shoulders_switch_tabs = shoulders_switch_tabs
	%NavTabs.tab_chosen.connect(tab_chosen.emit)
	%ClockTimer.timeout.connect(_update_clock)
	_update_clock()
	Input.joy_connection_changed.connect(func(_id: int, _on: bool) -> void: _update_pad_dot())
	_update_pad_dot()


func _update_pad_dot() -> void:
	var dot: PixelGlyph = %Dot
	dot.use_accent = not Input.get_connected_joypads().is_empty()
	dot.color = App.EDGE


func _update_clock() -> void:
	var t: Dictionary = Time.get_datetime_dict_from_system()
	_date.text = "%s %s %d" % [DAYS[t["weekday"]], MONTHS[t["month"] - 1], t["day"]]
	var hour: int = t["hour"] % 12
	if hour == 0:
		hour = 12
	_clock.text = "%d:%02d %s" % [hour, t["minute"], "PM" if t["hour"] >= 12 else "AM"]
