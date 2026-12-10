extends Node
## Sound effects and the menu music. The sounds are made by
## tools/make_sounds.py (run it again to change them).
##
## Effects play on their own: a tick when the D-pad moves focus, a click when
## a button is pressed (a pip for on/off switches), a blip on back, a chime
## for notices. Screens only call play() for one-offs (the boot chime).
##
## The music loops quietly. It pauses while the shell isn't the focused
## window (playing a game, in Godot) and while live, so it never ends up on
## stream. Config > Audio and the Quick menu switch music and effects off.

const SOUNDS: Dictionary[StringName, AudioStream] = {
	&"move": preload("res://assets/audio/move.ogg"),
	&"select": preload("res://assets/audio/select.ogg"),
	&"back": preload("res://assets/audio/back.ogg"),
	&"toggle": preload("res://assets/audio/toggle.ogg"),
	&"notice": preload("res://assets/audio/notice.ogg"),
	&"warn": preload("res://assets/audio/warn.ogg"),
	&"boot": preload("res://assets/audio/boot.ogg"),
}
## Loops (loop=true in music_menu.ogg.import).
const MUSIC: AudioStreamOggVorbis = preload("res://assets/audio/music_menu.ogg")
## How loud each effect plays (dB). The tick is quietest: it plays most.
const VOLUME_DB: Dictionary[StringName, float] = {&"move": -10.0, &"boot": -2.0}
const EFFECT_DB: float = -5.0
## Light background level, and how long fading in and out takes.
const MUSIC_DB: float = -14.0
const SILENT_DB: float = -60.0
const FADE_TIME: float = 1.2
## A focus change counts as a D-pad move only this soon after the press
## (screens also move focus by themselves when they open).
const MOVE_WINDOW_MS: int = 250
## Don't tick right after another sound (a press that also moves focus).
const QUIET_AFTER_MS: int = 80
const NAV_ACTIONS: Array[StringName] = [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_focus_next", &"ui_focus_prev", &"tab_prev", &"tab_next"]

var _players: Dictionary[StringName, AudioStreamPlayer] = {}
var _music: AudioStreamPlayer
var _music_tween: Tween
var _last_nav_ms: int = -100000
var _last_sound_ms: int = -100000
var _window_focused: bool = true
## Music starts after the boot intro.
var _past_boot: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_add_bus(&"SFX")
	_add_bus(&"Music")
	for key: StringName in SOUNDS:
		var p := AudioStreamPlayer.new()
		p.stream = SOUNDS[key]
		p.bus = &"SFX"
		p.max_polyphony = 3
		p.volume_db = VOLUME_DB.get(key, EFFECT_DB)
		add_child(p)
		_players[key] = p
	_music = AudioStreamPlayer.new()
	_music.stream = MUSIC
	_music.bus = &"Music"
	_music.volume_db = SILENT_DB
	add_child(_music)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	get_tree().node_added.connect(_on_node_added)
	App.notice.connect(func(_text: String, warning: bool) -> void: play(&"warn" if warning else &"notice"))
	App.sound_changed.connect(_update_music)
	App.live_changed.connect(func(_live: bool) -> void: _update_music())
	App.screen_changed.connect(func(screen: StringName) -> void:
		if screen != &"boot" and not _past_boot:
			_past_boot = true
			_update_music())


## Play an effect by name (a key of SOUNDS), unless effects are off.
func play(key: StringName) -> void:
	if not App.sfx_on or not _players.has(key):
		return
	_players[key].play()
	_last_sound_ms = Time.get_ticks_msec()


func _input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	for action: StringName in NAV_ACTIONS:
		if event.is_action(action):
			_last_nav_ms = Time.get_ticks_msec()
			return
	if event.is_action(&"ui_cancel"):
		play(&"back")
	elif event.is_action(&"quick_menu"):
		play(&"toggle")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_window_focused = false
		_update_music()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_window_focused = true
		_update_music()


func _on_focus_changed(_control: Control) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_nav_ms < MOVE_WINDOW_MS and now - _last_sound_ms > QUIET_AFTER_MS:
		play(&"move")


## Every button in every screen clicks when pressed; on/off switches pip.
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var b: BaseButton = node
		b.pressed.connect(func() -> void: play(&"toggle" if b.toggle_mode else &"select"))


## Music plays when it's on, after boot, while the shell is in front and
## not live. Fades rather than cutting.
func _update_music() -> void:
	var want: bool = App.music_on and _past_boot and _window_focused and not App.is_live
	if not want and not _music.playing:
		return
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween()
	if want:
		if not _music.playing:
			_music.play()
		_music.stream_paused = false
		_music_tween.tween_property(_music, "volume_db", MUSIC_DB, FADE_TIME)
	else:
		_music_tween.tween_property(_music, "volume_db", SILENT_DB, FADE_TIME * 0.5)
		_music_tween.tween_callback(func() -> void: _music.stream_paused = true)


func _add_bus(bus: StringName) -> void:
	if AudioServer.get_bus_index(bus) != -1:
		return
	AudioServer.add_bus()
	var i: int = AudioServer.bus_count - 1
	AudioServer.set_bus_name(i, bus)
	AudioServer.set_bus_send(i, &"Master")
