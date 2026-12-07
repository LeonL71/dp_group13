## Saves and loads command programs as JSON files.
##
## Programs are plain data (an array of command dictionaries), so this class never
## needs to know about commands, registries or the simulation. Together with the
## other classes in `io/` it is the only code that touches the file system.
class_name ProgramStore
extends RefCounted

const DEFAULT_DIRECTORY := "user://programs"


static func ensure_directory(directory: String = DEFAULT_DIRECTORY) -> bool:
	if DirAccess.dir_exists_absolute(directory):
		return true
	return DirAccess.make_dir_recursive_absolute(directory) == OK


## Saves `commands` (array of command dictionaries, see `Simulation.export_program`)
## under `program_name`.
static func save_program(program_name: String, commands: Array, directory: String = DEFAULT_DIRECTORY) -> Error:
	if not ensure_directory(directory):
		return ERR_CANT_CREATE
	var data := {
		"name": program_name,
		"version": 1,
		"saved_at": Time.get_datetime_string_from_system(),
		"commands": commands,
	}
	var file := FileAccess.open(directory.path_join(_file_name(program_name)), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return OK


## Reads a saved program; empty dictionary when the file is missing or invalid.
## The command list is under the "commands" key.
static func load_program(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary and parsed.get("commands") is Array else {}


static func list_programs(directory: String = DEFAULT_DIRECTORY) -> Array[String]:
	var names: Array[String] = []
	var dir := DirAccess.open(directory)
	if dir == null:
		return names
	for file_name in dir.get_files():
		if file_name.ends_with(".json"):
			names.append(file_name.get_basename())
	names.sort()
	return names


static func path_for(program_name: String, directory: String = DEFAULT_DIRECTORY) -> String:
	return directory.path_join(_file_name(program_name))


static func _file_name(program_name: String) -> String:
	var safe := program_name.strip_edges()
	safe = safe.replace("\\", "_").replace("/", "_").replace(":", "_").replace("*", "_")
	safe = safe.replace("?", "_").replace("\"", "_").replace("<", "_").replace(">", "_").replace("|", "_")
	if safe.is_empty():
		safe = "program"
	return safe + ".json"
