## Generic plug-in registry: maps a `type_id()` to the script that implements it.
##
## One instance per kind of extension (tools, sensors, commands, strategies,
## motion profiles). A registry is a plain object that is passed to whoever needs
## it - there are no static caches or hidden globals - and it never touches the
## file system. Finding the scripts is the job of `io/script_scanner.gd`.
class_name Registry
extends RefCounted

## Every registered script must extend this class (null = no check).
var base_script: Script = null
## Type created when an unknown id is requested (empty = return null instead).
var fallback_id: StringName = &""

var _types: Dictionary = {}


func _init(base: Script = null, fallback: StringName = &"") -> void:
	base_script = base
	fallback_id = fallback


## Registers `script` under the id its instances report from `type_id()`.
## Scripts that do not extend `base_script` or lack `type_id()` are ignored.
func register(script: Script) -> bool:
	if script == null or script == base_script:
		return false
	var probe: Variant = script.new()
	if base_script != null and not is_instance_of(probe, base_script):
		return false
	if not probe.has_method("type_id"):
		return false
	_types[probe.type_id()] = script
	return true


## Registers every script of the list and returns how many were accepted.
func register_all(scripts: Array) -> int:
	var accepted := 0
	for script in scripts:
		if register(script):
			accepted += 1
	return accepted


func has_type(type_id: StringName) -> bool:
	return _types.has(type_id)


func size() -> int:
	return _types.size()


func get_type_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in _types.keys():
		ids.append(id)
	ids.sort()
	return ids


## Creates a new, unconfigured instance. Unknown ids fall back to `fallback_id`
## (with a warning) or return null when no fallback is set.
func create(type_id: StringName) -> Variant:
	var script: Script = _types.get(type_id)
	if script == null and fallback_id != &"":
		push_warning("Registry: unknown type '%s', using '%s'" % [type_id, fallback_id])
		script = _types.get(fallback_id)
	if script == null:
		push_warning("Registry: unknown type '%s'" % type_id)
		return null
	return script.new()
