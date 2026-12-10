extends Control
## Screen 4: Library. Filter chips (LB/RB), search (Y), cover grid and the
## selected-game panel. Steam games come from pixelia-steam-list; Play runs
## pixelia-launch.

const FILTERS: Array[String] = ["ALL", "STEAM", "RETRODECK", "ADDED"]
const LOGO: Texture2D = preload("res://assets/art/logo-crystal.png")

@onready var _grid: GridContainer = %Grid
@onready var _search: LineEdit = %Search
@onready var _favorite: GlyphButton = %Favorite

var _filter: String = "ALL"
var _chips: Array[Button] = []
## Game id -> its cover button, for the games currently shown.
var _covers: Dictionary[String, Button] = {}


func _ready() -> void:
	App.load_steam_games()
	%TopBar.tab_chosen.connect(App.go_to)
	%TopBar.shoulders_switch_tabs = false
	_build_chips()
	_search.text_changed.connect(func(_t: String) -> void: _rebuild_grid())
	_search.text_submitted.connect(func(_t: String) -> void: _focus_selected())
	%Play.pressed.connect(_play)
	_favorite.pressed.connect(_toggle_favorite)
	%Options.pressed.connect(func() -> void: print("would run: open options for ", App.selected_game_id))
	_rebuild_grid()
	_show_selected()
	_focus_selected()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"tab_prev", false, true):
		_set_filter(FILTERS[wrapi(FILTERS.find(_filter) - 1, 0, FILTERS.size())])
	elif event.is_action_pressed(&"tab_next", false, true):
		_set_filter(FILTERS[wrapi(FILTERS.find(_filter) + 1, 0, FILTERS.size())])
	elif event.is_action_pressed(&"search", false, true):
		_search.grab_focus()
		_search.select_all()
	elif event.is_action_pressed(&"alt_action", false, true):
		_toggle_favorite()
	elif event.is_action_pressed(&"ui_cancel"):
		if _search.has_focus():
			_focus_selected()
		else:
			App.go_to(&"home")
	else:
		return
	get_viewport().set_input_as_handled()


func _build_chips() -> void:
	var group := ButtonGroup.new()
	for f: String in FILTERS:
		var chip := Button.new()
		chip.theme_type_variation = &"FilterChip"
		chip.text = f
		chip.toggle_mode = true
		chip.button_group = group
		chip.focus_mode = Control.FOCUS_NONE
		chip.custom_minimum_size = Vector2(0, 59)
		chip.button_pressed = f == _filter
		chip.pressed.connect(_set_filter.bind(f))
		%Chips.add_child(chip)
		_chips.append(chip)


func _set_filter(f: String) -> void:
	_filter = f
	for chip: Button in _chips:
		chip.set_pressed_no_signal(chip.text == f)
	_rebuild_grid()
	_focus_selected()


## The games that pass the filter chip and the search box.
func _visible_games() -> Array[Dictionary]:
	var query: String = _search.text.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for g: Dictionary in App.library:
		if _filter != "ALL" and g["kind"] != _filter:
			continue
		if query != "" and not String(g["name"]).to_lower().contains(query):
			continue
		out.append(g)
	return out


func _rebuild_grid() -> void:
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_covers.clear()
	var games: Array[Dictionary] = _visible_games()
	for g: Dictionary in games:
		_grid.add_child(_make_cover(g))
	var add := Button.new()
	add.theme_type_variation = &"AddTile"
	add.text = "+"
	add.add_theme_font_size_override("font_size", 43)
	add.custom_minimum_size = Vector2(0, 261)
	add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	add.pressed.connect(func() -> void: print("would run: pixelia: add a game or app"))
	_grid.add_child(add)
	# Keep the selection if it's still shown, else pick the first game.
	if not _covers.has(App.selected_game_id) and not games.is_empty():
		App.selected_game_id = games[0]["id"]
	_refresh_selection()
	_show_selected()


func _make_cover(g: Dictionary) -> Control:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 11)
	var cover := Button.new()
	cover.theme_type_variation = &"Tile"
	cover.custom_minimum_size = Vector2(0, 261)
	cover.add_child(_cover_art(g, 1, 27, Vector2i(168, 252)))
	cover.focus_entered.connect(_select.bind(g["id"]))
	SelectFirst.on_press(cover, _play)
	var name_label := Label.new()
	name_label.theme_type_variation = &"SmallLabel"
	name_label.add_theme_font_size_override("font_size", 23)
	name_label.text = g["name"]
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(cover)
	col.add_child(name_label)
	_covers[g["id"]] = cover
	return col


## Cover: Steam's cover art (scaled to fit `box`, shown 1:1) on the game's
## tint, or a placeholder: faded crystal logo and cover text.
func _cover_art(g: Dictionary, logo_scale: int, text_size: int, box: Vector2i) -> Control:
	var art := ColorRect.new()
	art.color = g["tint"]
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.offset_left = 4
	art.offset_top = 4
	art.offset_right = -4
	art.offset_bottom = -4
	var tex: Texture2D = App.cover_texture(g.get("cover_path", ""), box)
	if tex != null:
		var img := TextureRect.new()
		img.texture = tex
		img.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		img.set_anchors_preset(Control.PRESET_FULL_RECT)
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.add_child(img)
		return art
	var center := VBoxContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.alignment = BoxContainer.ALIGNMENT_CENTER
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_theme_constant_override("separation", 13)
	var logo := TextureRect.new()
	logo.texture = LOGO
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.custom_minimum_size = Vector2(40, 44) * logo_scale
	logo.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	logo.modulate.a = 0.55 if logo_scale == 1 else 1.0
	var text := Label.new()
	text.theme_type_variation = &"SystemLabel"
	text.add_theme_color_override("font_color", App.SOFT)
	text.add_theme_font_size_override("font_size", text_size)
	text.text = g["cover"]
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(logo)
	center.add_child(text)
	art.add_child(center)
	return art


func _select(id: String) -> void:
	App.selected_game_id = id
	_refresh_selection()
	_show_selected()


func _refresh_selection() -> void:
	for id: String in _covers:
		Tile.set_selected_look(_covers[id], id == App.selected_game_id)


func _focus_selected() -> void:
	if _covers.has(App.selected_game_id):
		_covers[App.selected_game_id].grab_focus()
	elif _grid.get_child_count() > 0:
		(_grid.get_child(0) as Control).grab_focus()


func _selected_game() -> Dictionary:
	for g: Dictionary in App.library:
		if g["id"] == App.selected_game_id:
			return g
	return App.library[0]


## Fill the right-hand panel for the selected game.
func _show_selected() -> void:
	var g: Dictionary = _selected_game()
	var art_host: Control = %SelArt
	for child: Node in art_host.get_children():
		child.queue_free()
	var art: Control = _cover_art(g, 2, 32, Vector2i(228, 342))
	art.offset_left = 0
	art.offset_top = 0
	art.offset_right = 0
	art.offset_bottom = 0
	art_host.add_child(art)
	%SelName.text = g["name"]
	%SelSource.text = g["source"]
	%Stats.text = "LAST PLAYED %s\nPLAY TIME %s" % [_last_played(g), _play_time(g)]
	var fav: bool = App.favorites.get(g["id"], false)
	_favorite.label = "FAVORITED" if fav else "FAVORITE"


func _play() -> void:
	var g: Dictionary = _selected_game()
	App.launch(g["launch"], g["name"])


## "DEC 9, 2026", or [--] when unknown or never played.
func _last_played(g: Dictionary) -> String:
	var t: int = g.get("last_played", 0)
	if t <= 0:
		return "[--]"
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(t)
	return "%s %d, %d" % [TopBar.MONTHS[d["month"] - 1], d["day"], d["year"]]


## "13 H 24 MIN", or [--] when unknown.
func _play_time(g: Dictionary) -> String:
	if not g.has("playtime_min"):
		return "[--]"
	var m: int = g["playtime_min"]
	return "%d MIN" % m if m < 60 else "%d H %d MIN" % [m / 60, m % 60]


func _toggle_favorite() -> void:
	var id: String = App.selected_game_id
	App.favorites[id] = not App.favorites.get(id, false)
	_show_selected()
