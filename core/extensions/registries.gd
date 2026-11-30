## The set of registries the model needs, plus typed creation helpers.
##
## It is created once by the composition root (`scenes/main.gd` or a test) and
## injected into `Simulation.setup()`. Everything below the simulation receives
## it through its constructor or `configure()` call, so no class has to reach for
## a global to find out which tools, sensors, commands, strategies or motion
## profiles exist.
class_name Registries
extends RefCounted

var tools := Registry.new(Tool, &"gripper")
var sensors := Registry.new(Sensor)
var commands := Registry.new(Command)
var strategies := Registry.new(ControlStrategy, &"manual")
var profiles := Registry.new(MotionProfile, &"linear")


func create_tool(type_id: StringName, robot: RobotModel, config: Dictionary = {}) -> Tool:
	var tool := tools.create(type_id) as Tool
	if tool != null:
		tool.configure(robot, config)
	return tool


func create_sensor(type_id: StringName, robot: RobotModel, config: Dictionary = {}) -> Sensor:
	var sensor := sensors.create(type_id) as Sensor
	if sensor != null:
		sensor.configure(robot, config)
	return sensor


## Builds every sensor listed in `configs`, e.g. [{"type": "joint_position"}].
## A robot without a usable sensor list still gets the end effector sensor.
func build_sensors(robot: RobotModel, configs: Array) -> Array[Sensor]:
	var built: Array[Sensor] = []
	for entry in configs:
		if not (entry is Dictionary):
			continue
		var config: Dictionary = entry
		var sensor := create_sensor(StringName(config.get("type", &"")), robot, config)
		if sensor != null:
			built.append(sensor)
	if built.is_empty():
		var fallback := create_sensor(&"end_effector", robot, {})
		if fallback != null:
			built.append(fallback)
	return built


func create_command(type_id: StringName) -> Command:
	return commands.create(type_id) as Command


## Rebuilds a command from its JSON form ({"type": "...", ...}).
func command_from_dict(data: Dictionary) -> Command:
	var command := create_command(StringName(data.get("type", &"")))
	if command != null:
		command.configure(data)
	return command


func create_strategy(type_id: StringName, context: ControlContext) -> ControlStrategy:
	var strategy := strategies.create(type_id) as ControlStrategy
	if strategy != null:
		strategy.configure(context)
	return strategy


func create_profile(type_id: StringName) -> MotionProfile:
	return profiles.create(type_id) as MotionProfile
