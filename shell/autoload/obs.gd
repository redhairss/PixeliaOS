extends Node
## Obs: controls OBS Studio over obs-websocket (port 4455). Autoloaded as `Obs`.
##
## Connects on its own whenever OBS is running (password from the file
## pixelia-setup wrote) and keeps the live/recording/replay/scene/audio state
## here, so Home and Stream just read it and listen to `changed`.
##
## The obs-websocket-gd plugin does the connection, login and message parsing.
## Requests are sent straight over its socket: the plugin's own send queue
## drops requests when several go out in the same frame.

signal changed

const ObsWebsocket: GDScript = preload("res://addons/obs-websocket-gd/obs_websocket.gd")
const HOST: String = "127.0.0.1"
const PORT: int = 4455
const PASSWORD_FILE: String = ".config/pixelia/obs-websocket-password" # in $HOME
const DEVLOG_DIR: String = "Videos/Devlogs" # in $HOME
const OBS_APP: String = "com.obsproject.Studio"
const RETRY_TIME: float = 2.0
const CLIP_EXTENSIONS: PackedStringArray = ["mkv", "mp4", "mov", "flv", "webm"]

var connected: bool = false
var recording: bool = false
var replay_active: bool = false
var platform: String = ""
var scenes: Array[String] = []
var current_scene: String = ""
## Audio sources, in OBS's order: {"name", "muted", "volume_db"}.
var inputs: Array[Dictionary] = []

var _ws: Node = null
var _probe: StreamPeerTCP = null
var _next_id: int = 0
var _input_order: PackedStringArray = []
var _input_state: Dictionary[String, Dictionary] = {}
## Request id -> input name, for GetInputMute/GetInputVolume answers.
var _pending_names: Dictionary[String, String] = {}
## True while a recording started by RECORD DEVLOG CLIP is running; its file
## is moved into ~/Videos/Devlogs when it stops.
var _clip_running: bool = false


func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = RETRY_TIME
	timer.timeout.connect(_try_connect)
	add_child(timer)
	timer.start()
	_try_connect()


#region Actions (buttons call these)

## GO LIVE / END STREAM. Opens OBS first if it isn't running.
func toggle_stream() -> void:
	if _need_obs():
		_request("ToggleStream")


## RECORD DEVLOG CLIP / STOP CLIP. OBS records to its usual folder (its
## settings are left alone); the finished clip is moved to ~/Videos/Devlogs.
func toggle_clip() -> void:
	if not _need_obs():
		return
	if recording:
		_request("StopRecord")
		return
	_clip_running = true
	_request("StartRecord")


## SAVE REPLAY: saves the replay buffer, or turns it on the first time.
func save_replay() -> void:
	if not _need_obs():
		return
	if replay_active:
		_request("SaveReplayBuffer")
	else:
		_request("StartReplayBuffer")


func set_scene(scene: String) -> void:
	if _need_obs():
		_request("SetCurrentProgramScene", {"sceneName": scene})


func set_muted(input: String, muted: bool) -> void:
	if _need_obs():
		_request("SetInputMute", {"inputName": input, "inputMuted": muted})


## Newest devlog clips: [{"name", "modified"}], up to `count`.
func recent_clips(count: int) -> Array[Dictionary]:
	var dir: String = home_path(DEVLOG_DIR)
	var clips: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(dir):
		return clips
	for file: String in DirAccess.get_files_at(dir):
		if file.get_extension().to_lower() in CLIP_EXTENSIONS:
			clips.append({"name": file, "modified": FileAccess.get_modified_time(dir.path_join(file))})
	clips.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["modified"] > b["modified"])
	return clips.slice(0, count)


## The first audio source that looks like a microphone, or {}.
func mic() -> Dictionary:
	for input: Dictionary in inputs:
		if "mic" in String(input["name"]).to_lower():
			return input
	return {}


static func home_path(relative: String) -> String:
	return OS.get_environment("HOME").path_join(relative)

#endregion


#region Connection

## Every RETRY_TIME while disconnected: check port 4455 quietly with a plain
## TCP probe first, so a closed OBS doesn't fill the log with websocket errors.
func _try_connect() -> void:
	if _ws != null:
		return
	if _probe == null:
		_probe = StreamPeerTCP.new()
		if _probe.connect_to_host(HOST, PORT) != OK:
			_probe = null
		return
	_probe.poll()
	var status: StreamPeerTCP.Status = _probe.get_status()
	if status == StreamPeerTCP.STATUS_CONNECTING:
		return
	_probe.disconnect_from_host()
	_probe = null
	if status == StreamPeerTCP.STATUS_CONNECTED:
		_open_socket()


func _open_socket() -> void:
	var password: String = FileAccess.get_file_as_string(home_path(PASSWORD_FILE)).strip_edges()
	if password == "":
		push_warning("Obs: no password in ~/%s (run pixelia-setup)" % PASSWORD_FILE)
		return
	_ws = ObsWebsocket.new()
	_ws.host = HOST
	_ws.port = str(PORT)
	_ws.password = password
	_ws.poll_time = 0.05
	_ws.connection_authenticated.connect(_on_authenticated)
	_ws.connection_closed.connect(_on_closed)
	_ws.data_received.connect(_on_data)
	add_child(_ws)
	_ws.establish_connection()


func _on_authenticated() -> void:
	print("Obs: connected")
	connected = true
	for request: String in ["GetSceneList", "GetStreamStatus", "GetRecordStatus", "GetReplayBufferStatus", "GetInputList", "GetStreamServiceSettings"]:
		_request(request)
	changed.emit()


func _on_closed() -> void:
	if connected:
		print("Obs: disconnected")
	_ws.queue_free()
	_ws = null
	connected = false
	recording = false
	replay_active = false
	scenes.clear()
	current_scene = ""
	inputs.clear()
	_input_order.clear()
	_input_state.clear()
	_pending_names.clear()
	_clip_running = false
	App.is_live = false
	changed.emit()


## True if OBS is connected; otherwise starts OBS and says so.
func _need_obs() -> bool:
	if connected:
		return true
	App.launch(["flatpak", OBS_APP], "OBS")
	App.notify("OPENING OBS. TRY AGAIN WHEN IT'S UP", false)
	return false


## Send a request; returns its id ("" if not connected).
func _request(type: String, data: Dictionary = {}) -> String:
	if _ws == null:
		return ""
	_next_id += 1
	var id: String = "%s:%d" % [type, _next_id]
	var message: Dictionary = {"op": 6, "d": {"requestType": type, "requestId": id}}
	if not data.is_empty():
		message["d"]["requestData"] = data
	_ws.obs_client.send_text(JSON.stringify(message))
	return id

#endregion


#region Messages from OBS

func _on_data(message: Object) -> void:
	if "event_type" in message:
		_on_event(message.event_type, message.event_data)
	elif "request_type" in message:
		_on_response(message.request_type, message.request_status.result, message.request_status.comment, message.response_data, message.request_id)


func _on_response(type: String, ok: bool, comment: String, data: Dictionary, id: String) -> void:
	if not ok:
		_pending_names.erase(id)
		_on_failed(type, comment, id)
		return
	match type:
		"GetSceneList":
			scenes.clear()
			# OBS lists scenes bottom-up; reverse to match its Scenes panel.
			for scene: Dictionary in data.get("scenes", []):
				scenes.push_front(String(scene["sceneName"]))
			current_scene = data.get("currentProgramSceneName", "")
		"GetStreamStatus":
			_set_live(data.get("outputActive", false), int(data.get("outputDuration", 0)))
		"GetRecordStatus":
			recording = data.get("outputActive", false)
		"GetReplayBufferStatus":
			replay_active = data.get("outputActive", false)
		"GetStreamServiceSettings":
			var settings: Dictionary = data.get("streamServiceSettings", {})
			platform = String(settings.get("service", settings.get("server", ""))).to_upper()
		"GetInputList":
			_input_order.clear()
			_input_state.clear()
			for input: Dictionary in data.get("inputs", []):
				var input_name: String = input["inputName"]
				_input_order.append(input_name)
				# Only audio sources answer these; the rest fail quietly.
				_pending_names[_request("GetInputMute", {"inputName": input_name})] = input_name
				_pending_names[_request("GetInputVolume", {"inputName": input_name})] = input_name
		"GetInputMute":
			_update_input(id, {"muted": data.get("inputMuted", false)})
		"GetInputVolume":
			_update_input(id, {"volume_db": float(data.get("inputVolumeDb", -100.0))})
		"StartReplayBuffer":
			App.notify("REPLAY BUFFER ON. FROM NOW ON, SAVE REPLAY KEEPS THE LAST 30S", false)
		_:
			return
	changed.emit()


func _on_failed(type: String, comment: String, id: String) -> void:
	match type:
		"GetInputMute", "GetInputVolume", "GetReplayBufferStatus", "GetStreamServiceSettings":
			return # not an audio source / replay buffer off: expected
		"StartReplayBuffer", "SaveReplayBuffer":
			App.notify("TURN ON THE REPLAY BUFFER IN OBS: SETTINGS > OUTPUT")
		"ToggleStream":
			App.notify("OBS COULD NOT GO LIVE: %s" % comment.to_upper())
		"StartRecord":
			_clip_running = false
			App.notify("OBS COULD NOT RECORD: %s" % comment.to_upper())
		_:
			App.notify("OBS: %s FAILED" % type.to_upper())
	push_warning("Obs: %s (%s) failed: %s" % [type, id, comment])


func _on_event(type: String, data: Dictionary) -> void:
	match type:
		"StreamStateChanged":
			_set_live(data.get("outputActive", false), 0)
		"RecordStateChanged":
			recording = data.get("outputActive", false)
			if data.get("outputState", "") == "OBS_WEBSOCKET_OUTPUT_STOPPED":
				_on_recording_stopped(data.get("outputPath", ""))
		"ReplayBufferStateChanged":
			replay_active = data.get("outputActive", false)
		"ReplayBufferSaved":
			App.notify("REPLAY SAVED: %s" % String(data.get("savedReplayPath", "")).get_file(), false)
		"CurrentProgramSceneChanged":
			current_scene = data.get("sceneName", "")
		"SceneListChanged", "SceneNameChanged", "SceneCreated", "SceneRemoved":
			_request("GetSceneList")
			return
		"InputMuteStateChanged":
			_update_input_named(data.get("inputName", ""), {"muted": data.get("inputMuted", false)})
		"InputVolumeChanged":
			_update_input_named(data.get("inputName", ""), {"volume_db": float(data.get("inputVolumeDb", -100.0))})
		"InputCreated", "InputRemoved", "InputNameChanged":
			_request("GetInputList")
			return
		"ExitStarted":
			_ws.break_connection("OBS is closing")
			return
		_:
			return
	changed.emit()

#endregion


func _set_live(live: bool, duration_msec: int) -> void:
	if live != App.is_live:
		App.is_live = live
	if live and duration_msec > 0:
		App.live_since_msec = Time.get_ticks_msec() - duration_msec


## Move a finished devlog clip into ~/Videos/Devlogs.
func _on_recording_stopped(path: String) -> void:
	if not _clip_running:
		return
	_clip_running = false
	var dir: String = home_path(DEVLOG_DIR)
	DirAccess.make_dir_recursive_absolute(dir)
	var target: String = dir.path_join(path.get_file())
	if path == "" or DirAccess.rename_absolute(path, target) != OK:
		App.notify("CLIP SAVED IN OBS'S FOLDER: %s" % path.get_file())
		return
	App.notify("CLIP SAVED: %s" % path.get_file(), false)


## Answers to GetInputMute/GetInputVolume don't name the input, so the name
## is looked up by the request's id.
func _update_input(id: String, values: Dictionary) -> void:
	var input_name: String = _pending_names.get(id, "")
	_pending_names.erase(id)
	_update_input_named(input_name, values)


func _update_input_named(input_name: String, values: Dictionary) -> void:
	if input_name == "" or not input_name in _input_order:
		return
	var state: Dictionary = _input_state.get(input_name, {"name": input_name, "muted": false, "volume_db": -100.0})
	state.merge(values, true)
	_input_state[input_name] = state
	inputs.clear()
	for n: String in _input_order:
		if _input_state.has(n):
			inputs.append(_input_state[n])
