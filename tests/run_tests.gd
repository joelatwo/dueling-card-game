extends SceneTree
## Minimal headless test runner.
##   godot --headless --path . --script res://tests/run_tests.gd
## Runs every method starting with "test_" in res://tests/test_*.gd.
## Exit code is the number of failed tests (0 = all passed).


func _init() -> void:
	var failed := 0
	var passed := 0
	var files := []
	for f in DirAccess.get_files_at("res://tests"):
		if f.begins_with("test_") and f.ends_with(".gd") and f != "test_case.gd":
			files.append(f)
	files.sort()
	for f in files:
		var script: Script = load("res://tests/" + f)
		for m in script.get_script_method_list():
			var name: String = m["name"]
			if not name.begins_with("test_"):
				continue
			var t = script.new()
			t.call(name)
			if t.failures.is_empty():
				passed += 1
			else:
				failed += 1
				print("FAIL %s::%s" % [f, name])
				for msg in t.failures:
					print("    ", msg)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(failed)
