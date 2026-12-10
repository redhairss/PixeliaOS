extends Control
## Screen 6: Stream. Go Live with on-air timer, devlog clip, replay, scene
## picker, clip list and audio mixer. Phase 1: no OBS, so it's all mock state.

@onready var _go_live: GlyphButton = %GoLive
@onready var _status: Label = %Status
@onready var _status_box: PixelGlyph = %StatusBox
@onready var _timer: Label = %Timer
@onready var _scenes: GridContainer = %Scenes
@onready var _mixer: VBoxContainer = %Mixer

var _scene_buttons: Array[Button] = []


func _ready() -> void:
	%TopBar.tab_chosen.connect(App.go_to)
	%Handle.text = App.stream_handle
	_go_live.pressed.connect(_toggle_live)
	%RecordClip.pressed.connect(_clip)
	%SaveReplay.pressed.connect(func() -> void: print("would run: obs: save replay buffer (last 30s)"))
	for i: int in App.stream_scenes.size():
		_scene_buttons.append(_make_scene(i))
	for ch: Dictionary in App.audio_channels:
		_mixer.add_child(_make_channel(ch))
	%Tick.timeout.connect(_refresh_timer)
	App.accent_changed.connect(func(_c: Color) -> void: _refresh())
	_refresh()
	_go_live.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"search", false, true):
		_toggle_live()
	elif event.is_action_pressed(&"alt_action", false, true):
		_clip()
	elif event.is_action_pressed(&"ui_cancel"):
		App.go_to(&"home")
	else:
		return
	get_viewport().set_input_as_handled()


func _toggle_live() -> void:
	App.is_live = not App.is_live
	print("would run: obs: ", "start streaming" if App.is_live else "stop streaming")
	_refresh()


func _clip() -> void:
	print("would run: obs: start recording devlog clip -> ~/Videos/Devlogs")


func _switch_scene(i: int) -> void:
	App.active_scene = i
	print("would run: obs: switch to scene ", App.stream_scenes[i])
	_refresh()


## Redraw everything that depends on live state, accent or the active scene.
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
	_refresh_timer()
	for i: int in _scene_buttons.size():
		var b: Button = _scene_buttons[i]
		var on: bool = i == App.active_scene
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


func _refresh_timer() -> void:
	if not App.is_live:
		_timer.text = "--:--:--"
		return
	var secs: int = (Time.get_ticks_msec() - App.live_since_msec) / 1000
	_timer.text = "%02d:%02d:%02d" % [secs / 3600, (secs / 60) % 60, secs % 60]


func _make_scene(i: int) -> Button:
	var b := Button.new()
	b.theme_type_variation = &"Tile"
	b.custom_minimum_size = Vector2(0, 200)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(_switch_scene.bind(i))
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
	title.text = App.stream_scenes[i]
	col.add_child(tag_row)
	col.add_child(spacer)
	col.add_child(title)
	margin.add_child(col)
	b.add_child(margin)
	_scenes.add_child(b)
	return b


func _make_channel(ch: Dictionary) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 11)
	var head := HBoxContainer.new()
	var name_label := Label.new()
	name_label.theme_type_variation = &"SmallLabel"
	name_label.add_theme_font_size_override("font_size", 27)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text = ch["name"]
	var meter := BlockMeter.new()
	meter.block_count = 14
	meter.value = ch["level"]
	meter.warn_from = 12
	var mute := Button.new()
	mute.theme_type_variation = &"MuteToggle"
	mute.toggle_mode = true
	mute.text = "MUTE"
	mute.custom_minimum_size = Vector2(0, 48)
	mute.toggled.connect(func(on: bool) -> void:
		mute.text = "MUTED" if on else "MUTE"
		meter.muted = on
		print("would run: obs: ", "mute " if on else "unmute ", ch["name"]))
	head.add_child(name_label)
	head.add_child(mute)
	col.add_child(head)
	col.add_child(meter)
	return col
