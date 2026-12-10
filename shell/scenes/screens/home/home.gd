extends Control
## Screen 3: Home. CONTINUE card (last project), STREAM card, PROJECTS row
## and LIBRARY row (Steam + favorites, see App.home_row). The STREAM card
## follows OBS (see Obs).

const TILE_SCENE: PackedScene = preload("res://scenes/components/tile.tscn")

@onready var _projects_row: HBoxContainer = %ProjectsRow
@onready var _library_row: HBoxContainer = %LibraryRow


func _ready() -> void:
	%TopBar.tab_chosen.connect(App.go_to)
	_fill_continue_card()
	_fill_projects()
	_fill_library()
	%StreamHandle.text = App.stream_handle
	%GoLive.pressed.connect(Obs.toggle_stream)
	%RecordClip.pressed.connect(Obs.toggle_clip)
	Obs.changed.connect(_refresh_stream_card)
	App.live_changed.connect(func(_live: bool) -> void: _refresh_stream_card())
	_refresh_stream_card()
	%NewProject.pressed.connect(App.start_new_project.bind(self))
	%SeeAll.pressed.connect(App.go_to.bind(&"library"))
	%SeeAll.icon = PixelGlyph.make_texture(&"play", 2, App.SOFT)
	%OpenGodot.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		App.go_to(&"title")


func _fill_continue_card() -> void:
	var p: Dictionary = App.get_project(App.last_project_id)
	%ProjectName.text = p["name"]
	%ProjectInfo.text = "%s · Godot · %s" % [p["genre"], p["folder"]]
	var path: String = p["folder"]
	%OpenGodot.pressed.connect(Host.run.bind("pixelia-dev", PackedStringArray(["editor", App.godot_folder(p)])))
	%ClaudeCode.pressed.connect(Host.run.bind("pixelia-dev", PackedStringArray(["claude", path])))
	%Playtest.pressed.connect(Host.run.bind("pixelia-dev", PackedStringArray(["playtest", App.playtest_folder(p)])))


func _fill_projects() -> void:
	for p: Dictionary in App.home_projects():
		var tile: Tile = TILE_SCENE.instantiate()
		tile.theme_type_variation = &"ProjectTile"
		tile.title = p["name"]
		tile.subtitle = p["genre"]
		tile.tile_icon = load(p["icon"])
		tile.tile_icon_size = 96
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		SelectFirst.on_press(tile, _open_project.bind(p["id"]))
		_projects_row.add_child(tile)


func _fill_library() -> void:
	for g: Dictionary in App.home_row():
		var tile: Tile = TILE_SCENE.instantiate()
		tile.title = g["name"]
		tile.subtitle = g["sub"]
		tile.compact = true
		tile.custom_minimum_size = Vector2(0, 117)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.size_flags_stretch_ratio = 1.0
		SelectFirst.on_press(tile, App.launch.bind(g["launch"], g["name"]))
		_library_row.add_child(tile)
	var add := Button.new()
	add.theme_type_variation = &"AddTile"
	add.text = "+ ADD GAME"
	add.custom_minimum_size = Vector2(0, 117)
	add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add.pressed.connect(func() -> void:
		App.add_game_on_library = true
		App.go_to(&"library"))
	_library_row.add_child(add)


## LIVE/OFFLINE, scene and mic, and the Go Live / clip buttons.
func _refresh_stream_card() -> void:
	var live: bool = App.is_live
	var color: Color = App.ON_AIR if live else App.MUTED
	%Status.text = "LIVE" if live else "OFFLINE"
	%Status.add_theme_color_override("font_color", color)
	%Square.color = color
	%Square.glyph = &"dot" if live else &"square"
	if Obs.connected:
		var mic: Dictionary = Obs.mic()
		var mic_text: String = "" if mic.is_empty() else (" · MIC MUTED" if mic["muted"] else " · MIC ON")
		%Scene.text = "SCENE: %s%s" % [Obs.current_scene.to_upper(), mic_text]
	else:
		%Scene.text = "OBS IS CLOSED · GO LIVE OPENS IT"
	%GoLive.theme_type_variation = &"EndStreamButton" if live else &"GoLiveButton"
	%GoLive.label = "END STREAM" if live else "GO LIVE"
	%GoLive.glyph = &"square" if live else &"dot"
	%RecordClip.text = "STOP CLIP" if Obs.recording else "RECORD DEVLOG CLIP"


func _open_project(id: String) -> void:
	App.selected_project_id = id
	App.go_to(&"projects")
