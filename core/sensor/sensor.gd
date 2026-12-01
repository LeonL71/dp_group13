## Base class for sensors attached to the arm.
##
## A sensor exposes named numeric channels which the telemetry recorder samples
## every tick and the graph widget plots. Adding a sensor = one file in
## `core/sensor/kinds/` plus an entry in the robot definition.
class_name Sensor
extends RefCounted

var id: StringName = &"sensor"
var display_name := "Sensor"
var _robot_ref: WeakRef = null

## The robot this sensor reads (held weakly: the simulation owns the sensors and
## the robot, a strong reference here would only create a cycle).
var robot: RobotModel:
	get:
		return _robot_ref.get_ref() if _robot_ref != null else null
	set(value):
		_robot_ref = weakref(value) if value != null else null
var channels: Array[StringName] = []
## channel -> human readable label (used by the graph legend).
var labels: Dictionary = {}


## Registry id used in robot definitions ("sensors": [{"type": "..."}]).
func type_id() -> StringName:
	return &"sensor"


## True when the sensor can be limited to one joint with the `joint` config key.
func accepts_joint_filter() -> bool:
	return false


func configure(owner_robot: RobotModel, config: Dictionary = {}) -> void:
	robot = owner_robot
	id = StringName(config.get("id", type_id()))
	display_name = String(config.get("name", display_name))
	channels = []
	labels = {}
	_build_channels(config)


## Subclasses declare their channels here.
func _build_channels(_config: Dictionary) -> void:
	pass


func get_channel_ids() -> Array[StringName]:
	return channels


func get_label(channel: StringName) -> String:
	return String(labels.get(channel, String(channel)))


func add_channel(channel: StringName, label: String) -> void:
	channels.append(channel)
	labels[channel] = label


## Current sample: channel -> value.
func read() -> Dictionary:
	return {}


## Optional 0..1 fallback range for channels without history.
func get_expected_range(_channel: StringName) -> Vector2:
	return Vector2(0.0, 1.0)
