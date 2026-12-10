extends Control
## Screen 5: Projects. Project list on the left, details on the right.
## Ⓐ on a project opens it in Godot, Ⓧ Claude Code, Ⓨ open folder.
## The buttons run pixelia-dev (see Host).

const TILE_SCENE: PackedScene = preload("res://scenes/components/tile.tscn")

## Project tiles and + NEW PROJECT, inside the list's scroll area.
@onready var _list: VBoxContainer = %Tiles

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
	%EditInfo.pressed.connect(_edit_info)
	_select(App.selected_project_id)
	_tiles[App.selected_project_id].grab_focus()
	# The scroll area only knows tile positions after the first layout.
	await get_tree().process_frame
	if is_inside_tree():
		(%Tiles.get_parent() as ScrollContainer).ensure_control_visible(_tiles[App.selected_project_id])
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
	elif g.get("missing", false):
		%Repo.text = p["repo"]
		%Branch.text = "FOLDER NOT FOUND"
	elif g["branch"] == "":
		%Repo.text = p["repo"]
		%Branch.text = "NOT A GIT REPO"
	else:
		%Repo.text = g["remote"] if g["remote"] != "" else "NO REMOTE SET"
		%Branch.text = "%s · %s" % [g["branch"], "UNCOMMITTED CHANGES" if g["dirty"] else "ALL COMMITTED"]


func _on_git(result: Dictionary, id: String) -> void:
	var data: Variant = JSON.parse_string(result["output"]) if result["code"] == 0 else null
	if not data is Dictionary:
		var missing: bool = String(result["output"]).contains("no such folder")
		if not missing:
			push_warning("pixelia-dev git %s failed: %s" % [id, result["output"]])
		data = {"branch": "", "dirty": false, "remote": "", "missing": missing}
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


## PUSH TO ITCH: butler uploads the project's builds (App.itch_pushes) to
## itch.io, after a confirm that lists them. With none set, ask which page
## (saved per project) and push export/ there.
func _push_itch() -> void:
	var p: Dictionary = _project()
	var pushes: Array[Dictionary] = App.itch_pushes(p)
	if pushes.is_empty():
		var id: String = p["id"]
		ChoiceMenu.open_over(self, "ITCH.IO PAGE", [
			{"text": "SAVE AND PUSH", "action": _save_itch.bind(id, true)},
			{"text": "JUST SAVE", "action": _save_itch.bind(id, false)},
		], "Type it as your itch name / game / channel, like redhairss/the-drift:linux. Butler uploads the project's export folder there.",
			{"placeholder": "USER/GAME:CHANNEL", "validate": App.check_itch_target})
		return
	var version: String = App.project_version(p)
	var lines: PackedStringArray = []
	for push: Dictionary in pushes:
		lines.append("%s  >  %s" % [push["dir"], push["target"]])
	if version != "":
		lines.append("VERSION %s (FROM PROJECT.GODOT)" % version)
	var title: String = "PUSH %d BUILDS?" % pushes.size() if pushes.size() > 1 else "PUSH TO ITCH?"
	ChoiceMenu.open_over(self, title, [
		{"text": "PUSH", "action": _run_push.bind(p["id"])},
		{"text": "CANCEL", "action": func() -> void: pass},
	], "\n".join(lines) + "\nExport the builds from Godot first. Butler only uploads what changed.")


func _run_push(id: String) -> void:
	var p: Dictionary = App.get_project(id)
	var version: String = App.project_version(p)
	var args := PackedStringArray(["itch", p["folder"], version if version != "" else "-"])
	for push: Dictionary in App.itch_pushes(p):
		args.append_array([push["dir"], push["target"]])
	App.notify("PUSHING %s TO ITCH.IO" % String(p["name"]).to_upper(), false)
	Host.run("pixelia-dev", args)


## EDIT INFO: pick a detail, then type it (saved per project).
const INFO_FIELDS: Array[Array] = [
	["next", "NEXT MILESTONE", "Like: Steam Next Fest, June 2027", 60],
	["online", "ONLINE PAGE", "Like: redhairss.itch.io/the-drift", 60],
	["itch", "ITCH.IO PAGE (FOR PUSH)", "Your itch name / game / channel, like redhairss/the-drift:linux", 60],
	["pitch", "ONE-LINE PITCH", "What the game is, in one line", 80],
]


func _edit_info() -> void:
	var p: Dictionary = _project()
	var choices: Array[Dictionary] = []
	for f: Array in INFO_FIELDS:
		if f[0] == "itch" and p.has("pushes"):
			continue # set for this project (see App.projects)
		var current: String = p.get(f[0], "")
		choices.append({"text": "%s: %s" % [f[1], current.to_upper() if current != "" else "[NOT SET]"], "action": _edit_field.bind(f)})
	if App.is_custom_project(p["id"]):
		choices.append({"text": "REMOVE FROM PIXELIAOS (KEEPS THE FOLDER)", "action": _remove_project.bind(p["id"], p["name"]), "warning": true})
	ChoiceMenu.open_over(self, String(p["name"]).to_upper(), choices)


## Takes a + NEW PROJECT project off the shell. Its folder stays on disk.
func _remove_project(id: String, project_name: String) -> void:
	App.remove_custom_project(id)
	App.notify("REMOVED %s FROM PIXELIAOS · ITS FOLDER IS STILL IN PROJECTS" % project_name.to_upper(), false)
	App.go_to(&"projects")


func _edit_field(f: Array) -> void:
	var p: Dictionary = _project()
	var current: String = p.get(f[0], "")
	if current.begins_with("["):
		current = "" # placeholders like [next milestone]
	var validate: Callable = App.check_itch_target if f[0] == "itch" else _check_not_empty
	ChoiceMenu.open_over(self, f[1], [{"text": "SAVE", "action": _save_field.bind(p["id"], f[0])}], f[2],
		{"placeholder": f[1], "text": current, "max": f[3], "validate": validate})


func _check_not_empty(text: String) -> String:
	return "" if text != "" else "TYPE SOMETHING FIRST"


func _save_field(value: String, id: String, key: String) -> void:
	App.set_project_info(id, key, value)
	_select(id)
	App.notify("SAVED", false)


func _save_itch(target: String, id: String, push: bool) -> void:
	App.set_itch_target(id, target)
	App.notify("ITCH.IO PAGE SAVED: %s" % target.to_upper(), false)
	if push:
		_push_itch()


## Run a pixelia-dev action on the selected project's folder.
func _dev(action: String) -> void:
	var p: Dictionary = _project()
	var folder: String = App.godot_folder(p) if action == "editor" else p["folder"]
	Host.run("pixelia-dev", PackedStringArray([action, folder]))
