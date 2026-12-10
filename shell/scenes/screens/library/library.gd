extends Control
## Screen 4: Library. Filter chips (LB/RB), search (Y), cover grid and the
## selected-game panel. Steam games come from pixelia-steam-list; Play runs
## pixelia-launch. + adds a Lutris game or Flatpak app (pixelia-launch list);
## Options has the selected game's extras (Steam page, verify, remove).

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
	# Read Steam again on every visit (fast): new installs and fresh play
	# times show up without restarting the shell.
	App.load_steam_games(true)
	%TopBar.tab_chosen.connect(App.go_to)
	%TopBar.shoulders_switch_tabs = false
	_build_chips()
	_search.text_changed.connect(func(_t: String) -> void: _rebuild_grid())
	_search.text_submitted.connect(func(_t: String) -> void: _focus_selected())
	%Play.pressed.connect(_play)
	_favorite.pressed.connect(_toggle_favorite)
	%Options.pressed.connect(_options)
	_rebuild_grid()
	_show_selected()
	_focus_selected()
	if App.add_game_on_library:
		App.add_game_on_library = false
		_add_game()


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


## The games that pass the filter chip and the search box, favorites first.
func _visible_games() -> Array[Dictionary]:
	var query: String = _search.text.strip_edges().to_lower()
	var out: Array[Dictionary] = []
	for g: Dictionary in App.library:
		if _filter != "ALL" and g["kind"] != _filter:
			continue
		if query != "" and not String(g["name"]).to_lower().contains(query):
			continue
		out.append(g)
	var favs: Array[Dictionary] = out.filter(func(g: Dictionary) -> bool: return App.favorites.has(g["id"]))
	var rest: Array[Dictionary] = out.filter(func(g: Dictionary) -> bool: return not App.favorites.has(g["id"]))
	return favs + rest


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
	add.pressed.connect(_add_game)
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
	var target: Control = null
	if _covers.has(App.selected_game_id):
		target = _covers[App.selected_game_id]
	elif _grid.get_child_count() > 0:
		target = _grid.get_child(0)
	if target == null:
		return
	target.grab_focus()
	# The grid is laid out a frame later (new covers): scroll then.
	await get_tree().process_frame
	if is_instance_valid(target) and target.is_inside_tree():
		# The cover's column, so its name under it shows too.
		var col: Control = target.get_parent() if target.get_parent() != _grid else target
		(%Scroll as ScrollContainer).ensure_control_visible(col)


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
	return App.local_date(t)


## "13 H 24 MIN", or [--] when unknown.
func _play_time(g: Dictionary) -> String:
	if not g.has("playtime_min"):
		return "[--]"
	var m: int = g["playtime_min"]
	return "%d MIN" % m if m < 60 else "%d H %d MIN" % [m / 60, m % 60]


func _toggle_favorite() -> void:
	var id: String = App.selected_game_id
	App.set_favorite(id, not App.favorites.get(id, false))
	_rebuild_grid() # favorites move to the front
	_focus_selected()


## OPTIONS: the selected game's extras in a pop-up menu.
func _options() -> void:
	var g: Dictionary = _selected_game()
	var choices: Array[Dictionary] = []
	var fav: bool = App.favorites.get(g["id"], false)
	choices.append({"text": "REMOVE FROM FAVORITES" if fav else "ADD TO FAVORITES", "action": _toggle_favorite})
	if g["kind"] == "STEAM":
		var appid: String = str(g["launch"][1])
		choices.append({"text": "GAME PAGE IN STEAM", "action": App.launch.bind(["steam-details", appid], "Steam")})
		choices.append({"text": "VERIFY GAME FILES", "action": App.launch.bind(["steam-verify", appid], "Steam")})
	elif g["kind"] == "ADDED":
		choices.append({"text": "REMOVE FROM LIBRARY", "action": _remove.bind(g["id"], g["name"]), "warning": true})
	ChoiceMenu.open_over(self, String(g["name"]).to_upper(), choices)


func _remove(id: String, game_name: String) -> void:
	App.remove_added_game(id)
	App.notify("REMOVED %s" % game_name.to_upper(), false)
	_rebuild_grid()
	_focus_selected()


## + : pick a Lutris game or Flatpak app that isn't in the Library yet.
func _add_game() -> void:
	App.notify("LOOKING FOR GAMES AND APPS...", false)
	Host.run_async("pixelia-launch", PackedStringArray(["list"]), _show_addable)


func _show_addable(result: Dictionary) -> void:
	var parsed: Variant = JSON.parse_string(result["output"])
	if result["code"] != 0 or not parsed is Array:
		App.notify("COULD NOT LIST GAMES AND APPS")
		push_warning("pixelia-launch list failed: %s" % result["output"])
		return
	var choices: Array[Dictionary] = []
	for item: Variant in parsed:
		if not item is Dictionary:
			continue
		var args: Array = [item["kind"], item["id"]]
		if App.has_game(args):
			continue
		var source: String = "Added game (Lutris)" if item["kind"] == "lutris" else "Added app (Flatpak)"
		var label: String = "%s  ·  %s" % [String(item["name"]).to_upper(), "LUTRIS" if item["kind"] == "lutris" else "APP"]
		choices.append({"text": label, "action": _add.bind(item["name"], args, source)})
	if choices.is_empty():
		App.notify("EVERYTHING INSTALLED IS ALREADY IN THE LIBRARY", false)
		return
	ChoiceMenu.open_over(self, "ADD A GAME OR APP", choices, "Lutris games and installed apps.")


func _add(game_name: String, args: Array, source: String) -> void:
	App.add_game(game_name, args, source)
	App.notify("ADDED %s" % game_name.to_upper(), false)
	if _filter != "ALL" and _filter != "ADDED":
		_set_filter("ADDED")
	else:
		_rebuild_grid()
		_focus_selected()
