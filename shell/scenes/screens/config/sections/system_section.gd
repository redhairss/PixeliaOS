extends ConfigSection
## Config > SYSTEM: what's inside this PC, PixeliaOS setup again, and KDE's
## system settings. (Version, update and rollback sit below every section.)

var _info: VBoxContainer


func _ready() -> void:
	_info = add_group("THIS PC")
	add_child(row([button("RUN PIXELIAOS SETUP AGAIN", _setup), kde_button("KDE SYSTEM SETTINGS", "system")]))
	add_child(note_label("SETUP SKIPS ANYTHING ALREADY DONE: APPS, PROJECTS, OBS. IT OPENS IN A TERMINAL WINDOW."))


func refresh() -> void:
	query(["about"], _show_about)


func _setup() -> void:
	App.notify("OPENING PIXELIAOS SETUP", false)
	HostSys.run(["setup"])


func _show_about(data: Variant) -> void:
	for child: Node in _info.get_children().slice(1):
		child.queue_free()
	if not data is Dictionary:
		_info.add_child(info_label("[COULD NOT READ]"))
		return
	var lines: Array[String] = [
		"CPU      %s" % String(data["cpu"]).to_upper(),
		"GPU      %s" % String(data["gpu"]).to_upper(),
		"MEMORY   %d GB" % int(data["ram_gb"]),
		"STORAGE  %d GB FREE OF %d GB" % [int(data["disk_free_gb"]), int(data["disk_total_gb"])],
		"KERNEL   %s" % String(data["kernel"]).to_upper(),
	]
	for line: String in lines:
		_info.add_child(info_label(line))
