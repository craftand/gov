extends SceneTree
## Headless test runner. Usage: godot --headless --path my-game --script res://tests/run_tests.gd -- [filter]


func _initialize() -> void:
	var filter := ""
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		filter = args[0]
	var catcher := ErrorCatcher.new()
	OS.add_logger(catcher)

	var passed := 0
	var failed := 0
	for file in _test_files(filter):
		var script: Script = load("res://tests/" + file)
		if script == null:
			print("FAIL %s: script failed to load" % file)
			failed += 1
			continue
		var probe: Object = script.new()
		var names: Array[String] = []
		for m in script.get_script_method_list():
			if String(m.name).begins_with("test_"):
				names.append(m.name)
		probe = null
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


func _test_files(filter: String) -> Array[String]:
	var files: Array[String] = []
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd" and (filter == "" or f.contains(filter)):
			files.append(f)
	files.sort()
	return files
