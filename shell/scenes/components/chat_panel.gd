class_name ChatPanel
extends VBoxContainer
## The stream's Twitch chat, for the Stream screen's right column. Reads from
## the Twitch autoload: names in their Twitch colours, MOD/VIP/SUB tags, subs
## and raids as accent lines. Signed in, a box at the bottom sends messages;
## signed out, a button starts Twitch sign-in and shows the code to type.

const FONT_SIZE: int = 24
const BADGES: Dictionary[String, String] = {"broadcaster": "HOST", "moderator": "MOD", "vip": "VIP", "subscriber": "SUB"}
const SAY_PLACEHOLDER: String = "SAY SOMETHING…"

var _log := RichTextLabel.new()
var _status := Label.new()
var _sign_in := Button.new()
var _code_box := VBoxContainer.new()
var _code := Label.new()
var _cancel := Button.new()
var _entry := LineEdit.new()
var _empty: bool = true


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	_build()
	Twitch.message_added.connect(_append)
	Twitch.messages_reset.connect(_rebuild)
	Twitch.changed.connect(_refresh)
	App.accent_changed.connect(func(_c: Color) -> void:
		_rebuild()
		_refresh())
	_rebuild()
	_refresh()


## The control the D-pad should land on when the panel opens.
func main_control() -> Control:
	if Twitch.can_send():
		return _entry
	return _cancel if not Twitch.sign_in_code.is_empty() else _sign_in


func _build() -> void:
	var well := PanelContainer.new()
	well.theme_type_variation = &"Well"
	well.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log.scroll_following = true
	_log.selection_enabled = false
	_log.focus_mode = Control.FOCUS_NONE
	_log.add_theme_font_override("normal_font", load("res://theme/fonts/pixelify_400.tres"))
	_log.add_theme_font_override("bold_font", load("res://theme/fonts/pixelify_700.tres"))
	_log.add_theme_font_size_override("normal_font_size", FONT_SIZE)
	_log.add_theme_font_size_override("bold_font_size", FONT_SIZE)
	_log.add_theme_color_override("default_color", App.TEXT)
	_log.add_theme_constant_override("line_separation", 6)
	# The mouse wheel still scrolls back; the bar itself stays out of sight.
	_log.get_v_scroll_bar().modulate = Color.TRANSPARENT
	well.add_child(_log)
	add_child(well)

	_status.theme_type_variation = &"SystemLabel"
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)

	_sign_in.text = "SIGN IN TO CHAT"
	_sign_in.custom_minimum_size = Vector2(0, 64)
	_sign_in.pressed.connect(Twitch.start_sign_in)
	add_child(_sign_in)

	_code_box.add_theme_constant_override("separation", 8)
	var where := Label.new()
	where.theme_type_variation = &"SystemLabel"
	where.text = "ON YOUR PHONE OR PC GO TO\nTWITCH.TV/ACTIVATE AND TYPE"
	_code.theme_type_variation = &"SmallLabel"
	_code.add_theme_font_override("font", load("res://theme/fonts/pixelify_700.tres"))
	_code.add_theme_font_size_override("font_size", 44)
	_code.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cancel.text = "CANCEL"
	_cancel.custom_minimum_size = Vector2(0, 56)
	_cancel.pressed.connect(Twitch.cancel_sign_in)
	_code_box.add_child(where)
	_code_box.add_child(_code)
	_code_box.add_child(_cancel)
	add_child(_code_box)

	_entry.theme_type_variation = &"SearchBox"
	_entry.placeholder_text = SAY_PLACEHOLDER
	_entry.max_length = Twitch.MAX_SEND_LENGTH
	_entry.custom_minimum_size = Vector2(0, 64)
	_entry.text_submitted.connect(_on_submitted)
	_entry.gui_input.connect(_on_entry_input)
	add_child(_entry)


func _refresh() -> void:
	var signing_in: bool = not Twitch.sign_in_code.is_empty()
	var can_send: bool = Twitch.can_send()
	var had_focus: bool = [_sign_in, _cancel, _entry].any(func(c: Control) -> bool: return c.has_focus())
	match Twitch.state:
		Twitch.State.OFFLINE:
			_status.text = "CHAT OFFLINE · RETRYING"
		Twitch.State.CONNECTING:
			_status.text = "CONNECTING TO CHAT…"
		Twitch.State.READING:
			_status.text = "READ ONLY · SIGN IN TO SEND"
		Twitch.State.CHATTING:
			_status.text = "CHATTING AS %s" % Twitch.login.to_upper()
	_code.text = Twitch.sign_in_code.get("code", "")
	_code.add_theme_color_override("font_color", App.accent)
	_sign_in.visible = not can_send and not signing_in
	_code_box.visible = not can_send and signing_in
	_entry.visible = can_send
	if had_focus and is_visible_in_tree():
		main_control().grab_focus()


func _rebuild() -> void:
	_log.clear()
	_empty = true
	for m: Dictionary in Twitch.messages:
		_append(m)
	if _empty:
		_log.push_color(App.SYSTEM)
		_log.add_text("NO MESSAGES YET")
		_log.pop()


func _append(m: Dictionary) -> void:
	if _empty:
		_log.clear()
		_empty = false
	elif _log.get_paragraph_count() > Twitch.MAX_MESSAGES + 20:
		_rebuild()
		return
	else:
		_log.newline()
	# add_text, never BBCode: chat text is shown exactly as typed.
	if m["system"]:
		_log.push_color(App.accent)
		_log.push_bold()
		_log.add_text("» " + String(m["text"]))
		_log.pop()
		_log.pop()
		return
	for badge: String in m["badges"]:
		if BADGES.has(badge):
			_log.push_color(App.SYSTEM)
			_log.add_text(BADGES[badge] + " ")
			_log.pop()
	_log.push_color(m["color"])
	_log.push_bold()
	_log.add_text(String(m["name"]))
	_log.pop()
	if m["action"]:
		_log.add_text(" " + String(m["text"]))
		_log.pop()
		return
	_log.pop()
	var text: String = m["text"]
	# Ideas for the game and mentions of the channel stand out.
	var lower: String = text.to_lower()
	var highlight: bool = lower.begins_with("idea:") or ("@" + Twitch.channel) in lower
	_log.add_text(": ")
	if highlight:
		_log.push_color(App.accent)
	_log.add_text(text)
	if highlight:
		_log.pop()


func _on_submitted(text: String) -> void:
	if Twitch.say(text):
		_entry.clear()


## Esc or Ⓑ leaves the box instead of leaving the screen. (Backspace is also
## a "back" key, but in the box it deletes text.)
func _on_entry_input(event: InputEvent) -> void:
	if event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_BACKSPACE:
		return
	if event.is_action_pressed(&"ui_cancel"):
		var next: Control = _entry.find_prev_valid_focus()
		if next != null and next != _entry:
			next.grab_focus()
		else:
			_entry.release_focus()
		_entry.accept_event()
