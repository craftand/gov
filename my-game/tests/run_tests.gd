extends SceneTree
## Headless test runner. Usage: godot --headless --path my-game --script res://tests/run_tests.gd -- [filter]


func _initialize() -> void:
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)

	# Nodes added during _initialize get _ready only once the tree has run a frame.
	await process_frame
	var passed := 0
	var failed := 0
	for file in _test_files(filter):
		var script: Script = load("res://tests/" + file)
		var names: Array[String] = []
		var problem := _check_script(script, names)
		if problem != "":
			print("FAIL %s: %s" % [file, problem])
			failed += 1
			continue
		for test_name in names:
			var test: TestCase = script.new()
			test.tree = self
			catcher.errors.clear()
			await test.call(test_name)
			for node in test.added:
				if is_instance_valid(node):
					node.queue_free()
			await process_frame
			var problems := PackedStringArray(test.failures)
			problems.append_array(catcher.errors)
			if problems.is_empty():
				passed += 1
				print("PASS %s::%s" % [file, test_name])
			else:
				failed += 1
				print("FAIL %s::%s" % [file, test_name])
				for p in problems:
					print("     " + p)
	if passed + failed == 0:
		print("FAIL no tests ran")
		failed += 1
	print("%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)


## Returns "" when the script can be run, else the reason it cannot. Fills `names` with its test_* methods.
## load() returns a non-null GDScript even when the file fails to parse, so a null check is not enough.
func _check_script(script: Script, names: Array[String]) -> String:
	if script == null or not script.can_instantiate():
		return "script failed to load or compile"
	if not _extends_test_case(script):
		return "script does not extend TestCase"
	for m in script.get_script_method_list():
		if m.name == "_init" and m.args.size() > m.default_args.size():
			return "script _init requires arguments, so it cannot be instantiated"
		if String(m.name).begins_with("test_") and m.args.size() > m.default_args.size():
			return "test_* method requires arguments: %s" % m.name
		if String(m.name).begins_with("test_"):
			names.append(m.name)
	if names.is_empty():
		return "script has no test_* methods"
	return ""


func _extends_test_case(script: Script) -> bool:
	var base := script
	while base != null:
		if base == TestCase:
			return true
		base = base.get_base_script()
	return false


func _test_files(filter: String) -> Array[String]:
	var files: Array[String] = []
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd" and (filter == "" or f.contains(filter)):
			files.append(f)
	files.sort()
	return files
