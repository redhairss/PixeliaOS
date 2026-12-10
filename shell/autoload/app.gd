extends Node
## App: the one place for shared state: accent color, current screen, the
## projects and games, and the saved settings (~/.config/pixelia/shell.cfg).
## Autoloaded as `App`, so any script can use App.accent etc.

signal accent_changed(color: Color)
signal screen_changed(screen: StringName)
signal wallpaper_changed(id: String)
signal live_changed(live: bool)
signal cursor_size_changed(large: bool)
## A short message for the player (Main shows it above the hint bar).
signal notice(text: String, warning: bool)
## Music or sound effects switched on/off (see Sound).
signal sound_changed

# ---- Palette (see CLAUDE.md) --------------------------------------------
const NIGHT := Color("#0B0A1A")
const PANEL := Color("#12102A")
const EMPTY := Color("#2A2550")
const EDGE := Color("#4A4380")
const TEXT := Color("#EDE9FF")
const SOFT := Color("#C9C3EE")
const MUTED := Color("#A9A3D1")
const SYSTEM := Color("#8C86B8")
const CRYSTAL := Color("#3DF2D0")
const LANTERN := Color("#FFA33D")
const INK := Color("#05040D") ## Hard shadows.
const ON_AIR := Color("#FF5C5C") ## Stream "LIVE" status only.

## Accent options shown in Config. Name -> color.
const ACCENTS: Dictionary[String, Color] = {
	"CRYSTAL": Color("#3DF2D0"),
	"LANTERN": Color("#FFA33D"),
	"AMETHYST": Color("#B48CFF"),
	"MOSS": Color("#7CE35A"),
}

## Theme color items that follow the accent: [item name, theme type].
const ACCENT_COLOR_ITEMS: Array[Array] = [
	["font_color", "AccentLabel"],
	["caret_color", "LineEdit"],
	["font_focus_color", "TextLink"],
]

const THEME: Theme = preload("res://theme/pixelia_theme.tres")

## Wallpaper options in Config. Id -> image ("" = plain NIGHT).
const WALLPAPERS: Dictionary[String, String] = {
	"night_castle": "res://assets/art/wallpaper-night-castle.jpg",
	"lantern_cliff": "res://assets/art/title-lantern-cliff.jpg",
	"plain": "",
}

## Screens Main can show. Name -> scene path.
const SCREENS: Dictionary[StringName, String] = {
	&"boot": "res://scenes/screens/boot/boot.tscn",
	&"title": "res://scenes/screens/title/title.tscn",
	&"home": "res://scenes/screens/home/home.tscn",
	&"library": "res://scenes/screens/library/library.tscn",
	&"projects": "res://scenes/screens/projects/projects.tscn",
	&"stream": "res://scenes/screens/stream/stream.tscn",
	&"config": "res://scenes/screens/config/config.tscn",
	&"style_check": "res://scenes/screens/style_check/style_check.tscn", ## F12 while building.
}
const FIRST_SCREEN: StringName = &"boot"

## Settings that last between sessions. A fixed path in the home folder, so
## the Flatpak editor and the exported shell share one file.
var settings_path: String = OS.get_environment("HOME").path_join(".config/pixelia/shell.cfg")
var _loading_settings: bool = false

## Changing this recolors every screen (the Theme is shared).
var accent: Color = CRYSTAL:
	set(value):
		accent = value
		_apply_accent()
		accent_changed.emit(accent)
		save_settings()

var current_screen: StringName = &""

var wallpaper: String = "night_castle":
	set(value):
		wallpaper = value
		wallpaper_changed.emit(value)
		save_settings()

## Cursor size from Config: false = NORMAL (2x), true = LARGE (3x).
var cursor_large: bool = false:
	set(value):
		cursor_large = value
		cursor_size_changed.emit(value)
		save_settings()

## Menu music and sound effects on/off (saved). Sound follows these.
var music_on: bool = true:
	set(value):
		music_on = value
		sound_changed.emit()
		save_settings()
var sfx_on: bool = true:
	set(value):
		sfx_on = value
		sound_changed.emit()
		save_settings()

## Stream state, kept in step with OBS by the Obs autoload.
var is_live: bool = false:
	set(value):
		is_live = value
		live_since_msec = Time.get_ticks_msec() if value else 0
		live_changed.emit(value)
var live_since_msec: int = 0

# ---- Projects and games ---------------------------------------------------
var projects: Array[Dictionary] = [
	{
		"id": "lantern", "name": "Lanternbearers", "genre": "2.5D action RPG",
		"icon": "res://assets/art/icons/lanternbearers.png", "tint": Color("#2A1A12"),
		"pitch": "Diablo-style dungeon crawler with FFXI jobs and subjobs",
		"folder": "~/Projects/Lanternbearers", "engine": "Godot 4.7.2",
		"repo": "github.com/redhairss/lanternbearers", "branch": "main",
		"online": "redhairss.itch.io/lanternbearers", "next": "Steam Next Fest, June 2027",
		"itch": "",
		# The Godot project is a subfolder of the repo.
		"godot": "~/Projects/Lanternbearers/2.5d-top-down-rpg",
		# Ship checklist (community/browser_demo_ship_checklist.md): all three
		# builds, versioned from project.godot's config/version.
		"pushes": [
			{"dir": "builds/windows", "target": "redhairss/lanternbearers:windows"},
			{"dir": "builds/linux", "target": "redhairss/lanternbearers:linux"},
			{"dir": "builds/web", "target": "redhairss/lanternbearers:html5"},
		],
		"version_file": "2.5d-top-down-rpg/project.godot",
	},
	{
		"id": "grind", "name": "Grind Fest MMO", "genre": "2D MMO",
		"icon": "res://assets/art/icons/grindfest.png", "tint": Color("#14281A"),
		"pitch": "Real-time 2D grinding MMO with parties and trading",
		"folder": "~/Projects/Grind Fest MMO", "engine": "Godot 4.7.2",
		"repo": "github.com/redhairss/grindfestmmo", "branch": "main",
		"online": "itch.io + RaGEZONE · server on VPS", "next": "[next milestone]",
		"itch": "",
		# Playtest runs the launcher (its own Godot project), which patches and starts the game.
		"playtest": "~/Projects/Grind Fest MMO/launcher",
		# Only the launcher goes to itch: it updates the game itself.
		# (launcher/export_presets.cfg exports to build/launcher/.)
		"pushes": [{"dir": "build/launcher", "target": "redhairss/grindfestmmo:windows"}],
	},
	{
		"id": "drift", "name": "The Drift", "genre": "Monster-part crafting",
		"icon": "res://assets/art/icons/the-drift.png", "tint": Color("#1A1740"),
		"pitch": "Castaway RPG: carve monster parts, craft gear, grow your crystal home",
		"folder": "~/Projects/The Drift", "engine": "Godot 4.7.2",
		"repo": "github.com/redhairss/the-drift", "branch": "main",
		"online": "[not published yet]", "next": "[next milestone]",
		"itch": "",
	},
]

## Library opens its + add game list when it next loads (Home's + ADD GAME).
var add_game_on_library: bool = false

## Project details Kyle edited (EDIT INFO, PUSH TO ITCH), saved:
## project id -> {key: text}. Keys are PROJECT_INFO_KEYS.
var _project_info: Dictionary = {}
const PROJECT_INFO_KEYS: Array[String] = ["next", "online", "itch", "pitch"]

## Projects made with + NEW PROJECT (saved): {"name", "kind": "2d"|"3d"}.
## Shown after the three above, in ~/Projects/<name>.
var custom_projects: Array[Dictionary] = []
var projects_dir: String = "~/Projects"

## Home screen LIBRARY row. "launch" = pixelia-launch arguments.
var home_games: Array[Dictionary] = [
	{"name": "Steam", "sub": "Big Picture", "launch": ["steam-bigpicture"]},
	{"name": "CatsEyeXI", "sub": "FFXI server", "launch": ["lutris", "catseyexi"]},
	{"name": "OSRS", "sub": "RuneLite", "launch": ["flatpak", "net.runelite.RuneLite"]},
	{"name": "City of Heroes", "sub": "Homecoming", "launch": ["lutris", "city-of-heroes"]},
	{"name": "Emulators", "sub": "Retro collection", "launch": ["flatpak", "net.retrodeck.retrodeck"]},
]

## Library screen grid, rebuilt by _rebuild_library(): RetroDECK, then the
## games Kyle added, then Steam. kind is the filter: STEAM, RETRODECK or ADDED.
## "launch" = pixelia-launch arguments.
var library: Array[Dictionary] = []
const RETRODECK: Dictionary = {"id": "retrodeck", "name": "RetroDECK", "cover": "RETRO", "source": "Emulators + ES-DE (Flatpak)", "kind": "RETRODECK", "tint": Color("#2B1F55"), "launch": ["flatpak", "net.retrodeck.retrodeck"]}
## Games and apps added with + (saved): {"name", "launch", "source"?}. RuneLite to start.
var added_games: Array[Dictionary] = [{"name": "RuneLite (OSRS)", "launch": ["flatpak", "net.runelite.RuneLite"]}]
## Tints behind added games' placeholder covers, in turn.
const ADDED_TINTS: Array[Color] = [Color("#1F3A2E"), Color("#2E1F3A"), Color("#3A2E1F"), Color("#1F2E3A")]
var _steam_games: Array[Dictionary] = []
## Tints behind Steam covers (and their placeholders), in turn.
const STEAM_TINTS: Array[Color] = [
	Color("#1A2440"), Color("#3A1F2E"), Color("#1F3340"), Color("#33301A"),
	Color("#241A40"), Color("#1A3A38"), Color("#40261A"), Color("#1F2A1A"),
]
var steam_loaded: bool = false
var _cover_cache: Dictionary[String, Texture2D] = {}

## Library game ids marked ★ favorite (saved). Change with set_favorite().
var favorites: Dictionary[String, bool] = {}

## A newer PixeliaOS image is waiting (check_for_update found it).
var update_available: bool = false

## When the shell last started each non-Steam game: id -> unix time (saved).
## Steam keeps its own times (pixelia-steam-list).
var launched: Dictionary[String, int] = {}
var selected_game_id: String = "retrodeck"

## Quick menu meters (out of 14 blocks) and toggles.
var volume: int = 9
var brightness: int = 12
var toggles: Dictionary[String, bool] = {"WI-FI": true, "BLUETOOTH": true, "DND": false}

## The Home CONTINUE card's project: the last one opened in Godot (saved).
var last_project_id: String = "lantern":
	set(value):
		last_project_id = value
		save_settings()
## Project to show when the Projects screen opens (set by Home's tiles).
var selected_project_id: String = "lantern"

var stream_handle: String = "ADHDGamerzzz"

## Which monitor the shell opens on, by position: "left" or "right". Games
## open on KDE's main monitor, so the shell can sit on the other one.
var shell_screen: String = "right":
	set(value):
		shell_screen = value
		save_settings()


func _ready() -> void:
	load_settings()
	_apply_accent()
	_rebuild_library()
	move_to_screen.call_deferred()


## Read the saved settings. Anything missing or unknown keeps its default.
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return
	_loading_settings = true
	var accent_name: String = cfg.get_value("look", "accent", "CRYSTAL")
	if ACCENTS.has(accent_name):
		accent = ACCENTS[accent_name]
	var wall: String = cfg.get_value("look", "wallpaper", wallpaper)
	if WALLPAPERS.has(wall):
		wallpaper = wall
	cursor_large = cfg.get_value("look", "cursor_large", false)
	music_on = cfg.get_value("sound", "music", true)
	sfx_on = cfg.get_value("sound", "effects", true)
	var screen: String = cfg.get_value("display", "screen", shell_screen)
	if screen in ["left", "right"]:
		shell_screen = screen
	var custom: Variant = cfg.get_value("projects", "custom", [])
	if custom is Array:
		for c: Variant in custom:
			if c is Dictionary and c.get("name") is String and get_project(project_id(c["name"])).is_empty():
				_append_custom_project(c["name"], String(c.get("kind", "2d")))
	_project_info.clear()
	var info: Variant = cfg.get_value("projects", "info", {})
	if info is Dictionary:
		for id: Variant in info:
			var fields: Variant = info[id]
			if not fields is Dictionary:
				continue
			for key: Variant in fields:
				if String(key) in PROJECT_INFO_KEYS and fields[key] is String:
					_apply_project_info(String(id), String(key), fields[key])
	var last: String = cfg.get_value("projects", "last", last_project_id)
	if not get_project(last).is_empty():
		last_project_id = last
		selected_project_id = last
	favorites.clear()
	for id: Variant in cfg.get_value("library", "favorites", []):
		favorites[String(id)] = true
	launched.clear()
	var times: Variant = cfg.get_value("library", "launched", {})
	if times is Dictionary:
		for id: Variant in times:
			if times[id] is int:
				launched[String(id)] = times[id]
	var added: Variant = cfg.get_value("library", "added", null)
	if added is Array:
		added_games.clear()
		for g: Variant in added:
			if g is Dictionary and g.get("name") is String and g.get("launch") is Array:
				var entry: Dictionary = {"name": g["name"], "launch": g["launch"]}
				if g.get("source") is String:
					entry["source"] = g["source"]
				added_games.append(entry)
	_loading_settings = false


## Write the settings file. Called whenever a saved setting changes.
func save_settings() -> void:
	if _loading_settings:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("look", "accent", ACCENTS.find_key(accent))
	cfg.set_value("look", "wallpaper", wallpaper)
	cfg.set_value("look", "cursor_large", cursor_large)
	cfg.set_value("sound", "music", music_on)
	cfg.set_value("sound", "effects", sfx_on)
	cfg.set_value("display", "screen", shell_screen)
	cfg.set_value("projects", "last", last_project_id)
	cfg.set_value("projects", "custom", custom_projects)
	cfg.set_value("projects", "info", _project_info)
	cfg.set_value("library", "favorites", favorites.keys())
	cfg.set_value("library", "added", added_games)
	cfg.set_value("library", "launched", launched)
	DirAccess.make_dir_recursive_absolute(settings_path.get_base_dir())
	var err: Error = cfg.save(settings_path)
	if err != OK:
		push_warning("App: could not save settings to %s (%s)" % [settings_path, error_string(err)])


## KDE's per-user autostart override for the image's
## /etc/xdg/autostart/pixelia-shell.desktop. Hidden=true there means "off"
## (the same file KDE's Autostart settings page writes).
func _autostart_override() -> String:
	return OS.get_environment("HOME").path_join(".config/autostart/pixelia-shell.desktop")


## Does PixeliaOS open when Kyle logs in? (On unless switched off.)
func login_autostart() -> bool:
	var text: String = FileAccess.get_file_as_string(_autostart_override())
	return not text.contains("Hidden=true")


## Switch opening at login on or off. Returns false if it couldn't.
func set_login_autostart(on: bool) -> bool:
	var path: String = _autostart_override()
	if on:
		if FileAccess.file_exists(path):
			return DirAccess.remove_absolute(path) == OK
		return true
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("[Desktop Entry]\nType=Application\nName=PixeliaOS\nExec=pixelia-shell\nHidden=true\n")
	f.close()
	return true


## Project id for a name: "custom_" + lowercase letters and digits.
func project_id(project_name: String) -> String:
	var id: String = ""
	for ch: String in project_name.to_lower():
		id += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	return "custom_" + id


## Is this a usable new project name? "" if yes, else what's wrong (shown
## as a notice). Same rule as pixelia-dev new.
func check_project_name(project_name: String) -> String:
	if project_name == "":
		return "TYPE A NAME FIRST"
	var re := RegEx.create_from_string("^[A-Za-z0-9][A-Za-z0-9 _-]{0,39}$")
	if re.search(project_name) == null:
		return "USE LETTERS, NUMBERS, SPACES, - OR _"
	for p: Dictionary in projects:
		if String(p["name"]).to_lower() == project_name.to_lower() or project_id(p["name"]) == project_id(project_name):
			return "%s IS ALREADY A PROJECT" % project_name.to_upper()
	return ""


## + NEW PROJECT (Home and Projects): ask for a name and a kind over `host`,
## then make it with pixelia-dev new and open it in Godot.
func start_new_project(host: Control) -> void:
	ChoiceMenu.open_over(host, "NEW PROJECT", [
		{"text": "2D PIXEL ART  ·  COMPATIBILITY", "action": _create_project.bind("2d")},
		{"text": "2D/3D  ·  FORWARD+", "action": _create_project.bind("3d")},
	], "Type a name, then pick a kind. It goes in ~/Projects with git set up, and opens in Godot.",
		{"placeholder": "PROJECT NAME", "validate": check_project_name})


func _create_project(project_name: String, kind: String) -> void:
	var folder: String = projects_dir.path_join(project_name)
	notify("MAKING %s..." % project_name.to_upper(), false)
	Host.run_async("pixelia-dev", PackedStringArray(["new", folder, kind]), func(result: Dictionary) -> void:
		if result["code"] != 0:
			var why: String = String(result["output"]).trim_prefix("pixelia-dev: ")
			notify(why.to_upper() if result["code"] == 2 else "COULD NOT MAKE %s" % project_name.to_upper())
			push_warning("pixelia-dev new failed: %s" % result["output"])
			return
		var id: String = add_custom_project(project_name, kind)
		selected_project_id = id
		last_project_id = id
		Host.run("pixelia-dev", PackedStringArray(["editor", folder]))
		notify("MADE %s · OPENING GODOT" % project_name.to_upper(), false)
		go_to(&"projects"))


func is_custom_project(id: String) -> bool:
	return custom_projects.any(func(c: Dictionary) -> bool: return project_id(c["name"]) == id)


## Take a + NEW PROJECT project off the shell (saved). Never touches files.
func remove_custom_project(id: String) -> void:
	custom_projects = custom_projects.filter(func(c: Dictionary) -> bool: return project_id(c["name"]) != id)
	projects = projects.filter(func(p: Dictionary) -> bool: return p["id"] != id)
	_project_info.erase(id)
	if last_project_id == id:
		last_project_id = projects[0]["id"]
	if selected_project_id == id:
		selected_project_id = last_project_id
	save_settings()


## Home's PROJECTS row: every project, or with more than 4, the last one
## opened first and then the rest in order, 4 in all.
func home_projects() -> Array[Dictionary]:
	if projects.size() <= 4:
		return projects
	var row: Array[Dictionary] = [get_project(last_project_id)]
	for p: Dictionary in projects:
		if row.size() == 4:
			break
		if p["id"] != last_project_id:
			row.append(p)
	return row


## Add a project made by pixelia-dev new (saved). Returns its id.
func add_custom_project(project_name: String, kind: String) -> String:
	var id: String = _append_custom_project(project_name, kind)
	save_settings()
	return id


func _append_custom_project(project_name: String, kind: String) -> String:
	custom_projects.append({"name": project_name, "kind": kind})
	var id: String = project_id(project_name)
	projects.append({
		"id": id, "name": project_name, "genre": "Godot · %s" % ("2D pixel art" if kind == "2d" else "2D/3D"),
		"icon": "res://assets/art/icons/new-project.png", "tint": Color("#1A2A40"),
		"pitch": "A new Godot project",
		"folder": projects_dir.path_join(project_name), "engine": "Godot 4.7.2",
		"repo": "[no repo yet]", "branch": "main",
		"online": "[not published yet]", "next": "[next milestone]",
		"itch": "",
	})
	return id


## itch.io push target "user/game:channel" for butler, or "" if it's wrong.
func check_itch_target(target: String) -> String:
	if RegEx.create_from_string("^[A-Za-z0-9_-]+/[A-Za-z0-9_-]+:[A-Za-z0-9._-]+$").search(target) == null:
		return "TYPE IT LIKE redhairss/the-drift:linux".to_upper()
	return ""


func set_itch_target(id: String, target: String) -> void:
	set_project_info(id, "itch", target)


## Change a project detail (next, online, itch, pitch) and save it.
func set_project_info(id: String, key: String, value: String) -> void:
	_apply_project_info(id, key, value)
	save_settings()


func _apply_project_info(id: String, key: String, value: String) -> void:
	var p: Dictionary = get_project(id)
	if p.is_empty():
		return
	p[key] = value
	if not _project_info.has(id):
		_project_info[id] = {}
	_project_info[id][key] = value


## Home's LIBRARY row: Steam (Big Picture) then up to 4 favorites, in
## Library order. No favorites: the default row (home_games).
func home_row() -> Array[Dictionary]:
	load_steam_games()
	var row: Array[Dictionary] = [home_games[0]]
	for g: Dictionary in favorite_games():
		if row.size() == 5:
			break
		var sub: String = {"STEAM": "Steam", "RETRODECK": "Emulators"}.get(g["kind"], "Lutris" if g["launch"][0] == "lutris" else "App")
		row.append({"name": g["name"], "sub": sub, "launch": g["launch"]})
	return row if row.size() > 1 else home_games


## Library games marked favorite, in Library order.
func favorite_games() -> Array[Dictionary]:
	return library.filter(func(g: Dictionary) -> bool: return favorites.has(g["id"]))


func set_favorite(id: String, on: bool) -> void:
	if on:
		favorites[id] = true
	else:
		favorites.erase(id)
	save_settings()


## Add a game or app to the Library (saved). `source` is shown under its name.
func add_game(game_name: String, launch_args: Array, source: String) -> void:
	added_games.append({"name": game_name, "launch": launch_args, "source": source})
	_rebuild_library()
	selected_game_id = _added_id(launch_args)
	save_settings()


func remove_added_game(id: String) -> void:
	added_games = added_games.filter(func(g: Dictionary) -> bool: return _added_id(g["launch"]) != id)
	favorites.erase(id)
	_rebuild_library()
	save_settings()


## Is this launch command already in the Library (or on the Home row)?
func has_game(launch_args: Array) -> bool:
	for g: Dictionary in library:
		if g["launch"] == launch_args:
			return true
	return false


func _added_id(launch_args: Array) -> String:
	return "added_" + "_".join(PackedStringArray(launch_args.map(func(a: Variant) -> String: return str(a))))


func _rebuild_library() -> void:
	library = [RETRODECK.duplicate()]
	var i: int = 0
	for g: Dictionary in added_games:
		var kind: String = g["launch"][0]
		library.append({
			"id": _added_id(g["launch"]), "name": g["name"], "cover": String(g["name"]).to_upper(),
			"source": g.get("source", "Added app (Lutris)" if kind == "lutris" else "Added app (Flatpak)"),
			"kind": "ADDED", "tint": ADDED_TINTS[i % ADDED_TINTS.size()], "launch": g["launch"],
		})
		i += 1
	for g: Dictionary in library:
		if launched.has(g["id"]):
			g["last_played"] = launched[g["id"]]
	library.append_array(_steam_games)


## Ask Main to show a screen by name (a key of SCREENS).
func go_to(screen: StringName) -> void:
	if not SCREENS.has(screen):
		push_error("App.go_to: unknown screen '%s'" % screen)
		return
	current_screen = screen
	screen_changed.emit(screen)


## Read the installed Steam games (pixelia-steam-list) into `library`, once
## per session unless `force`.
func load_steam_games(force: bool = false) -> void:
	if steam_loaded and not force:
		return
	var first: bool = not steam_loaded
	steam_loaded = true
	_steam_games.clear()
	var parsed: Variant = JSON.parse_string(Host.query("pixelia-steam-list"))
	if not parsed is Array:
		_rebuild_library()
		if first: # say it once, not on every Library visit
			notify("COULD NOT READ THE STEAM LIBRARY")
		return
	var i: int = 0
	for s: Dictionary in parsed:
		_steam_games.append({
			"id": "steam_" + String(s["appid"]), "name": s["name"], "cover": String(s["name"]).to_upper(),
			"source": "Steam", "kind": "STEAM", "tint": STEAM_TINTS[i % STEAM_TINTS.size()],
			"launch": ["steam", s["appid"]], "cover_path": s["cover"],
			"last_played": int(s["last_played"]), "playtime_min": int(s["playtime_min"]),
		})
		i += 1
	_rebuild_library()


## "DEC 9, 2026" for a unix time, in this PC's time zone.
func local_date(unix_time: int) -> String:
	var bias_sec: int = int(Time.get_time_zone_from_system()["bias"]) * 60
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(unix_time + bias_sec)
	return "%s %d, %d" % [TopBar.MONTHS[d["month"] - 1], d["day"], d["year"]]


## Start a game or app with pixelia-launch and tell the player how it went.
func launch(args: Array, title: String) -> void:
	var result: Dictionary = Host.execute("pixelia-launch", PackedStringArray(args))
	if result["code"] == 0:
		notify("STARTING %s" % title.to_upper(), false)
		_note_launch(args)
	elif result["code"] == 2:
		notify("%s: %s" % [title.to_upper(), String(result["output"]).trim_prefix("pixelia-launch: ").to_upper()])
	else:
		notify("COULD NOT START %s" % title.to_upper())
		push_warning("launch failed: %s" % result["output"])


## Save the start time of a non-Steam Library game (Steam tracks its own).
func _note_launch(args: Array) -> void:
	for g: Dictionary in library:
		if g["kind"] != "STEAM" and g["launch"] == args:
			launched[g["id"]] = int(Time.get_unix_time_from_system())
			g["last_played"] = launched[g["id"]]
			save_settings()
			return


## Ask once whether a newer PixeliaOS image is out (Main calls it a little
## after startup). Quiet when there's none or the check fails.
func check_for_update() -> void:
	HostSys.run(["update-check"], func(result: Dictionary) -> void:
		var data: Variant = JSON.parse_string(result["output"]) if result["code"] == 0 else null
		if data is Dictionary and data.get("available", false):
			update_available = true
			notify("A NEW PIXELIAOS VERSION IS READY · CONFIG > INSTALL UPDATE", false))


## Put the shell on the leftmost or rightmost monitor (shell_screen). With
## one monitor it stays put. Fullscreen is dropped for the move and put back.
func move_to_screen() -> void:
	var count: int = DisplayServer.get_screen_count()
	if count < 2:
		return
	var target: int = 0
	for i: int in count:
		var x: int = DisplayServer.screen_get_position(i).x
		var best: int = DisplayServer.screen_get_position(target).x
		if (shell_screen == "right" and x > best) or (shell_screen == "left" and x < best):
			target = i
	var window: Window = get_window()
	if window.current_screen == target:
		return
	var mode: Window.Mode = window.mode
	if mode == Window.MODE_FULLSCREEN or mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
		window.mode = Window.MODE_WINDOWED
	window.current_screen = target
	window.mode = mode


func notify(text: String, warning: bool = true) -> void:
	print("Notice: ", text)
	notice.emit(text, warning)


## Cover art from disk, scaled down once (smoothly, it's not pixel art) to fit
## `box`, then shown 1:1. Cached. null if the file can't be read.
func cover_texture(path: String, box: Vector2i) -> Texture2D:
	var key: String = "%s@%dx%d" % [path, box.x, box.y]
	if _cover_cache.has(key):
		return _cover_cache[key]
	var img := Image.load_from_file(path) if path != "" else null
	if img == null or img.is_empty():
		return null
	var scale: float = minf(float(box.x) / img.get_width(), float(box.y) / img.get_height())
	img.resize(maxi(1, roundi(img.get_width() * scale)), maxi(1, roundi(img.get_height() * scale)), Image.INTERPOLATE_LANCZOS)
	var tex := ImageTexture.create_from_image(img)
	_cover_cache[key] = tex
	return tex


## Folder Playtest runs: the project's "playtest" folder if it has one
## (Grind Fest starts through its launcher), else the project folder.
func playtest_folder(p: Dictionary) -> String:
	return p.get("playtest", godot_folder(p))


## Where project.godot is: the project folder, or a subfolder of it.
func godot_folder(p: Dictionary) -> String:
	return p.get("godot", p["folder"])


## What PUSH TO ITCH uploads: [{"dir" (in the project folder), "target"}].
## Set ones (Lanternbearers, Grind Fest), else export/ to the itch page
## typed in EDIT INFO, else none.
func itch_pushes(p: Dictionary) -> Array[Dictionary]:
	var set_pushes: Array[Dictionary] = []
	set_pushes.assign(p.get("pushes", []))
	if not set_pushes.is_empty():
		return set_pushes
	if p.get("itch", "") != "":
		return [{"dir": "export", "target": p["itch"]}]
	return set_pushes


## The game's version for butler (config/version in the project's
## version_file), or "" when it has none.
func project_version(p: Dictionary) -> String:
	if not p.has("version_file"):
		return ""
	var path: String = String(p["folder"]).replace("~", OS.get_environment("HOME")).path_join(p["version_file"])
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return ""
	return String(cfg.get_value("application", "config/version", ""))


func get_project(id: String) -> Dictionary:
	for p: Dictionary in projects:
		if p["id"] == id:
			return p
	return {}


## Push the accent into the shared Theme so every control updates at once.
func _apply_accent() -> void:
	for type_name: StringName in THEME.get_stylebox_type_list():
		for item: StringName in THEME.get_stylebox_list(type_name):
			var box: StyleBox = THEME.get_stylebox(item, type_name)
			if box is PixelBox:
				var pb: PixelBox = box
				if pb.accent_fill:
					# Keep the box's own alpha (the mode menu's 10% wash).
					pb.bg_color = Color(accent, pb.bg_color.a)
				if pb.accent_border:
					pb.border_color = accent
	for pair: Array in ACCENT_COLOR_ITEMS:
		THEME.set_color(pair[0], pair[1], accent)
	var selection := Color(accent, 0.35)
	THEME.set_color("selection_color", "LineEdit", selection)
