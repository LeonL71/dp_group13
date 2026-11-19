## Discovers sensor types and builds the sensors a robot definition asks for.
class_name SensorLibrary
extends RefCounted

const DIRECTORY := "res://core/sensor/kinds"

static var _types: Dictionary = {}


static func get_types() -> Dictionary:
	if _types.is_empty():
		_types = ExtensionRegistry.discover(DIRECTORY, Sensor)
	return _types


static func get_type_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id in get_types().keys():
		ids.append(id)
	ids.sort()
	return ids


static func create(type_id: StringName, robot: RobotModel, config: Dictionary = {}) -> Sensor:
	var script: Script = get_types().get(type_id)
	if script == null:
		push_warning("SensorLibrary: unknown sensor type '%s'" % type_id)
		return null
	var sensor: Sensor = script.new()
	sensor.configure(robot, config)
	return sensor


## Builds every sensor listed in `configs`, e.g. [{"type": "joint_position"}].
static func build_from_configs(robot: RobotModel, configs: Array) -> Array[Sensor]:
	var sensors: Array[Sensor] = []
	for entry in configs:
		if not (entry is Dictionary):
			continue
		var config: Dictionary = entry
		var sensor := create(StringName(config.get("type", &"")), robot, config)
		if sensor != null:
			sensors.append(sensor)
	if sensors.is_empty():
		sensors.append(create(&"end_effector", robot, {}))
	return sensors


static func reload() -> void:
	_types.clear()
