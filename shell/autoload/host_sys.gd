extends Node
## HostSys: the Quick menu's and Config's system controls, through
## pixelia-sys. Autoloaded as `HostSys`. Every call runs on a worker thread
## (ddcutil, rpm-ostree and friends can take a while), and results come back
## on the main thread.

signal status_changed
signal version_changed

## Last `pixelia-sys status`: volume, muted, brightness, wifi, bluetooth,
## dnd, battery. A null value means the PC doesn't have that.
var status: Dictionary = {}
## Last `pixelia-sys version`: image, built (unix time), reboot_pending.
var version: Dictionary = {}

var _tasks: Array[int] = []


func refresh_status() -> void:
	run(["status"], func(result: Dictionary) -> void:
		var data: Variant = JSON.parse_string(result["output"])
		if data is Dictionary:
			status = data
			status_changed.emit())


func refresh_version() -> void:
	run(["version"], func(result: Dictionary) -> void:
		var data: Variant = JSON.parse_string(result["output"])
		if data is Dictionary:
			version = data
			version_changed.emit())


## Run `pixelia-sys <args>` in the background. `on_done` gets
## {"code", "output"} on the main thread. A failure with no `on_done` is shown
## as a notice.
func run(args: Array, on_done: Callable = Callable()) -> void:
	# The task id is only known after add_task(), so the worker gets a holder
	# and the main thread reads the id from it in _finish().
	var holder: Dictionary = {"task": -1}
	holder["task"] = WorkerThreadPool.add_task(func() -> void:
		var result: Dictionary = Host.execute("pixelia-sys", PackedStringArray(args), args[0] == "status")
		_finish.call_deferred(holder, args, result, on_done))
	_tasks.append(holder["task"])


func _finish(holder: Dictionary, args: Array, result: Dictionary, on_done: Callable) -> void:
	WorkerThreadPool.wait_for_task_completion(holder["task"])
	_tasks.erase(holder["task"])
	if on_done.is_valid():
		on_done.call(result)
	elif result["code"] != 0:
		App.notify(String(result["output"]).trim_prefix("pixelia-sys: ").to_upper())
		push_warning("pixelia-sys %s failed: %s" % [" ".join(args), result["output"]])


func _exit_tree() -> void:
	for task: int in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
