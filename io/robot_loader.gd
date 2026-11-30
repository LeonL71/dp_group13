## Loads robot designs from `data/robots/*.json`.
##
## A new robot (different link lengths, extra joints, another grip) is a new JSON
## file - no code change, no scene change. The loader only produces plain
## dictionaries; turning one into a `RobotModel` happens in `Simulation.setup()`.
class_name RobotLoader
extends RefCounted

const DIRECTORY := "res://data/robots"
const DEFAULT_ROBOT := &"dobot_magician"


## Every robot definition found in the folder, keyed by robot id.
static func load_all(directory: String = DIRECTORY) -> Dictionary:
	var definitions := {}
	var dir := DirAccess.open(directory)
	if dir == null:
		push_error("RobotLoader: cannot open %s" % directory)
		return definitions
	for file_name in dir.get_files():
		if not file_name.ends_with(".json"):
			continue
		var path := directory.path_join(file_name)
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not (parsed is Dictionary):
			push_error("RobotLoader: %s is not a valid robot definition" % path)
			continue
		var definition: Dictionary = parsed
		definitions[StringName(definition.get("id", file_name.get_basename()))] = definition
	return definitions


static func get_ids(directory: String = DIRECTORY) -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in load_all(directory).keys():
		ids.append(id)
	ids.sort()
	return ids


static func has_robot(robot_id: StringName, directory: String = DIRECTORY) -> bool:
	return load_all(directory).has(robot_id)


## The definition of `robot_id`, or of the default robot when it does not exist.
## Empty when nothing could be loaded.
static func load_definition(robot_id: StringName = DEFAULT_ROBOT, directory: String = DIRECTORY) -> Dictionary:
	var definitions := load_all(directory)
	if definitions.has(robot_id):
		return (definitions[robot_id] as Dictionary).duplicate(true)
	if definitions.has(DEFAULT_ROBOT):
		return (definitions[DEFAULT_ROBOT] as Dictionary).duplicate(true)
	return {}
