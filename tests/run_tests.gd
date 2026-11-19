## Headless test runner.
##
##   godot --headless --path . --script res://tests/run_tests.gd
##
## Every `tests/test_*.gd` file is discovered automatically, every method whose
## name starts with `test_` is executed, and the process exit code reports the
## result (0 = all green). No window, no scene tree, no rendering involved.
extends SceneTree

const TESTS_DIRECTORY := "res://tests"
const EXCLUDED := ["run_tests.gd", "test_case.gd"]

var _total := 0
var _passed := 0
var _failed := 0
var _assertions := 0
var _failure_messages: Array[String] = []


func _initialize() -> void:
	var started := Time.get_ticks_msec()
	var suites := _discover_suites()
	if suites.is_empty():
		print("No test suites found in %s" % TESTS_DIRECTORY)
		quit(1)
		return

	print("Running %d test suites..." % suites.size())
	for path in suites:
		_run_suite(path)

	var elapsed := Time.get_ticks_msec() - started
	print("")
	print("----------------------------------------------")
	print("%d tests, %d assertions, %d passed, %d failed (%d ms)" % [
		_total, _assertions, _passed, _failed, elapsed,
	])
	if _failed > 0:
		print("")
		for message in _failure_messages:
			print("  FAIL  " + message)
	print("----------------------------------------------")
	quit(0 if _failed == 0 else 1)


func _discover_suites() -> Array[String]:
	var suites: Array[String] = []
	var dir := DirAccess.open(TESTS_DIRECTORY)
	if dir == null:
		return suites
	for file_name in dir.get_files():
		if not file_name.begins_with("test_") or not file_name.ends_with(".gd"):
			continue
		if EXCLUDED.has(file_name):
			continue
		suites.append(TESTS_DIRECTORY.path_join(file_name))
	suites.sort()
	return suites


func _run_suite(path: String) -> void:
	var script: Script = load(path)
	if script == null:
		_failed += 1
		_failure_messages.append("%s: cannot load suite" % path)
		return
	var suite: TestCase = script.new()
	var suite_name := path.get_file().get_basename()
	print("\n[%s]" % suite_name)

	for test_name in suite.get_test_methods():
		_total += 1
		suite.set_current_test(test_name)
		var failures_before := suite.failures.size()
		var assertions_before := suite.assertions
		suite.before_each()
		suite.call(test_name)
		suite.after_each()
		_assertions += suite.assertions - assertions_before
		if suite.failures.size() > failures_before:
			_failed += 1
			for i in range(failures_before, suite.failures.size()):
				_failure_messages.append(suite.failures[i])
				print("  FAIL  " + suite.failures[i])
		elif suite.assertions == assertions_before:
			# A test that never asserts almost always died on a script error.
			_failed += 1
			var aborted := "%s: no assertions ran (script error?)" % test_name
			_failure_messages.append(aborted)
			print("  FAIL  " + aborted)
		else:
			_passed += 1
			print("  ok    " + test_name)
