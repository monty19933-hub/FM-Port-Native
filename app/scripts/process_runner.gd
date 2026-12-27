class_name FMProcessRunner
extends Node

signal completed(result: Dictionary)

var _thread: Thread
var _active := false


func is_active() -> bool:
	return _active


func run(executable: String, arguments: PackedStringArray) -> bool:
	if _active:
		return false
	_active = true
	_thread = Thread.new()
	var error := _thread.start(_execute.bind(executable, arguments))
	if error != OK:
		_active = false
		completed.emit({"code": error, "output": "", "started": false})
		return false
	return true


func _execute(executable: String, arguments: PackedStringArray) -> void:
	var output: Array = []
	var code := OS.execute(executable, arguments, output, true, false)
	var joined := ""
	for chunk: Variant in output:
		joined += str(chunk)
	call_deferred("_deliver", {"code": code, "output": joined, "started": true})


func _deliver(result: Dictionary) -> void:
	if _thread != null:
		_thread.wait_to_finish()
	_thread = null
	_active = false
	completed.emit(result)


func _exit_tree() -> void:
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
