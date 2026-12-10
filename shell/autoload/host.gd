extends Node
## Host: runs the PixeliaOS helper scripts (pixelia-dev, pixelia-launch, ...).
## Autoloaded as `Host`.
##
## Where the scripts come from:
## - Exported build (the real session): /usr/libexec/pixelia/ from the image.
## - Godot editor (Flatpak sandbox): the copies in this repo, under
##   ../system_files/usr/libexec/pixelia/, so changes can be tried without
##   rebuilding the OS image. Falls back to /usr/libexec/pixelia/.
## Inside the Flatpak sandbox, host programs are run with `flatpak-spawn --host`.

const INSTALLED_DIR: String = "/usr/libexec/pixelia/"

var sandboxed: bool = FileAccess.file_exists("/.flatpak-info")
var _tasks: Array[int] = []
var _repo_dir: String = ProjectSettings.globalize_path("res://").path_join("../system_files/usr/libexec/pixelia/").simplify_path() + "/"


func _ready() -> void:
	print("Host: sandboxed=%s, scripts from %s" % [sandboxed, _script_dir()])


## Start a helper and don't wait for it (launching apps and games).
## Returns the process id, or -1 if it couldn't start.
func run(script: String, args: PackedStringArray = []) -> int:
	var cmd: PackedStringArray = _command(script, args)
	print("Host run: ", " ".join(cmd))
	var pid: int = OS.create_process(cmd[0], cmd.slice(1))
	if pid < 0:
		push_error("Host: could not start %s" % script)
	return pid


## Run a helper, wait for it and return what it printed ("" on failure).
## Blocks: use only for quick queries, or call it from a worker thread
## (SystemStats does for pixelia-stats).
func query(script: String, args: PackedStringArray = [], quiet: bool = false) -> String:
	var result: Dictionary = execute(script, args, quiet)
	if result["code"] != 0:
		push_warning("Host: %s exited with %d: %s" % [script, result["code"], result["output"]])
		return ""
	return result["output"]


## Run a helper, wait for it, and return {"code": exit code, "output": text}.
## Output includes stderr. Blocks: only for helpers that return quickly
## (pixelia-launch detaches the game and exits at once).
## `quiet` skips the log line (for helpers polled every few seconds).
func execute(script: String, args: PackedStringArray = [], quiet: bool = false) -> Dictionary:
	var cmd: PackedStringArray = _command(script, args)
	if not quiet:
		print("Host execute: ", " ".join(cmd))
	var output: Array = []
	var code: int = OS.execute(cmd[0], cmd.slice(1), output, true)
	return {"code": code, "output": "".join(output).strip_edges()}


## Run a helper on a worker thread. `on_done` gets {"code", "output"} on the
## main thread; if it belongs to a node that's gone by then, it's skipped.
func run_async(script: String, args: PackedStringArray, on_done: Callable) -> void:
	var holder: Dictionary = {"task": -1}
	holder["task"] = WorkerThreadPool.add_task(func() -> void:
		var result: Dictionary = execute(script, args, true)
		_finish_async.call_deferred(holder, result, on_done))
	_tasks.append(holder["task"])


func _finish_async(holder: Dictionary, result: Dictionary, on_done: Callable) -> void:
	WorkerThreadPool.wait_for_task_completion(holder["task"])
	_tasks.erase(holder["task"])
	if on_done.is_valid():
		on_done.call(result)


func _exit_tree() -> void:
	for task: int in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)


## Full command line for a helper, wrapped for the sandbox when needed.
func _command(script: String, args: PackedStringArray) -> PackedStringArray:
	var cmd := PackedStringArray([_script_dir() + script])
	cmd.append_array(args)
	if sandboxed:
		cmd = PackedStringArray(["flatpak-spawn", "--host"]) + cmd
	return cmd


func _script_dir() -> String:
	if sandboxed and DirAccess.dir_exists_absolute(_repo_dir):
		return _repo_dir
	return INSTALLED_DIR
