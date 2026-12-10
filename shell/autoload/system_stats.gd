extends Node
## SystemStats: live CPU/GPU/RAM for the hint bar. Autoloaded as `SystemStats`.
## Runs pixelia-stats on a worker thread every INTERVAL seconds (it takes
## ~0.4s, which would stutter the UI on the main thread).

signal changed(text: String)

const INTERVAL: float = 2.0
const UNKNOWN: String = "CPU -- · GPU -- · RAM --"

var text: String = UNKNOWN
var _task: int = -1


func _ready() -> void:
	var timer := Timer.new()
	timer.wait_time = INTERVAL
	timer.timeout.connect(_poll)
	add_child(timer)
	timer.start()
	_poll()


func _poll() -> void:
	if _task != -1 and not WorkerThreadPool.is_task_completed(_task):
		return # the last one is still running
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = WorkerThreadPool.add_task(_read)


## Worker thread: run the helper, hand the result back to the main thread.
func _read() -> void:
	var out: String = Host.query("pixelia-stats", PackedStringArray(), true)
	_apply.call_deferred(out)


func _apply(out: String) -> void:
	var data: Variant = JSON.parse_string(out)
	if not data is Dictionary:
		return
	text = "CPU %s · GPU %s · RAM %s" % [_pct(data.get("cpu")), _pct(data.get("gpu")), _pct(data.get("ram"))]
	changed.emit(text)


func _pct(value: Variant) -> String:
	return "--" if value == null else "%d%%" % int(value)


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
