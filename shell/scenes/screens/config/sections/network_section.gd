extends ConfigSection
## Config > NETWORK: Wi-Fi and Bluetooth on/off, the connection in use and
## this PC's address, plus KDE's network and Bluetooth settings.

var _wifi: HBoxContainer
var _bluetooth: HBoxContainer
var _connection: Label
var _ip: Label


func _ready() -> void:
	_wifi = on_off_pair(_switch.bind("wifi"))
	_bluetooth = on_off_pair(_switch.bind("bluetooth"))
	add_group("WI-FI").add_child(_wifi)
	add_group("BLUETOOTH").add_child(_bluetooth)
	var conn := add_group("CONNECTED TO")
	_connection = info_label()
	_ip = info_label()
	conn.add_child(_connection)
	conn.add_child(_ip)
	add_child(row([kde_button("KDE NETWORK SETTINGS", "network"), kde_button("KDE BLUETOOTH SETTINGS", "bluetooth")]))
	HostSys.status_changed.connect(_apply_status)


func refresh() -> void:
	HostSys.refresh_status()
	query(["network"], _show_network)


func _switch(on: bool, what: String) -> void:
	HostSys.run([what, "on" if on else "off"], _on_switched.bind(what, on))


func _on_switched(result: Dictionary, what: String, on: bool) -> void:
	if result["code"] != 0:
		App.notify("COULD NOT SWITCH %s %s" % [what.to_upper(), "ON" if on else "OFF"])
	refresh()


func _apply_status() -> void:
	set_pair(_wifi, HostSys.status.get("wifi"))
	set_pair(_bluetooth, HostSys.status.get("bluetooth"))


func _show_network(data: Variant) -> void:
	if not data is Dictionary:
		_connection.text = "[COULD NOT READ]"
		_ip.text = ""
		return
	var names: PackedStringArray = []
	for c: Dictionary in data["connections"]:
		names.append("%s (%s)" % [String(c["name"]).to_upper(), String(c["type"]).to_upper()])
	_connection.text = "  ·  ".join(names) if not names.is_empty() else "NOTHING: OFFLINE"
	_ip.text = "ADDRESS %s" % data["ip"] if data["ip"] != "" else ""
