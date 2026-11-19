## Loads robot designs from `data/robots/*.json`.
##
## A new robot (different link lengths, extra joints, another grip) is a new JSON
## file - no code change, no scene change.
class_name RobotLibrary
extends RefCounted

const DIRECTORY := "res://data/robots"
const DEFAULT_ROBOT := &"dobot_magician"

static var _definitions: Dictionary = {}


static func get_definitions() -> Dictionary:
	if _definitions.is_empty():
		_scan()
	return _definitions


static func _scan() -> void:
	_definitions.clear()
	var dir := DirAccess.open(DIRECTORY)
	if dir == null:
		push_error("RobotLibrary: cannot open %s" % DIRECTORY)
		return
	for file_name in dir.get_files():
		if not file_name.ends_with(".json"):
			continue
		var path := DIRECTORY.path_join(file_name)
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not (parsed is Dictionary):
			push_error("RobotLibrary: %s is not a valid robot definition" % path)
			continue
		var definition: Dictionary = parsed
		var robot_id := StringName(definition.get("id", file_name.get_basename()))
		_definitions[robot_id] = definition


static func get_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in get_definitions().keys():
		ids.append(id)
	ids.sort()
	return ids


static func has_robot(robot_id: StringName) -> bool:
	return get_definitions().has(robot_id)


static func get_definition(robot_id: StringName) -> Dictionary:
	var definitions := get_definitions()
	if definitions.has(robot_id):
		return (definitions[robot_id] as Dictionary).duplicate(true)
	if definitions.has(DEFAULT_ROBOT):
		return (definitions[DEFAULT_ROBOT] as Dictionary).duplicate(true)
	return {}


## Builds a ready-to-tick RobotModel.
static func build(robot_id: StringName = DEFAULT_ROBOT) -> RobotModel:
	var robot := RobotModel.new()
	robot.configure(get_definition(robot_id))
	return robot


static func reload() -> void:
	_definitions.clear()
