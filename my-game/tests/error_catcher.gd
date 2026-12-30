class_name ErrorCatcher
extends Logger
## Records every engine error so a crashed test cannot pass silently.

var errors: PackedStringArray = PackedStringArray()


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
	if error_type == Logger.ERROR_TYPE_WARNING:
		return
	var text := rationale if rationale != "" else code
	errors.append("%s (%s:%d in %s)" % [text, file, line, function])
