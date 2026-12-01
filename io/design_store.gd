## Saves and loads a customised robot design (`user://designs/<robot id>.json`).
##
## The design is the robot definition Dictionary after joints, sensors or grips were
## added in the running app. `scenes/main.gd` prefers a saved design over the
## definition shipped in `data/robots/`; deleting the saved file restores the default.
class_name DesignStore
extends RefCounted

const DEFAULT_DIRECTORY := "user://designs"


static func path_for(robot_id: StringName, directory: String = DEFAULT_DIRECTORY) -> String:
	return directory.path_join("%s.json" % String(robot_id))


static func has_design(robot_id: StringName, directory: String = DEFAULT_DIRECTORY) -> bool:
	return FileAccess.file_exists(path_for(robot_id, directory))


static func save_design(definition: Dictionary, directory: String = DEFAULT_DIRECTORY) -> Error:
	var robot_id := StringName(definition.get("id", ""))
	if robot_id == &"":
		return ERR_INVALID_DATA
	var error := DirAccess.make_dir_recursive_absolute(directory)
	if error != OK:
		return error
	var file := FileAccess.open(path_for(robot_id, directory), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(definition, "\t"))
	return OK


## The saved definition, or an empty Dictionary when there is none (or it is damaged).
static func load_design(robot_id: StringName, directory: String = DEFAULT_DIRECTORY) -> Dictionary:
	var path := path_for(robot_id, directory)
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		push_warning("DesignStore: %s is not a valid robot design, ignoring it" % path)
		return {}
	return parsed


static func delete_design(robot_id: StringName, directory: String = DEFAULT_DIRECTORY) -> bool:
	if not has_design(robot_id, directory):
		return false
	return DirAccess.remove_absolute(path_for(robot_id, directory)) == OK
