## Discovers extension classes in a directory at runtime.
##
## Every `.gd` file in `directory` that extends `base_script` and implements
## `type_id()` is registered by that id. Dropping a new file into the folder is
## therefore enough to add a new sensor / tool / command / strategy - existing
## code is not touched.
class_name ExtensionRegistry
extends RefCounted


## Returns `{type_id: GDScript}` for every matching script in `directory`.
static func discover(directory: String, base_script: Script) -> Dictionary:
	var found: Dictionary = {}
	var files := DirAccess.get_files_at(directory)
	for file_name in files:
		if not file_name.ends_with(".gd"):
			continue
		var script: Script = load(directory.path_join(file_name))
		if script == null or script == base_script:
			continue
		var probe = script.new()
		if not is_instance_of(probe, base_script):
			continue
		if not probe.has_method("type_id"):
			continue
		found[probe.type_id()] = script
	return found
