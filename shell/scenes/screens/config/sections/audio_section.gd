extends ConfigSection
## Config > AUDIO: volume, mute, which speakers/headset sound comes out of,
## and which microphone is used (OBS and Discord follow the default).

## The Config screen, for pop-up menus over it.
var screen: Control

var _mute: HBoxContainer
var _output: Label
var _input: Label
var _audio: Dictionary = {}


func _ready() -> void:
	var meter := SysMeter.new()
	meter.key = "volume"
	meter.title = "VOLUME"
	meter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_child(meter)
	_mute = on_off_pair(func(on: bool) -> void:
		HostSys.run(["mute", "on" if on else "off"], func(_r: Dictionary) -> void: HostSys.refresh_status()))
	add_group("MUTE").add_child(_mute)
	_output = info_label()
	_input = info_label()
	var out_group := add_group("SOUND COMES OUT OF")
	out_group.add_child(_output)
	out_group.add_child(row([_output_button()]))
	var in_group := add_group("MICROPHONE")
	in_group.add_child(_input)
	in_group.add_child(row([_input_button()]))
	add_child(row([kde_button("KDE SOUND SETTINGS", "sound")]))
	HostSys.status_changed.connect(_apply_status)


func _apply_status() -> void:
	set_pair(_mute, HostSys.status.get("muted"))


func refresh() -> void:
	HostSys.refresh_status()
	query(["audio"], _show_audio)


func _output_button() -> Button:
	return button("CHANGE", _pick.bind("outputs", "output", "audio-output", "SOUND COMES OUT OF"))


func _input_button() -> Button:
	return button("CHANGE", _pick.bind("inputs", "input", "audio-input", "MICROPHONE"))


func _show_audio(data: Variant) -> void:
	_audio = data if data is Dictionary else {}
	_output.text = _label_of("outputs", "output")
	_input.text = _label_of("inputs", "input")


## Label of the current default device, upper case.
func _label_of(list_key: String, current_key: String) -> String:
	for d: Dictionary in _audio.get(list_key, []):
		if d["name"] == _audio.get(current_key, ""):
			return String(d["label"]).to_upper()
	return "[NONE]" if not _audio.is_empty() else "[COULD NOT READ]"


func _pick(list_key: String, current_key: String, command: String, title: String) -> void:
	var choices: Array[Dictionary] = []
	for d: Dictionary in _audio.get(list_key, []):
		var mark: String = "> " if d["name"] == _audio.get(current_key, "") else ""
		choices.append({"text": mark + String(d["label"]).to_upper(), "action": _set_device.bind(command, d["name"], d["label"])})
	if choices.is_empty():
		App.notify("NO DEVICES FOUND")
		return
	ChoiceMenu.open_over(screen, title, choices)


func _set_device(command: String, device: String, label: String) -> void:
	HostSys.run([command, device], _on_device_set.bind(label))


func _on_device_set(result: Dictionary, label: String) -> void:
	if result["code"] == 0:
		App.notify("NOW USING %s" % label.to_upper(), false)
	else:
		App.notify("COULD NOT SWITCH TO %s" % label.to_upper())
	refresh()
