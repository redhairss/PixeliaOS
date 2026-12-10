extends Control
## Screen 5: Projects. Project list on the left, details on the right.
## Ⓐ on a project opens it in Godot, Ⓧ Claude Code, Ⓨ open folder.
## The buttons run pixelia-dev (see Host).

const TILE_SCENE: PackedScene = preload("res://scenes/components/tile.tscn")

@onready var _list: VBoxContainer = %List

## Project id -> its tile.
var _tiles: Dictionary[String, Tile] = {}


func _ready() -> void:
	%TopBar.tab_chosen.connect(App.go_to)
	for p: Dictionary in App.projects:
		var tile: Tile = TILE_SCENE.instantiate()
		tile.theme_type_variation = &"ProjectTile"
		tile.title = p["name"]
		tile.subtitle = p["genre"]
		tile.tile_icon = load(p["icon"])
		tile.arrow_when_selected = true
		tile.focus_entered.connect(_select.bind(p["id"]))
		SelectFirst.on_press(tile, _open_godot)
		_list.add_child(tile)
		_list.move_child(tile, _list.get_child_count() - 2) # above "+ NEW PROJECT"
		_tiles[p["id"]] = tile
	%NewProject.pressed.connect(_would_run.bind("pixelia-dev new-project"))
	%OpenGodot.pressed.connect(_open_godot)
	%ClaudeCode.pressed.connect(_claude_code)
	%OpenFolder.pressed.connect(_open_folder)
	%Playtest.pressed.connect(func() -> void:
		Host.run("pixelia-dev", PackedStringArray(["playtest", App.playtest_folder(_project())])))
	%PushItch.pressed.connect(_push_itch)
	_select(App.selected_project_id)
	_tiles[App.selected_project_id].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"alt_action", false, true):
		_claude_code()
	elif event.is_action_pressed(&"search", false, true):
		_open_folder()
	elif event.is_action_pressed(&"ui_cancel"):
		App.go_to(&"home")
	else:
		return
	get_viewport().set_input_as_handled()


func _project() -> Dictionary:
	return App.get_project(App.selected_project_id)


func _select(id: String) -> void:
	App.selected_project_id = id
	for tid: String in _tiles:
		_tiles[tid].selected = tid == id
	var p: Dictionary = _project()
	%Header.color = p["tint"]
	%Icon.texture = load(p["icon"])
	%Name.text = p["name"]
	%Pitch.text = p["pitch"]
	%Folder.text = p["folder"]
	%Engine.text = p["engine"]
	%Repo.text = p["repo"]
	%Branch.text = "%s · [uncommitted changes]" % p["branch"]
	%Online.text = p["online"]
	%Next.text = p["next"]


func _open_godot() -> void:
	App.last_project_id = App.selected_project_id
	_dev("editor")


func _claude_code() -> void:
	_dev("claude")


func _open_folder() -> void:
	_dev("folder")


func _push_itch() -> void:
	var target: String = _project()["itch"]
	if target == "":
		print("Push to itch: %s has no itch.io page set yet" % _project()["name"])
		return
	Host.run("pixelia-dev", PackedStringArray(["itch", _project()["folder"], target]))


## Run a pixelia-dev action on the selected project's folder.
func _dev(action: String) -> void:
	Host.run("pixelia-dev", PackedStringArray([action, _project()["folder"]]))


func _would_run(command: String) -> void:
	print("would run: ", command)
