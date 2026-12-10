extends Control
## Screen 6: Stream. Go Live with on-air timer, devlog clip, replay, scene
## picker, clip list, and a right column that swaps between the audio mixer
## and Twitch chat (View button / F2, or the AUDIO · CHAT tabs). All driven by
## OBS through the Obs autoload; chat comes from the Twitch autoload. While OBS is closed it shows placeholders, and Go Live (or any
## OBS button) opens OBS.

## How many scene tiles and mixer channels fit. Past 4 scenes the tiles get
## shorter (3 rows of 2) so the block keeps its height.
const MAX_SCENES: int = 6
const SCENE_TILE_HEIGHT: int = 200
const SCENE_TILE_HEIGHT_SHORT: int = 128
const MAX_CHANNELS: int = 4
const PLACEHOLDER_SCENES: Array[String] = ["[Your scene 1]", "[Your scene 2]", "[Your scene 3]", "[Your scene 4]"]
const PLACEHOLDER_CHANNELS: Array[String] = ["[MIC]", "[DESKTOP AUDIO]", "[MUSIC]"]
## Mixer meters show the OBS fader: -60 dB (empty) to 0 dB (full).
const METER_FLOOR_DB: float = -60.0
const METER_BLOCKS: int = 14
const HINTS: PackedStringArray = ["a:SWITCH SCENE", "y:GO LIVE", "x:CLIP", "VIEW:%s", "b:BACK"]

## Which right-column page shows (&"audio" or &"chat"); kept between visits.
static var _page: StringName = &"audio"

@onready var _go_live: GlyphButton = %GoLive
@onready var _status: Label = %Status
@onready var _status_box: PixelGlyph = %StatusBox
@onready var _timer: Label = %Timer
@onready var _scenes: GridContainer = %Scenes
@onready var _mixer: VBoxContainer = %Mixer

var _scene_buttons: Array[Button] = []
var _shown_scenes: Array[String] = []
var _shown_channels: Array[String] = []
## Channel name -> {"mute": Button, "meter": BlockMeter}.
var _channels: Dictionary[String, Dictionary] = {}
## Clip file -> length in seconds, from pixelia-dev clips (asked in the
## background, once per new clip).
var _clip_seconds: Dictionary = {}
var _asking_lengths: bool = false


func _ready() -> void:
	%TopBar.tab_chosen.connect(App.go_to)
	%Handle.text = App.stream_handle
	_go_live.pressed.connect(Obs.toggle_stream)
	%RecordClip.pressed.connect(Obs.toggle_clip)
	%SaveReplay.pressed.connect(Obs.save_replay)
	%Tick.timeout.connect(_refresh_timer)
	App.accent_changed.connect(func(_c: Color) -> void: _refresh())
	App.live_changed.connect(func(_live: bool) -> void: _refresh())
	Obs.changed.connect(_refresh)
	var tabs := ButtonGroup.new()
	%AudioTab.button_group = tabs
	%ChatTab.button_group = tabs
	%AudioTab.pressed.connect(_show_page.bind(&"audio"))
	%ChatTab.pressed.connect(_show_page.bind(&"chat"))
	# Going live brings chat up.
	App.live_changed.connect(func(live: bool) -> void:
		if live:
			_show_page(&"chat"))
	_show_page(_page)
	_refresh()
	_go_live.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	# While typing in chat, Ctrl+F / Y / X must not go live or start a clip.
	var typing: bool = get_viewport().gui_get_focus_owner() is LineEdit
	if event.is_action_pressed(&"swap_panel", false, true):
		_show_page(&"chat" if _page == &"audio" else &"audio")
	elif typing and (event.is_action(&"search") or event.is_action(&"alt_action")):
		return
	elif event.is_action_pressed(&"search", false, true):
		Obs.toggle_stream()
	elif event.is_action_pressed(&"alt_action", false, true):
		Obs.toggle_clip()
	elif event.is_action_pressed(&"ui_cancel"):
		App.go_to(&"home")
	else:
		return
	get_viewport().set_input_as_handled()


## Show the mixer or the chat in the right column. Focus follows if it was
## in the column.
func _show_page(page: StringName) -> void:
	var chat: ChatPanel = %ChatPage
	var focus: Control = get_viewport().gui_get_focus_owner()
	var focus_in_column: bool = focus != null and %Right.is_ancestor_of(focus)
	_page = page
	%AudioPage.visible = page == &"audio"
	chat.visible = page == &"chat"
	%AudioTab.set_pressed_no_signal(page == &"audio")
	%ChatTab.set_pressed_no_signal(page == &"chat")
	var hints: PackedStringArray = HINTS.duplicate()
	hints[3] = hints[3] % ("AUDIO" if page == &"chat" else "CHAT")
	%HintBar.hints = hints
	if focus_in_column:
		if page == &"chat":
			chat.main_control().grab_focus()
		else:
			_go_live.grab_focus()


## Redraw everything that depends on OBS state, live state or the accent.
func _refresh() -> void:
	var live: bool = App.is_live
	var status_color: Color = App.ON_AIR if live else App.SYSTEM
	_status.text = "LIVE" if live else "OFFLINE"
	_status.add_theme_color_override("font_color", status_color)
	_status_box.color = status_color
	_timer.add_theme_color_override("font_color", status_color)
	_go_live.theme_type_variation = &"EndStreamButton" if live else &"GoLiveButton"
	_go_live.label = "END STREAM" if live else "GO LIVE"
	_go_live.glyph = &"square" if live else &"dot"
	%RecordClip.label = "STOP CLIP" if Obs.recording else "RECORD DEVLOG CLIP"
	%SaveReplay.text = "SAVE REPLAY (LAST 30S)" if Obs.replay_active or not Obs.connected else "TURN ON REPLAY BUFFER"
	%Platform.text = (Obs.platform if Obs.platform != "" else "STREAM SERVICE NOT SET") if Obs.connected else "[PLATFORM]"
	%ObsNote.text = "OBS · CONNECTED ON PORT 4455" if Obs.connected else "OBS IS CLOSED\nGO LIVE OPENS IT"
	_refresh_timer()
	_refresh_scenes()
	_refresh_mixer()
	_refresh_clips()


func _refresh_timer() -> void:
	if not App.is_live:
		_timer.text = "--:--:--"
		return
	var secs: int = (Time.get_ticks_msec() - App.live_since_msec) / 1000
	_timer.text = "%02d:%02d:%02d" % [secs / 3600, (secs / 60) % 60, secs % 60]


func _refresh_scenes() -> void:
	var names: Array[String] = Obs.scenes.slice(0, MAX_SCENES) if Obs.connected else PLACEHOLDER_SCENES
	if names != _shown_scenes:
		var had_focus: bool = _scene_buttons.any(func(b: Button) -> bool: return b.has_focus())
		for b: Button in _scene_buttons:
			b.queue_free()
		_scene_buttons.clear()
		var tile_height: int = SCENE_TILE_HEIGHT if names.size() <= 4 else SCENE_TILE_HEIGHT_SHORT
		for scene: String in names:
			_scene_buttons.append(_make_scene(scene, tile_height))
		_shown_scenes = names.duplicate()
		if had_focus:
			_go_live.grab_focus()
	var live: bool = App.is_live
	for i: int in _scene_buttons.size():
		var b: Button = _scene_buttons[i]
		var on: bool = Obs.connected and _shown_scenes[i] == Obs.current_scene
		var tag: Label = b.find_child("Tag", true, false)
		var mark: PixelGlyph = b.find_child("Mark", true, false)
		var tag_color: Color = App.SYSTEM
		if on:
			tag_color = App.ON_AIR if live else App.accent
			tag.text = "ON AIR" if live else "ACTIVE"
			mark.glyph = &"dot" if live else &"play"
		else:
			tag.text = "SCENE %d" % (i + 1)
		mark.visible = on
		mark.color = tag_color
		tag.add_theme_color_override("font_color", tag_color)
		Tile.set_selected_look(b, on)


func _refresh_mixer() -> void:
	var names: Array[String] = []
	if Obs.connected:
		for input: Dictionary in Obs.inputs.slice(0, MAX_CHANNELS):
			names.append(input["name"])
	else:
		names = PLACEHOLDER_CHANNELS
	if names != _shown_channels:
		for child: Node in _mixer.get_children():
			child.queue_free()
		_channels.clear()
		for channel: String in names:
			_mixer.add_child(_make_channel(channel))
		_shown_channels = names.duplicate()
	for input: Dictionary in Obs.inputs:
		if not _channels.has(input["name"]):
			continue
		var mute: Button = _channels[input["name"]]["mute"]
		var meter: BlockMeter = _channels[input["name"]]["meter"]
		mute.set_pressed_no_signal(input["muted"])
		mute.text = "MUTED" if input["muted"] else "MUTE"
		meter.muted = input["muted"]
		var db: float = input["volume_db"]
		meter.value = clampi(roundi((db - METER_FLOOR_DB) / -METER_FLOOR_DB * METER_BLOCKS), 0, METER_BLOCKS)


func _refresh_clips() -> void:
	var lines: PackedStringArray = []
	var clips: Array[Dictionary] = Obs.recent_clips(2)
	for clip: Dictionary in clips:
		var parts: PackedStringArray = [String(clip["name"]).get_basename()]
		var length: String = _length_text(_clip_seconds.get(clip["name"], 0))
		if length != "":
			parts.append(length)
		parts.append(App.local_date(clip["modified"]))
		lines.append(" · ".join(parts))
	# Not while recording: the newest file is still growing.
	if not Obs.recording and not _asking_lengths and clips.any(func(c: Dictionary) -> bool: return not _clip_seconds.has(c["name"])):
		_asking_lengths = true
		Host.run_async("pixelia-dev", PackedStringArray(["clips", Obs.home_path(Obs.DEVLOG_DIR)]), _on_clip_lengths)
	if lines.is_empty():
		lines.append("NO CLIPS YET")
	lines.append("SAVED TO ~/%s" % Obs.DEVLOG_DIR)
	%ClipsText.text = "\n".join(lines)


func _on_clip_lengths(result: Dictionary) -> void:
	_asking_lengths = false
	var data: Variant = JSON.parse_string(result["output"]) if result["code"] == 0 else null
	if not data is Dictionary:
		# No lengths (don't ask again for these); names and dates still show.
		data = {}
		for clip: Dictionary in Obs.recent_clips(2):
			data[clip["name"]] = 0
	_clip_seconds.merge(data, true)
	if is_inside_tree():
		_refresh_clips()


## "1:05" for a clip length, "" when unknown.
static func _length_text(seconds: int) -> String:
	if seconds <= 0:
		return ""
	return "%d:%02d" % [seconds / 60, seconds % 60]


func _make_scene(scene: String, height: int) -> Button:
	var b := Button.new()
	b.theme_type_variation = &"Tile"
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(Obs.set_scene.bind(scene))
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 19)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tag_row := HBoxContainer.new()
	tag_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_row.add_theme_constant_override("separation", 10)
	var mark := PixelGlyph.new()
	mark.name = "Mark"
	mark.pixel_scale = 2
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tag := Label.new()
	tag.name = "Tag"
	tag.theme_type_variation = &"SystemLabel"
	tag_row.add_child(mark)
	tag_row.add_child(tag)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var title := Label.new()
	title.theme_type_variation = &"SmallLabel"
	title.add_theme_font_override("font", load("res://theme/fonts/pixelify_700.tres"))
	title.add_theme_font_size_override("font_size", 27)
	title.text = scene
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(tag_row)
	col.add_child(spacer)
	col.add_child(title)
	margin.add_child(col)
	b.add_child(margin)
	_scenes.add_child(b)
	return b


func _make_channel(channel: String) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 11)
	var head := HBoxContainer.new()
	var name_label := Label.new()
	name_label.theme_type_variation = &"SmallLabel"
	name_label.add_theme_font_size_override("font_size", 27)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.text = channel.to_upper()
	var meter := BlockMeter.new()
	meter.block_count = METER_BLOCKS
	meter.value = 0
	meter.warn_from = 12
	var mute := Button.new()
	mute.theme_type_variation = &"MuteToggle"
	mute.toggle_mode = true
	mute.text = "MUTE"
	mute.custom_minimum_size = Vector2(0, 48)
	# The button shows OBS's state: ask OBS, and _refresh_mixer() sets it
	# when OBS confirms (or puts it back if OBS is closed).
	mute.toggled.connect(func(on: bool) -> void:
		mute.set_pressed_no_signal(not on)
		Obs.set_muted(channel, on))
	head.add_child(name_label)
	head.add_child(mute)
	col.add_child(head)
	col.add_child(meter)
	_channels[channel] = {"mute": mute, "meter": meter}
	return col
