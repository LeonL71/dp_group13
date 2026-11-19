## Discovers and creates end effectors.
##
## The directory is scanned once and cached. Adding `my_tool.gd` with a
## `type_id()` to `core/robot/tools/` makes it available to robot definitions and
## to the GUI automatically.
class_name ToolLibrary
extends RefCounted

const DIRECTORY := "res://core/robot/tools"

static var _types: Dictionary = {}


static func get_types() -> Dictionary:
	if _types.is_empty():
		_types = ExtensionRegistry.discover(DIRECTORY, Tool)
	return _types


static func get_type_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in get_types().keys():
		ids.append(id)
	ids.sort()
	return ids


static func has_type(type_id: StringName) -> bool:
	return get_types().has(type_id)


static func create(type_id: StringName, robot: RobotModel, config: Dictionary = {}) -> Tool:
	var script: Script = get_types().get(type_id)
	if script == null:
		push_warning("Unknown tool type '%s', using gripper" % type_id)
		script = get_types().get(&"gripper")
	var tool: Tool = script.new()
	tool.configure(robot, config)
	return tool


static func reload() -> void:
	_types.clear()
