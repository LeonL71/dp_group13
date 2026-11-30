## Finds the GDScript files of a folder (file system access).
##
## The scanner only LOCATES scripts; deciding which ones are plug-ins is the job
## of `Registry`. It lives in `io/` because it talks to `DirAccess`.
class_name ScriptScanner
extends RefCounted


## Loads every top-level `.gd` file of `directory` (sub-folders are not scanned,
## which is why a tool's state classes can sit in a sub-folder next to its file).
##
## In exported projects scripts can show up as `name.gd.remap` in directory
## listings; the suffix is removed so `load()` receives the path it understands.
static func scan(directory: String) -> Array[Script]:
	var scripts: Array[Script] = []
	var files := DirAccess.get_files_at(directory)
	files.sort()
	var seen := {}
	for file_name in files:
		var script_name := file_name.trim_suffix(".remap")
		if not script_name.ends_with(".gd") or seen.has(script_name):
			continue
		seen[script_name] = true
		var script := load(directory.path_join(script_name)) as Script
		if script != null:
			scripts.append(script)
	return scripts
