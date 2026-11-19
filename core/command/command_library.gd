## Discovers command types and rebuilds them from saved JSON.
class_name CommandLibrary
extends RefCounted

const DIRECTORY := "res://core/command/kinds"

static var _types: Dictionary = {}


static func get_types() -> Dictionary:
	if _types.is_empty():
		_types = ExtensionRegistry.discover(DIRECTORY, Command)
	return _types


static func get_type_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in get_types().keys():
		ids.append(id)
	ids.sort()
	return ids


static func create(type_id: StringName) -> Command:
	var script: Script = get_types().get(type_id)
	if script == null:
		push_warning("CommandLibrary: unknown command type '%s'" % type_id)
		return null
	var command: Command = script.new()
	return command


static func from_dict(data: Dictionary) -> Command:
	var command := create(StringName(data.get("type", &"")))
	if command == null:
		return null
	command.configure(data)
	return command


static func reload() -> void:
	_types.clear()
