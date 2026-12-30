class_name ErrorLog
extends Logger
## Collects every error the engine reports, so a test that hits one can't pass.

var _mutex := Mutex.new()
var _errors: Array[String] = []


func _log_error(function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var place := "%s:%d in %s" % [file, line, function]
	for trace in script_backtraces:
		if trace.get_frame_count() > 0:
			place = "%s:%d in %s" % [trace.get_frame_file(0), trace.get_frame_line(0), trace.get_frame_function(0)]
			break
	_mutex.lock()
	_errors.append("%s (%s)" % [rationale if rationale else code, place])
	_mutex.unlock()


## Returns the errors since the last call.
func take() -> Array[String]:
	_mutex.lock()
	var taken := _errors
	_errors = []
	_mutex.unlock()
	return taken
