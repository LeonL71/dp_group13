## Discovers the available control strategies.
class_name StrategyLibrary
extends RefCounted

const DIRECTORY := "res://core/control/strategies"

static var _types: Dictionary = {}


static func get_types() -> Dictionary:
	if _types.is_empty():
		_types = ExtensionRegistry.discover(DIRECTORY, ControlStrategy)
	return _types


static func get_type_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in get_types().keys():
		ids.append(id)
	ids.sort()
	return ids


static func create(type_id: StringName, simulation: Simulation) -> ControlStrategy:
	var script: Script = get_types().get(type_id)
	if script == null:
		push_warning("StrategyLibrary: unknown strategy '%s', using manual" % type_id)
		script = get_types().get(&"manual")
	var strategy: ControlStrategy = script.new()
	strategy.configure(simulation)
	return strategy


static func reload() -> void:
	_types.clear()
