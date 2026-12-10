extends Control
## Screen 6: Stream, the remote for OBS (which runs hidden in the tray).
## Left: Go Live with on-air timer, Record, devlog clip, replay and stream
## health. Middle: a live preview of what viewers see, the scene strip and
## on/off switches for the sources in the current scene. Right: audio mixer or
## Twitch chat (View button / F2, or the AUDIO · CHAT tabs). OBS state comes
## from the Obs autoload, chat from the Twitch autoload.

## Scenes sit in one row under the preview.
const MAX_SCENES: int = 6
const SCENE_TILE_HEIGHT: int = 84
const MAX_CHANNELS: int = 4
const PLACEHOLDER_SCENES: Array[String] = ["[Scene 1]", "[Scene 2]", "[Scene 3]", "[Scene 4]", "[Scene 5]"]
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
var _source_buttons: Array[Button] = []
## [scene, [item ids]] the source switches were built for.
var _shown_sources: Array = []


func _ready() -> void:
	%TopBar.tab_chosen.connect(App.go_to)
	%Handle.text = App.stream_handle
	_go_live.pressed.connect(Obs.toggle_stream)
	%Record.pressed.connect(Obs.toggle_record)
	%RecordClip.pressed.connect(Obs.toggle_clip)
	%SaveReplay.pressed.connect(Obs.save_replay)
	%Tick.timeout.connect(_refresh_timer)
	App.accent_changed.connect(func(_c: Color) -> void: _refresh())
	App.live_changed.connect(func(_live: bool) -> void: _refresh())
	Obs.changed.connect(_refresh)
	Obs.health_changed.connect(_refresh_health)
	Obs.preview_frame.connect(func(texture: Texture2D) -> void: %Picture.texture = texture)
	Obs.preview_wanted = true
	tree_exiting.connect(func() -> void: Obs.preview_wanted = false)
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
	var clip: bool = Obs.is_clip_running()
	%RecordClip.label = "STOP CLIP" if clip else "CLIP"
	%RecordClip.glyph = &"square" if clip else &"dot"
	%Record.glyph = &"square" if Obs.recording and not clip else &"dot"
	%SaveReplay.text = "REPLAY 30S" if Obs.replay_active or not Obs.connected else "REPLAY OFF"
	%Platform.text = (Obs.platform if Obs.platform != "" else "STREAM SERVICE NOT SET") if Obs.connected else "[PLATFORM]"
	%ObsNote.text = "OBS RUNS HIDDEN IN THE TRAY\nITS TRAY ICON OPENS SETTINGS" if Obs.connected else "OBS IS STARTING OR CLOSED\nGO LIVE OPENS IT"
	%Empty.visible = not Obs.connected
	if not Obs.connected:
		%Picture.texture = null
	%PreviewTag.text = ("ON AIR · " if live else "PREVIEW · ") + Obs.current_scene.to_upper() if Obs.connected else ""
	%PreviewTag.add_theme_color_override("font_color", App.ON_AIR if live else App.TEXT)
	_refresh_timer()
	_refresh_scenes()
	_refresh_sources()
	_refresh_mixer()
	_refresh_health()


func _refresh_timer() -> void:
	var clip: bool = Obs.is_clip_running()
	if Obs.recording and not clip:
		var rec: int = (Time.get_ticks_msec() - Obs.record_since_msec) / 1000
		%Record.label = "STOP RECORDING  %d:%02d:%02d" % [rec / 3600, (rec / 60) % 60, rec % 60]
	else:
		%Record.label = "RECORD (CLIP RUNNING)" if clip else "RECORD"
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
		_scenes.columns = maxi(names.size(), 1)
		for scene: String in names:
			_scene_buttons.append(_make_scene(scene, SCENE_TILE_HEIGHT))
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
		margin.add_theme_constant_override("margin_" + side, 14)
	for side: String in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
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
	title.add_theme_font_size_override("font_size", 22)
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


## On/off switches for the current scene's sources (lit = showing).
func _refresh_sources() -> void:
	var ids: Array = Obs.scene_items.map(func(item: Dictionary) -> int: return item["id"])
	var key: Array = [Obs.current_scene, ids]
	if key != _shown_sources:
		var had_focus: bool = _source_buttons.any(func(b: Button) -> bool: return b.has_focus())
		for b: Button in _source_buttons:
			b.queue_free()
		_source_buttons.clear()
		for item: Dictionary in Obs.scene_items:
			var b := Button.new()
			b.theme_type_variation = &"QuickToggle"
			b.toggle_mode = true
			b.custom_minimum_size = Vector2(0, 52)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.clip_text = true
			b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			b.text = String(item["name"]).to_upper()
			var item_id: int = item["id"]
			# Shows OBS's state: ask OBS, and the refresh after its answer sets it.
			b.toggled.connect(func(on: bool) -> void:
				b.set_pressed_no_signal(not on)
				Obs.set_item_enabled(item_id, on))
			%Sources.add_child(b)
			_source_buttons.append(b)
		_shown_sources = key
		if had_focus:
			(_scene_buttons[0] if not _scene_buttons.is_empty() else _go_live).grab_focus()
	for i: int in _source_buttons.size():
		_source_buttons[i].set_pressed_no_signal(Obs.scene_items[i]["enabled"])
	%SourcesHead.text = "IN THIS SCENE" if not Obs.scene_items.is_empty() or not Obs.connected else "IN THIS SCENE · NO SOURCES"


func _refresh_health() -> void:
	var h: Dictionary = Obs.health
	var meter: BlockMeter = %HealthMeter
	if h.is_empty():
		%HealthText.text = "BITRATE   --\nDROPPED   --\nOBS FPS   --\nOBS CPU   --"
		meter.value = 0
		%HealthNote.text = "SHOWS WHILE LIVE"
		%HealthNote.add_theme_color_override("font_color", App.SYSTEM)
		return
	%HealthText.text = "BITRATE   %s KBPS\nDROPPED   %d · %.1f%%\nOBS FPS   %d\nOBS CPU   %.1f%%" % [
		_thousands(h.get("kbps", 0)), h.get("dropped", 0), h.get("drop_pct", 0.0), roundi(h.get("fps", 0.0)), h.get("cpu", 0.0)]
	var blocks: int = Obs.health_blocks()
	var color: Color = App.accent if blocks >= 4 else (App.LANTERN if blocks >= 2 else App.ON_AIR)
	meter.value = blocks
	meter.modulate = Color.WHITE
	%HealthNote.text = "CONNECTION GOOD" if blocks >= 4 else ("CONNECTION SHAKY" if blocks >= 2 else "CONNECTION BAD")
	%HealthNote.add_theme_color_override("font_color", color)
	meter.warn_from = 0 if blocks < 4 else -1


static func _thousands(n: int) -> String:
	var s: String = str(n)
	var out: String = ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out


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
