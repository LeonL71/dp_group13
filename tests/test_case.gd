## Tiny assertion helper shared by all test suites.
##
## Suites are plain RefCounted classes (no scene tree), which is what makes the
## "engine independence" evaluation metric possible to check: the core logic is
## executed headlessly by `tests/run_tests.gd`.
class_name TestCase
extends RefCounted

var failures: Array[String] = []
var assertions := 0
var _current_test := ""


func set_current_test(test_name: String) -> void:
	_current_test = test_name


func get_test_methods() -> Array[String]:
	var methods: Array[String] = []
	for entry in get_method_list():
		var method_name: String = entry.get("name", "")
		if method_name.begins_with("test_"):
			methods.append(method_name)
	methods.sort()
	return methods


func before_each() -> void:
	pass


func after_each() -> void:
	pass


# --- Fixtures ---------------------------------------------------------------
# The core has no hidden globals: every fixture builds its own registries, exactly
# like the composition root in `scenes/main.gd` does.

func make_registries() -> Registries:
	return RegistryLoader.load_default()


func make_robot(definition: Dictionary) -> RobotModel:
	var robot := RobotModel.new()
	robot.configure(definition, make_registries())
	return robot


## The robot of a stored definition (e.g. the Dobot Magician).
func build_robot(robot_id: StringName = &"dobot_magician") -> RobotModel:
	return make_robot(RobotLoader.load_definition(robot_id))


func make_simulation(robot_id: StringName = &"dobot_magician") -> Simulation:
	var simulation := Simulation.new()
	simulation.setup(RobotLoader.load_definition(robot_id), make_registries())
	return simulation


## Runs `seconds` of simulated time in fixed steps.
func run_for(simulation: Simulation, seconds: float) -> void:
	for i in int(seconds / Simulation.FIXED_DT):
		simulation.tick(Simulation.FIXED_DT)


# --- Assertions -------------------------------------------------------------

func assert_true(condition: bool, message: String) -> void:
	assertions += 1
	if not condition:
		_fail("expected true: " + message)


func assert_false(condition: bool, message: String) -> void:
	assertions += 1
	if condition:
		_fail("expected false: " + message)


func assert_eq(actual: Variant, expected: Variant, message: String) -> void:
	assertions += 1
	if actual != expected:
		_fail("%s (expected %s, got %s)" % [message, str(expected), str(actual)])


func assert_almost_eq(actual: float, expected: float, message: String, tolerance: float = 0.0001) -> void:
	assertions += 1
	if absf(actual - expected) > tolerance:
		_fail("%s (expected %.5f, got %.5f)" % [message, expected, actual])


func assert_vec3(actual: Vector3, expected: Vector3, message: String, tolerance: float = 0.001) -> void:
	assertions += 1
	if actual.distance_to(expected) > tolerance:
		_fail("%s (expected %s, got %s)" % [message, str(expected), str(actual)])


func fail(message: String) -> void:
	assertions += 1
	_fail(message)


func _fail(message: String) -> void:
	failures.append("%s: %s" % [_current_test, message])
