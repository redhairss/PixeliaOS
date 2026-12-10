extends Node
## App: the one place for shared state. Accent color, current screen and the
## Phase 1 mock data. Autoloaded as `App`, so any script can use App.accent etc.

signal accent_changed(color: Color)
signal screen_changed(screen: StringName)
signal wallpaper_changed(id: String)
signal live_changed(live: bool)
signal cursor_size_changed(large: bool)
## A short message for the player (Main shows it above the hint bar).
signal notice(text: String, warning: bool)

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

## Changing this recolors every screen (the Theme is shared).
var accent: Color = CRYSTAL:
	set(value):
		accent = value
		_apply_accent()
		accent_changed.emit(accent)

var current_screen: StringName = &""

var wallpaper: String = "night_castle":
	set(value):
		wallpaper = value
		wallpaper_changed.emit(value)

## Cursor size from Config: false = NORMAL (2x), true = LARGE (3x).
var cursor_large: bool = false:
	set(value):
		cursor_large = value
		cursor_size_changed.emit(value)

## Stream state (mock: no OBS yet).
var is_live: bool = false:
	set(value):
		is_live = value
		live_since_msec = Time.get_ticks_msec() if value else 0
		live_changed.emit(value)
var live_since_msec: int = 0
var active_scene: int = 0

# ---- Mock data (Phase 1: no system calls) --------------------------------
var projects: Array[Dictionary] = [
	{
		"id": "lantern", "name": "Lanternbearers", "genre": "2.5D action RPG",
		"icon": "res://assets/art/icons/lanternbearers.png", "tint": Color("#2A1A12"),
		"pitch": "Diablo-style dungeon crawler with FFXI jobs and subjobs",
		"folder": "~/Projects/Lanternbearers", "engine": "Godot 4.7.2",
		"repo": "github.com/redhairss/lanternbearers", "branch": "main",
		"online": "redhairss.itch.io/lanternbearers", "next": "Steam Next Fest, June 2027",
		"itch": "redhairss/lanternbearers:linux",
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

## Home screen LIBRARY row. "launch" = pixelia-launch arguments.
var home_games: Array[Dictionary] = [
	{"name": "Steam", "sub": "Big Picture", "launch": ["steam-bigpicture"]},
	{"name": "CatsEyeXI", "sub": "FFXI server", "launch": ["lutris", "catseyexi"]},
	{"name": "OSRS", "sub": "RuneLite", "launch": ["flatpak", "net.runelite.RuneLite"]},
	{"name": "City of Heroes", "sub": "Homecoming", "launch": ["lutris", "city-of-heroes"]},
	{"name": "Emulators", "sub": "Retro collection", "launch": ["flatpak", "net.retrodeck.retrodeck"]},
]

## Library screen grid. kind is the filter: STEAM, RETRODECK or ADDED.
## "launch" = pixelia-launch arguments. Steam games are added by load_steam_games().
var library: Array[Dictionary] = [
	{"id": "retrodeck", "name": "RetroDECK", "cover": "RETRO", "source": "Emulators + ES-DE (Flatpak)", "kind": "RETRODECK", "tint": Color("#2B1F55"), "launch": ["flatpak", "net.retrodeck.retrodeck"]},
	{"id": "runelite", "name": "RuneLite (OSRS)", "cover": "RUNELITE", "source": "Added app (Flatpak)", "kind": "ADDED", "tint": Color("#1F3A2E"), "launch": ["flatpak", "net.runelite.RuneLite"]},
]
## Tints behind Steam covers (and their placeholders), in turn.
const STEAM_TINTS: Array[Color] = [
	Color("#1A2440"), Color("#3A1F2E"), Color("#1F3340"), Color("#33301A"),
	Color("#241A40"), Color("#1A3A38"), Color("#40261A"), Color("#1F2A1A"),
]
var steam_loaded: bool = false
var _cover_cache: Dictionary[String, Texture2D] = {}

## Library game ids marked ★ favorite.
var favorites: Dictionary[String, bool] = {}
var selected_game_id: String = "retrodeck"

var stream_scenes: Array[String] = ["[Your scene 1]", "[Your scene 2]", "[Your scene 3]", "[Your scene 4]"]

## Stream audio mixer: channel name -> level out of 14 blocks.
var audio_channels: Array[Dictionary] = [
	{"name": "[MIC]", "level": 9},
	{"name": "[DESKTOP AUDIO]", "level": 11},
	{"name": "[MUSIC]", "level": 6},
]

## Quick menu meters (out of 14 blocks) and toggles.
var volume: int = 9
var brightness: int = 12
var toggles: Dictionary[String, bool] = {"WI-FI": true, "BLUETOOTH": true, "DND": false}

var last_project_id: String = "lantern"
## Project to show when the Projects screen opens (set by Home's tiles).
var selected_project_id: String = "lantern"

var stream_handle: String = "ADHDGamerzzz"


func _ready() -> void:
	_apply_accent()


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
	steam_loaded = true
	library = library.filter(func(g: Dictionary) -> bool: return g["kind"] != "STEAM")
	var parsed: Variant = JSON.parse_string(Host.query("pixelia-steam-list"))
	if not parsed is Array:
		notify("COULD NOT READ THE STEAM LIBRARY")
		return
	var i: int = 0
	for s: Dictionary in parsed:
		library.append({
			"id": "steam_" + String(s["appid"]), "name": s["name"], "cover": String(s["name"]).to_upper(),
			"source": "Steam", "kind": "STEAM", "tint": STEAM_TINTS[i % STEAM_TINTS.size()],
			"launch": ["steam", s["appid"]], "cover_path": s["cover"],
			"last_played": int(s["last_played"]), "playtime_min": int(s["playtime_min"]),
		})
		i += 1


## Start a game or app with pixelia-launch and tell the player how it went.
func launch(args: Array, title: String) -> void:
	var result: Dictionary = Host.execute("pixelia-launch", PackedStringArray(args))
	if result["code"] == 0:
		notify("STARTING %s" % title.to_upper(), false)
	elif result["code"] == 2:
		notify("%s: %s" % [title.to_upper(), String(result["output"]).trim_prefix("pixelia-launch: ").to_upper()])
	else:
		notify("COULD NOT START %s" % title.to_upper())
		push_warning("launch failed: %s" % result["output"])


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
	return p.get("playtest", p["folder"])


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
