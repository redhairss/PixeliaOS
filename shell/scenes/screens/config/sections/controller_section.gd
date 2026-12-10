extends ConfigSection
## Config > CONTROLLER: connected controllers, battery, a button tester, and
## Bluetooth pairing / KDE's game controller settings.

const BUTTON_NAMES: Dictionary[int, String] = {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_BACK: "SELECT / BACK", JOY_BUTTON_GUIDE: "GUIDE", JOY_BUTTON_START: "START (☰)",
	JOY_BUTTON_LEFT_STICK: "LEFT STICK CLICK", JOY_BUTTON_RIGHT_STICK: "RIGHT STICK CLICK",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
	JOY_BUTTON_DPAD_UP: "D-PAD UP", JOY_BUTTON_DPAD_DOWN: "D-PAD DOWN",
	JOY_BUTTON_DPAD_LEFT: "D-PAD LEFT", JOY_BUTTON_DPAD_RIGHT: "D-PAD RIGHT",
	JOY_BUTTON_MISC1: "SHARE / CAPTURE",
}

var _pads: VBoxContainer
var _battery: Label
var _tester: Label


func _ready() -> void:
	_pads = add_group("CONNECTED")
	_battery = info_label()
	add_group("BATTERY").add_child(_battery)
	_tester = info_label("PRESS ANY BUTTON ON A CONTROLLER")
	add_group("BUTTON TEST").add_child(_tester)
	add_child(row([kde_button("PAIR A CONTROLLER", "bluetooth"), kde_button("KDE GAME CONTROLLER SETTINGS", "controller")]))
	add_child(note_label("PAIRING: PUT THE CONTROLLER IN PAIRING MODE, THEN ADD IT IN KDE BLUETOOTH SETTINGS."))
	Input.joy_connection_changed.connect(_on_joy_changed)
	HostSys.status_changed.connect(_show_battery)


func refresh() -> void:
	_show_pads()
	_show_battery()
	HostSys.refresh_status()


func _on_joy_changed(_id: int, _connected: bool) -> void:
	_show_pads()


func _show_pads() -> void:
	for child: Node in _pads.get_children().slice(1):
		child.queue_free()
	var pads: Array[int] = Input.get_connected_joypads()
	if pads.is_empty():
		_pads.add_child(info_label("NONE · USING KEYBOARD AND MOUSE"))
	for id: int in pads:
		_pads.add_child(info_label("P%d  ·  %s" % [id + 1, Input.get_joy_name(id).to_upper()]))


func _show_battery() -> void:
	var battery: Variant = HostSys.status.get("battery")
	if battery is Dictionary:
		_battery.text = "%s  ·  %d%%" % [String(battery["name"]).to_upper(), int(battery["percent"])]
	else:
		_battery.text = "NO CONTROLLER BATTERY REPORTED"


## Show each controller press while this section is open.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var press := event as InputEventJoypadButton
	if press != null and press.pressed:
		_tester.text = "P%d PRESSED %s" % [press.device + 1, BUTTON_NAMES.get(press.button_index, "BUTTON %d" % press.button_index)]
		return
	var motion := event as InputEventJoypadMotion
	if motion != null and absf(motion.axis_value) > 0.6:
		var axis: String = {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT",
			JOY_AXIS_LEFT_X: "LEFT STICK", JOY_AXIS_LEFT_Y: "LEFT STICK",
			JOY_AXIS_RIGHT_X: "RIGHT STICK", JOY_AXIS_RIGHT_Y: "RIGHT STICK"}.get(motion.axis, "AXIS %d" % motion.axis)
		_tester.text = "P%d MOVED %s" % [motion.device + 1, axis]
