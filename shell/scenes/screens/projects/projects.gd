extends Control
## Screen 5: Projects. Project list on the left, details on the right.
## Ⓐ on a project opens it in Godot, Ⓧ Claude Code, Ⓨ open folder.
## The buttons run pixelia-dev (see Host).

const TILE_SCENE: PackedScene = preload("res://scenes/components/tile.tscn")

@onready var _list: VBoxContainer = %List

## Project id -> its tile.
var _tiles: Dictionary[String, Tile] = {}
## Project id -> `pixelia-dev git` result {"branch", "dirty", "remote"}.
var _git: Dictionary[String, Dictionary] = {}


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
	%NewProject.pressed.connect(App.start_new_project.bind(self))
	%OpenGodot.pressed.connect(_open_godot)
	%ClaudeCode.pressed.connect(_claude_code)
	%OpenFolder.pressed.connect(_open_folder)
	%Playtest.pressed.connect(func() -> void:
		Host.run("pixelia-dev", PackedStringArray(["playtest", App.playtest_folder(_project())])))
	%PushItch.pressed.connect(_push_itch)
	_select(App.selected_project_id)
	_tiles[App.selected_project_id].grab_focus()
	for p: Dictionary in App.projects:
		Host.run_async("pixelia-dev", PackedStringArray(["git", p["folder"]]), _on_git.bind(p["id"]))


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
	_show_git()
	%Online.text = p["online"]
	%Next.text = p["next"]


## Branch and repo from git once pixelia-dev answers; the saved ones until then.
func _show_git() -> void:
	var p: Dictionary = _project()
	var g: Dictionary = _git.get(p["id"], {})
	if g.is_empty():
		%Repo.text = p["repo"]
		%Branch.text = "%s · CHECKING..." % p["branch"]
	elif g["branch"] == "":
		%Repo.text = p["repo"]
		%Branch.text = "NOT A GIT REPO"
	else:
		%Repo.text = g["remote"] if g["remote"] != "" else "NO REMOTE SET"
		%Branch.text = "%s · %s" % [g["branch"], "UNCOMMITTED CHANGES" if g["dirty"] else "ALL COMMITTED"]


func _on_git(result: Dictionary, id: String) -> void:
	var data: Variant = JSON.parse_string(result["output"])
	if result["code"] != 0 or not data is Dictionary:
		push_warning("pixelia-dev git %s failed: %s" % [id, result["output"]])
		data = {"branch": "", "dirty": false, "remote": ""}
	_git[id] = data
	if id == App.selected_project_id:
		_show_git()


func _open_godot() -> void:
	App.last_project_id = App.selected_project_id
	_dev("editor")


func _claude_code() -> void:
	_dev("claude")


func _open_folder() -> void:
	_dev("folder")


## PUSH TO ITCH: butler uploads export/ to the project's itch.io page. The
## first time, ask which page (saved per project).
func _push_itch() -> void:
	var p: Dictionary = _project()
	if p["itch"] == "":
		var id: String = p["id"]
		ChoiceMenu.open_over(self, "ITCH.IO PAGE", [
			{"text": "SAVE AND PUSH", "action": _save_itch.bind(id, true)},
			{"text": "JUST SAVE", "action": _save_itch.bind(id, false)},
		], "Type it as your itch name / game / channel, like redhairss/the-drift:linux. Butler uploads the project's export folder there.",
			{"placeholder": "USER/GAME:CHANNEL", "validate": App.check_itch_target})
		return
	App.notify("PUSHING %s TO ITCH.IO" % String(p["name"]).to_upper(), false)
	Host.run("pixelia-dev", PackedStringArray(["itch", p["folder"], p["itch"]]))


func _save_itch(target: String, id: String, push: bool) -> void:
	App.set_itch_target(id, target)
	App.notify("ITCH.IO PAGE SAVED: %s" % target.to_upper(), false)
	if push:
		_push_itch()


## Run a pixelia-dev action on the selected project's folder.
func _dev(action: String) -> void:
	Host.run("pixelia-dev", PackedStringArray([action, _project()["folder"]]))
