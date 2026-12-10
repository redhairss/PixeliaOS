extends Node
## Twitch: the stream's chat, over Twitch IRC on a WebSocket. Autoloaded as
## `Twitch`.
##
## Chat is read from the moment the shell starts, with Twitch's anonymous
## read-only login. SIGN IN uses Twitch's device code flow (the shell shows a
## code, Kyle types it at twitch.tv/activate), then the shell logs in as him
## and can send messages too. The last MAX_MESSAGES messages are kept here so
## the Stream screen can redraw its chat panel whenever it opens.
##
## Sign-in needs the Client ID of a Twitch app registered as "Public" (no
## secret) in ~/.config/pixelia/twitch-client-id. Tokens are kept in
## ~/.config/pixelia/twitch-token.json, readable by Kyle only.

## A new chat line: {"id", "name", "login", "color": Color, "text", "badges":
## Array[String], "action": bool (a /me line), "system": bool (sub, raid…)}.
signal message_added(msg: Dictionary)
## Messages were removed (a mod cleared chat, timed someone out or deleted a
## line): redraw from `messages`.
signal messages_reset
## Connection or sign-in state changed.
signal changed

const IRC_URL: String = "wss://irc-ws.chat.twitch.tv:443"
const DEVICE_URL: String = "https://id.twitch.tv/oauth2/device"
const TOKEN_URL: String = "https://id.twitch.tv/oauth2/token"
const VALIDATE_URL: String = "https://id.twitch.tv/oauth2/validate"
const SCOPES: String = "chat:read chat:edit"
const CLIENT_ID_FILE: String = ".config/pixelia/twitch-client-id" # in $HOME
const TOKEN_FILE: String = ".config/pixelia/twitch-token.json" # in $HOME
const MAX_MESSAGES: int = 100
const MAX_SEND_LENGTH: int = 500
const RETRY_TIME: float = 5.0
## Twitch asks apps to check their token once an hour.
const VALIDATE_TIME: float = 3600.0
## Refresh the token when it has less than this left (seconds).
const REFRESH_BEFORE: int = 900
## Names with no Twitch colour get one of these (picked from the name).
const NAME_COLORS: Array[Color] = [Color("#3DF2D0"), Color("#B48CFF"), Color("#7CE35A"), Color("#FF8FB1"), Color("#6EC8FF"), Color("#FFD166")]

enum State { OFFLINE, CONNECTING, READING, CHATTING }

## READING: anonymous, read only. CHATTING: signed in, can send.
var state: State = State.OFFLINE
## The channel's chat (lowercase Twitch login).
var channel: String = ""
## Signed-in Twitch login, "" when not signed in.
var login: String = ""
var messages: Array[Dictionary] = []
## While signing in: {"code", "url"}. Empty otherwise.
var sign_in_code: Dictionary = {}

var _ws := WebSocketPeer.new()
var _ws_open: bool = false
var _retry: Timer
var _poll: Timer
var _validate_timer: Timer
var _token: Dictionary = {}
## The token passed /validate: connect with it rather than anonymously.
var _token_ok: bool = false
var _device_code: String = ""
var _device_expires_msec: int = 0
var _my_name: String = ""
var _my_color: Color = Color.TRANSPARENT
var _local_id: int = 0
## IRC turned the token down this many times in a row (stops a reconnect loop).
var _auth_failures: int = 0


func _ready() -> void:
	channel = App.stream_handle.to_lower()
	_retry = _make_timer(RETRY_TIME, true, _connect)
	_poll = _make_timer(5.0, false, _poll_device)
	_validate_timer = _make_timer(VALIDATE_TIME, false, _validate)
	_token = _load_token()
	if _token.is_empty():
		_connect()
	else:
		# Read anonymously right away; switch to the signed-in login once the
		# token checks out.
		_connect()
		_validate()


func _process(_delta: float) -> void:
	if state == State.OFFLINE:
		return
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _ws_open:
				_ws_open = true
				_log_in()
			while _ws.get_available_packet_count() > 0:
				for line: String in _ws.get_packet().get_string_from_utf8().split("\r\n", false):
					_handle(line)
		WebSocketPeer.STATE_CLOSED:
			_ws_open = false
			_set_state(State.OFFLINE)
			_retry.start()


#region Actions

## True when Kyle is signed in and can send.
func can_send() -> bool:
	return state == State.CHATTING


## Send a chat message as Kyle. Twitch doesn't echo our own messages, so it's
## added to the list here.
func say(text: String) -> bool:
	text = text.strip_edges().replace("\n", " ").left(MAX_SEND_LENGTH)
	if text == "" or not can_send():
		return false
	_send("PRIVMSG #%s :%s" % [channel, text])
	var action: bool = text.begins_with("/me ")
	if action:
		text = text.substr(4)
	_local_id += 1
	_add({"id": "local-%d" % _local_id, "name": _my_name if _my_name != "" else login, "login": login,
		"color": _readable(_my_color, login), "text": text, "badges": ["broadcaster"] if login == channel else [],
		"action": action, "system": false})
	return true


## SIGN IN: start the device code flow. Shows the code in `sign_in_code` and
## opens twitch.tv/activate in the browser.
func start_sign_in() -> void:
	var client_id: String = _client_id()
	if client_id == "":
		App.notify("TWITCH SIGN-IN NEEDS A CLIENT ID IN ~/%s" % CLIENT_ID_FILE)
		return
	_http(DEVICE_URL, HTTPClient.METHOD_POST, _form({"client_id": client_id, "scopes": SCOPES}), _on_device_started)


func cancel_sign_in() -> void:
	_poll.stop()
	_device_code = ""
	sign_in_code = {}
	changed.emit()


## Forget the token and go back to reading anonymously.
func sign_out() -> void:
	_token = {}
	_token_ok = false
	login = ""
	DirAccess.remove_absolute(_home(TOKEN_FILE))
	_reconnect()

#endregion


#region IRC

func _connect() -> void:
	if state != State.OFFLINE:
		return
	_set_state(State.CONNECTING)
	_ws = WebSocketPeer.new()
	_ws_open = false
	if _ws.connect_to_url(IRC_URL) != OK:
		_set_state(State.OFFLINE)
		_retry.start()


func _reconnect() -> void:
	if state != State.OFFLINE:
		_ws.close()
		_ws_open = false
		_set_state(State.OFFLINE)
	_connect()


func _log_in() -> void:
	_send("CAP REQ :twitch.tv/tags twitch.tv/commands")
	if _token_ok and login != "":
		_send("PASS oauth:" + String(_token["access_token"]))
		_send("NICK " + login)
	else:
		# Twitch's anonymous read-only login.
		_send("PASS SCHMOOPIIE")
		_send("NICK justinfan%d" % randi_range(10000, 99999))
	_send("JOIN #" + channel)


func _send(line: String) -> void:
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(line + "\r\n")


func _handle(line: String) -> void:
	var msg: Dictionary = _parse(line)
	var tags: Dictionary = msg["tags"]
	var params: PackedStringArray = msg["params"]
	match msg["command"]:
		"PING":
			_send("PONG :" + (params[-1] if not params.is_empty() else "tmi.twitch.tv"))
		"001":
			var signed_in: bool = _token_ok and login != ""
			if signed_in:
				_auth_failures = 0
			_set_state(State.CHATTING if signed_in else State.READING)
		"RECONNECT":
			_reconnect()
		"NOTICE":
			var text: String = params[-1] if not params.is_empty() else ""
			if "authentication failed" in text.to_lower() or "improperly formatted auth" in text.to_lower():
				# Bad token: try a refresh; meanwhile read anonymously.
				_token_ok = false
				_auth_failures += 1
				if _auth_failures >= 2:
					sign_out()
					App.notify("TWITCH CHAT TURNED THE SIGN-IN DOWN · SIGN IN AGAIN")
				else:
					_refresh_token()
					_reconnect()
		"USERSTATE", "GLOBALUSERSTATE":
			_my_name = tags.get("display-name", _my_name)
			if tags.get("color", "") != "":
				_my_color = Color(tags["color"])
		"PRIVMSG":
			var text: String = params[-1]
			var action: bool = text.begins_with("\u0001ACTION ") and text.ends_with("\u0001")
			if action:
				text = text.substr(8, text.length() - 9)
			var user: String = msg["nick"]
			_add({"id": tags.get("id", ""), "name": tags.get("display-name", user) if tags.get("display-name", "") != "" else user,
				"login": user, "color": _readable(Color(tags["color"]) if tags.get("color", "") != "" else Color.TRANSPARENT, user),
				"text": text, "badges": _badges(tags.get("badges", "")), "action": action, "system": false})
		"USERNOTICE":
			# Subs, gift subs, raids, announcements: Twitch's own wording, plus
			# the viewer's message if they wrote one.
			var note: String = tags.get("system-msg", "")
			if note != "":
				_add({"id": tags.get("id", ""), "name": "", "login": "", "color": App.accent, "text": note,
					"badges": [], "action": false, "system": true})
			if params.size() > 1:
				var user: String = tags.get("login", msg["nick"])
				_add({"id": tags.get("id", "") + "-text", "name": tags.get("display-name", user), "login": user,
					"color": _readable(Color(tags["color"]) if tags.get("color", "") != "" else Color.TRANSPARENT, user),
					"text": params[-1], "badges": _badges(tags.get("badges", "")), "action": false, "system": false})
		"CLEARCHAT":
			# Whole chat cleared, or one viewer timed out / banned.
			if params.size() > 1:
				var gone: String = params[-1].to_lower()
				messages.assign(messages.filter(func(m: Dictionary) -> bool: return m["login"] != gone))
			else:
				messages.clear()
			messages_reset.emit()
		"CLEARMSG":
			var gone_id: String = tags.get("target-msg-id", "")
			messages.assign(messages.filter(func(m: Dictionary) -> bool: return m["id"] != gone_id))
			messages_reset.emit()


func _add(m: Dictionary) -> void:
	messages.append(m)
	if messages.size() > MAX_MESSAGES:
		messages.assign(messages.slice(messages.size() - MAX_MESSAGES))
	message_added.emit(m)


## One IRC line -> {"tags": {}, "nick", "command", "params": [..., trailing]}.
static func _parse(line: String) -> Dictionary:
	var tags: Dictionary = {}
	var nick: String = ""
	if line.begins_with("@"):
		var space: int = line.find(" ")
		for pair: String in line.substr(1, space - 1).split(";"):
			var kv: PackedStringArray = pair.split("=", true, 1)
			tags[kv[0]] = _unescape(kv[1]) if kv.size() > 1 else ""
		line = line.substr(space + 1)
	if line.begins_with(":"):
		var space: int = line.find(" ")
		nick = line.substr(1, space - 1).get_slice("!", 0)
		line = line.substr(space + 1)
	var trailing: String = ""
	var has_trailing: bool = false
	var colon: int = line.find(" :")
	if colon >= 0:
		trailing = line.substr(colon + 2)
		has_trailing = true
		line = line.substr(0, colon)
	var words: PackedStringArray = line.split(" ", false)
	var command: String = words[0] if not words.is_empty() else ""
	var params: PackedStringArray = words.slice(1)
	if has_trailing:
		params.append(trailing)
	return {"tags": tags, "nick": nick, "command": command, "params": params}


static func _unescape(value: String) -> String:
	return value.replace("\\s", " ").replace("\\:", ";").replace("\\r", "").replace("\\n", "").replace("\\\\", "\\")


## "broadcaster/1,moderator/1" -> ["broadcaster", "moderator"].
static func _badges(value: String) -> Array[String]:
	var out: Array[String] = []
	for badge: String in value.split(",", false):
		out.append(badge.get_slice("/", 0))
	return out


## The viewer's Twitch colour, lifted if it's too dark for the night panel.
## No colour: one from NAME_COLORS, the same one every time for that name.
static func _readable(color: Color, user: String) -> Color:
	if color.a == 0.0:
		return NAME_COLORS[absi(user.hash()) % NAME_COLORS.size()]
	if color.get_luminance() < 0.4:
		return color.lerp(Color.WHITE, 0.45)
	return color

#endregion


#region Sign-in (device code flow) and tokens

func _on_device_started(code: int, data: Dictionary) -> void:
	if code != 200 or not data.has("device_code"):
		App.notify("TWITCH SIGN-IN DIDN'T START · %s" % data.get("message", "NO CONNECTION"))
		return
	_device_code = data["device_code"]
	_device_expires_msec = Time.get_ticks_msec() + int(data.get("expires_in", 1800)) * 1000
	sign_in_code = {"code": data.get("user_code", ""), "url": data.get("verification_uri", "https://www.twitch.tv/activate")}
	_poll.wait_time = maxf(float(data.get("interval", 5)), 2.0)
	_poll.start()
	OS.shell_open(sign_in_code["url"])
	changed.emit()


func _poll_device() -> void:
	if _device_code == "":
		_poll.stop()
		return
	if Time.get_ticks_msec() > _device_expires_msec:
		cancel_sign_in()
		App.notify("TWITCH SIGN-IN CODE EXPIRED · TRY AGAIN")
		return
	_http(TOKEN_URL, HTTPClient.METHOD_POST, _form({"client_id": _client_id(), "scopes": SCOPES, "device_code": _device_code,
		"grant_type": "urn:ietf:params:oauth:grant-type:device_code"}), _on_device_token)


func _on_device_token(code: int, data: Dictionary) -> void:
	if _device_code == "":
		return
	if code == 200 and data.has("access_token"):
		_poll.stop()
		_device_code = ""
		sign_in_code = {}
		_save_token(data)
		_validate()
	elif String(data.get("message", "")) != "authorization_pending":
		cancel_sign_in()
		App.notify("TWITCH SIGN-IN FAILED · %s" % String(data.get("message", "NO CONNECTION")).to_upper())


## Check the token with Twitch (and learn the login name). Hourly.
func _validate() -> void:
	if _token.is_empty():
		return
	_http(VALIDATE_URL, HTTPClient.METHOD_GET, "", _on_validated, ["Authorization: OAuth " + String(_token["access_token"])])


func _on_validated(code: int, data: Dictionary) -> void:
	if code == 401:
		_token_ok = false
		_refresh_token()
		return
	if code != 200:
		# No connection: keep reading anonymously and try again later.
		_validate_timer.start(60.0)
		return
	var was_ok: bool = _token_ok and login == data.get("login", "")
	login = String(data.get("login", ""))
	_token_ok = login != ""
	_validate_timer.start(VALIDATE_TIME)
	if int(data.get("expires_in", 0)) < REFRESH_BEFORE:
		_refresh_token()
	if not was_ok:
		_reconnect()
	changed.emit()


func _refresh_token() -> void:
	if not _token.has("refresh_token") or _client_id() == "":
		sign_out()
		return
	_http(TOKEN_URL, HTTPClient.METHOD_POST, _form({"grant_type": "refresh_token", "refresh_token": _token["refresh_token"],
		"client_id": _client_id()}), _on_refreshed)


func _on_refreshed(code: int, data: Dictionary) -> void:
	if code == 200 and data.has("access_token"):
		_save_token(data)
		_validate()
	elif code == 400 or code == 401:
		# Refresh token used up or expired (public apps: 30 days): sign in again.
		sign_out()
		App.notify("TWITCH SIGN-IN EXPIRED · SIGN IN AGAIN TO CHAT")


func _client_id() -> String:
	return FileAccess.get_file_as_string(_home(CLIENT_ID_FILE)).strip_edges()


func _load_token() -> Dictionary:
	if not FileAccess.file_exists(_home(TOKEN_FILE)):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_home(TOKEN_FILE)))
	return data if data is Dictionary and data.has("access_token") else {}


## Kept readable by Kyle only: the file is locked down before the token goes in.
func _save_token(data: Dictionary) -> void:
	_token = {"access_token": data["access_token"], "refresh_token": data.get("refresh_token", _token.get("refresh_token", ""))}
	var path: String = _home(TOKEN_FILE)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp: String = path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		App.notify("COULDN'T SAVE THE TWITCH SIGN-IN")
		return
	FileAccess.set_unix_permissions(tmp, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)
	file.store_string(JSON.stringify(_token))
	file.close()
	DirAccess.rename_absolute(tmp, path)

#endregion


#region Helpers

func _set_state(value: State) -> void:
	if state != value:
		state = value
		changed.emit()


func _make_timer(wait: float, one_shot: bool, on_timeout: Callable) -> Timer:
	var timer := Timer.new()
	timer.wait_time = wait
	timer.one_shot = one_shot
	timer.timeout.connect(on_timeout)
	add_child(timer)
	return timer


## One HTTPS request; on_done gets (status code, parsed JSON or {}).
## Status 0 means no answer (no connection).
func _http(url: String, method: HTTPClient.Method, body: String, on_done: Callable, headers: PackedStringArray = []) -> void:
	var request := HTTPRequest.new()
	add_child(request)
	if method == HTTPClient.METHOD_POST:
		headers.append("Content-Type: application/x-www-form-urlencoded")
	request.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, raw: PackedByteArray) -> void:
		request.queue_free()
		var data: Variant = JSON.parse_string(raw.get_string_from_utf8()) if raw.size() > 0 else null
		on_done.call(code if result == HTTPRequest.RESULT_SUCCESS else 0, data if data is Dictionary else {}))
	if request.request(url, headers, method, body) != OK:
		request.queue_free()
		on_done.call(0, {})


static func _form(fields: Dictionary) -> String:
	var parts: PackedStringArray = []
	for key: String in fields:
		parts.append("%s=%s" % [key, String(fields[key]).uri_encode()])
	return "&".join(parts)


static func _home(relative: String) -> String:
	return OS.get_environment("HOME").path_join(relative)

#endregion
