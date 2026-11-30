## The generic plug-in registry and the script scanner.
class_name TestRegistry
extends TestCase


func test_registers_scripts_by_type_id() -> void:
	var registry := Registry.new(Command)
	assert_true(registry.register(WaitCommand), "wait command accepted")
	assert_true(registry.has_type(&"wait"), "registered under its type id")
	assert_eq(registry.size(), 1, "one entry")


func test_rejects_scripts_of_the_wrong_base_class() -> void:
	var registry := Registry.new(Command)
	assert_false(registry.register(GripperTool), "a tool is not a command")
	assert_false(registry.register(null), "null rejected")
	assert_false(registry.register(Command), "the base class itself is not a plug-in")


func test_create_returns_fresh_instances() -> void:
	var registry := Registry.new(Command)
	registry.register(WaitCommand)
	var first: Command = registry.create(&"wait")
	var second: Command = registry.create(&"wait")
	assert_true(first != second, "every call builds a new object")


func test_unknown_type_without_fallback_returns_null() -> void:
	var registry := Registry.new(Command)
	assert_true(registry.create(&"nothing") == null, "no fallback, no object")


func test_unknown_type_uses_the_fallback() -> void:
	var registry := Registry.new(Tool, &"gripper")
	registry.register(GripperTool)
	var tool: Tool = registry.create(&"does_not_exist")
	assert_eq(tool.type_id(), &"gripper", "fallback type created")


func test_registries_are_independent_objects() -> void:
	var a := Registry.new(Command)
	var b := Registry.new(Command)
	a.register(WaitCommand)
	assert_false(b.has_type(&"wait"), "no hidden global state between registries")


func test_scanner_finds_the_plugin_folders() -> void:
	assert_true(ScriptScanner.scan(RegistryLoader.COMMANDS_DIRECTORY).size() >= 4, "command scripts found")
	assert_true(ScriptScanner.scan(RegistryLoader.PROFILES_DIRECTORY).size() >= 2, "profile scripts found")
	assert_eq(ScriptScanner.scan("res://does/not/exist").size(), 0, "missing folder gives an empty list")


func test_default_registries_are_complete() -> void:
	var registries := RegistryLoader.load_default()
	assert_eq(registries.commands.size(), 4, "four command kinds")
	for id in [&"home", &"joint_move", &"tool", &"wait"]:
		assert_true(registries.commands.has_type(id), "command '%s' registered" % id)
	assert_eq(registries.strategies.size(), 3, "three strategies")
	for id in [&"auto_cycle", &"manual", &"queue"]:
		assert_true(registries.strategies.has_type(id), "strategy '%s' registered" % id)
	assert_eq(registries.tools.size(), 2, "two tools")


func test_command_round_trip_through_the_registry() -> void:
	var registries := make_registries()
	var command := registries.command_from_dict({"type": "tool", "action": "close"})
	assert_eq(command.to_dict()["action"], "close", "configured from data")
	assert_true(registries.command_from_dict({"type": "nope"}) == null, "unknown command type gives null")
